import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../../core/models/timeline.dart';
import 'editor_controller.dart';

/// Plays the video track of the timeline in order using one decoder.
/// A new decoder is only opened when the next clip uses a different file.
class PreviewPlayer extends ChangeNotifier {
  PreviewPlayer(this.editor) {
    _lastTimeline = editor.timeline;
    editor.addListener(_onEditor);
    if (editor.timeline.videoClips.isNotEmpty) {
      seek(0);
    }
  }

  final EditorController editor;

  VideoPlayerController? controller;
  String? error;
  int playheadMs = 0;
  bool playing = false;

  String? _loadedMediaId;
  int _clipIndex = -1;
  int _generation = 0;
  bool _advancing = false;
  bool _disposed = false;
  late Timeline _lastTimeline;

  int get totalMs => editor.timeline.totalMs;

  /// The video clip currently shown in the preview.
  TrackClip? get currentClip {
    final clips = editor.timeline.videoClips;
    return (_clipIndex >= 0 && _clipIndex < clips.length)
        ? clips[_clipIndex]
        : null;
  }

  // Background audio (the audio track) is played by a second decoder.
  VideoPlayerController? _audio;
  String? _audioMediaId;
  String? _audioClipId;
  bool _audioBusy = false;

  void _onEditor() {
    if (identical(_lastTimeline, editor.timeline)) return;
    _lastTimeline = editor.timeline;
    playing = false;
    controller?.pause();
    seek(playheadMs);
  }

  Future<void> seek(int ms) async {
    final t = editor.timeline;
    if (t.videoClips.isEmpty) {
      playheadMs = 0;
      await _release();
      unawaited(_syncAudio(force: true));
      return;
    }
    playheadMs = ms.clamp(0, t.totalMs);
    notifyListeners();
    final idx = t.indexAt(playheadMs) ?? t.videoClips.length - 1;
    final offset = (playheadMs - t.startOf(idx)).clamp(0, t.videoClips[idx].durationMs);
    await _loadClip(idx, offset);
  }

  Future<void> _release() async {
    _generation++;
    final old = controller;
    controller = null;
    _loadedMediaId = null;
    _clipIndex = -1;
    playing = false;
    if (!_disposed) notifyListeners();
    old?.removeListener(_onTick);
    await old?.dispose();
  }

  Future<void> _loadClip(int idx, int offsetMs) async {
    final gen = ++_generation;
    final t = editor.timeline;
    if (idx < 0 || idx >= t.videoClips.length) return;
    final clip = t.videoClips[idx];
    final media = t.mediaById(clip.mediaId);
    if (media == null) return;
    _clipIndex = idx;
    error = null;

    if (controller == null || _loadedMediaId != media.id) {
      final old = controller;
      controller = null;
      _loadedMediaId = null;
      if (!_disposed) notifyListeners();
      old?.removeListener(_onTick);
      // Give the widget tree a moment to stop using the old texture.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await old?.dispose();

      final c = VideoPlayerController.file(File(media.path));
      try {
        await c.initialize();
      } catch (_) {
        await c.dispose();
        error = 'Could not open ${media.name}';
        if (!_disposed) notifyListeners();
        return;
      }
      if (gen != _generation || _disposed) {
        await c.dispose();
        return;
      }
      controller = c;
      _loadedMediaId = media.id;
      c.addListener(_onTick);
    }

    final c = controller!;
    await c.setPlaybackSpeed(clip.speed);
    await c.setVolume(clip.volume);
    await c.seekTo(
        Duration(milliseconds: clip.sourceStartMs + (offsetMs * clip.speed).round()));
    if (gen != _generation || _disposed) return;
    if (playing) {
      await c.play();
    } else {
      await c.pause();
    }
    if (!_disposed) notifyListeners();
    unawaited(_syncAudio(force: true));
  }

  /// Keeps the audio-track player in step with the playhead.
  Future<void> _syncAudio({bool force = false}) async {
    if (_audioBusy || _disposed) return;
    _audioBusy = true;
    try {
      final t = editor.timeline;
      TrackClip? active;
      for (final c in t.audioClips) {
        if (playheadMs >= c.startMs && playheadMs < c.startMs + c.durationMs) {
          active = c;
          break;
        }
      }
      final media = active == null ? null : t.mediaById(active.mediaId);
      if (active == null || media == null) {
        await _releaseAudio();
        return;
      }
      var justLoaded = false;
      if (_audio == null || _audioMediaId != media.id) {
        await _releaseAudio();
        final a = VideoPlayerController.file(File(media.path));
        try {
          await a.initialize();
        } catch (_) {
          await a.dispose();
          return;
        }
        if (_disposed) {
          await a.dispose();
          return;
        }
        _audio = a;
        _audioMediaId = media.id;
        justLoaded = true;
      }
      final a = _audio!;
      final target = active.sourceStartMs +
          ((playheadMs - active.startMs) * active.speed).round();
      final drift = (a.value.position.inMilliseconds - target).abs();
      if (justLoaded || force || _audioClipId != active.id || drift > 300) {
        await a.seekTo(Duration(milliseconds: target));
      }
      _audioClipId = active.id;
      await a.setVolume(active.volume * active.fadeGainAt(playheadMs - active.startMs));
      await a.setPlaybackSpeed(active.speed);
      if (playing) {
        if (!a.value.isPlaying) await a.play();
      } else if (a.value.isPlaying) {
        await a.pause();
      }
    } finally {
      _audioBusy = false;
    }
  }

  Future<void> _releaseAudio() async {
    final a = _audio;
    _audio = null;
    _audioMediaId = null;
    _audioClipId = null;
    await a?.dispose();
  }

  void _onTick() {
    final c = controller;
    if (!playing || c == null || !c.value.isInitialized) return;
    final t = editor.timeline;
    if (_clipIndex < 0 || _clipIndex >= t.videoClips.length) return;
    final clip = t.videoClips[_clipIndex];
    final pos = c.value.position.inMilliseconds;
    final atEnd = pos >= clip.sourceEndMs - 40 ||
        (c.value.duration > Duration.zero && c.value.position >= c.value.duration);
    if (atEnd) {
      _advance();
      return;
    }
    final base = t.startOf(_clipIndex);
    final ms = (base + ((pos - clip.sourceStartMs) / clip.speed).round())
        .clamp(base, base + clip.durationMs);
    if (clip.hasFades) {
      c.setVolume(clip.volume * clip.fadeGainAt(ms - base));
    }
    if ((ms - playheadMs).abs() >= 16) {
      playheadMs = ms;
      notifyListeners();
      unawaited(_syncAudio());
    }
  }

  Future<void> _advance() async {
    if (_advancing) return;
    _advancing = true;
    try {
      final next = _clipIndex + 1;
      if (next < editor.timeline.videoClips.length) {
        await _loadClip(next, 0);
      } else {
        await pause();
        playheadMs = totalMs;
        if (!_disposed) notifyListeners();
      }
    } finally {
      _advancing = false;
    }
  }

  Future<void> play() async {
    if (editor.timeline.videoClips.isEmpty) return;
    if (playheadMs >= totalMs) await seek(0);
    playing = true;
    await controller?.play();
    if (!_disposed) notifyListeners();
    unawaited(_syncAudio(force: true));
  }

  Future<void> pause() async {
    playing = false;
    await controller?.pause();
    if (!_disposed) notifyListeners();
    unawaited(_syncAudio());
  }

  Future<void> togglePlay() => playing ? pause() : play();

  @override
  void dispose() {
    _disposed = true;
    editor.removeListener(_onEditor);
    final c = controller;
    controller = null;
    c?.removeListener(_onTick);
    c?.dispose();
    _audio?.dispose();
    _audio = null;
    super.dispose();
  }
}
