import 'package:flutter/material.dart';

import 'bird_catalog.dart';
import 'bird_detail_screen.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets/common.dart';

typedef PlayClip = void Function(Detection bird, ClipRange clip);

/// Detected birds for one recording.
/// [onPlayClip] should seek/play your audio player to the clip range.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.detections,
    required this.duration,
    this.onPlayClip,
    this.onBack,
    this.threshold = 0.5,
    this.fallbackMinScore = 0.25,
    this.catalog = sampleBirdCatalog,
  });

  /// Called by the back arrow. If null, the arrow pops the route (when possible).
  final VoidCallback? onBack;
  final List<Detection> detections;
  final Duration duration;
  final PlayClip? onPlayClip;

  /// Species catalogue keyed by common name (defaults to the sample profiles).
  final Map<String, BirdInfo> catalog;

  /// Birds scoring strictly above this are shown. If no bird exceeds it,
  /// only the single highest-scoring bird is shown as the prediction —
  /// and only when it reaches [fallbackMinScore]. Below that, no bird is
  /// shown and the screen reports that no confident bird was detected.
  final double threshold;

  /// Minimum score for the fallback prediction when no bird exceeds
  /// [threshold]. If even the best bird scores below this, nothing shows.
  final double fallbackMinScore;

  @override
  Widget build(BuildContext context) {
    final sorted = [...detections]..sort((a, b) => b.score.compareTo(a.score));
    final confident = sorted.where((d) => d.score > threshold).toList();
    // Fallback: nothing above the threshold — show just the best guess,
    // unless even that is below the minimum, in which case show nothing.
    final shown = confident.isNotEmpty
        ? confident
        : (sorted.isNotEmpty && sorted.first.score >= fallbackMinScore
              ? sorted.take(1).toList()
              : <Detection>[]);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _Header(
              count: shown.length,
              canPop: onBack != null || Navigator.canPop(context),
              onBack: onBack,
            ),
          ),
          if (shown.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: _Soundscape(detections: shown, total: duration),
              ),
            )
          else
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(child: _NoBirds()),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, i) => _BirdCard(
                detection: shown[i],
                info: infoFor(shown[i].name, catalog),
                onPlayClip: onPlayClip,
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BirdDetailScreen(
                      info: infoFor(shown[i].name, catalog),
                      detection: shown[i],
                      onPlayClip: onPlayClip,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

class _NoBirds extends StatelessWidget {
  const _NoBirds();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BirdVoiceColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        children: [
          Icon(Icons.search_off_rounded, color: BirdVoiceColors.muted),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No confident bird detected',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.count, required this.canPop, this.onBack});
  final int count;
  final bool canPop;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      height: 170 + top,
      color: BirdVoiceColors.forest,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: HillsPainter())),
          const Positioned(
            top: -2,
            right: -6,
            child: LeafBranch(width: 120, flip: true),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(24, top + 20, 24, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (canPop)
                  IconButton(
                    tooltip: 'Back',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Color(0xFFFFF8E6),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pakshi',
                        style: serif(
                          36,
                          color: const Color(0xFFFFF8E6),
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        count == 0
                            ? 'Nothing clear in this recording'
                            : count == 1
                            ? '1 bird heard in your recording'
                            : '$count birds heard in your recording',
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFFDBE8D8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Soundscape extends StatelessWidget {
  const _Soundscape({required this.detections, required this.total});
  final List<Detection> detections;
  final Duration total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BirdVoiceColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Soundscape',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              Text(
                formatDuration(total),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: BirdVoiceColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SoundscapeTimeline(detections: detections, total: total),
        ],
      ),
    );
  }
}

class _BirdCard extends StatelessWidget {
  const _BirdCard({
    required this.detection,
    required this.info,
    required this.onOpen,
    this.onPlayClip,
  });
  final Detection detection;
  final BirdInfo info;
  final VoidCallback onOpen;
  final PlayClip? onPlayClip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BirdVoiceColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onOpen,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: 'bird-${detection.name}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 104,
                      height: 112,
                      child: BirdPhoto(asset: info.photoAsset),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(detection.name, style: serif(18, height: 1.2)),
                      const SizedBox(height: 4),
                      if (info.scientific.isNotEmpty)
                        Text(
                          info.scientific,
                          style: const TextStyle(
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            color: BirdVoiceColors.muted,
                          ),
                        ),
                      if (info.pakshiLabel != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'पक्षी: ${info.pakshiLabel}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: BirdVoiceColors.forestLight,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        info.short,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 6),
                      ScoreBadge(percent: detection.percent),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _ClipGrid(detection: detection, onPlayClip: onPlayClip),
        ],
      ),
    );
  }
}

/// Clip chips: a single chip sits left-aligned; several clips form the
/// two-column grid shown in the mock-up.
class _ClipGrid extends StatelessWidget {
  const _ClipGrid({required this.detection, this.onPlayClip});
  final Detection detection;
  final PlayClip? onPlayClip;

  ClipChip _chip(ClipRange c) => ClipChip(
    clip: c,
    onTap: onPlayClip == null ? null : () => onPlayClip!(detection, c),
  );

  @override
  Widget build(BuildContext context) {
    final clips = detection.clips;
    if (clips.isEmpty) return const SizedBox.shrink();
    if (clips.length == 1) {
      return Align(alignment: Alignment.centerLeft, child: _chip(clips.single));
    }
    return Column(
      children: [
        for (var i = 0; i < clips.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ClipChip(
                  clip: clips[i],
                  expand: true,
                  onTap: onPlayClip == null
                      ? null
                      : () => onPlayClip!(detection, clips[i]),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: i + 1 < clips.length
                    ? ClipChip(
                        clip: clips[i + 1],
                        expand: true,
                        onTap: onPlayClip == null
                            ? null
                            : () => onPlayClip!(detection, clips[i + 1]),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
