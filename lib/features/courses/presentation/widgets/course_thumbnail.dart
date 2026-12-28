import 'package:flutter/material.dart';

/// Placeholder artwork until courses have real thumbnail images.
class CourseThumbnail extends StatelessWidget {
  const CourseThumbnail({super.key, this.borderRadius = 12});

  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: FractionallySizedBox(
          widthFactor: 0.4,
          heightFactor: 0.4,
          child: FittedBox(
            child: Icon(Icons.school, color: colors.onPrimaryContainer),
          ),
        ),
      ),
    );
  }
}
