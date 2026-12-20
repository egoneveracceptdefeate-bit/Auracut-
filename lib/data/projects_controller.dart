import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/models/project.dart';
import '../core/models/timeline.dart';
import 'project_repository.dart';

/// App-wide project state (Provider + ChangeNotifier).
class ProjectsController extends ChangeNotifier {
  ProjectsController(this._repository);

  final ProjectRepository _repository;

  List<Project> _projects = [];
  bool _loaded = false;

  List<Project> get projects => List.unmodifiable(_projects);
  List<Project> get drafts => _projects.where((p) => p.isDraft).toList();
  List<Project> get recent => _projects.take(10).toList();
  bool get loaded => _loaded;

  Future<void> load() async {
    _projects = await _repository.loadAll();
    _loaded = true;
    notifyListeners();
  }

  Future<Project> create(String name) async {
    final now = DateTime.now();
    final trimmed = name.trim();
    final project = Project(
      id: now.microsecondsSinceEpoch.toString(),
      name: trimmed.isEmpty ? 'Untitled project' : trimmed,
      createdAt: now,
      updatedAt: now,
    );
    await _repository.save(project);
    _projects = [project, ..._projects];
    notifyListeners();
    return project;
  }

  Future<void> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _update(id, (p) => p.copyWith(name: trimmed));
  }

  Project? byId(String id) {
    for (final p in _projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> markExported(String id) =>
      _update(id, (p) => p.copyWith(exported: true));

  Future<int> storageBytes() => _repository.sizeBytes();

  Directory mediaDirFor(String id) => _repository.mediaDir(id);

  /// Autosave target for the editor.
  Future<void> saveTimeline(String id, Timeline timeline) {
    return _update(
      id,
      (p) => p.copyWith(timeline: timeline, durationMs: timeline.totalMs),
    );
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    _projects = _projects.where((p) => p.id != id).toList();
    notifyListeners();
  }

  Future<void> _update(String id, Project Function(Project) change) async {
    final index = _projects.indexWhere((p) => p.id == id);
    if (index < 0) return;
    final updated = change(_projects[index]).copyWith(updatedAt: DateTime.now());
    await _repository.save(updated);
    _projects = [..._projects]..[index] = updated;
    _projects.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    notifyListeners();
  }
}
