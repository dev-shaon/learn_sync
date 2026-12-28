import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';

class CourseProgress extends StatelessWidget {
  const CourseProgress({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            semanticsLabel: 'Course progress',
          ),
        ),
        const SizedBox(width: 12),
        Text(
          formatPercent(value),
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }
}
