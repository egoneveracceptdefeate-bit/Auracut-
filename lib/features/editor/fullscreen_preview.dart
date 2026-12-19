import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'editor_controller.dart';
import 'preview_player.dart';
import 'video_surface.dart';

/// Full-screen landscape preview. Tap anywhere to play or pause.
class FullscreenPreview extends StatefulWidget {
  const FullscreenPreview(
      {super.key, required this.player, required this.editor});

  final PreviewPlayer player;
  final EditorController editor;

  @override
  State<FullscreenPreview> createState() => _FullscreenPreviewState();
}

class _FullscreenPreviewState extends State<FullscreenPreview> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.player.togglePlay,
              child: AnimatedBuilder(
                animation: Listenable.merge([widget.player, widget.editor]),
                builder: (_, __) {
                  final surface =
                      buildPreviewSurface(widget.editor, widget.player);
                  if (surface == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Center(child: surface);
                },
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Exit full screen',
                icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
