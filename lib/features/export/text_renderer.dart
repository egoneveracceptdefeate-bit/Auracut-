import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/models/look.dart';
import 'export_plan.dart';

/// Draws a text overlay onto a transparent frame of the output size and saves
/// it as PNG, so the exported text matches the preview (fonts, outline,
/// shadow, background).
Future<TextRender> renderTextOverlay(
  TextOverlay t,
  int frameW,
  int frameH,
  Directory dir,
) async {
  final fontSize = math.max(6.0, t.size * frameH);
  final base = TextStyle(
    fontFamily: t.fontFamily,
    fontSize: fontSize,
    fontWeight: FontWeight.w700,
    height: 1.15,
  );
  final maxWidth = frameW * 0.92;

  final fill = TextPainter(
    text: TextSpan(
      text: t.text,
      style: base.copyWith(
        color: Color(t.colorValue),
        shadows: t.shadow
            ? [
                Shadow(
                  color: const Color(0xCC000000),
                  blurRadius: fontSize * 0.15,
                  offset: Offset(0, fontSize * 0.06),
                ),
              ]
            : null,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  final padX = t.background ? fontSize * 0.4 : 0.0;
  final padY = t.background ? fontSize * 0.15 : 0.0;
  final boxW = fill.width + padX * 2;
  final boxH = fill.height + padY * 2;

  // Keep the whole box inside the frame, like the preview does.
  final cx = (t.x * frameW).clamp(boxW / 2, math.max(boxW / 2, frameW - boxW / 2));
  final cy = (t.y * frameH).clamp(boxH / 2, math.max(boxH / 2, frameH - boxH / 2));
  final left = cx - boxW / 2;
  final top = cy - boxH / 2;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  if (t.background) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, boxW, boxH),
        Radius.circular(fontSize * 0.25),
      ),
      Paint()..color = const Color(0x99000000),
    );
  }
  if (t.outline) {
    final stroke = TextPainter(
      text: TextSpan(
        text: t.text,
        style: base.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, fontSize * 0.12)
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFF000000),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    stroke.paint(canvas, Offset(left + padX, top + padY));
  }
  fill.paint(canvas, Offset(left + padX, top + padY));

  final image = await recorder.endRecording().toImage(frameW, frameH);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) {
    throw StateError('Could not render the text "${t.text}"');
  }
  final file = File('${dir.path}/text_${t.id}.png');
  await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);

  return TextRender(
    pngPath: file.path,
    startMs: t.startMs,
    durationMs: t.durationMs,
    animation: t.animation,
    pivotX: cx / frameW,
    pivotY: cy / frameH,
  );
}
