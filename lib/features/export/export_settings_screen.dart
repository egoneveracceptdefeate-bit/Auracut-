import 'package:flutter/material.dart';

import '../../core/models/timeline.dart';
import '../../core/premium.dart';
import '../../core/theme.dart';
import '../editor/media_bin_sheet.dart' show formatDuration;
import '../premium/premium_screen.dart';
import 'export_bridge.dart';
import 'export_plan.dart';
import 'export_progress_screen.dart';

/// Lets the user choose resolution and frame rate, then starts the export.
class ExportSettingsScreen extends StatefulWidget {
  const ExportSettingsScreen({
    super.key,
    required this.projectId,
    required this.projectName,
    required this.timeline,
  });

  final String projectId;
  final String projectName;
  final Timeline timeline;

  @override
  State<ExportSettingsScreen> createState() => _ExportSettingsScreenState();
}

class _ExportSettingsScreenState extends State<ExportSettingsScreen> {
  late final List<int> _sides = availableShortSides(widget.timeline);
  double _sourceFps = 30;
  bool _probing = true;
  late int _shortSide = _sides.contains(1080) ? 1080 : _sides.last;
  int _fps = 30;

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Future<void> _probe() async {
    var best = 0.0;
    final seen = <String>{};
    for (final c in widget.timeline.videoClips) {
      final m = widget.timeline.mediaById(c.mediaId);
      if (m == null || !seen.add(m.path)) continue;
      final fps = await ExportBridge.probeFps(m.path);
      if (fps > best) best = fps;
    }
    if (!mounted) return;
    setState(() {
      _sourceFps = best == 0 ? 30 : best;
      _probing = false;
    });
  }

  bool _locked(int shortSide, int fps) =>
      !Entitlements.isPremium && (shortSide >= 2160 || fps >= 60);

  void _openPremium() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const PremiumScreen()));

  String _sizeLabel(int side) {
    final s = outputSize(widget.timeline, side);
    return '${s.width}x${s.height}';
  }

  @override
  Widget build(BuildContext context) {
    final fpsOptions = availableFps(_sourceFps);
    final fps = fpsOptions.contains(_fps) ? _fps : 30;
    final size = outputSize(widget.timeline, _shortSide);
    final bitrate = bitrateFor(size.width, size.height, fps);
    final bytes = estimateBytes(bitrate, widget.timeline.totalMs);
    final mb = bytes / (1024 * 1024);

    return Scaffold(
      appBar: AppBar(title: const Text('Export')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(widget.projectName,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Length ${formatDuration(widget.timeline.totalMs)}'),
          const SizedBox(height: 24),
          Text('Resolution', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final s in _sides)
                ChoiceChip(
                  avatar: _locked(s, fps)
                      ? const Icon(Icons.lock_outline, size: 16)
                      : null,
                  label: Text('${ExportSettings(shortSide: s, fps: 30).label}  ${_sizeLabel(s)}'),
                  selected: _shortSide == s,
                  selectedColor: AuraColors.accent,
                  onSelected: (_) {
                    if (_locked(s, 30)) return _openPremium();
                    setState(() => _shortSide = s);
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _sides.length == 1
                ? 'Your footage is below 1080p, so higher resolutions are not offered.'
                : 'Resolutions above your footage are not offered, to avoid blurry upscaling.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          Text('Frame rate', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_probing)
            const LinearProgressIndicator()
          else
            Wrap(
              spacing: 8,
              children: [
                for (final f in fpsOptions)
                  ChoiceChip(
                    avatar: _locked(_shortSide, f)
                        ? const Icon(Icons.lock_outline, size: 16)
                        : null,
                    label: Text('$f FPS'),
                    selected: fps == f,
                    selectedColor: AuraColors.accent,
                    onSelected: (_) {
                      if (f >= 60 && !Entitlements.isPremium) return _openPremium();
                      setState(() => _fps = f);
                    },
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Text(
            'Frames can be dropped but not invented, so 60 FPS is only offered '
            'for footage recorded at 60 FPS. Your footage: ${_sourceFps.round()} FPS.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AuraColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AuraColors.border),
            ),
            child: Text(
              'MP4 (H.264 + AAC)  •  ${size.width}x${size.height}  •  $fps FPS\n'
              'About ${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _probing || widget.timeline.videoClips.isEmpty
                ? null
                : () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => ExportProgressScreen(
                          projectId: widget.projectId,
                          projectName: widget.projectName,
                          timeline: widget.timeline,
                          settings:
                              ExportSettings(shortSide: _shortSide, fps: fps),
                          sourceMaxFps: _sourceFps,
                        ),
                      ),
                    ),
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('Export video'),
          ),
        ],
      ),
    );
  }
}
