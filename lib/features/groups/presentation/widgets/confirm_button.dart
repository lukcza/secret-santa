import 'package:flutter/material.dart';

class CustomConfirmButton extends StatefulWidget {
  const CustomConfirmButton({
    super.key,
    required this.shimmerAnim,
    required this.confirmed,
    this.onTap,
    required this.confirmedLabel,
    required this.unconfirmedLabel,
  });

  final Animation<double> shimmerAnim;
  final bool confirmed;
  final VoidCallback? onTap;
  final String confirmedLabel;
  final String unconfirmedLabel;

  @override
  State<CustomConfirmButton> createState() => _CustomConfirmButtonState();
}

class _CustomConfirmButtonState extends State<CustomConfirmButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDisabled = widget.onTap == null;
    final fg = isDisabled ? cs.onSurface : Colors.white;
    return Semantics(
      button: true,
      enabled: !isDisabled,
      // bez symbolu „✓”, żeby czytnik ekranu go nie odczytywał
      label:
          (widget.confirmed ? widget.confirmedLabel : widget.unconfirmedLabel)
              .replaceAll('✓', '')
              .trim(),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTapDown: isDisabled ? null : (_) => setState(() => _pressed = true),
        onTapUp:
            isDisabled
                ? null
                : (_) {
                  setState(() => _pressed = false);
                  widget.onTap?.call();
                },
        onTapCancel: isDisabled ? null : () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 52),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color:
                  isDisabled
                      ? cs.onSurface.withValues(alpha: 0.15)
                      : cs.primary,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!isDisabled)
                    AnimatedBuilder(
                      animation: widget.shimmerAnim,
                      builder:
                          (_, __) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment(
                                  widget.shimmerAnim.value - 0.4,
                                  -1,
                                ),
                                end: Alignment(
                                  widget.shimmerAnim.value + 0.4,
                                  1,
                                ),
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withValues(alpha: 0.10),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.confirmed) ...[
                          Icon(Icons.check_circle_rounded, color: fg, size: 18),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            widget.confirmed
                                ? widget.confirmedLabel
                                : widget.unconfirmedLabel,
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
