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

const int kRate = 48000;
const int kChunk = 144000; // 3 s at 48 kHz
const int kMinChunk = 72000; // 1.5 s, shorter tails are dropped (same as birdnetlib)
const int kEmbed = 1024;
const String kModelFile = 'birdnet_emb_v1.tflite'; // bump if you re-export the model
const MethodChannel _decoder = MethodChannel('pakshi/decoder');

void main() => runApp(const PakshiApp());

// ---------------------------------------------------------------------------
// trained head + metadata (assets/head.json, assets/head.bin)
// ---------------------------------------------------------------------------

class HeadData {
  HeadData(this.names, this.labelIdx, this.nIn, this.nHidden, this.nOut, this.w1,
      this.b1, this.w2, this.b2, this.params);
  final List<String> names;
  final List<int> labelIdx;
  final int nIn, nHidden, nOut;
  final Float32List w1, b1, w2, b2;
  final Map<String, dynamic> params;

  static Future<HeadData> load() async {
    final meta = jsonDecode(await rootBundle.loadString('assets/head.json'))
        as Map<String, dynamic>;
    final bd = await rootBundle.load('assets/head.bin');
    final f = Uint8List.fromList(
            bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes))
        .buffer
        .asFloat32List();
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
  final r = await _decoder
      .invokeMapMethod<String, dynamic>('decode', {'path': path});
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
  final isWav = bytes.length > 12 &&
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
    return {'error': 'The audio is too short to analyse (need at least 3 seconds).'};
  }

  final interp = Interpreter.fromFile(File(a['modelPath'] as String),
      options: InterpreterOptions()..threads = 4);
  final n = chunks.length;
  final fused = List.generate(n, (_) => Float64List(nO));
  final peakB = List<double>.filled(nO, 0.0); // best BirdNET score per species
  final peakH = List<double>.filled(nO, 0.0); // best head score per species

  for (var t = 0; t < n; t++) {
    interp.getInputTensor(0).data = chunks[t].buffer.asUint8List();
    interp.invoke();
    var o0 = Uint8List.fromList(interp.getOutputTensor(0).data).buffer.asFloat32List();
    var o1 = Uint8List.fromList(interp.getOutputTensor(1).data).buffer.asFloat32List();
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
          }
        ],
      });
  }
  detected.sort((x, y) =>
      (y['confidence'] as double).compareTo(x['confidence'] as double));

  final order = List<int>.generate(nO, (i) => i)
    ..sort((x, y) => peak[y].compareTo(peak[x]));
  final top = order
      .take(5)
      .map((k) => {
            'species': names[k].replaceAll('_', ' '),
            'confidence': peak[k],
            'birdnet': peakB[k],
            'head': peakH[k],
          })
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
// UI
// ---------------------------------------------------------------------------

class PakshiApp extends StatelessWidget {
  const PakshiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pakshi',
        // Disable the overscroll indicator: with Material 3 on Android it is a
        // StretchingOverscrollIndicator, which elongates the whole UI when the
        // user drags down past the top of the list.
        scrollBehavior:
            const MaterialScrollBehavior().copyWith(overscroll: false),
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  Timer? _stopTimer;
  HeadData? _head;
  String? _modelPath;
  String? _path;
  bool _recording = false;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File('${dir.path}/$kModelFile');
      if (!await f.exists()) {
        final data = await rootBundle.load('assets/birdnet_emb.tflite');
        await f.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            flush: true);
      }
      final head = await HeadData.load();
      if (!mounted) return;
      setState(() {
        _modelPath = f.path;
        _head = head;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to load model: $e');
    }
  }

  @override
  void dispose() {
    _stopTimer?.cancel();
    _rec.dispose();
    _player.dispose();
    super.dispose();
  }

  String _fmt(num s) {
    final t = s.round();
    return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      final p = await _rec.stop();
      setState(() => _recording = false);
      if (p != null) await _analyze(p);
      return;
    }
    if (!await _rec.hasPermission()) {
      setState(() => _error = 'Microphone permission denied.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final p = '${dir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.wav';
    await _rec.start(
        const RecordConfig(
            encoder: AudioEncoder.wav, sampleRate: kRate, numChannels: 1),
        path: p);
    setState(() {
      _recording = true;
      _error = null;
    });
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.audio);
    final p = r?.files.single.path;
    if (p != null) await _analyze(p);
  }

  Future<void> _analyze(String path) async {
    final h = _head;
    if (h == null || _modelPath == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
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
      if (res['error'] != null) {
        _error = res['error'] as String;
      } else {
        _result = res;
      }
    } catch (e) {
      _error = 'Analysis failed: $e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playEvent(num start, num end) async {
    if (_path == null) return;
    _stopTimer?.cancel();
    await _player.play(DeviceFileSource(_path!),
        position: Duration(milliseconds: (start * 1000).round()));
    _stopTimer = Timer(
        Duration(milliseconds: ((end - start) * 1000).round()), _player.stop);
  }

  Widget _results() {
    final r = _result;
    if (r == null) return const SizedBox.shrink();

    // TEMPORARY debug box: top 5 species with their separate scores
    final top = (r['top'] as List).cast<Map<String, dynamic>>();
    final dbg = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        top
            .map((t) =>
                '${t['species']}  fused ${((t['confidence'] as double) * 100).round()}'
                '  birdnet ${((t['birdnet'] as double) * 100).round()}'
                '  head ${((t['head'] as double) * 100).round()}')
            .join('\n'),
        style: const TextStyle(fontSize: 11),
      ),
    );

    if (r['noConfident'] == true) {
      return Column(children: [
        dbg,
        const Card(
          child: ListTile(
            leading: Icon(Icons.search_off),
            title: Text('No confident bird detected'),
          ),
        ),
      ]);
    }
    final detected = (r['detected'] as List).cast<Map<String, dynamic>>();
    return Column(
      children: [
        dbg,
        ...detected.map((d) {
        final events = (d['events'] as List).cast<Map<String, dynamic>>();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                      child: Text(d['species'] as String,
                          style: Theme.of(context).textTheme.titleMedium)),
                  Text('${((d['confidence'] as double) * 100).round()}%'),
                ]),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: events.map((e) {
                    final s = e['start'] as double, en = e['end'] as double;
                    return ActionChip(
                      avatar: const Icon(Icons.play_arrow, size: 18),
                      label: Text('${_fmt(s)}-${_fmt(en)}'),
                      onPressed: () => _playEvent(s, en),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _head != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Pakshi')),
      body: ListView(
        // Clamp instead of bounce/stretch at the edges, so dragging down at
        // the top doesn't move or elongate the content.
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (!ready && _error == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Loading model...'),
            ),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: (_busy || !ready) ? null : _toggleRecord,
                icon: Icon(_recording ? Icons.stop : Icons.mic),
                label: Text(_recording ? 'Stop' : 'Record'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: (_busy || _recording || !ready) ? null : _pick,
                icon: const Icon(Icons.audio_file),
                label: const Text('Pick file'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          if (_busy)
            const Center(
                child: Column(children: [
              CircularProgressIndicator(),
              SizedBox(height: 8),
              Text('Analysing on device...'),
            ])),
          if (_error != null)
            Text(_error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Duration: ${_fmt(_result!['duration'] as num)}'),
            ),
          _results(),
        ],
      ),
    );
  }
}
