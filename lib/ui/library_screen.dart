import 'package:flutter/material.dart';

import 'models.dart';
import 'pakshi_screen.dart';

/// Backwards-compatible name for the field guide. The screen itself is
/// now [PakshiScreen] — Pakshi (पक्षी), the birds.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key, required this.catalog});

  final Map<String, BirdInfo> catalog;

  @override
  Widget build(BuildContext context) => PakshiScreen(catalog: catalog);
}
