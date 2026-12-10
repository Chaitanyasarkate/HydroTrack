import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Beverage metadata for quick selection chips.
class BeverageOption {
  const BeverageOption({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;
}

const List<BeverageOption> kBeverageOptions = <BeverageOption>[
  BeverageOption(
    label: 'Water',
    icon: Icons.water_drop_rounded,
    color: Color(0xFF0284C7),
  ),
  BeverageOption(
    label: 'Sparkling',
    icon: Icons.bubble_chart_rounded,
    color: Color(0xFF06B6D4),
  ),
  BeverageOption(
    label: 'Tea',
    icon: Icons.eco_rounded,
    color: Color(0xFF10B981),
  ),
  BeverageOption(
    label: 'Coffee',
    icon: Icons.local_cafe_rounded,
    color: Color(0xFF92400E),
  ),
  BeverageOption(
    label: 'Electrolyte',
    icon: Icons.bolt_rounded,
    color: Color(0xFF8B5CF6),
  ),
];

/// Quick-add preset grid with beverage type picker and custom volume dialog.
class QuickAddGrid extends StatefulWidget {
  const QuickAddGrid({
    super.key,
    required this.onAddWater,
  });

  final Future<void> Function(int ml, String beverageType) onAddWater;

  @override
  State<QuickAddGrid> createState() => _QuickAddGridState();
}

class _QuickAddGridState extends State<QuickAddGrid> {
  String _selectedBeverage = 'Water';

  static const List<({int ml, String label, IconData icon})> _presets = [
    (ml: 150, label: 'Sip', icon: Icons.water_drop_outlined),
    (ml: 250, label: 'Glass', icon: Icons.local_drink_rounded),
    (ml: 350, label: 'Mug', icon: Icons.coffee_rounded),
    (ml: 500, label: 'Bottle', icon: Icons.water_rounded),
    (ml: 750, label: 'Flask', icon: Icons.waves_rounded),
  ];

  Future<void> _handlePresetTap(int ml) async {
    HapticFeedback.lightImpact();
    await widget.onAddWater(ml, _selectedBeverage);
  }

  Future<void> _openCustomAmountSheet() async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return _CustomAmountSheet(beverageType: _selectedBeverage);
      },
    );

    if (result != null && result > 0) {
      HapticFeedback.mediumImpact();
      await widget.onAddWater(result, _selectedBeverage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: kBeverageOptions.map((option) {
              final isSelected = option.label == _selectedBeverage;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() => _selectedBeverage = option.label);
                  },
                  avatar: Icon(
                    option.icon,
                    size: 16,
                    color: isSelected
                        ? theme.colorScheme.onPrimaryContainer
                        : option.color,
                  ),
                  label: Text(option.label),
                  labelStyle: theme.textTheme.labelLarge?.copyWith(
                    color: isSelected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? theme.colorScheme.primary.withValues(alpha: 0.4)
                        : hydro.cardBorder,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.12,
          children: [
            ..._presets.map((preset) {
              return _QuickAddTile(
                title: '+${preset.ml} ml',
                subtitle: preset.label,
                icon: preset.icon,
                onTap: () => _handlePresetTap(preset.ml),
              );
            }),
            _QuickAddTile(
              title: 'Custom',
              subtitle: 'Any ml',
              icon: Icons.tune_rounded,
              isAccent: true,
              onTap: _openCustomAmountSheet,
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickAddTile extends StatelessWidget {
  const _QuickAddTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.isAccent = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hydro = context.hydroColors;

    return Material(
      color: isAccent
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.65)
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isAccent
                  ? theme.colorScheme.primary.withValues(alpha: 0.35)
                  : hydro.cardBorder,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomAmountSheet extends StatefulWidget {
  const _CustomAmountSheet({required this.beverageType});

  final String beverageType;

  @override
  State<_CustomAmountSheet> createState() => _CustomAmountSheetState();
}

class _CustomAmountSheetState extends State<_CustomAmountSheet> {
  int _customMl = 300;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _customMl.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Custom ${widget.beverageType} Intake',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Adjust the slider or enter a custom volume in milliliters.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                onPressed: () {
                  final next = (_customMl - 50).clamp(50, 2000);
                  setState(() {
                    _customMl = next;
                    _controller.text = next.toString();
                  });
                },
                icon: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 130,
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: const InputDecoration(
                    suffixText: 'ml',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final parsed = int.tryParse(value);
                    if (parsed != null && parsed > 0) {
                      setState(() {
                        _customMl = parsed.clamp(10, 3000);
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 16),
              IconButton.filledTonal(
                onPressed: () {
                  final next = (_customMl + 50).clamp(50, 2000);
                  setState(() {
                    _customMl = next;
                    _controller.text = next.toString();
                  });
                },
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Slider(
            value: _customMl.clamp(50, 1500).toDouble(),
            min: 50,
            max: 1500,
            divisions: 29,
            label: '$_customMl ml',
            onChanged: (val) {
              final rounded = (val / 50).round() * 50;
              setState(() {
                _customMl = rounded;
                _controller.text = rounded.toString();
              });
            },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              final parsed = int.tryParse(_controller.text) ?? _customMl;
              Navigator.of(context).pop(parsed.clamp(1, 5000));
            },
            icon: const Icon(Icons.add_rounded),
            label: Text('Add $_customMl ml'),
          ),
        ],
      ),
    );
  }
}
