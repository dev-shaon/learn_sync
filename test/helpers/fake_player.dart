import 'package:flutter/foundation.dart';
import 'package:learn_sync/features/player/data/datasources/playback_remote_datasource.dart';
import 'package:learn_sync/features/player/data/models/playback_model.dart';
import 'package:video_player/video_player.dart';

/// Stands in for the playback API and the device's video player.
class FakePlayer implements PlaybackRemoteDataSource {
  Object? error;
  bool hlsFails = false;
  bool fileFails = false;
  Duration resumeAt = Duration.zero;
  DateTime urlExpiresAt = DateTime.utc(2100);
  int requests = 0;
  final controllers = <FakeVideoController>[];

  FakeVideoController get current => controllers.last;

  @override
  Future<PlaybackModel> getPlayback(String lessonId) async {
    requests++;
    if (error case final error?) throw error;
    return PlaybackModel(
      lessonId: lessonId,
      url: Uri.parse('https://media.example.test/video.mp4'),
      hlsUrl: Uri.parse('https://media.example.test/master.m3u8'),
      urlExpiresAt: urlExpiresAt,
      resumeAt: resumeAt,
    );
  }

  VideoPlayerController create(Uri url, {VideoFormat? format}) {
    final controller = FakeVideoController(
      url,
      fails:
          (hlsFails && format == VideoFormat.hls) ||
          (fileFails && url.isScheme('file')),
    );
    controllers.add(controller);
    return controller;
  }
}

class FakeVideoController extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  FakeVideoController(this.url, {this.fails = false})
    : super(const VideoPlayerValue(duration: Duration.zero));

  final Uri url;
  final bool fails;
  bool isDisposed = false;

  void playTo(Duration position) => value = value.copyWith(position: position);

  void fail() => value = const VideoPlayerValue.erroneous('connection lost');

  // No picture is drawn without a real player.
  @override
  int get playerId => VideoPlayerController.kUninitializedPlayerId;

  @override
  Future<void> initialize() async {
    if (fails) throw Exception('cannot open');
    value = value.copyWith(
      duration: const Duration(minutes: 30),
      isInitialized: true,
    );
  }

  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);

  @override
  Future<void> seekTo(Duration position) async => playTo(position);

  @override
  Future<void> dispose() async {
    isDisposed = true;
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
