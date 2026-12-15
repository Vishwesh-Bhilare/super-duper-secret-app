# Pakshi

Record a bird, pick an audio file, and Pakshi identifies the birds
in it on-device (BirdNET embeddings + a trained head, see `lib/main.dart`).

## Pakshi · पक्षी — field guide

**Pakshi** (पक्षी, "bird" in Marathi/Hindi) is also the
searchable field guide to every species the classifier supports
(`lib/ui/pakshi_screen.dart`, opened from "Pakshi · पक्षी — browse birds"
on the home screen).

- Search by English name, scientific name, or Pakshi name — in
  Devanagari or Roman script (e.g. `chimani`, `खंड्या`, `popat`).
- Cards and detail pages show the Pakshi name where one is known, e.g.
  House Sparrow — पक्षी: चिमणी · chimani.
- Pakshi names live in `pakshiBirdNames` in `lib/ui/bird_catalog.dart`;
  add an entry there to cover more species.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
