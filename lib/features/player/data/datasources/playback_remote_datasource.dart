import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../models/playback_model.dart';

abstract interface class PlaybackRemoteDataSource {
  Future<PlaybackModel> getPlayback(String lessonId);
}

class ApiPlaybackRemoteDataSource implements PlaybackRemoteDataSource {
  const ApiPlaybackRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<PlaybackModel> getPlayback(String lessonId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.lessonPlayback(lessonId),
    );
    if (response.data case {'data': final Map<String, dynamic> data}) {
      return PlaybackModel.fromJson(data);
    }
    throw const FormatException('Unexpected playback response');
  }
}

final playbackRemoteDataSourceProvider = Provider<PlaybackRemoteDataSource>(
  (ref) => ApiPlaybackRemoteDataSource(ref.watch(dioProvider)),
);
