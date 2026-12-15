import 'package:flutter/material.dart';

import 'models.dart';
import 'results_screen.dart' show PlayClip;
import 'theme.dart';
import 'widgets/common.dart';

/// Species profile. [detection] is set when opened from a recording's
/// results (adds the score badge and playable clip chips); it is null when
/// opened from the library.
class BirdDetailScreen extends StatelessWidget {
  const BirdDetailScreen({
    super.key,
    required this.info,
    this.detection,
    this.onPlayClip,
  });
  final BirdInfo info;
  final Detection? detection;
  final PlayClip? onPlayClip;

  @override
  Widget build(BuildContext context) {
    final clips = detection?.clips ?? const <ClipRange>[];
    final heroTag = 'bird-${info.common}';

    // Fact pairs, showing only the ones we actually have data for.
    final facts = <(String, String)>[
      if (info.size != null && info.size!.isNotEmpty) ('Size', info.size!),
      if (info.status != null && info.status!.isNotEmpty)
        ('Status (IUCN)', info.status!),
      if (info.habitat != null && info.habitat!.isNotEmpty)
        ('Habitat', info.habitat!),
      if (info.diet != null && info.diet!.isNotEmpty) ('Diet', info.diet!),
    ];

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(
            children: [
              Hero(
                tag: heroTag,
                child: SizedBox(
                  height: 380,
                  width: double.infinity,
                  child: BirdPhoto(asset: info.photoAsset),
                ),
              ),
              Positioned(
                left: 16,
                top: MediaQuery.of(context).padding.top + 8,
                child: Material(
                  color: BirdVoiceColors.card,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: BirdVoiceColors.forest,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(info.common, style: serif(30, height: 1.2)),
                    ),
                    if (detection != null) ...[
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: ScoreBadge(percent: detection!.percent),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                if (info.scientific.isNotEmpty)
                  Text(
                    info.scientific,
                    style: const TextStyle(
                      fontSize: 15,
                      fontStyle: FontStyle.italic,
                      color: BirdVoiceColors.muted,
                    ),
                  ),
                if (info.pakshiLabel != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Pakshi name: ${info.pakshiLabel}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: BirdVoiceColors.forestLight,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  info.about.isNotEmpty ? info.about : info.short,
                  style: const TextStyle(fontSize: 15, height: 1.55),
                ),
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  for (var i = 0; i < facts.length; i += 2) ...[
                    if (i > 0) const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _Fact(label: facts[i].$1, value: facts[i].$2),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: i + 1 < facts.length
                              ? _Fact(
                                  label: facts[i + 1].$1,
                                  value: facts[i + 1].$2,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                ],
                if (clips.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: BirdVoiceColors.forest,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Heard in your recording',
                          style: serif(18, color: const Color(0xFFFFF8E6)),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final c in clips)
                              ClipChip(
                                clip: c,
                                onDark: true,
                                onTap: onPlayClip == null || detection == null
                                    ? null
                                    : () => onPlayClip!(detection!, c),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (info.sourceUrl != null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Source: Wikipedia (CC BY-SA 4.0)',
                    style: TextStyle(
                      fontSize: 12,
                      color: BirdVoiceColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BirdVoiceColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: BirdVoiceColors.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
