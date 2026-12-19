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
    if ((ms - playheadMs).abs() >= 16) {
      playheadMs = ms;
      notifyListeners();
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
  }

  Future<void> pause() async {
    playing = false;
    await controller?.pause();
    if (!_disposed) notifyListeners();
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
    super.dispose();
  }
}
