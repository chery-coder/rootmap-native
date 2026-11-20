import 'package:flutter/material.dart';

import '../services/speech_service.dart';
import '../theme.dart';

/// Compact US / UK pronunciation button pair for word detail views.
class PronounceBar extends StatelessWidget {
  const PronounceBar({super.key, required this.word});

  final String word;

  @override
  Widget build(BuildContext context) {
    final speech = SpeechService.instance;
    return ValueListenableBuilder<String?>(
      valueListenable: speech.speakingKey,
      builder: (context, activeKey, _) {
        final speakingUs = activeKey == SpeechService.keyFor(word, 'en-US');
        final speakingUk = activeKey == SpeechService.keyFor(word, 'en-GB');
        return Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _AccentButton(
              label: '美音朗读',
              active: speakingUs,
              accentColor: RootMapTheme.orange,
              onTap: () => speech.speak(word, accent: 'en-US'),
            ),
            _AccentButton(
              label: '英音朗读',
              active: speakingUk,
              accentColor: RootMapTheme.teal,
              onTap: () => speech.speak(word, accent: 'en-GB'),
            ),
          ],
        );
      },
    );
  }
}

class _AccentButton extends StatelessWidget {
  const _AccentButton({
    required this.label,
    required this.active,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? accentColor.withAlpha(42) : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? accentColor : const Color(0xFF2E2E2E),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (active)
              Icon(Icons.graphic_eq, size: 15, color: accentColor)
            else
              const Icon(Icons.volume_up, size: 15, color: Colors.white70),
            const SizedBox(width: 5),
            Text(
              label,
              softWrap: false,
              style: TextStyle(
                color: active ? accentColor : Colors.white,
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small 1-click speaker icon button for word cards.
class SpeakIconButton extends StatelessWidget {
  const SpeakIconButton({super.key, required this.word});

  final String word;

  @override
  Widget build(BuildContext context) {
    final speech = SpeechService.instance;
    return ValueListenableBuilder<String?>(
      valueListenable: speech.speakingKey,
      builder: (context, activeKey, _) {
        final speaking = activeKey == SpeechService.keyFor(word, 'en-US') ||
            activeKey == SpeechService.keyFor(word, 'en-GB');
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => speech.speak(word, accent: 'en-US'),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: speaking
                ? const Icon(
                    Icons.graphic_eq,
                    size: 16,
                    color: RootMapTheme.orange,
                  )
                : const Icon(
                    Icons.volume_up_outlined,
                    size: 16,
                    color: RootMapTheme.textMuted,
                  ),
          ),
        );
      },
    );
  }
}
