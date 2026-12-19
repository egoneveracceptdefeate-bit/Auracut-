import 'package:flutter/material.dart';

import '../../core/premium.dart';
import '../../core/theme.dart';

/// Premium screen. Billing is intentionally disabled: no payment provider is
/// configured yet, and no fake purchase flow is provided.
class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  static const _free = [
    'Basic editing and trimming',
    'Basic filters',
    'Text editing',
    'Standard exports',
  ];
  static const _premium = [
    'Advanced effects',
    'Premium transitions',
    'Additional filters',
    'Advanced editing tools',
    'Higher-quality export options',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AURACUT Premium')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (Entitlements.ownerUnlocked) ...[
            const _OwnerBanner(),
            const SizedBox(height: 16),
          ],
          const _Plan(title: 'Free', items: _free, highlighted: false),
          const SizedBox(height: 16),
          const _Plan(title: 'Premium', items: _premium, highlighted: true),
          const SizedBox(height: 24),
          const FilledButton(onPressed: null, child: Text('Subscribe')),
          const SizedBox(height: 12),
          Text(
            'Subscriptions are not available yet. Billing will be enabled once a payment provider is configured.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _Plan extends StatelessWidget {
  const _Plan({
    required this.title,
    required this.items,
    required this.highlighted,
  });

  final String title;
  final List<String> items;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AuraColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: highlighted ? AuraColors.accent : AuraColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.check_rounded,
                      size: 18,
                      color: highlighted
                          ? AuraColors.accent
                          : AuraColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(item)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OwnerBanner extends StatelessWidget {
  const _OwnerBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AuraColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        'Owner build: all premium features are unlocked in this debug version. '
        'Release builds unlock premium only with a verified subscription.',
      ),
    );
  }
}
