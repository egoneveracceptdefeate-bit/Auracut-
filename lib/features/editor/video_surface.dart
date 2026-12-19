import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/effects/color_matrix.dart';
import '../../core/models/look.dart';
import 'editor_controller.dart';
import 'preview_player.dart';

/// Preview frame for the current clip: crop, flip, rotation, colour and text
/// overlays, in that order.
class VideoSurface extends StatelessWidget {
  const VideoSurface({
    super.key,
    required this.controller,
    required this.look,
    required this.texts,
    required this.playheadMs,
  });

  final VideoPlayerController controller;
  final VideoLook look;
  final List<TextOverlay> texts;
  final int playheadMs;

  @override
  Widget build(BuildContext context) {
    final cropW = (1 - look.cropL - look.cropR).clamp(0.05, 1.0);
    final cropH = (1 - look.cropT - look.cropB).clamp(0.05, 1.0);
    final preAspect = controller.value.aspectRatio * cropW / cropH;
    final turns = (look.rotation ~/ 90) % 4;
    final aspect = turns.isOdd ? 1 / preAspect : preAspect;

    Widget video = AspectRatio(
      aspectRatio: preAspect,
      child: LayoutBuilder(builder: (context, c) {
        final fullW = c.maxWidth / cropW;
        final fullH = c.maxHeight / cropH;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: fullW,
            maxWidth: fullW,
            minHeight: fullH,
            maxHeight: fullH,
            child: Transform.translate(
              offset: Offset(-look.cropL * fullW, -look.cropT * fullH),
              child: SizedBox(
                width: fullW,
                height: fullH,
                child: VideoPlayer(controller),
              ),
            ),
          ),
        );
      }),
    );

    if (look.flipH || look.flipV) {
      video = Transform(
        alignment: Alignment.center,
        transform:
            Matrix4.diagonal3Values(look.flipH ? -1 : 1, look.flipV ? -1 : 1, 1),
        child: video,
      );
    }
    if (turns != 0) video = RotatedBox(quarterTurns: turns, child: video);
    if (look.hasColor) {
      video = ColorFiltered(
        colorFilter: ColorFilter.matrix(toColorFilterValues(lookMatrix(look))),
        child: video,
      );
    }

    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          video,
          if (texts.isNotEmpty) _TextLayer(texts: texts, playheadMs: playheadMs),
        ],
      ),
    );
  }
}

/// Builds the preview surface for the current state, or null when nothing can
/// be shown yet.
Widget? buildPreviewSurface(EditorController editor, PreviewPlayer player) {
  final c = player.controller;
  final clip = player.currentClip;
  if (c == null || !c.value.isInitialized || clip == null) return null;
  return VideoSurface(
    controller: c,
    look: editor.lookFor(clip),
    texts: editor.textsAt(player.playheadMs),
    playheadMs: player.playheadMs,
  );
}

class _TextLayer extends StatelessWidget {
  const _TextLayer({required this.texts, required this.playheadMs});

  final List<TextOverlay> texts;
  final int playheadMs;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return ClipRect(
        child: Stack(
          children: [
            for (final t in texts)
              Positioned.fill(
                child: Align(
                  alignment: Alignment(
                    (t.x.clamp(0.0, 1.0)) * 2 - 1,
                    (t.y.clamp(0.0, 1.0)) * 2 - 1,
                  ),
                  child: _AnimatedText(
                    overlay: t,
                    frameHeight: c.maxHeight,
                    elapsedMs: playheadMs - t.startMs,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _AnimatedText extends StatelessWidget {
  const _AnimatedText({
    required this.overlay,
    required this.frameHeight,
    required this.elapsedMs,
  });

  final TextOverlay overlay;
  final double frameHeight;
  final int elapsedMs;

  @override
  Widget build(BuildContext context) {
    var text = overlay.text;
    var opacity = 1.0;
    var scale = 1.0;
    var dy = 0.0;
    final e = elapsedMs.toDouble();

    switch (overlay.animation) {
      case 'fade':
        opacity = (e / 500).clamp(0.0, 1.0);
        break;
      case 'pop':
        final p = (e / 350).clamp(0.0, 1.0);
        scale = 0.5 + 0.5 * Curves.easeOutBack.transform(p);
        opacity = p;
        break;
      case 'slide':
        final p = Curves.easeOut.transform((e / 450).clamp(0.0, 1.0));
        dy = (1 - p) * frameHeight * 0.08;
        opacity = p;
        break;
      case 'typewriter':
        final n = math.min(text.length, (e / 60).floor());
        text = text.substring(0, math.max(0, n));
        if (text.isEmpty) text = ' ';
        break;
    }

    final fontSize = math.max(6.0, overlay.size * frameHeight);
    final color = Color(overlay.colorValue);
    final base = TextStyle(
      fontFamily: overlay.fontFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.15,
    );

    Widget label = Stack(
      children: [
        if (overlay.outline)
          Text(
            text,
            textAlign: TextAlign.center,
            style: base.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = math.max(1.5, fontSize * 0.12)
                ..strokeJoin = StrokeJoin.round
                ..color = Colors.black,
            ),
          ),
        Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            color: color,
            shadows: overlay.shadow
                ? [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.8),
                      blurRadius: fontSize * 0.15,
                      offset: Offset(0, fontSize * 0.06),
                    ),
                  ]
                : null,
          ),
        ),
      ],
    );

    if (overlay.background) {
      label = Container(
        padding: EdgeInsets.symmetric(
            horizontal: fontSize * 0.4, vertical: fontSize * 0.15),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(fontSize * 0.25),
        ),
        child: label,
      );
    }

    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Transform.scale(scale: scale, child: label),
      ),
    );
  }
}
