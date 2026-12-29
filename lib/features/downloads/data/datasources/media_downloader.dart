import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef DownloadProgress = Future<void> Function(int received, int? total);

abstract interface class MediaDownloader {
  /// Downloads [url] into [target], continuing after the bytes it already has.
  /// On an error the received part stays in [target].
  Future<void> download(
    Uri url,
    File target, {
    required int? sizeBytes,
    required CancelToken cancelToken,
    required DownloadProgress onProgress,
  });
}

class HttpMediaDownloader implements MediaDownloader {
  const HttpMediaDownloader(this._dio);

  final Dio _dio;

  @override
  Future<void> download(
    Uri url,
    File target, {
    required int? sizeBytes,
    required CancelToken cancelToken,
    required DownloadProgress onProgress,
  }) async {
    var received = await target.exists() ? await target.length() : 0;
    if (received > 0 && received == sizeBytes) return;

    final response = await _dio.getUri<ResponseBody>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          HttpHeaders.acceptEncodingHeader: 'identity',
          if (received > 0) HttpHeaders.rangeHeader: 'bytes=$received-',
        },
        validateStatus: (status) => const {
          HttpStatus.ok,
          HttpStatus.partialContent,
          HttpStatus.requestedRangeNotSatisfiable,
        }.contains(status),
      ),
    );
    final body = response.data!;

    int? total;
    if (response.statusCode == HttpStatus.ok) {
      // The whole file, also when only the rest was asked for.
      received = 0;
      total = int.tryParse(
        response.headers.value(HttpHeaders.contentLengthHeader) ?? '',
      );
    } else {
      final range = RegExp(r'^bytes (\d+)-\d+/(\d+|\*)$').firstMatch(
        response.headers.value(HttpHeaders.contentRangeHeader) ?? '',
      );
      if (range == null || int.parse(range[1]!) != received) {
        // The received part does not fit this file, so the next try restarts.
        await body.stream.listen(null).cancel();
        if (await target.exists()) await target.delete();
        throw const HttpException('Unexpected range');
      }
      total = int.tryParse(range[2]!);
    }

    final output = await target.open(
      mode: received == 0 ? FileMode.write : FileMode.append,
    );
    try {
      await for (final bytes in body.stream) {
        await output.writeFrom(bytes);
        received += bytes.length;
        await onProgress(received, total ?? sizeBytes);
      }
    } finally {
      await output.close();
    }
    if (received == 0 || (total != null && received != total)) {
      throw const HttpException('Incomplete download');
    }
  }
}

final mediaDownloaderProvider = Provider<MediaDownloader>((ref) {
  // Not the API client: that one logs the URL, which holds a token here.
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  ref.onDispose(dio.close);
  return HttpMediaDownloader(dio);
});
