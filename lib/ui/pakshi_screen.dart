import 'package:flutter/material.dart';

import 'bird_detail_screen.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets/common.dart';

/// Pakshi (पक्षी) — the bird field guide.
///
/// Lists every species the classifier supports, searchable by English
/// name, scientific name, or Pakshi (Marathi/Hindi) name in Devanagari
/// or Roman script (e.g. "chimani", "खंड्या", "popat").
class PakshiScreen extends StatefulWidget {
  const PakshiScreen({super.key, required this.catalog});

  /// Catalogue keyed by common name (may also contain slug-name aliases,
  /// which are de-duplicated here).
  final Map<String, BirdInfo> catalog;

  @override
  State<PakshiScreen> createState() => _PakshiScreenState();
}

class _PakshiScreenState extends State<PakshiScreen> {
  String _query = '';

  List<BirdInfo> get _allBirds {
    final bySlug = <String, BirdInfo>{};
    for (final bird in widget.catalog.values) {
      bySlug[bird.slug ?? bird.common] = bird;
    }
    return bySlug.values.toList()..sort((a, b) => a.common.compareTo(b.common));
  }

  bool _matches(BirdInfo bird) {
    if (_query.isEmpty) return true;
    final haystacks = [
      bird.common,
      bird.scientific,
      bird.slug ?? '',
      bird.localName ?? '',
      bird.localNameRoman ?? '',
    ];
    return haystacks.any((h) => h.toLowerCase().contains(_query));
  }

  @override
  Widget build(BuildContext context) {
    final birds = _allBirds.where(_matches).toList();
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          Container(
            color: BirdVoiceColors.forest,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: HillsPainter()),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, top + 12, 24, 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Color(0xFFFFF8E6),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pakshi',
                              style: serif(
                                34,
                                color: const Color(0xFFFFF8E6),
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'पक्षी · ${_allBirds.length} birds',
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
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search Pakshi — chimani, खंड्या, sparrow…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: BirdVoiceColors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: BirdVoiceColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: BirdVoiceColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(
                        color: BirdVoiceColors.forestLight,
                        width: 1.5,
                      ),
                    ),
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                ),
                const SizedBox(height: 16),
                if (birds.isEmpty)
                  _EmptyPakshi(query: _query)
                else
                  for (final bird in birds)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: BirdVoiceColors.card,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BirdDetailScreen(info: bird),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(13),
                                  child: SizedBox(
                                    width: 52,
                                    height: 52,
                                    child: BirdPhoto(asset: bird.photoAsset),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bird.common,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: BirdVoiceColors.ink,
                                        ),
                                      ),
                                      if (bird.pakshiLabel != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'पक्षी: ${bird.pakshiLabel}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: BirdVoiceColors.forestLight,
                                          ),
                                        ),
                                      ],
                                      if (bird.scientific.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          bird.scientific,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontStyle: FontStyle.italic,
                                            color: BirdVoiceColors.muted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: BirdVoiceColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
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

class _EmptyPakshi extends StatelessWidget {
  const _EmptyPakshi({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BirdVoiceColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_off_rounded, color: BirdVoiceColors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              query.isEmpty
                  ? 'No pakshi in the field guide yet.'
                  : 'No pakshi found for “$query”.',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
