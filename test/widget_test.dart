import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bird_voice/ui/models.dart';
import 'package:bird_voice/ui/results_screen.dart';
import 'package:bird_voice/ui/widgets/common.dart';

void main() {
  testWidgets('score badge shows the percentage as a match pill', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ScoreBadge(percent: 85))),
    );
    expect(find.text('85% match'), findsOneWidget);
  });

  testWidgets('clip chip shows its range and fires on tap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ClipChip(
            clip: ClipRange.secs(135, 138),
            onTap: () => tapped = true,
          ),
        ),
      ),
    );
    expect(find.text('2:15–2:18'), findsOneWidget);
    await tester.tap(find.byType(ClipChip));
    expect(tapped, isTrue);
  });

  testWidgets('idle soundscape timeline renders its lanes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SoundscapeTimeline(
            detections: const [
              Detection(
                name: 'Rose-ringed Parakeet',
                score: 0.85,
                clips: [
                  ClipRange(Duration(seconds: 135), Duration(seconds: 138)),
                ],
              ),
            ],
            total: const Duration(minutes: 2, seconds: 57),
          ),
        ),
      ),
    );
    expect(find.byType(SoundscapeTimeline), findsOneWidget);
  });

  testWidgets('results screen hides birds scoring 50% or less', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultsScreen(
          detections: [
            Detection(
              name: 'Rose-ringed Parakeet',
              score: 0.85,
              clips: [
                ClipRange(Duration(seconds: 135), Duration(seconds: 138)),
              ],
            ),
            Detection(
              name: 'House Sparrow',
              score: 0.5,
              clips: [ClipRange(Duration(seconds: 9), Duration(seconds: 12))],
            ),
            Detection(
              name: 'Rock Dove',
              score: 0.29,
              clips: [ClipRange(Duration(seconds: 40), Duration(seconds: 43))],
            ),
          ],
          duration: Duration(minutes: 2, seconds: 57),
        ),
      ),
    );
    expect(find.text('Rose-ringed Parakeet'), findsOneWidget);
    expect(find.text('85% match'), findsOneWidget);
    expect(find.text('2:15–2:18'), findsOneWidget);
    expect(find.text('House Sparrow'), findsNothing);
    expect(find.text('Rock Dove'), findsNothing);
  });

  testWidgets('results screen shows only the best bird when none exceed 50%', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultsScreen(
          detections: [
            Detection(
              name: 'House Sparrow',
              score: 0.18,
              clips: [ClipRange(Duration(seconds: 9), Duration(seconds: 12))],
            ),
            Detection(
              name: 'Rock Dove',
              score: 0.29,
              clips: [ClipRange(Duration(seconds: 40), Duration(seconds: 43))],
            ),
          ],
          duration: Duration(minutes: 2, seconds: 57),
        ),
      ),
    );
    expect(find.text('1 bird heard in your recording'), findsOneWidget);
    expect(find.text('Rock Dove'), findsOneWidget);
    expect(find.text('29% match'), findsOneWidget);
    expect(find.text('0:40–0:43'), findsOneWidget);
    expect(find.text('House Sparrow'), findsNothing);
    expect(find.text('18% match'), findsNothing);
  });

  testWidgets('results screen shows no bird when all score below 25%', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultsScreen(
          detections: [
            Detection(
              name: 'House Sparrow',
              score: 0.18,
              clips: [ClipRange(Duration(seconds: 9), Duration(seconds: 12))],
            ),
            Detection(
              name: 'Rock Dove',
              score: 0.24,
              clips: [ClipRange(Duration(seconds: 40), Duration(seconds: 43))],
            ),
          ],
          duration: Duration(minutes: 2, seconds: 57),
        ),
      ),
    );
    expect(find.text('No confident bird detected'), findsOneWidget);
    expect(find.text('Nothing clear in this recording'), findsOneWidget);
    expect(find.text('Rock Dove'), findsNothing);
    expect(find.text('House Sparrow'), findsNothing);
    expect(find.text('24% match'), findsNothing);
  });

  testWidgets('results screen shows best bird at exactly 25%', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultsScreen(
          detections: [
            Detection(
              name: 'House Sparrow',
              score: 0.18,
              clips: [ClipRange(Duration(seconds: 9), Duration(seconds: 12))],
            ),
            Detection(
              name: 'Rock Dove',
              score: 0.25,
              clips: [ClipRange(Duration(seconds: 40), Duration(seconds: 43))],
            ),
          ],
          duration: Duration(minutes: 2, seconds: 57),
        ),
      ),
    );
    expect(find.text('1 bird heard in your recording'), findsOneWidget);
    expect(find.text('Rock Dove'), findsOneWidget);
    expect(find.text('25% match'), findsOneWidget);
    expect(find.text('House Sparrow'), findsNothing);
    expect(find.text('No confident bird detected'), findsNothing);
  });
}
