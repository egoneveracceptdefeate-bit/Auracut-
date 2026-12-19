import 'dart:io';

import 'package:auracut/data/project_repository.dart';
import 'package:auracut/data/projects_controller.dart';
import 'package:auracut/features/home/home_screen.dart';
import 'package:auracut/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('splash leads to home with empty state', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('auracut_widget');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final controller = ProjectsController(ProjectRepository(tmp));
    await tester.runAsync(controller.load);

    await tester.pumpWidget(AuraCutApp(controller: controller));
    expect(find.text('AURACUT'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('New Project'), findsOneWidget);
    expect(find.text('Recent Projects'), findsOneWidget);
    expect(find.text('Drafts'), findsOneWidget);
  });
}
