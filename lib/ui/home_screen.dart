import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets/common.dart';

/// Landing screen: big record button + pick file.
/// Hook [onRecord] and [onPickFile] to your existing recording / file logic.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onRecord,
    required this.onPickFile,
    this.isRecording = false,
    this.elapsed,
    this.busy = false,
    this.statusText,
    this.error,
    this.onLibrary,
  });

  /// Pass null to disable the button (e.g. while loading or analysing).
  final VoidCallback? onRecord;
  final VoidCallback? onPickFile;

  /// Opens Pakshi (पक्षी), the bird field guide.
  /// Hidden when null.
  final VoidCallback? onLibrary;
  final bool isRecording;
  final String? elapsed;

  /// Shows a spinner under the status text.
  final bool busy;

  /// Overrides the label under the record button ("Analysing on device…").
  final String? statusText;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BirdVoiceColors.forest,
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: HillsPainter(tall: true)),
          ),
          // Corner grass silhouettes, as in the mock-up.
          const Positioned(
            left: -6,
            bottom: 0,
            child: GrassSilhouette(width: 170, height: 210),
          ),
          const Positioned(
            right: -6,
            bottom: 0,
            child: GrassSilhouette(width: 170, height: 190, flip: true),
          ),
          // Leafy branch top-left and gold sun next to the wordmark.
          const Positioned(top: -4, left: -6, child: LeafBranch(width: 150)),
          Positioned(
            top: 84,
            right: 30,
            child: Container(
              width: 112,
              height: 112,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: BirdVoiceColors.gold,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 44, 28, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pakshi',
                    style: serif(
                      52,
                      color: const Color(0xFFFFF8E6),
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const SizedBox(
                    width: 220,
                    child: Text(
                      'Who is singing near you?',
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.4,
                        color: Color(0xFFFFF8E6),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Center(
                    child: Semantics(
                      button: true,
                      label: isRecording
                          ? 'Stop recording'
                          : 'Record bird sounds',
                      child: GestureDetector(
                        onTap: onRecord,
                        child: Container(
                          width: 176,
                          height: 176,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: BirdVoiceColors.gold.withValues(alpha: 0.25),
                          ),
                          child: Container(
                            width: 148,
                            height: 148,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: BirdVoiceColors.gold,
                            ),
                            child: Icon(
                              isRecording
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded,
                              size: 60,
                              color: BirdVoiceColors.forest,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      statusText ??
                          (isRecording
                              ? 'Listening… ${elapsed ?? ''}'
                              : 'Tap to record'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFFF8E6),
                      ),
                    ),
                  ),
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: BirdVoiceColors.gold,
                        ),
                      ),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFFFFB4A8),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: onPickFile,
                      icon: const Icon(Icons.audio_file_rounded),
                      label: const Text('Pick an audio file'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFFF8E6),
                        backgroundColor: BirdVoiceColors.forest,
                        side: const BorderSide(
                          color: Color(0xFFFFF8E6),
                          width: 1.5,
                        ),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (onLibrary != null)
                    Center(
                      child: TextButton.icon(
                        onPressed: onLibrary,
                        icon: const Icon(
                          Icons.menu_book_rounded,
                          size: 18,
                          color: Color(0xFFDBE8D8),
                        ),
                        label: const Text(
                          'Pakshi · पक्षी — browse birds',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFFF8E6),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
