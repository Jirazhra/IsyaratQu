import 'package:flutter/material.dart';

import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

class AppProgressIndicator extends StatelessWidget {
  const AppProgressIndicator({
    super.key,
    required this.value,
    required this.label,
    required this.valueLabel,
  }) : assert(value >= 0 && value <= 1);

  final double value;
  final String label;
  final String valueLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      value: valueLabel,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.capsule),
          child: SizedBox(
            height: AppSpacing.small,
            child: LinearProgressIndicator(value: value),
          ),
        ),
      ),
    );
  }
}
