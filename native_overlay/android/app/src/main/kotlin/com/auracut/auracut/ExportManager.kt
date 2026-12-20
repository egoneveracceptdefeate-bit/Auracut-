package com.auracut.auracut

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.media3.common.C
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.OverlaySettings
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.common.audio.SpeedProvider
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.Crop
import androidx.media3.effect.FrameDropEffect
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.effect.ScaleAndRotateTransformation
import androidx.media3.effect.SingleColorLut
import androidx.media3.effect.StaticOverlaySettings
import androidx.media3.effect.TextureOverlay
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import com.google.common.collect.ImmutableList
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.concurrent.thread

/**
 * Turns an export job (JSON from Flutter) into a Media3 Composition and runs
 * it. Video is streamed through the hardware codecs, so large files are never
 * loaded into memory.
 */
@UnstableApi
class ExportManager(
    private val context: Context,
    private val callbacks: Callbacks,
) {
    interface Callbacks {
        fun onProgress(progress: Double)
        fun onCompleted(uri: String, name: String, canOpen: Boolean, location: String)
        fun onFailed(message: String)
    }

    private val main = Handler(Looper.getMainLooper())
    private var transformer: Transformer? = null
    private var tempFile: File? = null
    private var running = false
    private var cancelled = false
    private var displayName = "AURACUT.mp4"
    private var bitmaps = mutableListOf<Bitmap>()

    private val poll = object : Runnable {
        override fun run() {
            val t = transformer ?: return
            if (!running) return
            val holder = ProgressHolder()
            if (t.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                callbacks.onProgress(holder.progress / 100.0)
            }
            main.postDelayed(this, 300)
        }
    }

    fun start(json: String) {
        check(!running) { "An export is already running" }
        val job = JSONObject(json)
        cancelled = false
        displayName = job.getString("fileName")

        val width = job.getInt("width")
        val height = job.getInt("height")
        val fps = job.getInt("fps")
        val bitrate = job.getInt("bitrate")

        // 1. Video track (clips one after another).
        val videoSequence = EditedMediaItemSequence.Builder(emptyList<EditedMediaItem>())
            .experimentalSetForceAudioTrack(true)
        val videoClips = job.getJSONArray("videoClips")
        for (i in 0 until videoClips.length()) {
            videoSequence.addItem(buildVideoItem(videoClips.getJSONObject(i), width, height))
        }
        val sequences = mutableListOf(videoSequence.build())

        // 2. Audio clips, each on its own sequence so they can overlap.
        val audioClips = job.getJSONArray("audioClips")
        for (i in 0 until audioClips.length()) {
            val a = audioClips.getJSONObject(i)
            val seq = EditedMediaItemSequence.Builder(emptyList<EditedMediaItem>())
            val gapUs = a.getLong("timelineStartMs") * 1000L
            if (gapUs > 0) seq.addGap(gapUs)
            seq.addItem(buildAudioItem(a))
            sequences.add(seq.build())
        }

        // 3. Composition-level effects: text overlays and frame rate.
        val compositionEffects = ArrayList<Effect>()
        val overlays = buildTextOverlays(job.getJSONArray("texts"))
        if (overlays.isNotEmpty()) {
            compositionEffects.add(OverlayEffect(ImmutableList.copyOf(overlays)))
        }
        if (job.getBoolean("limitFps")) {
            compositionEffects.add(FrameDropEffect.createDefaultFrameDropEffect(fps.toFloat()))
        }
        val composition = Composition.Builder(sequences)
            .setEffects(Effects(emptyList<AudioProcessor>(), compositionEffects))
            .build()

        // 4. Encoder: H.264 + AAC for compatibility, bitrate chosen by Flutter.
        val encoderFactory = DefaultEncoderFactory.Builder(context)
            .setRequestedVideoEncoderSettings(
                VideoEncoderSettings.Builder().setBitrate(bitrate).build(),
            )
            .setEnableFallback(true)
            .build()

        val out = File(context.cacheDir, "export_${System.currentTimeMillis()}.mp4")
        tempFile = out

        val listener = object : Transformer.Listener {
            override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                finish { saveAndReport(out) }
            }

            override fun onError(
                composition: Composition,
                exportResult: ExportResult,
                exportException: ExportException,
            ) {
                finish {
                    out.delete()
                    if (cancelled) {
                        callbacks.onFailed("cancelled")
                    } else {
                        callbacks.onFailed(
                            "${exportException.errorCodeName}: ${exportException.message ?: "Export failed"}",
                        )
                    }
                }
            }
        }

        val t = Transformer.Builder(context)
            .setEncoderFactory(encoderFactory)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .addListener(listener)
            .build()
        transformer = t
        running = true
        t.start(composition, out.absolutePath)
        main.postDelayed(poll, 300)
    }

    fun cancel() {
        if (!running) return
        cancelled = true
        transformer?.cancel()
    }

    private fun finish(block: () -> Unit) {
        running = false
        main.removeCallbacks(poll)
        transformer = null
        bitmaps.forEach { it.recycle() }
        bitmaps = mutableListOf()
        block()
    }

    // ---- Video clips ----------------------------------------------------

    private fun buildVideoItem(c: JSONObject, width: Int, height: Int): EditedMediaItem {
        val item = mediaItem(c.getString("path"), c.getLong("startMs"), c.getLong("endMs"))
        val look = c.getJSONObject("look")
        val effects = ArrayList<Effect>()

        // Same order as the preview: crop, flip, rotate, colour, fit to frame.
        val l = look.getDouble("cropL").toFloat()
        val t = look.getDouble("cropT").toFloat()
        val r = look.getDouble("cropR").toFloat()
        val b = look.getDouble("cropB").toFloat()
        if (l > 0f || t > 0f || r > 0f || b > 0f) {
            // Crop takes normalised device coordinates (-1..1).
            effects.add(Crop(-1f + 2f * l, 1f - 2f * r, -1f + 2f * b, 1f - 2f * t))
        }
        val flipH = look.getBoolean("flipH")
        val flipV = look.getBoolean("flipV")
        if (flipH || flipV) {
            effects.add(
                ScaleAndRotateTransformation.Builder()
                    .setScale(if (flipH) -1f else 1f, if (flipV) -1f else 1f)
                    .build(),
            )
        }
        val rotation = look.getInt("rotation")
        if (rotation != 0) {
            // Media3 rotates counter-clockwise; the app stores clockwise.
            effects.add(
                ScaleAndRotateTransformation.Builder()
                    .setRotationDegrees(-rotation.toFloat())
                    .build(),
            )
        }
        val matrix = look.optJSONArray("matrix")
        if (matrix != null && matrix.length() == 20) {
            effects.add(colourLut(matrix))
        }
        effects.add(
            Presentation.createForWidthAndHeight(width, height, Presentation.LAYOUT_SCALE_TO_FIT),
        )

        val audio = ArrayList<AudioProcessor>()
        val volume = c.getDouble("volume").toFloat()
        if (volume != 1f) audio.add(volumeProcessor(volume))

        val speed = c.getDouble("speed").toFloat()
        if (speed != 1f) {
            val change = Effects.createExperimentalSpeedChangingEffect(constantSpeed(speed))
            audio.add(0, change.first)
            effects.add(0, change.second)
        }
        addFade(audio, c)
        return EditedMediaItem.Builder(item)
            .setEffects(Effects(audio, effects))
            .build()
    }

    private fun buildAudioItem(a: JSONObject): EditedMediaItem {
        val item = mediaItem(a.getString("path"), a.getLong("startMs"), a.getLong("endMs"))
        val audio = ArrayList<AudioProcessor>()
        val volume = a.getDouble("volume").toFloat()
        if (volume != 1f) audio.add(volumeProcessor(volume))
        val speed = a.getDouble("speed").toFloat()
        if (speed != 1f) {
            val change = Effects.createExperimentalSpeedChangingEffect(constantSpeed(speed))
            audio.add(0, change.first)
        }
        addFade(audio, a)
        return EditedMediaItem.Builder(item)
            .setRemoveVideo(true)
            .setEffects(Effects(audio, emptyList<Effect>()))
            .build()
    }

    private fun addFade(audio: MutableList<AudioProcessor>, c: JSONObject) {
        val fadeIn = c.optLong("fadeInMs", 0)
        val fadeOut = c.optLong("fadeOutMs", 0)
        if (fadeIn > 0 || fadeOut > 0) {
            audio.add(FadeAudioProcessor(fadeIn, fadeOut, c.getLong("outDurationMs")))
        }
    }

    private fun mediaItem(path: String, startMs: Long, endMs: Long): MediaItem {
        return MediaItem.Builder()
            .setUri(Uri.fromFile(File(path)))
            .setClippingConfiguration(
                MediaItem.ClippingConfiguration.Builder()
                    .setStartPositionMs(startMs)
                    .setEndPositionMs(endMs)
                    .build(),
            )
            .build()
    }

    private fun constantSpeed(speed: Float): SpeedProvider = object : SpeedProvider {
        override fun getSpeed(timeUs: Long): Float = speed
        override fun getNextSpeedChangeTimeUs(timeUs: Long): Long = C.TIME_UNSET
    }

    private fun volumeProcessor(volume: Float): ChannelMixingAudioProcessor {
        val p = ChannelMixingAudioProcessor()
        p.putChannelMixingMatrix(ChannelMixingMatrix.createForConstantGain(1, 1).scaleBy(volume))
        p.putChannelMixingMatrix(ChannelMixingMatrix.createForConstantGain(2, 2).scaleBy(volume))
        return p
    }

    /**
     * Bakes the 4x5 colour matrix (values 0..255, offsets included) into a 3D
     * lookup table so the export matches the preview exactly.
     */
    private fun colourLut(m: JSONArray): SingleColorLut {
        val n = 33
        val v = DoubleArray(20) { m.getDouble(it) }
        val cube = Array(n) { Array(n) { IntArray(n) } }
        fun clamp(x: Double): Int = Math.round(x).toInt().coerceIn(0, 255)
        for (ri in 0 until n) {
            val r = ri * 255.0 / (n - 1)
            for (gi in 0 until n) {
                val g = gi * 255.0 / (n - 1)
                for (bi in 0 until n) {
                    val b = bi * 255.0 / (n - 1)
                    val outR = v[0] * r + v[1] * g + v[2] * b + v[4]
                    val outG = v[5] * r + v[6] * g + v[7] * b + v[9]
                    val outB = v[10] * r + v[11] * g + v[12] * b + v[14]
                    cube[ri][gi][bi] = Color.rgb(clamp(outR), clamp(outG), clamp(outB))
                }
            }
        }
        return SingleColorLut.createFromCube(cube)
    }

    // ---- Text -----------------------------------------------------------

    /** Each text is a full-frame transparent PNG drawn by Flutter. */
    private fun buildTextOverlays(texts: JSONArray): List<TextureOverlay> {
        val list = ArrayList<TextureOverlay>()
        for (i in 0 until texts.length()) {
            val t = texts.getJSONObject(i)
            val bmp = BitmapFactory.decodeFile(t.getString("png")) ?: continue
            bitmaps.add(bmp)
            list.add(TextBitmapOverlay(bmp, t))
        }
        return list
    }

    private class TextBitmapOverlay(
        private val bitmap: Bitmap,
        spec: JSONObject,
    ) : BitmapOverlay() {
        private val startUs = spec.getLong("startMs") * 1000L
        private val endUs = startUs + spec.getLong("durationMs") * 1000L
        private val animation = spec.getString("animation")
        // Text centre in normalised device coordinates (-1..1, y up).
        private val px = (spec.getDouble("pivotX") * 2 - 1).toFloat()
        private val py = (1 - spec.getDouble("pivotY") * 2).toFloat()

        override fun getBitmap(presentationTimeUs: Long): Bitmap = bitmap

        override fun getOverlaySettings(presentationTimeUs: Long): OverlaySettings {
            val b = StaticOverlaySettings.Builder()
            if (presentationTimeUs < startUs || presentationTimeUs >= endUs) {
                return b.setAlphaScale(0f).build()
            }
            val e = (presentationTimeUs - startUs) / 1000f
            var alpha = 1f
            var scale = 1f
            var dy = 0f
            when (animation) {
                // Typewriter is exported as a fade.
                "fade", "typewriter" -> alpha = (e / 500f).coerceIn(0f, 1f)
                "pop" -> {
                    val p = (e / 350f).coerceIn(0f, 1f)
                    scale = 0.5f + 0.5f * p
                    alpha = p
                }
                "slide" -> {
                    val p = (e / 450f).coerceIn(0f, 1f)
                    dy = (1f - p) * -0.16f
                    alpha = p
                }
            }
            return b.setAlphaScale(alpha)
                .setScale(scale, scale)
                .setOverlayFrameAnchor(px, py)
                .setBackgroundFrameAnchor(px, py + dy)
                .build()
        }
    }

    // ---- Saving ---------------------------------------------------------

    private fun saveAndReport(file: File) {
        callbacks.onProgress(1.0)
        thread(name = "auracut-save") {
            try {
                val saved = saveToGallery(file)
                file.delete()
                main.post {
                    callbacks.onCompleted(saved.first, displayName, saved.second, saved.third)
                }
            } catch (e: Exception) {
                main.post { callbacks.onFailed("Could not save the video: ${e.message}") }
            }
        }
    }

    /** Returns (uri, canOpen, human readable location). */
    private fun saveToGallery(src: File): Triple<String, Boolean, String> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = context.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, displayName)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "Movies/AURACUT")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Gallery refused the file")
            resolver.openOutputStream(uri)?.use { out ->
                src.inputStream().use { it.copyTo(out) }
            } ?: throw IllegalStateException("Could not open the gallery file")
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return Triple(uri.toString(), true, "Movies/AURACUT/$displayName")
        }
        // Older Android: app-specific movies folder (no storage permission).
        val dir = context.getExternalFilesDir(Environment.DIRECTORY_MOVIES) ?: context.filesDir
        dir.mkdirs()
        val dest = File(dir, displayName)
        src.copyTo(dest, overwrite = true)
        return Triple(Uri.fromFile(dest).toString(), false, dest.absolutePath)
    }
}
