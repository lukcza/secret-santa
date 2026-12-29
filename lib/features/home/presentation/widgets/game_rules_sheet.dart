import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:secret_santa/core/extensions/context_extension.dart';

const _rulesRed = Color(0xFFD32F2F);

/// Teksty zasad gry są po polsku (wymóg zadania), choć aplikacja ma tylko
/// angielską lokalizację; locale pozwala czytnikowi ekranu czytać je po polsku.
const _polish = Locale('pl');

/// Otwiera modal z zasadami gry (instrukcja w 3 krokach).
Future<void> showGameRulesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x9E000000),
    builder: (_) => const GameRulesSheet(),
  );
}

/// Przycisk „Zasady gry” wyświetlany na dole ekranu głównego.
class GameRulesButton extends StatelessWidget {
  const GameRulesButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: _RulesActionButton(
        key: const Key('gameRulesButton'),
        label: context.loc.gameRulesButton,
        onPressed: () => showGameRulesSheet(context),
      ),
    );
  }
}

/// Treść modalu z zasadami gry.
class GameRulesSheet extends StatelessWidget {
  const GameRulesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final steps = [
      context.loc.gameRulesStep1,
      context.loc.gameRulesStep2,
      context.loc.gameRulesStep3,
    ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF112217),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      // Przewijanie, żeby przy dużej czcionce systemowej „Rozumiem” był osiągalny.
      child: SingleChildScrollView(
        // Dolny odstęp 32 z Figmy, ale nie mniejszy niż strefa paska Home.
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          math.max(32, MediaQuery.viewPaddingOf(context).bottom),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                context.loc.gameRulesTitle,
                locale: _polish,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0,
                ),
              ),
            ),
            for (var i = 0; i < steps.length; i++) ...[
              const SizedBox(height: 16),
              _RuleStep(number: i + 1, text: steps[i]),
            ],
            const SizedBox(height: 16),
            _RulesActionButton(
              key: const Key('gameRulesConfirmButton'),
              label: context.loc.gameRulesConfirm,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleStep extends StatelessWidget {
  final int number;
  final String text;

  const _RuleStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    // Numer i treść kroku czytnik ekranu odczytuje razem.
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: _rulesRed,
              shape: BoxShape.circle,
            ),
            // Kółko ma stałe 32×32 z Figmy, więc przy dużej czcionce
            // cyfra zmniejsza się do jego rozmiaru zamiast się ucinać.
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$number',
                  key: Key('gameRulesStepNumber$number'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              locale: _polish,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 16,
                fontWeight: FontWeight.w500,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RulesActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _RulesActionButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: _rulesRed,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          // Bazujemy na labelLarge z motywu, żeby zachować font PlusJakartaSans.
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0,
            height: 1.25,
          ),
        ),
        child: Text(label, locale: _polish),
      ),
    );
  }
}
