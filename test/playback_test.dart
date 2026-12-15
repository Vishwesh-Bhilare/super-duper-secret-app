import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bird_voice/ui/bird_catalog.dart';
import 'package:bird_voice/ui/bird_detail_screen.dart';
import 'package:bird_voice/ui/models.dart';
import 'package:bird_voice/ui/results_screen.dart';

void main() {
  final detection = Detection(
    name: 'Rose-ringed Parakeet',
    score: 0.9,
    clips: [ClipRange.secs(3, 6)],
  );

  testWidgets('results clip chip tap fires onPlayClip with the clip', (
    tester,
  ) async {
    final played = <(String, ClipRange)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ResultsScreen(
          detections: [detection],
          duration: const Duration(seconds: 30),
          catalog: sampleBirdCatalog,
          onPlayClip: (bird, clip) => played.add((bird.name, clip)),
        ),
      ),
    );

    await tester.tap(find.text('0:03–0:06'));
    await tester.pump();

    expect(played, [(detection.name, detection.clips.single)]);
  });

  testWidgets('detail clip chip tap fires onPlayClip with the clip', (
    tester,
  ) async {
    final played = <(String, ClipRange)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: BirdDetailScreen(
          info: sampleBirdCatalog['Rose-ringed Parakeet']!,
          detection: detection,
          onPlayClip: (bird, clip) => played.add((bird.name, clip)),
        ),
      ),
    );

    // The chip sits below the fold of the detail ListView; scroll to it.
    await tester.ensureVisible(find.text('0:03–0:06'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('0:03–0:06'));
    await tester.pump();

    expect(played, [(detection.name, detection.clips.single)]);
  });
}
