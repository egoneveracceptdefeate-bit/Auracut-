import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/models/timeline.dart';
import '../../core/theme.dart';
import '../../data/projects_controller.dart';
import 'export_bridge.dart';
import 'export_plan.dart';
import 'text_renderer.dart';

enum _Phase { preparing, running, done, failed, cancelled }

/// Runs the export and shows progress, cancel, errors and the finished result.
class ExportProgressScreen extends StatefulWidget {
  const ExportProgressScreen({
    super.key,
    required this.projectId,
    required this.projectName,
    required this.timeline,
    required this.settings,
    required this.sourceMaxFps,
  });

  final String projectId;
  final String projectName;
  final Timeline timeline;
  final ExportSettings settings;
  final double sourceMaxFps;

  @override
  State<ExportProgressScreen> createState() => _ExportProgressScreenState();
}

class _ExportProgressScreenState extends State<ExportProgressScreen> {
  _Phase _phase = _Phase.preparing;
  double _progress = 0;
  String _error = '';
  ExportEvent? _result;
  StreamSubscription<ExportEvent>? _sub;
  Directory? _tmp;

  @override
  void initState() {
    super.initState();
    _sub = ExportBridge.events.listen(_onEvent);
    _start();
  }

  @override
  void dispose() {
    _sub?.cancel();
    ExportBridge.keepScreenOn(false);
    _cleanup();
    super.dispose();
  }

  void _cleanup() {
    final dir = _tmp;
    if (dir != null && dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  Future<void> _start() async {
    try {
      final base = await getTemporaryDirectory();
      _tmp = await Directory('${base.path}/export_${DateTime.now().millisecondsSinceEpoch}')
          .create(recursive: true);

      final size = outputSize(widget.timeline, widget.settings.shortSide);
      final texts = <TextRender>[];
      for (final t in widget.timeline.texts) {
        if (t.text.trim().isEmpty) continue;
        texts.add(await renderTextOverlay(t, size.width, size.height, _tmp!));
      }

      final stamp = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final fileName =
          'AURACUT_${stamp.year}${two(stamp.month)}${two(stamp.day)}_${two(stamp.hour)}${two(stamp.minute)}${two(stamp.second)}.mp4';

      final job = buildExportJob(
        timeline: widget.timeline,
        settings: widget.settings,
        sourceMaxFps: widget.sourceMaxFps,
        texts: texts,
        fileName: fileName,
      );
      if (job == null) {
        _fail('There is no video to export.');
        return;
      }
      await ExportBridge.keepScreenOn(true);
      if (!mounted) return;
      setState(() => _phase = _Phase.running);
      await ExportBridge.start(job);
    } catch (e) {
      _fail('Could not start the export: $e');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    ExportBridge.keepScreenOn(false);
    setState(() {
      _phase = _Phase.failed;
      _error = message;
    });
  }

  void _onEvent(ExportEvent e) {
    if (!mounted) return;
    switch (e.kind) {
      case ExportEventKind.progress:
        if (_phase == _Phase.running) setState(() => _progress = e.progress);
      case ExportEventKind.completed:
        ExportBridge.keepScreenOn(false);
        context.read<ProjectsController>().markExported(widget.projectId);
        setState(() {
          _phase = _Phase.done;
          _progress = 1;
          _result = e;
        });
      case ExportEventKind.failed:
        _fail(e.message);
      case ExportEventKind.cancelled:
        ExportBridge.keepScreenOn(false);
        setState(() => _phase = _Phase.cancelled);
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel export?'),
        content: const Text('The video will not be saved.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep exporting')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Cancel export')),
        ],
      ),
    );
    if (ok == true && _phase == _Phase.running) {
      await ExportBridge.cancel();
    }
  }

  bool get _busy => _phase == _Phase.preparing || _phase == _Phase.running;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _busy) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Exporting'),
          automaticallyImplyLeading: !_busy,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: _content(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    switch (_phase) {
      case _Phase.preparing:
      case _Phase.running:
        final pct = (_progress * 100).round();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_phase == _Phase.preparing ? 'Preparing...' : '$pct%',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 20),
            LinearProgressIndicator(
              value: _phase == _Phase.preparing ? null : _progress,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 16),
            Text(
              '${widget.settings.label} • ${widget.settings.fps} FPS. '
              'Keep AURACUT open until the export finishes.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            OutlinedButton(
              onPressed: _phase == _Phase.running ? _cancel : null,
              child: const Text('Cancel'),
            ),
          ],
        );
      case _Phase.done:
        final r = _result!;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded,
                size: 72, color: AuraColors.accent),
            const SizedBox(height: 16),
            Text('Export complete',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('Saved to ${r.location}', textAlign: TextAlign.center),
            const SizedBox(height: 28),
            if (r.canOpen)
              FilledButton.icon(
                onPressed: () async {
                  final ok = await ExportBridge.open(r.uri);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('No app found to play the video.')));
                  }
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Play video'),
              ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        );
      case _Phase.failed:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 72, color: AuraColors.accent),
            const SizedBox(height: 16),
            Text('Export failed',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(_error, textAlign: TextAlign.center),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to editor'),
            ),
          ],
        );
      case _Phase.cancelled:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cancel_outlined,
                size: 72, color: AuraColors.textSecondary),
            const SizedBox(height: 16),
            Text('Export cancelled',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to editor'),
            ),
          ],
        );
    }
  }
}
