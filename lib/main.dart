import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'ui/bird_catalog.dart';
import 'ui/home_screen.dart';
import 'ui/library_screen.dart';
import 'ui/models.dart';
import 'ui/results_screen.dart';
import 'ui/theme.dart';

const int kRate = 48000;
const int kChunk = 144000; // 3 s at 48 kHz
const int kMinChunk =
    72000; // 1.5 s, shorter tails are dropped (same as birdnetlib)
const int kEmbed = 1024;
const String kModelFile =
    'birdnet_emb_v1.tflite'; // bump if you re-export the model
const MethodChannel _decoder = MethodChannel('bird_voice/decoder');

void main() => runApp(const BirdVoiceApp());

// ---------------------------------------------------------------------------
// trained head + metadata (assets/head.json, assets/head.bin)
// ---------------------------------------------------------------------------

class HeadData {
  HeadData(
    this.names,
    this.labelIdx,
    this.nIn,
    this.nHidden,
    this.nOut,
    this.w1,
    this.b1,
    this.w2,
    this.b2,
    this.params,
  );
  final List<String> names;
  final List<int> labelIdx;
  final int nIn, nHidden, nOut;
  final Float32List w1, b1, w2, b2;
  final Map<String, dynamic> params;

  static Future<HeadData> load() async {
    final meta = jsonDecode(
      await rootBundle.loadString('assets/head.json'),
    ) as Map<String, dynamic>;
    final bd = await rootBundle.load('assets/head.bin');
    final f = Uint8List.fromList(
      bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes),
    ).buffer.asFloat32List();
    final nIn = meta['n_in'] as int;
    final nH = meta['n_hidden'] as int;
    final nO = meta['n_out'] as int;
    var o = 0;
    Float32List take(int n) {
      final r = f.sublist(o, o + n);
      o += n;
      return r;
    }

    return HeadData(
      (meta['names'] as List).cast<String>(),
      (meta['label_idx'] as List).cast<int>(),
      nIn,
      nH,
      nO,
      take(nIn * nH),
      take(nH),
      take(nH * nO),
      take(nO),
      meta['params'] as Map<String, dynamic>,
    );
  }
}

// ---------------------------------------------------------------------------
// audio loading -> mono float32 @ 48 kHz
// ---------------------------------------------------------------------------

class _Pcm {
  _Pcm(this.samples, this.channels, this.rate);
  final Float32List samples; // interleaved
  final int channels, rate;
}

_Pcm _parseWav(Uint8List b) {
  final bd = ByteData.sublistView(b);
  var pos = 12;
  int tag = 1, ch = 1, rate = kRate, bits = 16, dOff = -1, dLen = 0;
  while (pos + 8 <= b.length) {
    final id = String.fromCharCodes(b.sublist(pos, pos + 4));
    final size = bd.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ') {
      tag = bd.getUint16(body, Endian.little);
      ch = bd.getUint16(body + 2, Endian.little);
      rate = bd.getUint32(body + 4, Endian.little);
      bits = bd.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      dOff = body;
      dLen = (size == 0 || body + size > b.length) ? b.length - body : size;
      break;
    }
    pos = body + size + (size & 1);
  }
  if (dOff < 0) throw const FormatException('WAV has no data chunk');
  if (bits == 16) {
    final n = dLen ~/ 2;
    final s = Float32List(n);
    for (var i = 0; i < n; i++) {
      s[i] = bd.getInt16(dOff + 2 * i, Endian.little) / 32768.0;
    }
    return _Pcm(s, ch, rate);
  }
  if (bits == 32 && tag == 3) {
    final n = dLen ~/ 4;
    final s = Float32List(n);
    for (var i = 0; i < n; i++) {
      s[i] = bd.getFloat32(dOff + 4 * i, Endian.little);
    }
    return _Pcm(s, ch, rate);
  }
  throw FormatException('Unsupported WAV format ($bits-bit)');
}

Future<_Pcm> _decodeNative(String path) async {
  final r = await _decoder.invokeMapMethod<String, dynamic>('decode', {
    'path': path,
  });
  final pcm = r!['pcm'] as Uint8List;
  final bd = ByteData.sublistView(pcm);
  final n = pcm.length ~/ 2;
  final s = Float32List(n);
  for (var i = 0; i < n; i++) {
    s[i] = bd.getInt16(2 * i, Endian.little) / 32768.0;
  }
  return _Pcm(s, r['channels'] as int, r['rate'] as int);
}

Float32List _toMono48k(Float32List x, int ch, int rate) {
  final frames = x.length ~/ ch;
  final mono = Float32List(frames);
  if (ch == 1) {
    mono.setAll(0, x.sublist(0, frames));
  } else {
    for (var f = 0; f < frames; f++) {
      var sum = 0.0;
      for (var c = 0; c < ch; c++) {
        sum += x[f * ch + c];
      }
      mono[f] = sum / ch;
    }
  }
  if (rate == kRate) return mono;
  final outLen = (frames * kRate / rate).floor();
  final out = Float32List(outLen);
  final ratio = rate / kRate;
  for (var i = 0; i < outLen; i++) {
    final pos = i * ratio;
    final i0 = pos.floor();
    final frac = pos - i0;
    final i1 = math.min(i0 + 1, frames - 1);
    out[i] = (mono[i0] * (1 - frac) + mono[i1] * frac).toDouble();
  }
  return out;
}

Future<Float32List> _prep(Float32List x, int ch, int rate) =>
    Isolate.run(() => _toMono48k(x, ch, rate));

Future<Float32List> loadAudio48k(String path) async {
  final bytes = await File(path).readAsBytes();
  final isWav =
      bytes.length > 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WAVE';
  final pcm = isWav ? _parseWav(bytes) : await _decodeNative(path);
  return _prep(pcm.samples, pcm.channels, pcm.rate);
}

// ---------------------------------------------------------------------------
// analysis (runs in a background isolate)
// ---------------------------------------------------------------------------

double _sigmoid(double x) => 1.0 / (1.0 + math.exp(-x));

Map<String, dynamic> analyzeIsolate(Map<String, dynamic> a) {
  final audio = a['audio'] as Float32List;
  final nIn = a['nIn'] as int, nH = a['nHidden'] as int, nO = a['nOut'] as int;
  final names = (a['names'] as List).cast<String>();
  final labelIdx = (a['labelIdx'] as List).cast<int>();
  final w1 = a['w1'] as Float32List, b1 = a['b1'] as Float32List;
  final w2 = a['w2'] as Float32List, b2 = a['b2'] as Float32List;
  final wB = a['wBirdnet'] as double;
  final tHigh = a['tHigh'] as double, tLow = a['tLow'] as double;
  final gap = a['mergeGap'] as double;

  // 3 s chunks, zero-padded tail, tails < 1.5 s dropped
  final chunks = <Float32List>[];
  for (var i = 0; i < audio.length; i += kChunk) {
    final end = math.min(i + kChunk, audio.length);
    if (end - i < kMinChunk) break;
    final c = Float32List(kChunk);
    c.setRange(0, end - i, audio, i);
    chunks.add(c);
  }
  if (chunks.isEmpty) {
    return {
      'error': 'The audio is too short to analyse (need at least 3 seconds).',
    };
  }

  final interp = Interpreter.fromFile(
    File(a['modelPath'] as String),
    options: InterpreterOptions()..threads = 4,
  );
  final n = chunks.length;
  final fused = List.generate(n, (_) => Float64List(nO));
  final peakB = List<double>.filled(nO, 0.0); // best BirdNET score per species
  final peakH = List<double>.filled(nO, 0.0); // best head score per species

  for (var t = 0; t < n; t++) {
    interp.getInputTensor(0).data = chunks[t].buffer.asUint8List();
    interp.invoke();
    var o0 = Uint8List.fromList(interp.getOutputTensor(0).data).buffer
        .asFloat32List();
    var o1 = Uint8List.fromList(interp.getOutputTensor(1).data).buffer
        .asFloat32List();
    var logits = o0, emb = o1;
    if (o0.length == kEmbed && o1.length != kEmbed) {
      logits = o1;
      emb = o0;
    }

    // L2-normalise embedding
    var norm = 0.0;
    for (var i = 0; i < kEmbed; i++) {
      norm += emb[i] * emb[i];
    }
    norm = math.max(math.sqrt(norm), 1e-12);

    // hidden = relu(x @ W1 + b1)
    final h = Float64List(nH);
    for (var j = 0; j < nH; j++) {
      h[j] = b1[j];
    }
    for (var i = 0; i < nIn; i++) {
      final xi = emb[i] / norm;
      final base = i * nH;
      for (var j = 0; j < nH; j++) {
        h[j] += xi * w1[base + j];
      }
    }
    // out = h @ W2 + b2
    final o = Float64List(nO);
    for (var k = 0; k < nO; k++) {
      o[k] = b2[k];
    }
    for (var j = 0; j < nH; j++) {
      final hj = h[j] > 0 ? h[j] : 0.0;
      if (hj == 0) continue;
      final base = j * nO;
      for (var k = 0; k < nO; k++) {
        o[k] += hj * w2[base + k];
      }
    }
    for (var k = 0; k < nO; k++) {
      final ph = _sigmoid(o[k]);
      if (ph > peakH[k]) peakH[k] = ph;
      if (labelIdx[k] >= 0) {
        final lg = logits[labelIdx[k]].clamp(-15.0, 15.0).toDouble();
        final pb = _sigmoid(lg);
        if (pb > peakB[k]) peakB[k] = pb;
        fused[t][k] = wB * pb + (1 - wB) * ph;
      } else {
        fused[t][k] = ph;
      }
    }
  }
  interp.close();

  // hysteresis events
  final detected = <Map<String, dynamic>>[];
  final peak = List<double>.filled(nO, 0.0);
  for (var k = 0; k < nO; k++) {
    var mx = 0.0;
    for (var s = 0; s < n; s++) {
      if (fused[s][k] > mx) mx = fused[s][k];
    }
    peak[k] = mx;
    if (mx < tHigh) continue;
    final events = <Map<String, double>>[];
    for (var s = 0; s < n; s++) {
      final c = fused[s][k];
      if (c < tLow) continue;
      final start = s * 3.0, end = start + 3.0;
      if (events.isNotEmpty && start - events.last['end']! <= gap) {
        final e = events.last;
        e['end'] = end;
        e['conf'] = math.max(e['conf']!, c);
      } else {
        events.add({'start': start, 'end': end, 'conf': c});
      }
    }
    final kept = events.where((e) => e['conf']! >= tHigh).toList();
    if (kept.isNotEmpty) {
      detected.add({
        'species': names[k].replaceAll('_', ' '),
        'confidence': mx,
        'events': kept,
      });
    }
  }
  if (!detected.any((d) => (d['confidence'] as double) >= 0.5)) {
    var bestSpecies = 0;
    var bestScore = peak[0];
    for (var k = 1; k < nO; k++) {
      if (peak[k] > bestScore) {
        bestSpecies = k;
        bestScore = peak[k];
      }
    }
    var bestChunk = 0;
    for (var t = 1; t < n; t++) {
      if (fused[t][bestSpecies] > fused[bestChunk][bestSpecies]) {
        bestChunk = t;
      }
    }
    detected
      ..clear()
      ..add({
        'species': names[bestSpecies].replaceAll('_', ' '),
        'confidence': bestScore,
        'events': [
          {
            'start': bestChunk * 3.0,
            'end': (bestChunk + 1) * 3.0,
            'conf': bestScore,
          },
        ],
      });
  }
  detected.sort(
    (x, y) => (y['confidence'] as double).compareTo(x['confidence'] as double),
  );

  final order = List<int>.generate(nO, (i) => i)
    ..sort((x, y) => peak[y].compareTo(peak[x]));
  final top = order
      .take(5)
      .map(
        (k) => {
          'species': names[k].replaceAll('_', ' '),
          'confidence': peak[k],
          'birdnet': peakB[k],
          'head': peakH[k],
        },
      )
      .toList();

  return {
    'detected': detected,
    'top': top,
    'duration': n * 3.0,
    'noConfident': detected.isEmpty,
  };
}

Future<Map<String, dynamic>> runAnalysis(Map<String, dynamic> args) =>
    Isolate.run(() => analyzeIsolate(args));

// ---------------------------------------------------------------------------
// app shell: wires the lib/ui/ screens (home + results + detail + library)
// to recording, on-device analysis and clip playback
// ---------------------------------------------------------------------------

class BirdVoiceApp extends StatelessWidget {
  const BirdVoiceApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Pakshi',
    debugShowCheckedModeBanner: false,
    // Disable the overscroll indicator: with Material 3 on Android it is a
    // StretchingOverscrollIndicator, which elongates the whole UI when the
    // user drags down past the top of the list.
    scrollBehavior: const MaterialScrollBehavior().copyWith(overscroll: false),
    theme: birdVoiceTheme(),
    home: const BirdVoiceHomePage(),
  );
}

class BirdVoiceHomePage extends StatefulWidget {
  const BirdVoiceHomePage({super.key});
  @override
  State<BirdVoiceHomePage> createState() => _BirdVoiceHomePageState();
}

class _BirdVoiceHomePageState extends State<BirdVoiceHomePage> {
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  Timer? _stopTimer;
  Timer? _elapsedTimer;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;

  /// Live full-recording playback for the results screen's play/pause
  /// button; driven by the player's own state/position streams below.
  final _fullProgress = ValueNotifier<PlaybackProgress>(
    PlaybackProgress.stopped,
  );

  /// True while the player is playing the full recording (as opposed to a
  /// bird clip), so player events drive [_fullProgress] only then.
  bool _fullPlayback = false;
  Duration? _fullEnd;
  Duration _position = Duration.zero;
  HeadData? _head;
  String? _modelPath;
  String? _path;
  bool _recording = false;
  bool _busy = false;
  int _elapsedSeconds = 0;
  String? _error;
  Map<String, BirdInfo> _catalog = const {};

  bool get _ready => _head != null && _modelPath != null;

  @override
  void initState() {
    super.initState();
    _listenToPlayer();
    _init();
  }

  /// Mirrors the player's position/state into [_fullProgress] while a
  /// full recording is playing, so the results button's icon and
  /// elapsed/total time follow the actual audio (~200 ms updates).
  void _listenToPlayer() {
    _positionSub = _player.onPositionChanged.listen((pos) {
      _position = pos;
      if (!_fullPlayback) return;
      _fullProgress.value = PlaybackProgress(
        _fullProgress.value.isPaused
            ? PlaybackStatus.paused
            : PlaybackStatus.playing,
        pos,
      );
    });
    _playerStateSub = _player.onPlayerStateChanged.listen((state) {
      if (!_fullPlayback) return;
      switch (state) {
        case PlayerState.playing:
          _fullProgress.value = PlaybackProgress(
            PlaybackStatus.playing,
            _position,
          );
        case PlayerState.paused:
          _fullProgress.value = PlaybackProgress(
            PlaybackStatus.paused,
            _position,
          );
        case PlayerState.stopped:
        case PlayerState.completed:
        case PlayerState.disposed:
          _resetFullProgress();
      }
    });
  }

  void _resetFullProgress() {
    _fullPlayback = false;
    _fullEnd = null;
    _position = Duration.zero;
    _stopTimer?.cancel();
    _fullProgress.value = PlaybackProgress.stopped;
  }

  Future<void> _init() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File('${dir.path}/$kModelFile');
      if (!await f.exists()) {
        final data = await rootBundle.load('assets/birdnet_emb.tflite');
        await f.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }
      final head = await HeadData.load();
      final catalog = await loadBirdCatalog();
      if (!mounted) return;
      setState(() {
        _modelPath = f.path;
        _head = head;
        _catalog = catalog;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to load model: $e');
    }
  }

  @override
  void dispose() {
    _stopTimer?.cancel();
    _elapsedTimer?.cancel();
    _positionSub?.cancel();
    _playerStateSub?.cancel();
    _fullProgress.dispose();
    _rec.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      _elapsedTimer?.cancel();
      final p = await _rec.stop();
      if (mounted) setState(() => _recording = false);
      if (p != null) await _analyze(p);
      return;
    }
    if (!await _rec.hasPermission()) {
      if (mounted) setState(() => _error = 'Microphone permission denied.');
      return;
    }
    final dir = await getTemporaryDirectory();
    // On macOS getTemporaryDirectory() can return a path that does not
    // exist yet (first run); the recorder cannot create the file then.
    await dir.create(recursive: true);
    final p = '${dir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.wav';
    await _rec.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: kRate,
        numChannels: 1,
      ),
      path: p,
    );
    if (!mounted) return;
    setState(() {
      _recording = true;
      _elapsedSeconds = 0;
      _error = null;
    });
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.audio);
    final p = r?.files.single.path;
    if (p != null) await _analyze(p);
  }

  /// Maps the isolate result onto the results-screen models: confident
  /// detections (with their clips) plus any strong runner-up from the
  /// top-5 peaks. The results screen only displays birds scoring above
  /// 50%, or — if none do — the single highest-scoring bird.
  List<Detection> _toDetections(Map<String, dynamic> res) {
    final detections = <Detection>[];
    final seen = <String>{};
    for (final d in (res['detected'] as List).cast<Map<String, dynamic>>()) {
      final name = d['species'] as String;
      seen.add(name);
      detections.add(
        Detection(
          name: name,
          score: (d['confidence'] as num).toDouble(),
          clips: [
            for (final e in (d['events'] as List).cast<Map<String, dynamic>>())
              ClipRange(
                Duration(seconds: (e['start'] as num).round()),
                Duration(seconds: (e['end'] as num).round()),
              ),
          ],
        ),
      );
    }
    for (final t in (res['top'] as List).cast<Map<String, dynamic>>()) {
      final name = t['species'] as String;
      final score = (t['confidence'] as num).toDouble();
      if (!seen.contains(name) && score >= 0.2) {
        detections.add(Detection(name: name, score: score, clips: const []));
      }
    }
    detections.sort((a, b) => b.score.compareTo(a.score));
    return detections;
  }

  Future<void> _analyze(String path) async {
    final h = _head;
    if (h == null || _modelPath == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _path = path;
    });
    try {
      final audio = await loadAudio48k(path);
      final res = await runAnalysis({
        'audio': audio,
        'modelPath': _modelPath,
        'names': h.names,
        'labelIdx': h.labelIdx,
        'nIn': h.nIn,
        'nHidden': h.nHidden,
        'nOut': h.nOut,
        'w1': h.w1,
        'b1': h.b1,
        'w2': h.w2,
        'b2': h.b2,
        'wBirdnet': (h.params['w_birdnet'] as num).toDouble(),
        'tHigh': (h.params['t_high'] as num).toDouble(),
        'tLow': (h.params['t_low'] as num).toDouble(),
        'mergeGap': (h.params['merge_gap'] as num).toDouble(),
      });
      if (!mounted) return;
      if (res['error'] != null) {
        setState(() => _error = res['error'] as String);
        return;
      }
      final detections = _toDetections(res);
      final duration = Duration(seconds: (res['duration'] as num).round());
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultsScreen(
            detections: detections,
            duration: duration,
            catalog: _catalog,
            onPlayClip: _playClip,
            onPlayFullRecording: () => _playFullRecording(duration),
            onPauseFullRecording: _pauseFullRecording,
            fullRecordingProgress: _fullProgress,
          ),
        ),
      );
      _resetFullProgress();
      await _player.stop();
    } catch (e) {
      if (mounted) setState(() => _error = 'Analysis failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _playClip(Detection bird, ClipRange clip) {
    // A clip takes over the player: the full-recording button goes back
    // to its stopped/play state instead of tracking the clip position.
    _resetFullProgress();
    _playEvent(
      clip.start.inMilliseconds / 1000,
      clip.end.inMilliseconds / 1000,
    );
  }

  /// Plays the whole recording from the start, not just a bird's clip.
  /// When it is paused, tapping play again resumes where it left off.
  void _playFullRecording(Duration duration) {
    if (_fullPlayback && _player.state == PlayerState.paused) {
      _resumeFullRecording();
      return;
    }
    _playEvent(0, duration.inMilliseconds / 1000, isFullRecording: true);
  }

  /// Pauses full-recording playback, keeping the current position so the
  /// next play tap resumes from there. The end-of-recording stop timer is
  /// cancelled here and re-armed with the remaining time on resume.
  void _pauseFullRecording() {
    if (!_fullPlayback || _player.state != PlayerState.playing) return;
    _stopTimer?.cancel();
    _player.pause();
    _fullProgress.value = PlaybackProgress(PlaybackStatus.paused, _position);
  }

  Future<void> _resumeFullRecording() async {
    await _player.resume();
    final pos = await _player.getCurrentPosition() ?? _position;
    _position = pos;
    _fullProgress.value = PlaybackProgress(PlaybackStatus.playing, pos);
    final end = _fullEnd;
    if (end != null) {
      final remaining = end - pos;
      _stopTimer?.cancel();
      _stopTimer = Timer(
        remaining > Duration.zero ? remaining : Duration.zero,
        _player.stop,
      );
    }
  }

  Future<void> _playEvent(
    num start,
    num end, {
    bool isFullRecording = false,
  }) async {
    final path = _path;
    if (path == null) {
      debugPrint('Pakshi: clip tapped but no audio file is loaded');
      return;
    }
    _stopTimer?.cancel();
    if (isFullRecording) {
      _fullPlayback = true;
      _fullEnd = Duration(milliseconds: (end * 1000).round());
      _position = Duration(milliseconds: (start * 1000).round());
      _fullProgress.value = PlaybackProgress(PlaybackStatus.playing, _position);
    }
    try {
      // The recorder leaves the Darwin audio session in playAndRecord;
      // reset it to the default playback context so AVPlayer output is
      // audible. Best-effort only: playback must go on either way.
      try {
        await _player.setAudioContext(AudioContext());
      } catch (e) {
        debugPrint('Pakshi: setAudioContext failed (continuing): $e');
      }
      await _player.play(
        DeviceFileSource(path),
        position: Duration(milliseconds: (start * 1000).round()),
      );
    } catch (e) {
      // Previously this error was swallowed (fire-and-forget tap handler),
      // so a failed play looked like a dead clip with no diagnostics.
      debugPrint('Pakshi: clip playback failed: $e');
      if (isFullRecording) _resetFullProgress();
      if (mounted) setState(() => _error = 'Could not play clip: $e');
      return;
    }
    _stopTimer = Timer(
      Duration(milliseconds: ((end - start) * 1000).round()),
      _player.stop,
    );
  }

  void _openLibrary() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => LibraryScreen(catalog: _catalog)));
  }

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      onRecord: (_busy || !_ready) ? null : _toggleRecord,
      onPickFile: (_busy || _recording || !_ready) ? null : _pick,
      onLibrary: _catalog.isEmpty ? null : _openLibrary,
      isRecording: _recording,
      elapsed: formatDuration(Duration(seconds: _elapsedSeconds)),
      busy: _busy,
      statusText: _busy
          ? 'Analysing on device…'
          : _error != null && !_ready
          ? 'Model unavailable'
          : _ready
          ? null
          : 'Warming up the field guide…',
      error: _error,
    );
  }
}
