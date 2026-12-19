import 'package:flutter/material.dart';

import '../../core/theme.dart';

class _Tip {
  const _Tip(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

const _tips = [
  _Tip(Icons.content_cut_rounded, 'Split and trim',
      'Move the playhead to where you want to cut, then tap Split. Drag clip edges to trim.'),
  _Tip(Icons.speed_rounded, 'Change speed',
      'Select a clip and choose Speed to create slow motion or fast motion.'),
  _Tip(Icons.music_note_rounded, 'Add music',
      'Import an audio file, then set its volume and fades on the audio track.'),
  _Tip(Icons.ios_share_rounded, 'Export',
      'Pick a resolution and frame rate, then export. You can cancel at any time.'),
];

class TutorialsSection extends StatelessWidget {
  const TutorialsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Editing tutorials',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        for (final tip in _tips)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(tip.icon, color: AuraColors.accent),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tip.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(tip.body,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
