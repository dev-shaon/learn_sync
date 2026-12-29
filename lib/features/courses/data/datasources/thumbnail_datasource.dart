import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/network/dio_client.dart';

/// Keeps course pictures on the device, so they show without internet and use
/// data only once.
class ThumbnailDataSource {
  const ThumbnailDataSource(this._dio, this._getDirectory);

  final Dio _dio;
  final Future<Directory> Function() _getDirectory;

  Future<Uint8List> load(String url) async {
    final directory = await _getDirectory();
    final file = File('${directory.path}/${Uri.encodeComponent(url)}');
    if (await file.exists()) return file.readAsBytes();

    final response = await _dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = Uint8List.fromList(response.data!);
    final type = response.headers.value(Headers.contentTypeHeader) ?? '';
    if (!type.startsWith('image/')) {
      throw const FormatException('Not a picture');
    }
    // Renamed when complete, so a half written picture is never used.
    await directory.create(recursive: true);
    final part = await File('${file.path}.part').writeAsBytes(bytes);
    await part.rename(file.path);
    return bytes;
  }
}

final thumbnailDataSourceProvider = Provider<ThumbnailDataSource>(
  (ref) => ThumbnailDataSource(
    ref.watch(dioProvider),
    () async => Directory(
      '${(await getApplicationSupportDirectory()).path}/thumbnails',
    ),
  ),
);

final thumbnailProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, url) => ref.watch(thumbnailDataSourceProvider).load(url),
  // Requests are already repeated by the API client.
  retry: (_, _) => null,
);
