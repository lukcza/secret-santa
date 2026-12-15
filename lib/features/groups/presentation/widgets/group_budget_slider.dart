import 'package:flutter/material.dart';
import 'package:secret_santa/features/groups/presentation/widgets/currency_chooser.dart';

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
  late double _budget = widget.budget;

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
                padding: EdgeInsets.fromLTRB(6, 0, 0, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 70,
                      child: TextField(
                        textAlign: TextAlign.end,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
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
                            setState(() {
                              if (newValue <= 1000) {
                                _budget = newValue;
                              } else {
                                _budget = 1000;
                              }
                            });
                            if (newValue <= 1000) {
                              widget.onChanged(newValue);
                            } else {
                              widget.onChanged(1000);
                            }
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
                    value: _budget,
                    min: 0,
                    max: 1000,
                    onChanged: (double value) {
                      setState(() {
                        _budget = value;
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
