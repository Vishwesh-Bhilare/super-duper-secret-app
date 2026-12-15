import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// Pakshi (पक्षी — "bird" in Marathi/Hindi) names: common name ->
/// (name in Devanagari, Roman transliteration for search).
///
/// Only the well-known local names are listed here; species missing from
/// this map simply show no Pakshi name. Add an entry to extend coverage.
const Map<String, (String, String)> pakshiBirdNames = {
  'House Sparrow': ('चिमणी', 'chimani'),
  'House Crow': ('कावळा', 'kavala'),
  'Large-billed Crow': ('डोंगर कावळा', 'dongar kavala'),
  'Rock Dove': ('पारवा (कबूतर)', 'parva kabutar'),
  'Spotted Dove': ('ठिपकेदार होला', 'thipkedar hola'),
  'Common Myna': ('मैना', 'maina'),
  'Rose-ringed Parakeet': ('पोपट', 'popat'),
  'Indian Peafowl': ('मोर', 'mor'),
  'Asian Koel': ('कोकिळा', 'kokila'),
  'Greater Coucal': ('भारद्वाज', 'bharadvaj'),
  'Common Tailorbird': ('शिंपी पक्षी', 'shimpi pakshi'),
  'Indian Robin': ('दयाळ', 'dayal'),
  'Black Drongo': ('काळा कोतवाल', 'kala kotwal'),
  'Ashy Drongo': ('राखाडी कोतवाल', 'rakhadi kotwal'),
  'White-throated Kingfisher': ('खंड्या', 'khandya'),
  'Common Kingfisher': ('छोटा खंड्या', 'chhota khandya'),
  'Purple Sunbird': ('जांभळा सूर्यपक्षी', 'jambhala suryapakshi'),
  'Indian Roller': ('नीलपंख', 'nilpankh'),
  'Indian Pond Heron': ('वक', 'vak'),
  'Little Egret': ('लहान बगळा', 'lahan bagla'),
  'Barn Swallow': ('पाकोळी', 'pakoli'),
  'Spotted Owlet': ('ठिपकेदार घुबड', 'thipkedar ghubad'),
  'Shikra': ('शिकरा', 'shikra'),
  'Jungle Babbler': ('सातभाई', 'satbhai'),
  'Indian Nightjar': ('रातवा', 'ratva'),
  'Coppersmith Barbet': ('तांबट', 'tambat'),
};

/// Hand-written profiles for the species shown in the design mock-up.
/// These override the (longer, truncated) Wikipedia extracts loaded from
/// assets/birds/info.json for the same species.
const Map<String, BirdInfo> sampleBirdCatalog = {
  'Rose-ringed Parakeet': BirdInfo(
    common: 'Rose-ringed Parakeet',
    slug: 'Rose-ringed_Parakeet',
    scientific: 'Psittacula krameri',
    short: 'Long-tailed green parrot with a shrill screech.',
    about:
        'A slim, bright green parrot with a long tail. Males have a dark neck ring with a rosy tint. '
        'It travels in noisy flocks and nests in tree holes and old buildings.',
    size: 'About 40 cm',
    status: 'Least Concern',
    habitat: 'Towns, farms, woodland',
    diet: 'Fruit, seeds, grain',
    photoAsset: 'assets/birds/Rose-ringed_Parakeet.jpg',
    localName: 'पोपट',
    localNameRoman: 'popat',
  ),
  'Yellow-billed Babbler': BirdInfo(
    common: 'Yellow-billed Babbler',
    slug: 'Yellow-billed_Babbler',
    scientific: 'Argya affinis',
    short: 'Chatty brown bird that moves in small flocks.',
    about:
        'A sociable brown babbler with a pale yellow bill. Groups hop along the ground and through '
        'bushes together, calling to each other all the time.',
    size: 'About 25 cm',
    status: 'Least Concern',
    habitat: 'Scrub, gardens, dry forest',
    diet: 'Insects, seeds, berries',
    photoAsset: 'assets/birds/Yellow-billed_Babbler.jpg',
  ),
  'White-throated Kingfisher': BirdInfo(
    common: 'White-throated Kingfisher',
    slug: 'White-throated_Kingfisher',
    scientific: 'Halcyon smyrnensis',
    short: 'Bright blue back, red bill, rattling laugh.',
    about:
        'A bright blue-backed kingfisher with a chocolate head, white bib and heavy red bill. '
        'It is often seen far from water, watching for prey from wires and branches.',
    size: 'About 28 cm',
    status: 'Least Concern',
    habitat: 'Farms, gardens, wetlands',
    diet: 'Insects, frogs, lizards, fish',
    photoAsset: 'assets/birds/White-throated_Kingfisher.jpg',
    localName: 'खंड्या',
    localNameRoman: 'khandya',
  ),
  'Greater Coucal': BirdInfo(
    common: 'Greater Coucal',
    slug: 'Greater_Coucal',
    scientific: 'Centropus sinensis',
    short: 'Black bird with chestnut wings and a deep call.',
    about:
        'A large, black and chestnut member of the cuckoo family. It walks through thick '
        'undergrowth and gives a deep, booming "coop-coop-coop" call.',
    size: 'About 48 cm',
    status: 'Least Concern',
    habitat: 'Scrub, thickets, gardens',
    diet: 'Insects, snails, small reptiles',
    photoAsset: 'assets/birds/Greater_Coucal.jpg',
    localName: 'भारद्वाज',
    localNameRoman: 'bharadvaj',
  ),
  'Rock Dove': BirdInfo(
    common: 'Rock Dove',
    slug: 'Rock_Dove',
    scientific: 'Columba livia',
    short: 'Common grey pigeon of towns and cliffs.',
    about: 'The wild ancestor of city pigeons, grey with two dark wing bars and a glossy neck.',
    size: 'About 32 cm',
    status: 'Least Concern',
    habitat: 'Cliffs, towns, farms',
    diet: 'Seeds, grain',
    photoAsset: 'assets/birds/Rock_Dove.jpg',
    localName: 'पारवा (कबूतर)',
    localNameRoman: 'parva kabutar',
  ),
};

/// Derives the one-line card description from a Wikipedia extract:
/// first sentence, truncated at a word boundary if needed.
String shortFromExtract(String extract) {
  final flat = extract.replaceAll(RegExp(r'\s+'), ' ').trim();
  final end = flat.indexOf(RegExp(r'[.!?]\s'));
  final sentence = end < 0 ? flat : flat.substring(0, end + 1);
  const maxLen = 95;
  if (sentence.length <= maxLen) return sentence;
  final cut = sentence.lastIndexOf(' ', maxLen);
  return '${sentence.substring(0, cut > 0 ? cut : maxLen).trim()}…';
}

/// Loads the real field guide from assets/birds/{species,info}.json
/// (written by tools/download_bird_images.py / fetch_bird_info.py), keyed by
/// common name. Each entry is also registered under its head-data name
/// (slug with "_" -> " "), which differs for e.g. "Tickells Blue Flycatcher"
/// vs the proper "Tickell's Blue Flycatcher".
Future<Map<String, BirdInfo>> loadBirdCatalog() async {
  Map<String, dynamic> species = {};
  Map<String, dynamic> info = {};
  try {
    species = jsonDecode(
      await rootBundle.loadString('assets/birds/species.json'),
    ) as Map<String, dynamic>;
  } catch (_) {
    // Catalogue metadata is optional: cards fall back to placeholders.
  }
  try {
    info = jsonDecode(
      await rootBundle.loadString('assets/birds/info.json'),
    ) as Map<String, dynamic>;
  } catch (_) {
    // Descriptions are optional at runtime.
  }
  final catalog = <String, BirdInfo>{};
  species.forEach((slug, raw) {
    final meta = raw as Map<String, dynamic>;
    final common = (meta['common'] as String?) ?? slug.replaceAll('_', ' ');
    final file = meta['file'] as String?;
    final extract =
        (info[slug] as Map<String, dynamic>?)?['extract'] as String?;
    final curated = sampleBirdCatalog[common];
    final pakshiName = pakshiBirdNames[common];
    final bird = BirdInfo(
      common: common,
      slug: slug,
      scientific: curated?.scientific ?? (meta['scientific'] as String?) ?? '',
      short:
          curated?.short ??
          (extract == null || extract.isEmpty
              ? 'Details coming soon.'
              : shortFromExtract(extract)),
      about:
          curated?.about ??
          (extract?.trim().isNotEmpty == true ? extract!.trim() : ''),
      photoAsset: file == null ? curated?.photoAsset : 'assets/birds/$file',
      sourceUrl: (info[slug] as Map<String, dynamic>?)?['url'] as String?,
      size: curated?.size,
      status: curated?.status,
      habitat: curated?.habitat,
      diet: curated?.diet,
      localName: pakshiName?.$1 ?? curated?.localName,
      localNameRoman: pakshiName?.$2 ?? curated?.localNameRoman,
    );
    catalog[common] = bird;
    catalog[slug.replaceAll('_', ' ')] = bird;
  });
  // Keep the hand-written sample profiles if the JSON assets are missing.
  for (final entry in sampleBirdCatalog.entries) {
    catalog.putIfAbsent(entry.key, () => entry.value);
  }
  return catalog;
}

BirdInfo infoFor(
  String name, [
  Map<String, BirdInfo> catalog = sampleBirdCatalog,
]) =>
    catalog[name] ??
    sampleBirdCatalog[name] ??
    BirdInfo(
      common: name,
      scientific: '',
      short: 'Details coming soon.',
      about: 'We do not have a profile for this species yet.',
    );
