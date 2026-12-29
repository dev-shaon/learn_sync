import 'package:flutter/material.dart';

/// Shows the text of a reading lesson. Supports the headings, bullet lists and
/// bold text of Markdown; anything else stays readable as it was written.
class LessonText extends StatelessWidget {
  const LessonText(this.text, {super.key});

  final String text;

  static final _heading = RegExp(r'^(#{1,6})\s+(.+)$');
  static final _bullet = RegExp(r'^\s*[-*+]\s+(.+)$');
  static final _bold = RegExp(r'\*\*(.+?)\*\*');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final lines = text.trim().split(RegExp(r'\r?\n'));

    return SelectableText.rich(
      TextSpan(
        style: theme.bodyLarge,
        children: [
          for (final (index, line) in lines.indexed) ...[
            if (index > 0) const TextSpan(text: '\n'),
            if (_heading.firstMatch(line) case final match?)
              TextSpan(
                style: match[1]!.length == 1
                    ? theme.titleLarge
                    : theme.titleMedium,
                children: _inline(match[2]!),
              )
            else if (_bullet.firstMatch(line) case final match?)
              TextSpan(children: _inline('• ${match[1]}'))
            else
              TextSpan(children: _inline(line)),
          ],
        ],
      ),
    );
  }

  List<TextSpan> _inline(String line) {
    final spans = <TextSpan>[];
    var end = 0;
    for (final match in _bold.allMatches(line)) {
      spans
        ..add(TextSpan(text: line.substring(end, match.start)))
        ..add(
          TextSpan(
            text: match[1],
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      end = match.end;
    }
    return spans..add(TextSpan(text: line.substring(end)));
  }
}
