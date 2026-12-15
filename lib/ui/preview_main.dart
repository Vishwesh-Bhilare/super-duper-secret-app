// Run the new UI on its own with sample data (does not touch your main.dart):
//   flutter run -t lib/ui/preview_main.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'bird_catalog.dart';
import 'home_screen.dart';
import 'models.dart';
import 'pakshi_screen.dart';
import 'results_screen.dart';
import 'theme.dart';

void main() => runApp(const _Preview());

final _sample = [
  Detection(
    name: 'Rose-ringed Parakeet',
    score: 0.85,
    clips: [ClipRange.secs(135, 138)],
  ),
  Detection(
    name: 'Yellow-billed Babbler',
    score: 0.61,
    clips: [ClipRange.secs(111, 120)],
  ),
  Detection(
    name: 'White-throated Kingfisher',
    score: 0.58,
    clips: [
      ClipRange.secs(9, 12),
      ClipRange.secs(18, 63),
      ClipRange.secs(72, 75),
      ClipRange.secs(90, 114),
    ],
  ),
  Detection(
    name: 'Greater Coucal',
    score: 0.57,
    clips: [ClipRange.secs(156, 159)],
  ),
  Detection(name: 'Rock Dove', score: 0.29, clips: [ClipRange.secs(40, 43)]),
];

class _Preview extends StatelessWidget {
  const _Preview();

  // The preview has no real recording, so clip taps play a generated tone
  // at the clip's offset instead of doing nothing (previously no
  // onPlayClip was passed and every clip chip was dead).
  static final _player = AudioPlayer();
  static String? _tonePath;
  static final _fullProgress = ValueNotifier<PlaybackProgress>(
    PlaybackProgress.stopped,
  );
  static bool _fullPlayback = false;
  static bool _listening = false;
  static Duration _previewPosition = Duration.zero;

  static void _ensureListening() {
    if (_listening) return;
    _listening = true;
    _player.onPositionChanged.listen((pos) {
      _previewPosition = pos;
      if (!_fullPlayback) return;
      _fullProgress.value = PlaybackProgress(
        _fullProgress.value.isPaused
            ? PlaybackStatus.paused
            : PlaybackStatus.playing,
        pos,
      );
    });
    _player.onPlayerStateChanged.listen((state) {
      if (!_fullPlayback) return;
      switch (state) {
        case PlayerState.playing:
          _fullProgress.value = PlaybackProgress(
            PlaybackStatus.playing,
            _previewPosition,
          );
        case PlayerState.paused:
          _fullProgress.value = PlaybackProgress(
            PlaybackStatus.paused,
            _previewPosition,
          );
        case PlayerState.stopped:
        case PlayerState.completed:
        case PlayerState.disposed:
          _fullPlayback = false;
          _previewPosition = Duration.zero;
          _fullProgress.value = PlaybackProgress.stopped;
      }
    });
  }

  static Future<String> _tone() async {
    final cached = _tonePath;
    if (cached != null) return cached;
    final dir = await getTemporaryDirectory();
    await dir.create(recursive: true);
    const rate = 22050;
    const secs = 180; // covers every sample clip offset below
    final n = rate * secs;
    final data = ByteData(n * 2 + 44);
    void w32(int off, int v) => data.setUint32(off, v, Endian.little);
    void w16(int off, int v) => data.setUint16(off, v, Endian.little);
    data.setUint8(0, 0x52);
    data.setUint8(1, 0x49);
    data.setUint8(2, 0x46);
    data.setUint8(3, 0x46);
    w32(4, 36 + n * 2);
    data.setUint8(8, 0x57);
    data.setUint8(9, 0x41);
    data.setUint8(10, 0x56);
    data.setUint8(11, 0x45);
    data.setUint8(12, 0x66);
    data.setUint8(13, 0x6d);
    data.setUint8(14, 0x74);
    data.setUint8(15, 0x20);
    w32(16, 16);
    w16(20, 1);
    w16(22, 1);
    w32(24, rate);
    w32(28, rate * 2);
    w16(32, 2);
    w16(34, 16);
    data.setUint8(36, 0x64);
    data.setUint8(37, 0x61);
    data.setUint8(38, 0x74);
    data.setUint8(39, 0x61);
    w32(40, n * 2);
    for (var i = 0; i < n; i++) {
      final s = (8000 * math.sin(2 * math.pi * 440 * i / rate)).round();
      data.setInt16(44 + i * 2, s, Endian.little);
    }
    final f = File('${dir.path}/preview_tone.wav');
    await f.writeAsBytes(data.buffer.asUint8List());
    return _tonePath = f.path;
  }

  static Future<void> _playTone(Detection bird, ClipRange clip) async {
    _ensureListening();
    _fullPlayback = false;
    _previewPosition = Duration.zero;
    _fullProgress.value = PlaybackProgress.stopped;
    try {
      final path = await _tone();
      await _player.play(DeviceFileSource(path), position: clip.start);
    } catch (e) {
      debugPrint('Pakshi preview: clip playback failed: $e');
    }
  }

  static Future<void> _playFullTone() async {
    _ensureListening();
    try {
      if (_fullPlayback && _player.state == PlayerState.paused) {
        await _player.resume();
        _fullProgress.value = PlaybackProgress(
          PlaybackStatus.playing,
          _previewPosition,
        );
        return;
      }
      _fullPlayback = true;
      _previewPosition = Duration.zero;
      _fullProgress.value = PlaybackProgress(
        PlaybackStatus.playing,
        Duration.zero,
      );
      final path = await _tone();
      await _player.play(DeviceFileSource(path), position: Duration.zero);
    } catch (e) {
      _fullPlayback = false;
      _fullProgress.value = PlaybackProgress.stopped;
      debugPrint('Pakshi preview: full recording playback failed: $e');
    }
  }

  static Future<void> _pauseFullTone() async {
    if (!_fullPlayback || _player.state != PlayerState.playing) return;
    await _player.pause();
    _fullProgress.value = PlaybackProgress(
      PlaybackStatus.paused,
      _previewPosition,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pakshi',
      debugShowCheckedModeBanner: false,
      theme: birdVoiceTheme(),
      home: Builder(
        builder: (context) => HomeScreen(
          onRecord: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ResultsScreen(
                detections: _sample,
                duration: const Duration(minutes: 2, seconds: 57),
                catalog: sampleBirdCatalog,
                onPlayClip: _playTone,
                onPlayFullRecording: _playFullTone,
                onPauseFullRecording: _pauseFullTone,
                fullRecordingProgress: _fullProgress,
              ),
            ),
          ),
          onPickFile: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ResultsScreen(
                detections: _sample,
                duration: const Duration(minutes: 2, seconds: 57),
                catalog: sampleBirdCatalog,
                onPlayClip: _playTone,
                onPlayFullRecording: _playFullTone,
                onPauseFullRecording: _pauseFullTone,
                fullRecordingProgress: _fullProgress,
              ),
            ),
          ),
          onLibrary: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PakshiScreen(catalog: sampleBirdCatalog),
            ),
          ),
        ),
      ),
    );
  }
}
