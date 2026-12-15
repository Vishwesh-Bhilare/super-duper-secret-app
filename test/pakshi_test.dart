import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bird_voice/ui/bird_catalog.dart';
import 'package:bird_voice/ui/home_screen.dart';
import 'package:bird_voice/ui/models.dart';
import 'package:bird_voice/ui/pakshi_screen.dart';

const _catalog = {
  'House Sparrow': BirdInfo(
    common: 'House Sparrow',
    scientific: 'Passer domesticus',
    short: 'Small brown sparrow of towns.',
    about: 'About house sparrows.',
    localName: 'चिमणी',
    localNameRoman: 'chimani',
  ),
  'Rose-ringed Parakeet': BirdInfo(
    common: 'Rose-ringed Parakeet',
    scientific: 'Psittacula krameri',
    short: 'Long-tailed green parrot.',
    about: 'About parakeets.',
    localName: 'पोपट',
    localNameRoman: 'popat',
  ),
};

void main() {
  test('pakshiLabel joins Devanagari and Roman names', () {
    const bird = BirdInfo(
      common: 'House Sparrow',
      scientific: 'Passer domesticus',
      short: '',
      about: '',
      localName: 'चिमणी',
      localNameRoman: 'chimani',
    );
    expect(bird.pakshiLabel, 'चिमणी · chimani');
    expect(bird.hasPakshiName, isTrue);

    const unnamed = BirdInfo(
      common: 'Ashy Drongo',
      scientific: 'Dicrurus leucophaeus',
      short: '',
      about: '',
    );
    expect(unnamed.pakshiLabel, isNull);
    expect(unnamed.hasPakshiName, isFalse);
  });

  test('curated Pakshi names cover common birds', () {
    expect(pakshiBirdNames['House Sparrow'], ('चिमणी', 'chimani'));
    expect(
      sampleBirdCatalog['Rose-ringed Parakeet']!.pakshiLabel,
      'पोपट · popat',
    );
  });

  testWidgets('Pakshi screen shows birds with their Pakshi names', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PakshiScreen(catalog: _catalog)),
    );

    expect(find.text('Pakshi'), findsOneWidget);
    expect(find.text('House Sparrow'), findsOneWidget);
    expect(find.text('पक्षी: चिमणी · chimani'), findsOneWidget);
    expect(find.text('पक्षी: पोपट · popat'), findsOneWidget);
  });

  testWidgets('Pakshi search matches Roman and Devanagari names', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PakshiScreen(catalog: _catalog)),
    );

    await tester.enterText(find.byType(TextField), 'chimani');
    await tester.pump();
    expect(find.text('House Sparrow'), findsOneWidget);
    expect(find.text('Rose-ringed Parakeet'), findsNothing);

    await tester.enterText(find.byType(TextField), 'पोपट');
    await tester.pump();
    expect(find.text('House Sparrow'), findsNothing);
    expect(find.text('Rose-ringed Parakeet'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz-no-bird');
    await tester.pump();
    expect(find.textContaining('No pakshi found'), findsOneWidget);
  });

  testWidgets('home screen is titled Pakshi and links to the field guide', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(onRecord: () {}, onPickFile: () {}, onLibrary: () {}),
      ),
    );

    expect(find.text('Pakshi'), findsOneWidget);
    expect(find.text('Pakshi · पक्षी — browse birds'), findsOneWidget);
  });
}
