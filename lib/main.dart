import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/project_repository.dart';
import 'data/projects_controller.dart';
import 'features/splash/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AuraColors.background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final docs = await getApplicationDocumentsDirectory();
  final controller =
      ProjectsController(ProjectRepository(Directory('${docs.path}/projects')));
  await controller.load();

  runApp(AuraCutApp(controller: controller));
}

class AuraCutApp extends StatelessWidget {
  const AuraCutApp({super.key, required this.controller});

  final ProjectsController controller;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ProjectsController>.value(
      value: controller,
      child: MaterialApp(
        title: 'AURACUT',
        debugShowCheckedModeBanner: false,
        theme: buildAuraTheme(),
        home: const SplashScreen(),
      ),
    );
  }
}
