String formatDuration(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

class ClipRange {
  const ClipRange(this.start, this.end);

  /// Convenience: ClipRange.secs(135, 138) is 2:15-2:18.
  ClipRange.secs(int start, int end)
    : start = Duration(seconds: start),
      end = Duration(seconds: end);

  final Duration start;
  final Duration end;

  String get label => '${formatDuration(start)}–${formatDuration(end)}';
}

enum PlaybackStatus { stopped, playing, paused }

/// Live state of full-recording playback, as reported by whoever owns the
/// audio player: whether it is playing/paused and how far through it is.
/// The results screen's play/pause button listens to this so its icon and
/// elapsed/total time track the actual audio instead of staying at 0:00.
class PlaybackProgress {
  const PlaybackProgress(this.status, this.position);

  static const stopped = PlaybackProgress(
    PlaybackStatus.stopped,
    Duration.zero,
  );

  final PlaybackStatus status;
  final Duration position;

  bool get isPlaying => status == PlaybackStatus.playing;
  bool get isPaused => status == PlaybackStatus.paused;

  @override
  bool operator ==(Object other) =>
      other is PlaybackProgress &&
      other.status == status &&
      other.position == position;

  @override
  int get hashCode => Object.hash(status, position);
}

/// One species found in a recording. Mapped from the on-device model output.
class Detection {
  const Detection({
    required this.name,
    required this.score,
    required this.clips,
  });

  /// Common name, e.g. "Rose-ringed Parakeet".
  final String name;

  /// Final (fused) score from 0 to 1.
  final double score;
  final List<ClipRange> clips;

  int get percent => (score * 100).round();
}

/// Catalogue entry for one species. The optional fact fields are only set
/// for the handful of hand-written profiles; species loaded from
/// assets/birds/*.json leave them null and the detail screen hides them.
class BirdInfo {
  const BirdInfo({
    required this.common,
    required this.scientific,
    required this.short,
    required this.about,
    this.slug,
    this.photoAsset,
    this.sourceUrl,
    this.size,
    this.status,
    this.habitat,
    this.diet,
    this.localName,
    this.localNameRoman,
  });

  /// Common name, e.g. "Rose-ringed Parakeet" (also the catalogue key).
  final String common;

  /// Head-data slug, e.g. "Rose-ringed_Parakeet", when known.
  final String? slug;

  final String scientific;

  /// One-line description shown on result cards.
  final String short;

  /// Full description shown on the detail screen.
  final String about;

  /// e.g. assets/birds/Rose-ringed_Parakeet.jpg
  final String? photoAsset;

  /// Wikipedia article the description came from, when applicable.
  final String? sourceUrl;

  final String? size;
  final String? status;
  final String? habitat;
  final String? diet;

  /// Pakshi (पक्षी) name in Marathi/Hindi script, e.g. चिमणी for House
  /// Sparrow. Null for species without a curated local name yet.
  final String? localName;

  /// Roman transliteration of [localName] for search, e.g. "chimani".
  final String? localNameRoman;

  bool get hasPakshiName => localName != null && localName!.isNotEmpty;

  /// "चिमणी · chimani" when a Pakshi name is known, otherwise null.
  String? get pakshiLabel {
    if (!hasPakshiName) return null;
    final roman = localNameRoman?.trim() ?? '';
    return roman.isEmpty ? localName : '$localName · $roman';
  }
}
