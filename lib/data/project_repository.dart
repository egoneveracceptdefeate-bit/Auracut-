import 'dart:convert';
import 'dart:io';

import '../core/models/project.dart';

/// Stores each project as `<root>/<id>/project.json` on local storage.
class ProjectRepository {
  ProjectRepository(this.root);

  final Directory root;

  File _file(String id) => File('${root.path}/$id/project.json');

  /// Folder holding the imported media of a project.
  Directory mediaDir(String id) => Directory('${root.path}/$id/media');

  Future<List<Project>> loadAll() async {
    if (!await root.exists()) return [];
    final projects = <Project>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final id = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final file = _file(id);
      if (!await file.exists()) continue;
      try {
        final json = jsonDecode(await file.readAsString());
        projects.add(Project.fromJson(json as Map<String, dynamic>));
      } catch (_) {
        // Skip unreadable project files instead of crashing the whole list.
      }
    }
    projects.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return projects;
  }

  Future<void> save(Project project) async {
    final file = _file(project.id);
    await file.parent.create(recursive: true);
    // Write to a temp file first so a crash cannot corrupt the saved project.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(project.toJson()), flush: true);
    await tmp.rename(file.path);
  }

  /// Total size of all project files on disk.
  Future<int> sizeBytes() async {
    if (!await root.exists()) return 0;
    var total = 0;
    await for (final e in root.list(recursive: true)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  Future<void> delete(String id) async {
    final dir = Directory('${root.path}/$id');
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
