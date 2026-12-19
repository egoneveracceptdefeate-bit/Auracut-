import 'package:flutter/material.dart';

import '../../core/models/look.dart';
import '../../core/theme.dart';
import 'editor_controller.dart';
import 'media_bin_sheet.dart' show formatDuration;

const _fonts = <(String, String)>[
  ('Sans', 'sans-serif'),
  ('Serif', 'serif'),
  ('Mono', 'monospace'),
  ('Condensed', 'sans-serif-condensed'),
  ('Script', 'cursive'),
  ('Casual', 'casual'),
];

const _animations = <(String, String)>[
  ('None', 'none'),
  ('Fade', 'fade'),
  ('Pop', 'pop'),
  ('Slide up', 'slide'),
  ('Typewriter', 'typewriter'),
];

const _colors = <int>[
  0xFFFFFFFF,
  0xFF000000,
  0xFFFF2020,
  0xFFFFC107,
  0xFF4CAF50,
  0xFF29B6F6,
  0xFFAB47BC,
  0xFFFF80AB,
];

/// Opens the text editor. Pass [existing] to edit a text that is already on
/// the timeline. Changes show live in the preview and are saved with Done.
Future<void> showTextSheet(
  BuildContext context,
  EditorController editor, {
  TextOverlay? existing,
  required int playheadMs,
}) {
  final isNew = existing == null;
  var draft = existing ??
      TextOverlay(id: editor.newId(), startMs: playheadMs);
  final totalMs = editor.timeline.totalMs;
  final maxStart = (totalMs > 1000 ? totalMs : 1000).toDouble();
  final controller = TextEditingController(text: draft.text);
  editor.setDraftText(draft);

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void update(TextOverlay next) {
          draft = next;
          editor.setDraftText(draft);
          setState(() {});
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.55),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(isNew ? 'Add text' : 'Edit text',
                            style: Theme.of(ctx).textTheme.titleMedium),
                        const Spacer(),
                        if (!isNew)
                          IconButton(
                            tooltip: 'Delete text',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () {
                              editor.removeText(draft.id);
                              Navigator.of(ctx).pop();
                            },
                          ),
                      ],
                    ),
                    TextField(
                      controller: controller,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Type your text'),
                      onChanged: (v) => update(draft.copyWith(text: v)),
                    ),
                    const _Label('Font'),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      for (final f in _fonts)
                        ChoiceChip(
                          label: Text(f.$1, style: TextStyle(fontFamily: f.$2)),
                          selected: draft.fontFamily == f.$2,
                          onSelected: (_) => update(draft.copyWith(fontFamily: f.$2)),
                        ),
                    ]),
                    const _Label('Colour'),
                    Wrap(spacing: 10, runSpacing: 8, children: [
                      for (final c in _colors)
                        GestureDetector(
                          onTap: () => update(draft.copyWith(colorValue: c)),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: draft.colorValue == c
                                    ? AuraColors.accent
                                    : AuraColors.border,
                                width: draft.colorValue == c ? 3 : 1.5,
                              ),
                            ),
                          ),
                        ),
                    ]),
                    const _Label('Size'),
                    Slider(
                      value: draft.size.clamp(0.03, 0.2),
                      min: 0.03,
                      max: 0.2,
                      onChanged: (v) => update(draft.copyWith(size: v)),
                    ),
                    Wrap(spacing: 8, children: [
                      FilterChip(
                        label: const Text('Shadow'),
                        selected: draft.shadow,
                        onSelected: (v) => update(draft.copyWith(shadow: v)),
                      ),
                      FilterChip(
                        label: const Text('Outline'),
                        selected: draft.outline,
                        onSelected: (v) => update(draft.copyWith(outline: v)),
                      ),
                      FilterChip(
                        label: const Text('Background'),
                        selected: draft.background,
                        onSelected: (v) => update(draft.copyWith(background: v)),
                      ),
                    ]),
                    const _Label('Position'),
                    Row(children: [
                      const SizedBox(width: 24, child: Text('X')),
                      Expanded(
                        child: Slider(
                          value: draft.x.clamp(0.0, 1.0),
                          onChanged: (v) => update(draft.copyWith(x: v)),
                        ),
                      ),
                    ]),
                    Row(children: [
                      const SizedBox(width: 24, child: Text('Y')),
                      Expanded(
                        child: Slider(
                          value: draft.y.clamp(0.0, 1.0),
                          onChanged: (v) => update(draft.copyWith(y: v)),
                        ),
                      ),
                    ]),
                    _Label('Starts at ${formatDuration(draft.startMs)}'),
                    Slider(
                      value: draft.startMs.clamp(0, maxStart.toInt()).toDouble(),
                      max: maxStart,
                      onChanged: (v) => update(draft.copyWith(startMs: v.round())),
                    ),
                    _Label('Duration ${formatDuration(draft.durationMs)}'),
                    Slider(
                      value: draft.durationMs.clamp(500, 20000).toDouble(),
                      min: 500,
                      max: 20000,
                      onChanged: (v) =>
                          update(draft.copyWith(durationMs: v.round())),
                    ),
                    const _Label('Animation'),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      for (final a in _animations)
                        ChoiceChip(
                          label: Text(a.$1),
                          selected: draft.animation == a.$2,
                          onSelected: (_) => update(draft.copyWith(animation: a.$2)),
                        ),
                    ]),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        if (draft.text.trim().isEmpty) {
                          editor.setDraftText(null);
                          if (!isNew) editor.removeText(draft.id);
                        } else {
                          editor.commitText(draft);
                        }
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  ).whenComplete(() {
    editor.setDraftText(null);
    controller.dispose();
  });
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      );
}
