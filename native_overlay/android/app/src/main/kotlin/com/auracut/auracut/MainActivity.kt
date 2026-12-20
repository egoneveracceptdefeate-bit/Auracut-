package com.auracut.auracut

import android.content.Intent
import android.media.MediaExtractor
import android.media.MediaCodec
import android.media.MediaFormat
import android.media.MediaMuxer
import java.nio.ByteBuffer
import kotlin.concurrent.thread
import android.net.Uri
import android.view.WindowManager
import androidx.media3.common.util.UnstableApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

@UnstableApi
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var exporter: ExportManager? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "auracut/export")
        channel = ch

        val callbacks = object : ExportManager.Callbacks {
            override fun onProgress(progress: Double) {
                ch.invokeMethod("progress", progress)
            }

            override fun onCompleted(uri: String, name: String, canOpen: Boolean, location: String) {
                ch.invokeMethod(
                    "completed",
                    mapOf("uri" to uri, "name" to name, "canOpen" to canOpen, "location" to location),
                )
            }

            override fun onFailed(message: String) {
                ch.invokeMethod("failed", message)
            }
        }
        exporter = ExportManager(applicationContext, callbacks)

        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "probe" -> {
                    val path = call.argument<String>("path")
                    result.success(if (path == null) 30.0 else probeFps(path))
                }
                "export" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_args", "Missing export job", null)
                    } else {
                        try {
                            exporter?.start(json)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("start_failed", e.message ?: e.toString(), null)
                        }
                    }
                }
                "extractAudio" -> {
                    val src = call.argument<String>("src")
                    val dest = call.argument<String>("dest")
                    if (src == null || dest == null) {
                        result.error("bad_args", "Missing paths", null)
                    } else {
                        thread(name = "auracut-extract") {
                            val error = extractAudio(src, dest)
                            runOnUiThread { result.success(error) }
                        }
                    }
                }
                "cancel" -> {
                    exporter?.cancel()
                    result.success(null)
                }
                "open" -> {
                    val uri = call.arguments as? String
                    result.success(uri != null && openVideo(uri))
                }
                "keepScreenOn" -> {
                    val on = call.arguments as? Boolean ?: false
                    if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        exporter?.cancel()
        super.onDestroy()
    }

    private fun openVideo(uri: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(Uri.parse(uri), "video/mp4")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    /**
     * Copies the first audio track of [src] into an .m4a file without
     * re-encoding. Returns null on success or a message on failure.
     */
    private fun extractAudio(src: String, dest: String): String? {
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        var started = false
        try {
            extractor.setDataSource(src)
            var track = -1
            for (i in 0 until extractor.trackCount) {
                val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    track = i
                    break
                }
            }
            if (track < 0) return "This video has no audio track."
            extractor.selectTrack(track)
            val m = MediaMuxer(dest, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            muxer = m
            val outTrack = m.addTrack(extractor.getTrackFormat(track))
            m.start()
            started = true
            val buffer = ByteBuffer.allocate(1 shl 20)
            val info = MediaCodec.BufferInfo()
            while (true) {
                buffer.clear()
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                info.set(0, size, extractor.sampleTime, extractor.sampleFlags)
                m.writeSampleData(outTrack, buffer, info)
                extractor.advance()
            }
            return null
        } catch (e: Exception) {
            return "Could not extract audio: ${e.message ?: e.javaClass.simpleName}"
        } finally {
            try {
                if (started) muxer?.stop()
            } catch (e: Exception) {
                // Ignore: nothing was written.
            }
            muxer?.release()
            extractor.release()
        }
    }

    /** Frame rate of the first video track, or 30 when unknown. */
    private fun probeFps(path: String): Double {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (!mime.startsWith("video/")) continue
                if (!format.containsKey(MediaFormat.KEY_FRAME_RATE)) return 30.0
                return try {
                    format.getInteger(MediaFormat.KEY_FRAME_RATE).toDouble()
                } catch (e: ClassCastException) {
                    format.getFloat(MediaFormat.KEY_FRAME_RATE).toDouble()
                }
            }
        } catch (e: Exception) {
            // Fall through to the default.
        } finally {
            extractor.release()
        }
        return 30.0
    }
}
