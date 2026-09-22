import 'package:flutter/material.dart';
import 'package:secret_santa/features/groups/presentation/widgets/currency%20_chooser.dart';

class GroupBudgetSlider extends StatefulWidget {
  const GroupBudgetSlider({
    super.key,
    required this.controller,
    required this.minLimitText,
    required this.maxLimitText,
    required this.budget,
    required this.onChanged,
    required this.budgetText,
    required this.onCurrencyChanged,
  });
  final TextEditingController controller;
  final String budgetText;
  final String minLimitText;
  final String maxLimitText;
  final double budget;
  final ValueChanged<double> onChanged;
  final ValueChanged<String> onCurrencyChanged;
  @override
  State<GroupBudgetSlider> createState() => _GroupBudgetSliderState();
}

class _GroupBudgetSliderState extends State<GroupBudgetSlider> {
  late double _currentBudget;

  @override
  void initState() {
    super.initState();
    _currentBudget = widget.budget;
  }

  @override
  void didUpdateWidget(covariant GroupBudgetSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.budget != widget.budget) {
      _currentBudget = widget.budget;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.secondaryContainer.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                mainAxisSize: MainAxisSize.max,
                children: [
                  Icon(
                    Icons.attach_money_rounded,
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
                  Text(
                    widget.budgetText,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                width: 140,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Theme.of(context).colorScheme.primary,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    SizedBox(
                      width: 50,
                      child: TextField(
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                        controller: widget.controller,
                        keyboardType: TextInputType.number,
                        onChanged: (value) {
                          double? newValue = double.tryParse(value);
                          if (newValue != null) {
                            final clamped = newValue <= 1000 ? newValue : 1000.0;
                            setState(() {
                              _currentBudget = clamped;
                            });
                            widget.onChanged(clamped);
                          }
                        },
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      child: CurrencyChooser(
                        onCurrencyChanged: widget.onCurrencyChanged,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Container(
            padding: EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text(
                  widget.minLimitText,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    thumbShape: RoundSliderThumbShape(
                      enabledThumbRadius: 12,
                      elevation: 1,
                    ),
                    inactiveTrackColor: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.2),
                    thumbColor: Theme.of(context).colorScheme.tertiary,
                    overlayColor: Theme.of(
                      context,
                    ).colorScheme.tertiary.withValues(alpha: 0.2),
                    overlayShape: RoundSliderOverlayShape(overlayRadius: 10),
                  ),
                  child: Slider(
                    value: _currentBudget.clamp(0, 1000),
                    min: 0,
                    max: 1000,
                    onChanged: (double value) {
                      setState(() {
                        _currentBudget = value;
                        widget.controller.text = value.toStringAsFixed(0);
                      });
                      widget.onChanged(value);
                    },
                  ),
                ),
                Text(
                  widget.maxLimitText,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
