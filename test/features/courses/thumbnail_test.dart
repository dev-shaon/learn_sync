import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/features/courses/data/datasources/thumbnail_datasource.dart';
import 'package:learn_sync/features/courses/presentation/widgets/course_thumbnail.dart';

/// A transparent picture of one pixel.
final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

class _Adapter implements HttpClientAdapter {
  String contentType = 'image/png';
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    return ResponseBody.fromBytes(
      _picture,
      200,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const url = 'https://api.example.test/v1/media/1/stream';

  test('a picture is requested once and then read from the device', () async {
    final parent = await Directory.systemTemp.createTemp('learn_sync_test');
    addTearDown(() => parent.delete(recursive: true));
    final directory = Directory('${parent.path}/thumbnails');
    final adapter = _Adapter()..contentType = 'text/html';
    final source = ThumbnailDataSource(
      Dio()..httpClientAdapter = adapter,
      () async => directory,
    );
    await expectLater(source.load(url), throwsFormatException);

    adapter.contentType = 'image/png';
    expect(await source.load(url), _picture);
    expect(await source.load(url), _picture);
    expect(adapter.requests, 2);
    expect(directory.listSync(), hasLength(1));
  });

  for (final (name, load, image, icon) in [
    ('the picture', () async => _picture, findsOneWidget, findsNothing),
    (
      'the placeholder when it cannot load',
      () async => throw const SocketException('offline'),
      findsNothing,
      findsOneWidget,
    ),
  ]) {
    testWidgets('shows $name', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [thumbnailProvider(url).overrideWith((ref) => load())],
          child: const MaterialApp(home: CourseThumbnail(url: url)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), image);
      expect(find.byIcon(Icons.school), icon);
    });
  }
}
