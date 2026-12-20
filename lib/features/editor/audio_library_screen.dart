import 'package:flutter/material.dart';

import '../../core/models/timeline.dart';
import '../../core/theme.dart';
import 'editor_controller.dart';
import 'media_bin_sheet.dart';
import 'media_importer.dart';

/// Audio library: import music and sound effects from the phone, add them to
/// the timeline, or pull the soundtrack out of an imported video.
/// AURACUT does not bundle music or sound effects (licensing), so everything
/// here comes from files the user owns.
class AudioLibraryScreen extends StatefulWidget {
  const AudioLibraryScreen(
      {super.key, required this.editor, required this.importer});

  final EditorController editor;
  final MediaImporter importer;

  @override
  State<AudioLibraryScreen> createState() => _AudioLibraryScreenState();
}

class _AudioLibraryScreenState extends State<AudioLibraryScreen> {
  bool _busy = false;

  Future<void> _run(Future<ImportResult> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await job();
      if (r.items.isNotEmpty) widget.editor.addMedia(r.items);
      if (r.errors.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(r.errors.join('\n'))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('That did not work. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Audio library')),
      body: AnimatedBuilder(
        animation: widget.editor,
        builder: (context, _) {
          final media = widget.editor.timeline.media;
          final audio = media.where((m) => m.kind == MediaKind.audio).toList();
          final videos = media.where((m) => m.kind == MediaKind.video).toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FilledButton.icon(
                onPressed:
                    _busy ? null : () => _run(widget.importer.pickAudio),
                icon: const Icon(Icons.library_music_outlined),
                label: const Text('Import music or sound effects'),
              ),
              if (_busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 20),
              Text('Your audio', style: Theme.of(context).textTheme.titleMedium),
              if (audio.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No audio imported yet.'),
                ),
              for (final m in audio) _AudioTile(item: m, editor: widget.editor),
              if (videos.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Extract audio from a video',
                    style: Theme.of(context).textTheme.titleMedium),
                for (final v in videos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.videocam_outlined,
                        color: AuraColors.accent),
                    title: Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(formatDuration(v.durationMs)),
                    trailing: TextButton(
                      onPressed:
                          _busy ? null : () => _run(() => widget.importer.extractAudio(v)),
                      child: const Text('Extract'),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AudioTile extends StatelessWidget {
  const _AudioTile({required this.item, required this.editor});

  final MediaItem item;
  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.music_note_outlined, color: AuraColors.accent),
      title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(formatDuration(item.durationMs)),
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => MediaPreviewDialog(item: item),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Add to timeline',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () {
              editor.addToTimeline(item);
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Added to timeline')));
            },
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => editor.removeMedia(item.id),
          ),
        ],
      ),
    );
  }
}
