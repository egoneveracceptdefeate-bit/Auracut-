import 'dart:io';

import 'package:auracut/core/models/project.dart';
import 'package:auracut/data/project_repository.dart';
import 'package:auracut/data/projects_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late ProjectRepository repo;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('auracut_test');
    repo = ProjectRepository(tmp);
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  test('Project JSON round trip', () {
    final p = Project(
      id: '1',
      name: 'Trip',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
      durationMs: 5000,
    );
    final back = Project.fromJson(p.toJson());
    expect(back.name, 'Trip');
    expect(back.durationMs, 5000);
    expect(back.isDraft, isTrue);
  });

  test('save, reload, rename and delete', () async {
    final controller = ProjectsController(repo);
    final p = await controller.create('  My film ');
    expect(p.name, 'My film');

    final reloaded = ProjectsController(repo);
    await reloaded.load();
    expect(reloaded.projects.single.name, 'My film');

    await reloaded.rename(p.id, 'Renamed');
    final again = ProjectsController(repo);
    await again.load();
    expect(again.projects.single.name, 'Renamed');

    await again.delete(p.id);
    expect(again.projects, isEmpty);
    final empty = ProjectsController(repo);
    await empty.load();
    expect(empty.projects, isEmpty);
  });

  test('empty name falls back to a default', () async {
    final controller = ProjectsController(repo);
    final p = await controller.create('   ');
    expect(p.name, 'Untitled project');
  });

  test('corrupt project file is skipped', () async {
    final dir = Directory('${tmp.path}/bad')..createSync();
    File('${dir.path}/project.json').writeAsStringSync('{not json');
    final controller = ProjectsController(repo);
    await controller.load();
    expect(controller.projects, isEmpty);
  });
}
