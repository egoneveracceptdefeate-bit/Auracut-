import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/models/timeline.dart';

/// Holds the timeline being edited, selection, undo/redo and autosave.
class EditorController extends ChangeNotifier {
  EditorController({
    required Timeline initial,
    required this.onSave,
    this.saveDelay = const Duration(milliseconds: 600),
  }) : _timeline = initial;

  final Future<void> Function(Timeline timeline) onSave;
  final Duration saveDelay;

  Timeline _timeline;
  String? _selectedId;
  final List<Timeline> _undo = [];
  final List<Timeline> _redo = [];
  Timer? _saveTimer;
  bool _dirty = false;
  int _idCounter = 0;

  Timeline get timeline => _timeline;
  String? get selectedId => _selectedId;
  TrackClip? get selectedClip =>
      _selectedId == null ? null : _timeline.clipById(_selectedId!);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';

  void select(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }

  void _commit(Timeline next) {
    if (identical(next, _timeline)) return;
    _undo.add(_timeline);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
    _apply(next);
  }

  void _apply(Timeline next) {
    _timeline = next;
    if (_selectedId != null && next.clipById(_selectedId!) == null) {
      _selectedId = null;
    }
    _scheduleSave();
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_timeline);
    _apply(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_timeline);
    _apply(_redo.removeLast());
  }

  /// Registers imported files in the media bin. They are not on the timeline
  /// until [addToTimeline] is called.
  void addMedia(List<MediaItem> items) => _commit(_timeline.addMedia(items));

  void addToTimeline(MediaItem item) =>
      _commit(_timeline.addToTimeline(item, _newId()));

  /// Imports and places in one step.
  void addMediaAndPlace(List<MediaItem> items) {
    var t = _timeline.addMedia(items);
    for (final item in items) {
      t = t.addToTimeline(item, _newId());
    }
    _commit(t);
  }

  void removeMedia(String mediaId) =>
      _commit(_timeline.removeMedia(mediaId));

  /// Splits the selected clip at [playheadMs], or the video clip under the
  /// playhead when nothing is selected. Returns false if no cut was possible.
  bool split(int playheadMs) {
    String? target = _selectedId;
    if (target == null) {
      final i = _timeline.indexAt(playheadMs);
      if (i != null) target = _timeline.videoClips[i].id;
    }
    if (target == null) return false;
    final next = _timeline.splitClip(target, playheadMs, _newId());
    if (identical(next, _timeline)) return false;
    _commit(next);
    return true;
  }

  void deleteSelected() {
    final id = _selectedId;
    if (id == null) return;
    _commit(_timeline.removeClip(id));
  }

  void trimSelected(int startMs, int endMs) {
    final id = _selectedId;
    if (id == null) return;
    _commit(_timeline.trimClip(id, startMs, endMs));
  }

  void setSpeedSelected(double speed) {
    final id = _selectedId;
    if (id == null) return;
    _commit(_timeline.setSpeed(id, speed));
  }

  void setVolumeSelected(double volume) {
    final id = _selectedId;
    if (id == null) return;
    _commit(_timeline.setVolume(id, volume));
  }

  void moveVideoClip(int oldIndex, int newIndex) =>
      _commit(_timeline.moveVideoClip(oldIndex, newIndex));

  void _scheduleSave() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, flush);
  }

  /// Writes pending changes immediately.
  Future<void> flush() async {
    _saveTimer?.cancel();
    if (!_dirty) return;
    _dirty = false;
    await onSave(_timeline);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_dirty) {
      _dirty = false;
      unawaited(onSave(_timeline));
    }
    super.dispose();
  }
}
