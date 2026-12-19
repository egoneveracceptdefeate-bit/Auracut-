import 'package:flutter/material.dart';

import '../../core/effects/color_matrix.dart';
import '../../core/models/look.dart';
import '../../core/models/timeline.dart';
import '../../core/premium.dart';
import '../../core/theme.dart';
import '../premium/premium_screen.dart';
import 'editor_controller.dart';

/// The video clip that look tools act on: the selected one, otherwise the
/// clip under the playhead.
TrackClip? lookTarget(EditorController editor, int playheadMs) {
  final sel = editor.selectedClip;
  if (sel != null && editor.timeline.videoClips.any((c) => c.id == sel.id)) {
    return sel;
  }
  final i = editor.timeline.indexAt(playheadMs);
  if (i != null) return editor.timeline.videoClips[i];
  final clips = editor.timeline.videoClips;
  return clips.isEmpty ? null : clips.last;
}

void rotateClip(EditorController editor, TrackClip clip) {
  editor.commitLook(
      clip.id, clip.look.copyWith(rotation: (clip.look.rotation + 90) % 360));
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

void showFlipSheet(BuildContext context, EditorController editor, TrackClip clip) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) {
      var look = clip.look;
      return StatefulBuilder(
        builder: (ctx, setState) => _Sheet(
          title: 'Flip',
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Mirror horizontally'),
                value: look.flipH,
                onChanged: (v) {
                  look = look.copyWith(flipH: v);
                  editor.commitLook(clip.id, look);
                  setState(() {});
                },
              ),
              SwitchListTile(
                title: const Text('Flip vertically'),
                value: look.flipV,
                onChanged: (v) {
                  look = look.copyWith(flipV: v);
                  editor.commitLook(clip.id, look);
                  setState(() {});
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

void showCropSheet(BuildContext context, EditorController editor, TrackClip clip) {
  final media = editor.timeline.mediaById(clip.mediaId);
  final srcAspect = (media != null && media.width > 0 && media.height > 0)
      ? media.width / media.height
      : 16 / 9;
  final turnsOdd = (clip.look.rotation ~/ 90).isOdd;

  VideoLook cropTo(double? finalAspect) {
    final base = clip.look
        .copyWith(cropL: 0, cropT: 0, cropR: 0, cropB: 0);
    if (finalAspect == null) return base;
    // Crop is applied before rotation, so convert to source space.
    final target = turnsOdd ? 1 / finalAspect : finalAspect;
    if (target < srcAspect) {
      final side = (1 - target / srcAspect) / 2;
      return base.copyWith(cropL: side, cropR: side);
    }
    final side = (1 - srcAspect / target) / 2;
    return base.copyWith(cropT: side, cropB: side);
  }

  const presets = <(String, double?)>[
    ('Original', null),
    ('1:1', 1),
    ('4:5', 4 / 5),
    ('9:16', 9 / 16),
    ('16:9', 16 / 9),
    ('4:3', 4 / 3),
  ];

  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => _Sheet(
      title: 'Crop',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in presets)
            ActionChip(
              label: Text(p.$1),
              onPressed: () {
                editor.commitLook(clip.id, cropTo(p.$2));
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    ),
  );
}

void showAdjustSheet(BuildContext context, EditorController editor, TrackClip clip) {
  var look = clip.look;
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Widget slider(String label, double value, VideoLook Function(double) set) {
          return Row(
            children: [
              SizedBox(width: 92, child: Text(label)),
              Expanded(
                child: Slider(
                  value: value,
                  min: -1,
                  max: 1,
                  onChanged: (v) {
                    look = set(v);
                    editor.setDraftLook(clip.id, look);
                    setState(() {});
                  },
                  onChangeEnd: (_) => editor.commitLook(clip.id, look),
                ),
              ),
              SizedBox(
                  width: 36,
                  child: Text((value * 100).round().toString(),
                      textAlign: TextAlign.end)),
            ],
          );
        }

        return _Sheet(
          title: 'Adjust',
          child: Column(
            children: [
              slider('Brightness', look.brightness,
                  (v) => look.copyWith(brightness: v)),
              slider('Contrast', look.contrast, (v) => look.copyWith(contrast: v)),
              slider('Saturation', look.saturation,
                  (v) => look.copyWith(saturation: v)),
              slider('Exposure', look.exposure, (v) => look.copyWith(exposure: v)),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    look = look.copyWith(
                        brightness: 0, contrast: 0, saturation: 0, exposure: 0);
                    editor.commitLook(clip.id, look);
                    setState(() {});
                  },
                  child: const Text('Reset'),
                ),
              ),
            ],
          ),
        );
      },
    ),
  ).whenComplete(() => editor.clearDraftLook(clip.id));
}

void showFilterSheet(BuildContext context, EditorController editor, TrackClip clip) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final current = editor.timeline.clipById(clip.id)?.look.filterId ?? 'none';
        return _Sheet(
          title: 'Filters',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in filterDefs)
                ChoiceChip(
                  avatar: f.premium && !Entitlements.isPremium
                      ? const Icon(Icons.lock_outline, size: 16)
                      : null,
                  label: Text(f.name),
                  selected: current == f.id,
                  selectedColor: AuraColors.accent,
                  onSelected: (_) {
                    if (f.premium && !Entitlements.isPremium) {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => const PremiumScreen()));
                      return;
                    }
                    final look =
                        (editor.timeline.clipById(clip.id)?.look ?? clip.look)
                            .copyWith(filterId: f.id);
                    editor.commitLook(clip.id, look);
                    setState(() {});
                  },
                ),
            ],
          ),
        );
      },
    ),
  );
}
