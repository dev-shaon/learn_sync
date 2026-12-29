import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/thumbnail_datasource.dart';

/// The picture of a course, or placeholder artwork while it is not available.
class CourseThumbnail extends ConsumerWidget {
  const CourseThumbnail({super.key, this.url, this.borderRadius = 12});

  final String? url;
  final double borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = this.url;
    final bytes = url == null ? null : ref.watch(thumbnailProvider(url)).value;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: bytes == null
            ? const _Placeholder()
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                cacheWidth: 800,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const _Placeholder(),
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ColoredBox(
      color: colors.primaryContainer,
      child: FractionallySizedBox(
        widthFactor: 0.4,
        heightFactor: 0.4,
        child: FittedBox(
          child: Icon(Icons.school, color: colors.onPrimaryContainer),
        ),
      ),
    );
  }
}
