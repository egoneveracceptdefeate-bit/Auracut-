import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/projects_controller.dart';
import 'project_actions.dart';

class ProjectLibraryScreen extends StatelessWidget {
  const ProjectLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectsController>().projects;
    return Scaffold(
      appBar: AppBar(title: const Text('Project library')),
      body: projects.isEmpty
          ? const Center(child: Text('No projects yet.'))
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.9,
              ),
              itemCount: projects.length,
              itemBuilder: (_, i) =>
                  ProjectCard(project: projects[i], width: double.infinity),
            ),
    );
  }
}
