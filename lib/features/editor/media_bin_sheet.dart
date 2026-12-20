import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/models/timeline.dart';
import '../../core/theme.dart';
import 'editor_controller.dart';

String formatDuration(int ms) {
  final totalTenths = (ms / 100).round();
  final tenths = totalTenths % 10;
  final totalSec = totalTenths ~/ 10;
  final m = totalSec ~/ 60;
  final s = totalSec % 60;
  return '$m:${s.toString().padLeft(2, '0')}.$tenths';
}

/// Lists imported media with duration and resolution. Items can be previewed,
/// added to the timeline or removed.
class MediaBinSheet extends StatelessWidget {
  const MediaBinSheet({
    super.key,
    required this.editor,
    required this.onImportVideo,
    required this.onImportAudio,
  });

  final EditorController editor;
  final VoidCallback onImportVideo;
  final VoidCallback onImportAudio;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: editor,
        builder: (context, _) {
          final media = editor.timeline.media;
          return ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Text('Media', style: Theme.of(context).textTheme.titleMedium),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onImportVideo,
                          icon: const Icon(Icons.video_library_outlined),
                          label: const Text('Videos'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onImportAudio,
                          icon: const Icon(Icons.library_music_outlined),
                          label: const Text('Audio'),
                        ),
                      ),
                    ],
                  ),
                ),
                if (media.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Nothing imported yet.'),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: media.length,
                      itemBuilder: (_, i) => _MediaTile(
                        item: media[i],
                        editor: editor,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({required this.item, required this.editor});

  final MediaItem item;
  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    final isVideo = item.kind == MediaKind.video;
    final details = [
      formatDuration(item.durationMs),
      if (item.resolutionLabel.isNotEmpty) item.resolutionLabel,
    ].join('  •  ');
    return ListTile(
      leading: Icon(isVideo ? Icons.videocam_outlined : Icons.music_note_outlined,
          color: AuraColors.accent),
      title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(details),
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
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Added to timeline')));
            },
          ),
          IconButton(
            tooltip: 'Remove media',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Remove media?'),
                  content: const Text(
                      'This also removes its clips from the timeline.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Cancel')),
                    TextButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Remove')),
                  ],
                ),
              );
              if (ok == true) editor.removeMedia(item.id);
            },
          ),
        ],
      ),
    );
  }
}

class MediaPreviewDialog extends StatefulWidget {
  const MediaPreviewDialog({super.key, required this.item});

  final MediaItem item;

  @override
  State<MediaPreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<MediaPreviewDialog> {
  late final VideoPlayerController _c =
      VideoPlayerController.file(File(widget.item.path));
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _c.play();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.item.kind == MediaKind.video;
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_ready)
              const SizedBox(
                  height: 120, child: Center(child: CircularProgressIndicator()))
            else if (isVideo)
              AspectRatio(
                  aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c))
            else
              const SizedBox(
                  height: 100,
                  child: Icon(Icons.music_note, size: 48, color: AuraColors.accent)),
            if (_ready)
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: _c,
                builder: (_, v, __) => IconButton(
                  icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                  onPressed: () => v.isPlaying ? _c.pause() : _c.play(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
