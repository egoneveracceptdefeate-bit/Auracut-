import 'dart:math' as math;

import '../../core/effects/color_matrix.dart';
import '../../core/models/look.dart';
import '../../core/models/timeline.dart';

/// Chosen export quality.
class ExportSettings {
  const ExportSettings({required this.shortSide, required this.fps});

  /// 720, 1080 or 2160 (the shorter side of the output frame).
  final int shortSide;
  final int fps;

  String get label => switch (shortSide) {
        2160 => '4K',
        _ => '${shortSide}p',
      };
}

/// Size of a clip's frame after crop and rotation.
({double w, double h}) finalFrameSize(MediaItem media, VideoLook look) {
  var w = (media.width > 0 ? media.width : 1920).toDouble();
  var h = (media.height > 0 ? media.height : 1080).toDouble();
  w *= (1 - look.cropL - look.cropR).clamp(0.05, 1.0);
  h *= (1 - look.cropT - look.cropB).clamp(0.05, 1.0);
  if ((look.rotation ~/ 90).isOdd) {
    final tmp = w;
    w = h;
    h = tmp;
  }
  return (w: w, h: h);
}

/// Largest short side among the video clips, used to avoid offering
/// resolutions the footage cannot support.
int maxSourceShortSide(Timeline t) {
  var best = 0.0;
  for (final c in t.videoClips) {
    final m = t.mediaById(c.mediaId);
    if (m == null) continue;
    final f = finalFrameSize(m, c.look);
    best = math.max(best, math.min(f.w, f.h));
  }
  return best.round();
}

/// Resolutions that make sense for this footage (never upscales past the
/// source, 720p is always offered).
List<int> availableShortSides(Timeline t) {
  final src = maxSourceShortSide(t);
  return [720, if (src >= 1080) 1080, if (src >= 2160) 2160];
}

/// Frame rates offered. 60 only when the source has at least ~50 fps.
List<int> availableFps(double sourceMaxFps) =>
    [24, 30, if (sourceMaxFps >= 50) 60];

int _even(num v) {
  final n = v.round();
  return n.isOdd ? n + 1 : n;
}

/// Output frame size. Follows the first clip's shape; clips with another shape
/// are fitted inside it with black bars.
({int width, int height}) outputSize(Timeline t, int shortSide) {
  var aspect = 16 / 9;
  if (t.videoClips.isNotEmpty) {
    final first = t.videoClips.first;
    final m = t.mediaById(first.mediaId);
    if (m != null) {
      final f = finalFrameSize(m, first.look);
      aspect = f.w / f.h;
    }
  }
  if (aspect >= 1) {
    return (width: _even(shortSide * aspect), height: _even(shortSide));
  }
  return (width: _even(shortSide), height: _even(shortSide / aspect));
}

/// Target video bitrate in bits per second.
int bitrateFor(int width, int height, int fps) {
  final bits = width * height * fps * 0.18;
  return bits.clamp(2e6, 60e6).round();
}

/// Rough size of the finished file in bytes.
int estimateBytes(int bitrate, int durationMs) =>
    ((bitrate + 128000) / 8 * durationMs / 1000).round();

/// Describes one pre-rendered text image for the native exporter.
class TextRender {
  const TextRender({
    required this.pngPath,
    required this.startMs,
    required this.durationMs,
    required this.animation,
    required this.pivotX,
    required this.pivotY,
  });

  final String pngPath;
  final int startMs;
  final int durationMs;
  final String animation;
  final double pivotX;
  final double pivotY;

  Map<String, dynamic> toJson() => {
        'png': pngPath,
        'startMs': startMs,
        'durationMs': durationMs,
        'animation': animation,
        'pivotX': pivotX,
        'pivotY': pivotY,
      };
}

/// Builds the JSON job the Kotlin exporter understands.
/// Returns null when there is nothing to export.
Map<String, dynamic>? buildExportJob({
  required Timeline timeline,
  required ExportSettings settings,
  required double sourceMaxFps,
  required List<TextRender> texts,
  required String fileName,
}) {
  if (timeline.videoClips.isEmpty) return null;
  final size = outputSize(timeline, settings.shortSide);
  final totalMs = timeline.totalMs;

  final videoClips = <Map<String, dynamic>>[];
  for (final c in timeline.videoClips) {
    final m = timeline.mediaById(c.mediaId);
    if (m == null) continue;
    final look = c.look;
    videoClips.add({
      'path': m.path,
      'startMs': c.sourceStartMs,
      'endMs': c.sourceEndMs,
      'speed': c.speed,
      'volume': c.volume,
      'fadeInMs': c.fadeInMs,
      'fadeOutMs': c.fadeOutMs,
      'outDurationMs': c.durationMs,
      'look': {
        'rotation': look.rotation,
        'flipH': look.flipH,
        'flipV': look.flipV,
        'cropL': look.cropL,
        'cropT': look.cropT,
        'cropR': look.cropR,
        'cropB': look.cropB,
        'matrix':
            look.hasColor ? toColorFilterValues(lookMatrix(look)) : null,
      },
    });
  }
  if (videoClips.isEmpty) return null;

  // Audio may not run past the end of the video.
  final audioClips = <Map<String, dynamic>>[];
  for (final c in timeline.audioClips) {
    final m = timeline.mediaById(c.mediaId);
    if (m == null || c.startMs >= totalMs) continue;
    var endMs = c.sourceEndMs;
    final available = totalMs - c.startMs;
    if (c.durationMs > available) {
      endMs = c.sourceStartMs + (available * c.speed).round();
    }
    if (endMs - c.sourceStartMs < Timeline.minClipMs) continue;
    final outMs = ((endMs - c.sourceStartMs) / c.speed).round();
    audioClips.add({
      'path': m.path,
      'startMs': c.sourceStartMs,
      'endMs': endMs,
      'timelineStartMs': c.startMs,
      'speed': c.speed,
      'volume': c.volume,
      'fadeInMs': c.fadeInMs,
      'fadeOutMs': c.fadeOutMs > outMs ? outMs : c.fadeOutMs,
      'outDurationMs': outMs,
    });
  }

  return {
    'fileName': fileName,
    'width': size.width,
    'height': size.height,
    'fps': settings.fps,
    // Frames can only be dropped, never invented.
    'limitFps': settings.fps < sourceMaxFps - 1,
    'bitrate': bitrateFor(size.width, size.height, settings.fps),
    'totalMs': totalMs,
    'videoClips': videoClips,
    'audioClips': audioClips,
    'texts': [for (final t in texts) t.toJson()],
  };
}
