import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/project.dart';
import '../../core/theme.dart';
import '../../data/projects_controller.dart';
import '../../widgets/aura_logo.dart';
import '../library/project_library_screen.dart';
import '../library/project_actions.dart';
import '../premium/premium_screen.dart';
import '../settings/settings_screen.dart';
import '../tutorials/tutorials_section.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ProjectsController>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Row(
                  children: [
                    const AuraLogo(size: 24),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Settings',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => createProjectFlow(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Project'),
                ),
                const SizedBox(height: 12),
                _PremiumBanner(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const PremiumScreen()),
                  ),
                ),
                const SizedBox(height: 28),
                _SectionHeader(
                  title: 'Recent Projects',
                  action: controller.projects.isEmpty ? null : 'See all',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const ProjectLibraryScreen()),
                  ),
                ),
                const SizedBox(height: 12),
                if (!controller.loaded)
                  const Center(child: CircularProgressIndicator())
                else if (controller.recent.isEmpty)
                  const _EmptyState(
                      message: 'No projects yet. Tap New Project to start.')
                else
                  _ProjectStrip(projects: controller.recent),
                const SizedBox(height: 28),
                const _SectionHeader(title: 'Drafts'),
                const SizedBox(height: 12),
                if (controller.drafts.isEmpty)
                  const _EmptyState(message: 'Unfinished projects appear here.')
                else
                  _ProjectStrip(projects: controller.drafts),
                const SizedBox(height: 28),
                const TutorialsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const Spacer(),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AuraColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AuraColors.border),
      ),
      child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

class _ProjectStrip extends StatelessWidget {
  const _ProjectStrip({required this.projects});

  final List<Project> projects;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: projects.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => ProjectCard(project: projects[i]),
      ),
    );
  }
}

class _PremiumBanner extends StatelessWidget {
  const _PremiumBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AuraColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AuraColors.accent.withValues(alpha: 0.6)),
          ),
          child: const Row(
            children: [
              Icon(Icons.workspace_premium_rounded, color: AuraColors.accent),
              SizedBox(width: 12),
              Expanded(
                child: Text('AURACUT Premium',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
