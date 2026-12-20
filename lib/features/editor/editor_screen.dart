import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/timeline.dart';
import '../../core/theme.dart';
import '../../data/projects_controller.dart';
import 'editor_controller.dart';
import 'fullscreen_preview.dart';
import 'media_bin_sheet.dart';
import '../export/export_settings_screen.dart';
import 'audio_library_screen.dart';
import 'look_sheets.dart';
import 'media_importer.dart';
import 'preview_player.dart';
import 'text_sheet.dart';
import 'timeline_view.dart';
import 'video_surface.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.projectId});

  final String projectId;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final ProjectsController _projects;
  late final EditorController _editor;
  late final PreviewPlayer _player;
  late final MediaImporter _importer;
  late final String _title;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _projects = context.read<ProjectsController>();
    final project = _projects.byId(widget.projectId)!;
    _title = project.name;
    _editor = EditorController(
      initial: project.timeline,
      onSave: (t) => _projects.saveTimeline(widget.projectId, t),
    );
    _player = PreviewPlayer(_editor);
    _importer = MediaImporter(_projects.mediaDirFor(widget.projectId));
  }

  @override
  void dispose() {
    _player.dispose();
    _editor.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _import(Future<ImportResult> Function() pick,
      {required bool place}) async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final result = await pick();
      if (result.items.isNotEmpty) {
        place
            ? _editor.addMediaAndPlace(result.items)
            : _editor.addMedia(result.items);
      }
      if (result.errors.isNotEmpty) _toast(result.errors.join('\n'));
    } catch (_) {
      _toast('Import failed. Please try again.');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _openAudioLibrary() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AudioLibraryScreen(editor: _editor, importer: _importer),
    ));
  }

  void _openMediaBin() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MediaBinSheet(
        editor: _editor,
        onImportVideo: () => _import(_importer.pickVideos, place: false),
        onImportAudio: () => _import(_importer.pickAudio, place: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (_, __) => _editor.flush(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            AnimatedBuilder(
              animation: _editor,
              builder: (_, __) => Row(children: [
                IconButton(
                  tooltip: 'Undo',
                  icon: const Icon(Icons.undo),
                  onPressed: _editor.canUndo ? _editor.undo : null,
                ),
                IconButton(
                  tooltip: 'Redo',
                  icon: const Icon(Icons.redo),
                  onPressed: _editor.canRedo ? _editor.redo : null,
                ),
              ]),
            ),
            AnimatedBuilder(
              animation: _editor,
              builder: (_, __) => IconButton(
                tooltip: 'Export',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: _editor.timeline.videoClips.isEmpty
                    ? null
                    : () async {
                        await _player.pause();
                        await _editor.flush();
                        if (!context.mounted) return;
                        Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => ExportSettingsScreen(
                            projectId: widget.projectId,
                            projectName: _title,
                            timeline: _editor.timeline,
                          ),
                        ));
                      },
              ),
            ),
            IconButton(
              tooltip: 'Media',
              icon: const Icon(Icons.perm_media_outlined),
              onPressed: _openMediaBin,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: _PreviewPanel(editor: _editor, player: _player, onImport: () => _import(_importer.pickVideos, place: true), importing: _importing)),
              _TransportBar(player: _player, editor: _editor),
              TimelineView(
                editor: _editor,
                player: _player,
                onEditText: (t) => showTextSheet(context, _editor,
                    existing: t, playheadMs: _player.playheadMs),
              ),
              _ToolBar(
                editor: _editor,
                player: _player,
                onAddVideo: () => _import(_importer.pickVideos, place: true),
                onAddAudio: _openAudioLibrary,
                toast: _toast,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.editor,
    required this.player,
    required this.onImport,
    required this.importing,
  });

  final EditorController editor;
  final PreviewPlayer player;
  final VoidCallback onImport;
  final bool importing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AuraColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedBuilder(
        animation: Listenable.merge([player, editor]),
        builder: (context, _) {
          if (importing) {
            return const Center(child: CircularProgressIndicator());
          }
          if (player.editor.timeline.videoClips.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.video_call_outlined,
                      size: 48, color: AuraColors.textSecondary),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: onImport,
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(180, 48)),
                    child: const Text('Import videos'),
                  ),
                ],
              ),
            );
          }
          if (player.error != null) {
            return Center(child: Text(player.error!));
          }
          final surface = buildPreviewSurface(editor, player);
          if (surface == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return Center(child: surface);
        },
      ),
    );
  }
}

class _TransportBar extends StatelessWidget {
  const _TransportBar({required this.player, required this.editor});

  final PreviewPlayer player;
  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: player,
      builder: (context, _) {
        final total = player.totalMs;
        final enabled = total > 0;
        return Row(
          children: [
            const SizedBox(width: 8),
            IconButton(
              tooltip: player.playing ? 'Pause' : 'Play',
              icon: Icon(player.playing ? Icons.pause_circle : Icons.play_circle,
                  size: 36),
              color: AuraColors.accent,
              onPressed: enabled ? player.togglePlay : null,
            ),
            Text(formatDuration(player.playheadMs),
                style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            Expanded(
              child: Slider(
                value: enabled
                    ? player.playheadMs.clamp(0, total).toDouble()
                    : 0,
                max: enabled ? total.toDouble() : 1,
                onChangeStart: (_) => player.pause(),
                onChanged: enabled ? (v) => player.seek(v.round()) : null,
              ),
            ),
            Text(formatDuration(total),
                style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            IconButton(
              tooltip: 'Full screen',
              icon: const Icon(Icons.fullscreen),
              onPressed: enabled
                  ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) =>
                      FullscreenPreview(player: player, editor: editor)))
                  : null,
            ),
          ],
        );
      },
    );
  }
}

class _ToolBar extends StatelessWidget {
  const _ToolBar({
    required this.editor,
    required this.player,
    required this.onAddVideo,
    required this.onAddAudio,
    required this.toast,
  });

  final EditorController editor;
  final PreviewPlayer player;
  final VoidCallback onAddVideo;
  final VoidCallback onAddAudio;
  final void Function(String) toast;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: editor,
      builder: (context, _) {
        final hasSel = editor.selectedClip != null;
        final hasVideo = editor.timeline.videoClips.isNotEmpty;
        final hasClips = editor.timeline.videoClips.isNotEmpty ||
            editor.timeline.audioClips.isNotEmpty;
        return Container(
          height: 76,
          decoration: const BoxDecoration(
            color: AuraColors.surface,
            border: Border(top: BorderSide(color: AuraColors.border)),
          ),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              _ToolButton(Icons.video_call_outlined, 'Add video', onAddVideo),
              _ToolButton(Icons.library_music_outlined, 'Add audio', onAddAudio),
              _ToolButton(Icons.text_fields, 'Text', () {
                showTextSheet(context, editor, playheadMs: player.playheadMs);
              }),
              _ToolButton(
                Icons.content_cut,
                'Split',
                hasClips
                    ? () {
                        if (!editor.split(player.playheadMs)) {
                          toast('Move the playhead inside a clip to split it.');
                        }
                      }
                    : null,
              ),
              _ToolButton(Icons.crop, 'Trim', hasSel ? () => _trim(context) : null),
              _ToolButton(Icons.speed, 'Speed', hasSel ? () => _speed(context) : null),
              _ToolButton(Icons.volume_up_outlined, 'Volume',
                  hasSel ? () => _volume(context) : null),
              _ToolButton(Icons.crop_rotate, 'Crop',
                  hasVideo ? () => _withClip(context, showCropSheet) : null),
              _ToolButton(Icons.rotate_90_degrees_cw_outlined, 'Rotate',
                  hasVideo ? () => _withClip(context, (c, e, clip) => rotateClip(e, clip)) : null),
              _ToolButton(Icons.flip, 'Flip',
                  hasVideo ? () => _withClip(context, showFlipSheet) : null),
              _ToolButton(Icons.tune, 'Adjust',
                  hasVideo ? () => _withClip(context, showAdjustSheet) : null),
              _ToolButton(Icons.auto_awesome_outlined, 'Filters',
                  hasVideo ? () => _withClip(context, showFilterSheet) : null),
              _ToolButton(Icons.delete_outline, 'Delete',
                  hasSel ? editor.deleteSelected : null),
            ],
          ),
        );
      },
    );
  }

  void _withClip(BuildContext context,
      void Function(BuildContext, EditorController, TrackClip) action) {
    final clip = lookTarget(editor, player.playheadMs);
    if (clip == null) {
      toast('Add a video clip first.');
      return;
    }
    action(context, editor, clip);
  }

  void _trim(BuildContext context) {
    final clip = editor.selectedClip;
    final media = clip == null ? null : editor.timeline.mediaById(clip.mediaId);
    if (clip == null || media == null) return;
    var range = RangeValues(
        clip.sourceStartMs.toDouble(), clip.sourceEndMs.toDouble());
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Trim', style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 8),
                RangeSlider(
                  values: range,
                  min: 0,
                  max: media.durationMs.toDouble(),
                  onChanged: (v) => setState(() => range = v),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Start ${formatDuration(range.start.round())}'),
                    Text('End ${formatDuration(range.end.round())}'),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    final start = range.start.round();
                    final end = range.end.round();
                    if (end - start < Timeline.minClipMs) {
                      toast('The clip must be at least 0.1 seconds long.');
                      return;
                    }
                    editor.trimSelected(start, end);
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Apply'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _speed(BuildContext context) {
    final clip = editor.selectedClip;
    if (clip == null) return;
    const options = [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 4.0];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Speed', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text('Below 1x is slow motion, above 1x is fast motion.'),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in options)
                    ChoiceChip(
                      label: Text('${s}x'),
                      selected: clip.speed == s,
                      onSelected: (_) {
                        editor.setSpeedSelected(s);
                        Navigator.of(ctx).pop();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _volume(BuildContext context) {
    final clip = editor.selectedClip;
    if (clip == null) return;
    var value = clip.volume;
    var fadeIn = clip.fadeInMs.toDouble();
    var fadeOut = clip.fadeOutMs.toDouble();
    final maxFade = (clip.durationMs / 2).clamp(100, 10000).toDouble();
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Volume ${(value * 100).round()}%',
                    style: Theme.of(ctx).textTheme.titleMedium),
                Slider(
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                  onChangeEnd: (v) => editor.setVolumeSelected(v),
                ),
                Text('Fade in ${(fadeIn / 1000).toStringAsFixed(1)} s'),
                Slider(
                  value: fadeIn.clamp(0, maxFade),
                  max: maxFade,
                  onChanged: (v) => setState(() => fadeIn = v),
                  onChangeEnd: (v) =>
                      editor.setFadesSelected(v.round(), fadeOut.round()),
                ),
                Text('Fade out ${(fadeOut / 1000).toStringAsFixed(1)} s'),
                Slider(
                  value: fadeOut.clamp(0, maxFade),
                  max: maxFade,
                  onChanged: (v) => setState(() => fadeOut = v),
                  onChangeEnd: (v) =>
                      editor.setFadesSelected(fadeIn.round(), v.round()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled ? Colors.white : AuraColors.textSecondary.withValues(alpha: 0.4);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11, color: color)),
          ],
        ),
      ),
    );
  }
}
