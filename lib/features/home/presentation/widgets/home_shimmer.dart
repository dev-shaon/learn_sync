import 'package:flutter/material.dart';

import '../../../../core/widgets/shimmer.dart';

/// Stands in for everything below the profile while the first courses load.
class HomeShimmer extends StatelessWidget {
  const HomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading your courses',
      child: const Shimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(width: 220, height: 18),
            SizedBox(height: 32),
            ShimmerBox(width: 170, height: 22),
            SizedBox(height: 16),
            _ContinueLearningShimmer(),
            SizedBox(height: 16),
            ShimmerBox(height: 72, radius: 12),
            SizedBox(height: 24),
            ShimmerBox(width: 130, height: 22),
            SizedBox(height: 16),
            _CourseCardShimmer(),
            _CourseCardShimmer(),
            _CourseCardShimmer(),
          ],
        ),
      ),
    );
  }
}

class _ContinueLearningShimmer extends StatelessWidget {
  const _ContinueLearningShimmer();

  @override
  Widget build(BuildContext context) {
    return const Card.outlined(
      // The shimmer paints over filled areas and would hide the shapes.
      color: Colors.transparent,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ShimmerBox(height: 0, radius: 12),
            ),
            SizedBox(height: 16),
            ShimmerBox(width: 180, height: 18),
            SizedBox(height: 8),
            ShimmerBox(width: 140, height: 14),
            SizedBox(height: 16),
            ShimmerBox(height: 8),
            SizedBox(height: 20),
            ShimmerBox(height: 40, radius: 20),
          ],
        ),
      ),
    );
  }
}

class _CourseCardShimmer extends StatelessWidget {
  const _CourseCardShimmer();

  @override
  Widget build(BuildContext context) {
    return const Card.outlined(
      color: Colors.transparent,
      margin: EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            ShimmerBox(width: 112, height: 63, radius: 12),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(width: 140, height: 18),
                  SizedBox(height: 14),
                  ShimmerBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
