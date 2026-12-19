import 'package:flutter/material.dart';

import '../../core/models/look.dart';
import '../../core/models/timeline.dart';
import '../../core/theme.dart';
import 'editor_controller.dart';
import 'preview_player.dart';

/// Ruler, video track and audio track in one horizontally scrolling area.
/// Tap to select a clip and move the playhead, long-press a video clip to drag
/// it to a new position, use the zoom buttons to change the scale.
class TimelineView extends StatefulWidget {
  const TimelineView({
    super.key,
    required this.editor,
    required this.player,
    required this.onEditText,
  });

  final EditorController editor;
  final PreviewPlayer player;
  final void Function(TextOverlay text) onEditText;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  static const double _pad = 16;
  static const double _rulerH = 24;
  static const double _videoH = 64;
  static const double _audioH = 44;
  static const double _textH = 32;

  final _scroll = ScrollController();
  double _pps = 60; // pixels per second

  double _x(int ms) => _pad + ms * _pps / 1000;
  int _ms(double x) => ((x - _pad) / _pps * 1000).round();

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_followPlayhead);
  }

  @override
  void dispose() {
    widget.player.removeListener(_followPlayhead);
    _scroll.dispose();
    super.dispose();
  }

  void _followPlayhead() {
    if (!widget.player.playing || !_scroll.hasClients) return;
    final x = _x(widget.player.playheadMs);
    final pos = _scroll.position;
    if (x > pos.pixels + pos.viewportDimension - 40 || x < pos.pixels) {
      _scroll.jumpTo((x - 60).clamp(0.0, pos.maxScrollExtent));
    }
  }

  void _zoom(double factor) =>
      setState(() => _pps = (_pps * factor).clamp(8.0, 400.0));

  void _seekToX(double x) {
    final t = widget.editor.timeline;
    widget.player.pause();
    widget.player.seek(_ms(x).clamp(0, t.totalMs));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.editor, widget.player]),
      builder: (context, _) {
        final t = widget.editor.timeline;
        var endMs = t.totalMs > t.audioEndMs ? t.totalMs : t.audioEndMs;
        for (final x in t.texts) {
          if (x.endMs > endMs) endMs = x.endMs;
        }
        final width = _x(endMs) + 140;
        final playX = _x(widget.player.playheadMs);
        final audioRow = t.audioClips.isEmpty ? 0.0 : _audioH + 8;
        final textRow = t.texts.isEmpty ? 0.0 : _textH + 8;
        final trackH = _rulerH + _videoH + 8 + audioRow + textRow + 8;

        return Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 12),
                Text('Timeline', style: Theme.of(context).textTheme.bodyMedium),
                const Spacer(),
                IconButton(
                  tooltip: 'Zoom out',
                  icon: const Icon(Icons.zoom_out),
                  onPressed: () => _zoom(0.7),
                ),
                IconButton(
                  tooltip: 'Zoom in',
                  icon: const Icon(Icons.zoom_in),
                  onPressed: () => _zoom(1.4),
                ),
              ],
            ),
            SizedBox(
              height: trackH,
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  height: trackH,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: _rulerH,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) => _seekToX(d.localPosition.dx),
                          child: CustomPaint(
                            painter: _RulerPainter(
                                pps: _pps, pad: _pad, endMs: endMs),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: _rulerH,
                        width: width,
                        height: _videoH,
                        child: _videoTrack(t),
                      ),
                      if (t.audioClips.isNotEmpty)
                        Positioned(
                          left: 0,
                          top: _rulerH + _videoH + 8,
                          width: width,
                          height: _audioH,
                          child: _audioTrack(t),
                        ),
                      if (t.texts.isNotEmpty)
                        Positioned(
                          left: 0,
                          top: _rulerH + _videoH + 8 + audioRow,
                          width: width,
                          height: _textH,
                          child: _textTrack(t),
                        ),
                      Positioned(
                        left: playX - 1,
                        top: 0,
                        bottom: 0,
                        width: 2,
                        child: const IgnorePointer(
                          child: ColoredBox(color: AuraColors.accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _videoTrack(Timeline t) {
    if (t.videoClips.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(left: _pad),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('No video clips', style: TextStyle(color: AuraColors.textSecondary)),
        ),
      );
    }
    return ReorderableListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(left: _pad),
      itemCount: t.videoClips.length,
      onReorder: (oldIndex, newIndex) {
        if (newIndex > oldIndex) newIndex -= 1;
        widget.editor.moveVideoClip(oldIndex, newIndex);
      },
      itemBuilder: (context, i) {
        final clip = t.videoClips[i];
        final w = (clip.durationMs * _pps / 1000).clamp(12.0, 100000.0);
        final media = t.mediaById(clip.mediaId);
        final selected = widget.editor.selectedId == clip.id;
        return ReorderableDelayedDragStartListener(
          key: ValueKey(clip.id),
          index: i,
          child: GestureDetector(
            onTapUp: (d) {
              widget.editor.select(clip.id);
              widget.player.pause();
              widget.player.seek(t.startOf(i) + (d.localPosition.dx / _pps * 1000).round());
            },
            child: _ClipBox(
              width: w,
              height: _videoH,
              selected: selected,
              color: const Color(0xFF3A3A3A),
              label: media?.name ?? 'Missing file',
              badge: clip.speed == 1.0 ? null : '${_trim(clip.speed)}x',
              icon: Icons.videocam_outlined,
            ),
          ),
        );
      },
    );
  }

  Widget _textTrack(Timeline t) {
    return Stack(
      children: [
        for (final x in t.texts)
          Positioned(
            left: _x(x.startMs),
            top: 0,
            width: (x.durationMs * _pps / 1000).clamp(16.0, 100000.0),
            height: _textH,
            child: GestureDetector(
              onTap: () => widget.onEditText(x),
              child: _ClipBox(
                width: double.infinity,
                height: _textH,
                selected: false,
                color: const Color(0xFF4A2A55),
                label: x.text,
                icon: Icons.text_fields,
              ),
            ),
          ),
      ],
    );
  }

  Widget _audioTrack(Timeline t) {
    return Stack(
      children: [
        for (final clip in t.audioClips)
          Positioned(
            left: _x(clip.startMs),
            top: 0,
            width: (clip.durationMs * _pps / 1000).clamp(12.0, 100000.0),
            height: _audioH,
            child: GestureDetector(
              onTap: () {
                widget.editor.select(clip.id);
                widget.player.pause();
              },
              child: _ClipBox(
                width: double.infinity,
                height: _audioH,
                selected: widget.editor.selectedId == clip.id,
                color: const Color(0xFF1F3B4D),
                label: t.mediaById(clip.mediaId)?.name ?? 'Missing file',
                badge: clip.speed == 1.0 ? null : '${_trim(clip.speed)}x',
                icon: Icons.music_note_outlined,
              ),
            ),
          ),
      ],
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}

class _ClipBox extends StatelessWidget {
  const _ClipBox({
    required this.width,
    required this.height,
    required this.selected,
    required this.color,
    required this.label,
    required this.icon,
    this.badge,
  });

  final double width;
  final double height;
  final bool selected;
  final Color color;
  final String label;
  final String? badge;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? AuraColors.accent : Colors.black,
          width: selected ? 2.5 : 1.5,
        ),
      ),
      clipBehavior: Clip.hardEdge,
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.white70),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
              style: const TextStyle(fontSize: 11, color: Colors.white),
            ),
          ),
          if (badge != null)
            Text(badge!,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AuraColors.accent)),
        ],
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({required this.pps, required this.pad, required this.endMs});

  final double pps;
  final double pad;
  final int endMs;

  @override
  void paint(Canvas canvas, Size size) {
    final tick = Paint()
      ..color = AuraColors.border
      ..strokeWidth = 1;
    // Choose a label step that keeps labels about 70px apart or more.
    var stepSec = 1;
    while (stepSec * pps < 70) {
      stepSec *= stepSec < 5 ? 5 : 2;
    }
    final seconds = (endMs / 1000).ceil() + 2;
    for (var s = 0; s <= seconds; s += 1) {
      final x = pad + s * pps;
      final major = s % stepSec == 0;
      if (!major && pps < 24) continue;
      canvas.drawLine(
          Offset(x, size.height - (major ? 10 : 5)), Offset(x, size.height), tick);
      if (major) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}',
            style: const TextStyle(fontSize: 10, color: AuraColors.textSecondary),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 3, 2));
      }
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.pps != pps || old.endMs != endMs;
}
