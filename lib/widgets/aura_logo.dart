import 'package:flutter/material.dart';

import '../core/theme.dart';

/// AURACUT wordmark with a red cut mark.
class AuraLogo extends StatelessWidget {
  const AuraLogo({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size * 1.1,
          height: size * 1.1,
          decoration: BoxDecoration(
            color: AuraColors.accent,
            borderRadius: BorderRadius.circular(size * 0.3),
            boxShadow: [
              BoxShadow(
                color: AuraColors.accent.withValues(alpha: 0.45),
                blurRadius: size * 0.6,
              ),
            ],
          ),
          child: Icon(Icons.content_cut_rounded,
              color: Colors.white, size: size * 0.65),
        ),
        SizedBox(width: size * 0.4),
        Text(
          'AURACUT',
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w900,
            letterSpacing: size * 0.12,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
