import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import 'bird_catalog.dart';
import 'bird_detail_screen.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets/common.dart';

typedef PlayClip = void Function(Detection bird, ClipRange clip);

/// Detected birds for one recording.
/// [onPlayClip] should seek/play your audio player to the clip range.
/// [onPlayFullRecording] should play (or resume) the whole recording from
/// the start; it is shown as a play/pause button at the top of the screen,
/// above the per-bird clip chips (which only play where each bird was
/// heard). [onPauseFullRecording] pauses it, and [fullRecordingProgress]
/// reports the live position so the button shows elapsed/total time.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.detections,
    required this.duration,
    this.onPlayClip,
    this.onPlayFullRecording,
    this.onPauseFullRecording,
    this.fullRecordingProgress,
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

  /// Plays the full recording from 0 to [duration] (or resumes it when
  /// paused). Unlike [onPlayClip], which only plays the moment a bird was
  /// heard, this plays everything. Hidden when null (e.g. previews/tests
  /// with no audio to play).
  final VoidCallback? onPlayFullRecording;

  /// Pauses full-recording playback. Tapping the button while it is
  /// playing calls this instead of [onPlayFullRecording].
  final VoidCallback? onPauseFullRecording;

  /// Live full-recording position/status for the play/pause button's icon
  /// and elapsed/total time. When null the button just fires
  /// [onPlayFullRecording] on every tap and always shows the full range.
  final ValueListenable<PlaybackProgress>? fullRecordingProgress;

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
          // Full-recording playback sits on top, above the soundscape and
          // the per-bird clips, so the whole recording is always reachable
          // even when no bird was confidently detected.
          if (onPlayFullRecording != null && duration > Duration.zero)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: fullRecordingProgress == null
                    ? _PlayFullRecordingButton(
                        duration: duration,
                        progress: PlaybackProgress.stopped,
                        onPlay: onPlayFullRecording,
                        onPause: onPauseFullRecording,
                      )
                    : ValueListenableBuilder<PlaybackProgress>(
                        valueListenable: fullRecordingProgress!,
                        builder: (context, progress, _) =>
                            _PlayFullRecordingButton(
                              duration: duration,
                              progress: progress,
                              onPlay: onPlayFullRecording,
                              onPause: onPauseFullRecording,
                            ),
                      ),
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

/// Play/pause button for the full recording at the top of the results:
/// plays the recording from the start, unlike the per-bird [ClipChip]s
/// below it, which only play where that bird was heard. While playing the
/// icon becomes a pause button and the time counts up from the start
/// towards the total; tapping again pauses (and tapping once more
/// resumes where it left off).
class _PlayFullRecordingButton extends StatelessWidget {
  const _PlayFullRecordingButton({
    required this.duration,
    required this.progress,
    required this.onPlay,
    this.onPause,
  });
  final Duration duration;
  final PlaybackProgress progress;
  final VoidCallback? onPlay;
  final VoidCallback? onPause;

  @override
  Widget build(BuildContext context) {
    final isPlaying = progress.isPlaying;
    final position = progress.position < Duration.zero
        ? Duration.zero
        : (progress.position > duration ? duration : progress.position);
    // Stopped shows the whole range; once started it shows how far
    // through the recording playback actually is (e.g. 0:05 / 0:30).
    final timeLabel = progress.status == PlaybackStatus.stopped
        ? ClipRange(Duration.zero, duration).label
        : '${formatDuration(position)} / ${formatDuration(duration)}';
    final title = isPlaying
        ? 'Pause recording'
        : progress.isPaused
        ? 'Resume recording'
        : 'Play full recording';
    final fraction = duration.inMilliseconds <= 0
        ? 0.0
        : position.inMilliseconds / duration.inMilliseconds;
    return Semantics(
      button: true,
      label: '$title, $timeLabel',
      child: Material(
        color: BirdVoiceColors.forest,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // While playing the tap pauses; otherwise it plays/resumes.
          // Callers without a pause callback keep the old behaviour of
          // firing onPlay on every tap.
          onTap: isPlaying && onPause != null ? onPause : onPlay,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: BirdVoiceColors.gold,
                    ),
                    child: Icon(
                      isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 24,
                      color: BirdVoiceColors.forest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFFF8E6),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeLabel,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFFDBE8D8),
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: fraction,
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(99),
                          backgroundColor: const Color(0x33FFF8E6),
                          valueColor: const AlwaysStoppedAnimation(
                            BirdVoiceColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
