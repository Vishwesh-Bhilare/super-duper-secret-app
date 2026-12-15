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

  testWidgets(
    'play full recording sits on top and tap fires onPlayFullRecording',
    (tester) async {
      var playedFull = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(
            detections: [detection],
            duration: const Duration(seconds: 30),
            catalog: sampleBirdCatalog,
            onPlayClip: (_, _) {},
            onPlayFullRecording: () => playedFull++,
          ),
        ),
      );

      expect(find.text('Play full recording'), findsOneWidget);
      // The whole recording, not just the 0:03–0:06 bird clip.
      expect(find.text('0:00–0:30'), findsOneWidget);
      // On top: above the soundscape and the per-bird clip chips.
      expect(
        tester.getTopLeft(find.text('Play full recording')).dy,
        lessThan(tester.getTopLeft(find.text('Soundscape')).dy),
      );

      await tester.tap(find.text('Play full recording'));
      await tester.pump();

      expect(playedFull, 1);
    },
  );

  testWidgets('full recording button pauses while playing and time counts up', (
    tester,
  ) async {
    final progress = ValueNotifier<PlaybackProgress>(PlaybackProgress.stopped);
    addTearDown(progress.dispose);
    var plays = 0;
    var pauses = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ResultsScreen(
          detections: [detection],
          duration: const Duration(seconds: 30),
          catalog: sampleBirdCatalog,
          onPlayFullRecording: () => plays++,
          onPauseFullRecording: () => pauses++,
          fullRecordingProgress: progress,
        ),
      ),
    );

    expect(find.text('Play full recording'), findsOneWidget);
    expect(find.text('0:00–0:30'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsNothing);

    // The player reports it is playing, 5 seconds in.
    progress.value = const PlaybackProgress(
      PlaybackStatus.playing,
      Duration(seconds: 5),
    );
    await tester.pump();

    expect(find.text('Pause recording'), findsOneWidget);
    expect(find.text('Play full recording'), findsNothing);
    expect(find.text('0:05 / 0:30'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await tester.tap(find.text('Pause recording'));
    await tester.pump();
    expect(pauses, 1);
    expect(plays, 0);

    // Paused: the button offers to resume from the same position.
    progress.value = const PlaybackProgress(
      PlaybackStatus.paused,
      Duration(seconds: 5),
    );
    await tester.pump();

    expect(find.text('Resume recording'), findsOneWidget);
    expect(find.text('0:05 / 0:30'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsNothing);

    await tester.tap(find.text('Resume recording'));
    await tester.pump();
    expect(plays, 1);
    expect(pauses, 1);
  });

  testWidgets('play full recording shows even when no bird was detected', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResultsScreen(
          detections: const [],
          duration: const Duration(seconds: 30),
          catalog: sampleBirdCatalog,
          onPlayFullRecording: () {},
        ),
      ),
    );

    expect(find.text('No confident bird detected'), findsOneWidget);
    expect(find.text('Play full recording'), findsOneWidget);
  });

  testWidgets('play full recording is hidden without a callback', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResultsScreen(
          detections: [detection],
          duration: const Duration(seconds: 30),
          catalog: sampleBirdCatalog,
        ),
      ),
    );

    expect(find.text('Play full recording'), findsNothing);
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
