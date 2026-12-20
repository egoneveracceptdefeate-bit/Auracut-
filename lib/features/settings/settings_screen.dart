import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/premium.dart';
import '../../data/projects_controller.dart';
import '../premium/premium_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? _projectBytes;
  int? _cacheBytes;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<List<Directory>> _exportCacheDirs() async {
    final tmp = await getTemporaryDirectory();
    if (!await tmp.exists()) return [];
    return [
      await for (final e in tmp.list())
        if (e is Directory && e.uri.pathSegments.where((s) => s.isNotEmpty).last.startsWith('export_')) e
    ];
  }

  Future<int> _dirSize(Directory d) async {
    var total = 0;
    await for (final e in d.list(recursive: true)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  Future<void> _refresh() async {
    final projects = await context.read<ProjectsController>().storageBytes();
    var cache = 0;
    for (final d in await _exportCacheDirs()) {
      cache += await _dirSize(d);
    }
    if (!mounted) return;
    setState(() {
      _projectBytes = projects;
      _cacheBytes = cache;
    });
  }

  Future<void> _clearCache() async {
    for (final d in await _exportCacheDirs()) {
      try {
        await d.delete(recursive: true);
      } catch (_) {}
    }
    await _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Temporary files cleared')));
  }

  String _size(int? bytes) {
    if (bytes == null) return '...';
    final mb = bytes / (1024 * 1024);
    return mb < 1 ? '${(bytes / 1024).round()} KB' : '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: const Text('AURACUT Premium'),
            subtitle: Text(Entitlements.isPremium
                ? 'Premium features unlocked'
                : 'Free plan'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: const Text('Project storage'),
            subtitle: Text('Imported media and projects: ${_size(_projectBytes)}'),
          ),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Clear temporary files'),
            subtitle: Text('Leftovers from exports: ${_size(_cacheBytes)}'),
            onTap: _clearCache,
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Open-source licenses'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'AURACUT',
              applicationVersion: '0.1.0',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Version'),
            subtitle: Text('0.1.0'),
          ),
        ],
      ),
    );
  }
}
