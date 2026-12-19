import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/project.dart';
import '../../core/theme.dart';
import '../../data/projects_controller.dart';
import '../editor/editor_screen.dart';

Future<String?> _askName(BuildContext context,
    {required String title, String initial = '', required String confirm}) {
  final textController = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: textController,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Project name'),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(textController.text),
          child: Text(confirm),
        ),
      ],
    ),
  );
}

/// Asks for a name and creates the project.
/// The editor workspace is wired in here in Phase 3.
Future<void> createProjectFlow(BuildContext context) async {
  final controller = context.read<ProjectsController>();
  final messenger = ScaffoldMessenger.of(context);
  final name = await _askName(context, title: 'New project', confirm: 'Create');
  if (name == null) return;
  final project = await controller.create(name);
  if (!context.mounted) {
    messenger.showSnackBar(SnackBar(content: Text('Created "${project.name}"')));
    return;
  }
  openEditor(context, project);
}

void openEditor(BuildContext context, Project project) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EditorScreen(projectId: project.id)));
}

Future<void> renameProjectFlow(BuildContext context, Project project) async {
  final controller = context.read<ProjectsController>();
  final name = await _askName(context,
      title: 'Rename project', initial: project.name, confirm: 'Save');
  if (name == null) return;
  await controller.rename(project.id, name);
}

Future<void> deleteProjectFlow(BuildContext context, Project project) async {
  final controller = context.read<ProjectsController>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete project?'),
      content: Text('"${project.name}" will be permanently removed.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(foregroundColor: AuraColors.accent),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true) await controller.delete(project.id);
}

/// Bottom sheet with project actions.
void showProjectMenu(BuildContext context, Project project) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Rename'),
            onTap: () {
              Navigator.of(ctx).pop();
              renameProjectFlow(context, project);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: AuraColors.accent),
            title: const Text('Delete'),
            onTap: () {
              Navigator.of(ctx).pop();
              deleteProjectFlow(context, project);
            },
          ),
        ],
      ),
    ),
  );
}

/// Thumbnail card used on the home screen and in the library.
class ProjectCard extends StatelessWidget {
  const ProjectCard({super.key, required this.project, this.width = 150});

  final Project project;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openEditor(context, project),
          onLongPress: () => showProjectMenu(context, project),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: AuraColors.surfaceHigh,
                  child: const Icon(Icons.movie_creation_outlined,
                      color: AuraColors.textSecondary, size: 36),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    InkWell(
                      onTap: () => showProjectMenu(context, project),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.more_vert, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
