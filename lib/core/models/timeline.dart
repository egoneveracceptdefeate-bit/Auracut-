import 'dart:math';

import 'look.dart';

enum MediaKind { video, audio }

/// A file imported into a project (copied into the project's media folder).
class MediaItem {
  const MediaItem({
    required this.id,
    required this.path,
    required this.name,
    required this.kind,
    required this.durationMs,
    this.width = 0,
    this.height = 0,
  });

  final String id;
  final String path;
  final String name;
  final MediaKind kind;
  final int durationMs;
  final int width;
  final int height;

  String get resolutionLabel =>
      width > 0 && height > 0 ? '${width}x$height' : '';

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'name': name,
        'kind': kind.name,
        'durationMs': durationMs,
        'width': width,
        'height': height,
      };

  factory MediaItem.fromJson(Map<String, dynamic> j) => MediaItem(
        id: j['id'] as String,
        path: j['path'] as String,
        name: j['name'] as String,
        kind: MediaKind.values.byName(j['kind'] as String),
        durationMs: (j['durationMs'] as num).toInt(),
        width: (j['width'] as num?)?.toInt() ?? 0,
        height: (j['height'] as num?)?.toInt() ?? 0,
      );
}

/// A segment of a media file placed on a track.
/// Video clips are laid out one after another; audio clips use [startMs].
class TrackClip {
  const TrackClip({
    required this.id,
    required this.mediaId,
    required this.sourceStartMs,
    required this.sourceEndMs,
    this.speed = 1.0,
    this.volume = 1.0,
    this.startMs = 0,
    this.look = VideoLook.none,
    this.fadeInMs = 0,
    this.fadeOutMs = 0,
  });

  final String id;
  final String mediaId;
  final int sourceStartMs;
  final int sourceEndMs;
  final double speed;
  final double volume;

  /// Position on the timeline (audio clips only).
  final int startMs;

  /// Crop, rotation, flip and colour (video clips).
  final VideoLook look;

  /// Volume ramps at the start and end of the clip (timeline time).
  final int fadeInMs;
  final int fadeOutMs;

  /// Length on the timeline, after applying speed.
  int get durationMs => ((sourceEndMs - sourceStartMs) / speed).round();

  /// Volume multiplier (0..1) from the fades, [offsetMs] into the clip.
  double fadeGainAt(int offsetMs) {
    var g = 1.0;
    if (fadeInMs > 0 && offsetMs < fadeInMs) g = offsetMs / fadeInMs;
    if (fadeOutMs > 0) {
      final remaining = durationMs - offsetMs;
      if (remaining < fadeOutMs) g = min(g, remaining / fadeOutMs);
    }
    return g.clamp(0.0, 1.0);
  }

  bool get hasFades => fadeInMs > 0 || fadeOutMs > 0;

  TrackClip copyWith({
    String? id,
    int? sourceStartMs,
    int? sourceEndMs,
    double? speed,
    double? volume,
    int? startMs,
    VideoLook? look,
    int? fadeInMs,
    int? fadeOutMs,
  }) =>
      TrackClip(
        id: id ?? this.id,
        mediaId: mediaId,
        sourceStartMs: sourceStartMs ?? this.sourceStartMs,
        sourceEndMs: sourceEndMs ?? this.sourceEndMs,
        speed: speed ?? this.speed,
        volume: volume ?? this.volume,
        startMs: startMs ?? this.startMs,
        look: look ?? this.look,
        fadeInMs: fadeInMs ?? this.fadeInMs,
        fadeOutMs: fadeOutMs ?? this.fadeOutMs,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'mediaId': mediaId,
        'sourceStartMs': sourceStartMs,
        'sourceEndMs': sourceEndMs,
        'speed': speed,
        'volume': volume,
        'startMs': startMs,
        'look': look.toJson(),
        'fadeInMs': fadeInMs,
        'fadeOutMs': fadeOutMs,
      };

  factory TrackClip.fromJson(Map<String, dynamic> j) => TrackClip(
        id: j['id'] as String,
        mediaId: j['mediaId'] as String,
        sourceStartMs: (j['sourceStartMs'] as num).toInt(),
        sourceEndMs: (j['sourceEndMs'] as num).toInt(),
        speed: (j['speed'] as num?)?.toDouble() ?? 1.0,
        volume: (j['volume'] as num?)?.toDouble() ?? 1.0,
        startMs: (j['startMs'] as num?)?.toInt() ?? 0,
        look: j['look'] is Map<String, dynamic>
            ? VideoLook.fromJson(j['look'] as Map<String, dynamic>)
            : VideoLook.none,
        fadeInMs: (j['fadeInMs'] as num?)?.toInt() ?? 0,
        fadeOutMs: (j['fadeOutMs'] as num?)?.toInt() ?? 0,
      );
}

/// Immutable timeline. Every edit returns a new instance, which makes
/// undo/redo a matter of keeping old instances. An edit that cannot be applied
/// returns `this`.
class Timeline {
  const Timeline({
    this.media = const [],
    this.videoClips = const [],
    this.audioClips = const [],
    this.texts = const [],
  });

  static const empty = Timeline();
  static const minClipMs = 100;

  final List<MediaItem> media;
  final List<TrackClip> videoClips;
  final List<TrackClip> audioClips;
  final List<TextOverlay> texts;

  int get totalMs => videoClips.fold(0, (s, c) => s + c.durationMs);

  int get audioEndMs =>
      audioClips.fold(0, (m, c) => max(m, c.startMs + c.durationMs));

  int startOf(int index) {
    var s = 0;
    for (var i = 0; i < index; i++) {
      s += videoClips[i].durationMs;
    }
    return s;
  }

  /// Index of the video clip playing at [ms], or null past the end.
  int? indexAt(int ms) {
    var s = 0;
    for (var i = 0; i < videoClips.length; i++) {
      final end = s + videoClips[i].durationMs;
      if (ms >= s && ms < end) return i;
      s = end;
    }
    return null;
  }

  MediaItem? mediaById(String id) {
    for (final m in media) {
      if (m.id == id) return m;
    }
    return null;
  }

  TrackClip? clipById(String id) {
    for (final c in [...videoClips, ...audioClips]) {
      if (c.id == id) return c;
    }
    return null;
  }

  bool isAudioClip(String id) => audioClips.any((c) => c.id == id);

  Timeline copyWith({
    List<MediaItem>? media,
    List<TrackClip>? videoClips,
    List<TrackClip>? audioClips,
    List<TextOverlay>? texts,
  }) =>
      Timeline(
        media: media ?? this.media,
        videoClips: videoClips ?? this.videoClips,
        audioClips: audioClips ?? this.audioClips,
        texts: texts ?? this.texts,
      );

  Timeline addMedia(List<MediaItem> items) =>
      items.isEmpty ? this : copyWith(media: [...media, ...items]);

  /// Puts a whole media file on its track. Video is appended at the end;
  /// audio starts at the beginning of the timeline.
  Timeline addToTimeline(MediaItem item, String clipId) {
    final clip = TrackClip(
      id: clipId,
      mediaId: item.id,
      sourceStartMs: 0,
      sourceEndMs: item.durationMs,
    );
    if (item.kind == MediaKind.video) {
      return copyWith(videoClips: [...videoClips, clip]);
    }
    return copyWith(audioClips: [...audioClips, clip]);
  }

  /// Splits clip [id] at timeline position [timelineMs].
  Timeline splitClip(String id, int timelineMs, String newId) {
    final vi = videoClips.indexWhere((c) => c.id == id);
    if (vi >= 0) {
      final c = videoClips[vi];
      final offset = timelineMs - startOf(vi);
      final cut = c.sourceStartMs + (offset * c.speed).round();
      if (!_cutIsValid(c, cut)) return this;
      final list = [...videoClips]
        ..[vi] = c.copyWith(sourceEndMs: cut)
        ..insert(vi + 1, c.copyWith(id: newId, sourceStartMs: cut));
      return copyWith(videoClips: list);
    }
    final ai = audioClips.indexWhere((c) => c.id == id);
    if (ai >= 0) {
      final c = audioClips[ai];
      final offset = timelineMs - c.startMs;
      final cut = c.sourceStartMs + (offset * c.speed).round();
      if (!_cutIsValid(c, cut)) return this;
      final first = c.copyWith(sourceEndMs: cut);
      final list = [...audioClips]
        ..[ai] = first
        ..insert(
          ai + 1,
          c.copyWith(
              id: newId, sourceStartMs: cut, startMs: c.startMs + first.durationMs),
        );
      return copyWith(audioClips: list);
    }
    return this;
  }

  bool _cutIsValid(TrackClip c, int cut) =>
      cut - c.sourceStartMs >= minClipMs && c.sourceEndMs - cut >= minClipMs;

  /// Changes the used part of a clip's source file.
  Timeline trimClip(String id, int startMs, int endMs) {
    final c = clipById(id);
    final m = c == null ? null : mediaById(c.mediaId);
    if (c == null || m == null) return this;
    if (startMs < 0 || endMs > m.durationMs || endMs - startMs < minClipMs) {
      return this;
    }
    return _replace(c.copyWith(sourceStartMs: startMs, sourceEndMs: endMs));
  }

  Timeline setSpeed(String id, double speed) {
    final c = clipById(id);
    if (c == null || speed <= 0 || c.speed == speed) return this;
    return _replace(c.copyWith(speed: speed));
  }

  Timeline setFades(String id, int fadeInMs, int fadeOutMs) {
    final c = clipById(id);
    if (c == null) return this;
    var fi = fadeInMs.clamp(0, c.durationMs);
    var fo = fadeOutMs.clamp(0, c.durationMs);
    if (fi + fo > c.durationMs) {
      // Keep the one the user is not moving; shrink the other.
      fo = c.durationMs - fi;
    }
    if (fi == c.fadeInMs && fo == c.fadeOutMs) return this;
    return _replace(c.copyWith(fadeInMs: fi, fadeOutMs: fo));
  }

  Timeline setLook(String id, VideoLook look) {
    final c = clipById(id);
    if (c == null || !videoClips.any((v) => v.id == id)) return this;
    return _replace(c.copyWith(look: look));
  }

  /// Adds the text, or replaces the one with the same id.
  Timeline upsertText(TextOverlay t) {
    final i = texts.indexWhere((x) => x.id == t.id);
    final list = [...texts];
    if (i >= 0) {
      list[i] = t;
    } else {
      list.add(t);
    }
    return copyWith(texts: list);
  }

  Timeline removeText(String id) =>
      copyWith(texts: texts.where((t) => t.id != id).toList());

  TextOverlay? textById(String id) {
    for (final t in texts) {
      if (t.id == id) return t;
    }
    return null;
  }

  Timeline setVolume(String id, double volume) {
    final c = clipById(id);
    if (c == null) return this;
    return _replace(c.copyWith(volume: volume.clamp(0.0, 1.0)));
  }

  Timeline removeClip(String id) => copyWith(
        videoClips: videoClips.where((c) => c.id != id).toList(),
        audioClips: audioClips.where((c) => c.id != id).toList(),
      );

  /// Removes a media file and every clip that uses it.
  Timeline removeMedia(String mediaId) => copyWith(
        media: media.where((m) => m.id != mediaId).toList(),
        videoClips: videoClips.where((c) => c.mediaId != mediaId).toList(),
        audioClips: audioClips.where((c) => c.mediaId != mediaId).toList(),
      );

  /// [newIndex] is the final index after the move (already adjusted).
  Timeline moveVideoClip(int oldIndex, int newIndex) {
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        newIndex < 0 ||
        oldIndex >= videoClips.length ||
        newIndex >= videoClips.length) {
      return this;
    }
    final list = [...videoClips];
    list.insert(newIndex, list.removeAt(oldIndex));
    return copyWith(videoClips: list);
  }

  Timeline _replace(TrackClip clip) => copyWith(
        videoClips:
            videoClips.map((c) => c.id == clip.id ? clip : c).toList(),
        audioClips:
            audioClips.map((c) => c.id == clip.id ? clip : c).toList(),
      );

  Map<String, dynamic> toJson() => {
        'media': media.map((m) => m.toJson()).toList(),
        'videoClips': videoClips.map((c) => c.toJson()).toList(),
        'audioClips': audioClips.map((c) => c.toJson()).toList(),
        'texts': texts.map((t) => t.toJson()).toList(),
      };

  factory Timeline.fromJson(Map<String, dynamic> j) => Timeline(
        media: [
          for (final m in (j['media'] as List? ?? []))
            MediaItem.fromJson(m as Map<String, dynamic>)
        ],
        videoClips: [
          for (final c in (j['videoClips'] as List? ?? []))
            TrackClip.fromJson(c as Map<String, dynamic>)
        ],
        audioClips: [
          for (final c in (j['audioClips'] as List? ?? []))
            TrackClip.fromJson(c as Map<String, dynamic>)
        ],
        texts: [
          for (final t in (j['texts'] as List? ?? []))
            TextOverlay.fromJson(t as Map<String, dynamic>)
        ],
      );
}
