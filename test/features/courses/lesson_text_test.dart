import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/features/courses/presentation/widgets/lesson_text.dart';

void main() {
  for (final (name, markdown, shown) in [
    (
      'the lesson from the API',
      '# Flutter for Beginners\n\nThis lesson is available offline.',
      'Flutter for Beginners\n\nThis lesson is available offline.',
    ),
    ('bullets', '- One\n* Two', '• One\n• Two'),
    ('bold text', 'A **bold** word and **more**', 'A bold word and more'),
    ('text without markup', '2 * 3 #tag\r\n**open', '2 * 3 #tag\n**open'),
    ('an empty text', '', ''),
  ]) {
    testWidgets('shows $name', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: LessonText(markdown))),
      );
      final text = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(text.textSpan!.toPlainText(), shown);
    });
  }

  testWidgets('a heading is larger than the text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LessonText('# Title\nText'))),
    );
    final root = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .textSpan!;
    final title = root.children!.first;
    expect(title.toPlainText(), 'Title');
    expect(title.style!.fontSize, greaterThan(root.style!.fontSize!));
  });
}
