import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/error/api_error_mapper.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../courses/domain/entities/lesson.dart';
import '../../../downloads/data/repositories/downloads_repository_impl.dart';
import '../../data/datasources/playback_remote_datasource.dart';

typedef VideoControllerFactory = VideoPlayerController Function(
  Uri url, {
  VideoFormat? format,
});

/// Replaced in tests, which have no video support.
final videoControllerFactoryProvider = Provider<VideoControllerFactory>(
  (ref) =>
      (url, {format}) => url.isScheme('file')
      ? VideoPlayerController.file(File.fromUri(url))
      : VideoPlayerController.networkUrl(url, formatHint: format),
);

/// Plays a lesson from where the student stopped. The position is saved while
/// playing, so an interruption costs a few seconds at most.
class LessonPlayer extends ConsumerStatefulWidget {
  const LessonPlayer({
    super.key,
    required this.lesson,
    required this.onPositionChanged,
  });

  final Lesson lesson;
  final ValueChanged<Duration> onPositionChanged;

  @override
  ConsumerState<LessonPlayer> createState() => _LessonPlayerState();
}

class _LessonPlayerState extends ConsumerState<LessonPlayer>
    with WidgetsBindingObserver {
  static const _skip = Duration(seconds: 10);
  static const _saveInterval = Duration(seconds: 5);
  static const _openTimeout = Duration(seconds: 30);
  static const _controlsTimeout = Duration(seconds: 3);

  VideoPlayerController? _controller;
  late Duration _position = widget.lesson.lastPosition;
  late Duration _savedPosition = _position;
  Duration? _dragPosition;
  DateTime? _urlExpiresAt;
  String? _error;
  bool _isPlaying = false;
  bool _isSeeking = false;
  bool _renewedUrl = false;
  bool _controlsVisible = true;
  Timer? _hideControls;

  /// Increases with every load, so an outdated one can tell it was replaced.
  int _loadId = 0;

  Duration get _duration =>
      _controller?.value.duration ?? widget.lesson.duration;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loadId++;
    _savePosition();
    _hideControls?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _savePosition();
  }

  Future<void> _load({bool play = false}) async {
    final loadId = ++_loadId;
    final previous = _controller;
    setState(() {
      _controller = null;
      _error = null;
    });
    previous?.removeListener(_onVideoChanged);
    // It may still be notifying its listeners.
    scheduleMicrotask(() => previous?.dispose());

    try {
      final controller = await _openDownload() ?? await _openOnline(loadId);
      if (controller == null) return;
      if (loadId != _loadId) return unawaited(controller.dispose());
      if (_position > controller.value.duration) {
        _position = controller.value.duration;
      }
      await controller.seekTo(_position);
      if (play) await controller.play();
      if (loadId != _loadId) return unawaited(controller.dispose());

      _isPlaying = play;
      controller.addListener(_onVideoChanged);
      setState(() => _controller = controller);
      _showControls();
    } catch (error) {
      if (loadId != _loadId) return;
      _isPlaying = play;
      setState(
        () => _error = error is DioException
            ? mapApiError(error).message
            : 'Could not play this video. Please try again.',
      );
    }
  }

  /// Plays the downloaded file, which needs no internet. Null without one.
  Future<VideoPlayerController?> _openDownload() async {
    final create = ref.read(videoControllerFactoryProvider);
    try {
      final video = await ref
          .read(downloadsRepositoryProvider)
          .downloadedVideo(widget.lesson.id);
      if (video == null) return null;
      final controller = await _initialize(create(video.uri));
      _urlExpiresAt = null;
      return controller;
    } catch (_) {
      // The online version may still play.
      return null;
    }
  }

  /// Null when a newer load replaced this one.
  Future<VideoPlayerController?> _openOnline(int loadId) async {
    if (loadId != _loadId) return null;
    final playback = await ref
        .read(playbackRemoteDataSourceProvider)
        .getPlayback(widget.lesson.id);
    if (loadId != _loadId) return null;
    _urlExpiresAt = playback.urlExpiresAt;
    // This device knows best, unless the lesson was only watched elsewhere.
    if (_position == Duration.zero) _position = playback.resumeAt;
    return _open(playback.hlsUrl, playback.url);
  }

  /// Prefers the adaptive version and falls back to the whole file.
  Future<VideoPlayerController> _open(Uri? hlsUrl, Uri url) async {
    final create = ref.read(videoControllerFactoryProvider);
    if (hlsUrl != null) {
      try {
        return await _initialize(create(hlsUrl, format: VideoFormat.hls));
      } catch (_) {
        // The whole file may still play.
      }
    }
    return _initialize(create(url));
  }

  Future<VideoPlayerController> _initialize(
    VideoPlayerController controller,
  ) async {
    try {
      await controller.initialize().timeout(_openTimeout);
      return controller;
    } catch (_) {
      unawaited(controller.dispose());
      rethrow;
    }
  }

  void _onVideoChanged() {
    final value = _controller!.value;
    // A failed video reports position zero, so the last good one is kept.
    if (value.hasError) return _onVideoFailed();

    final wasPlaying = _isPlaying;
    setState(() {
      _isPlaying = value.isPlaying;
      if (!_isSeeking) _position = value.position;
    });
    if (wasPlaying != _isPlaying) _showControls();
    final unsaved = (_position - _savedPosition).abs();
    if (unsaved >= _saveInterval || (wasPlaying && !_isPlaying)) {
      _savePosition();
    }
  }

  void _onVideoFailed() {
    _savePosition();
    final expiresAt = _urlExpiresAt;
    if (!_renewedUrl &&
        expiresAt != null &&
        DateTime.now().isAfter(expiresAt)) {
      // Only once, in case the clock of this device is wrong.
      _renewedUrl = true;
      _load(play: _isPlaying);
      return;
    }
    final failed = _controller;
    failed?.removeListener(_onVideoChanged);
    setState(() {
      _controller = null;
      _error =
          'The video stopped. Check your internet connection and try again.';
    });
    scheduleMicrotask(() => failed?.dispose());
  }

  void _savePosition() {
    if (_position == _savedPosition) return;
    _savedPosition = _position;
    widget.onPositionChanged(_position);
  }

  Future<void> _seekTo(Duration target) async {
    final controller = _controller;
    if (controller == null) return;
    _showControls();
    setState(() {
      _dragPosition = null;
      _isSeeking = true;
      _position = target < Duration.zero
          ? Duration.zero
          : target > _duration
          ? _duration
          : target;
    });
    _savePosition();
    try {
      await controller.seekTo(_position);
    } finally {
      _isSeeking = false;
    }
  }

  /// Hides them again after a moment, but only while the video plays.
  void _showControls() {
    _hideControls?.cancel();
    setState(() => _controlsVisible = true);
    if (!_isPlaying) return;
    _hideControls = Timer(_controlsTimeout, () {
      if (_isPlaying) setState(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    if (!_controlsVisible) return _showControls();
    if (!_isPlaying) return;
    _hideControls?.cancel();
    setState(() => _controlsVisible = false);
  }

  void _togglePlaying() {
    final controller = _controller;
    if (controller == null) return;
    controller.value.isPlaying ? controller.pause() : controller.play();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(isConnectedProvider, (previous, next) {
      final isBack = previous?.value == false && next.value == true;
      if (isBack && _error != null) _load(play: _isPlaying);
    });

    final controller = _controller;
    final duration = _duration;
    final position = _dragPosition ?? _position;
    // A screen reader cannot tap the video to bring them back.
    final showControls =
        _controlsVisible || MediaQuery.accessibleNavigationOf(context);

    return ColoredBox(
      color: Colors.black,
      child: IconTheme.merge(
        data: const IconThemeData(color: Colors.white),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (controller != null)
                      AspectRatio(
                        aspectRatio: controller.value.aspectRatio,
                        child: VideoPlayer(controller),
                      ),
                    if (_error case final error?)
                      _PlayerError(
                        message: error,
                        onRetry: () => _load(play: _isPlaying),
                      )
                    else if (controller == null)
                      const _PlayerSpinner()
                    else ...[
                      if (controller.value.isBuffering)
                        const SizedBox.square(
                          dimension: 88,
                          child: _PlayerSpinner(),
                        ),
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _toggleControls,
                          child: IgnorePointer(
                            ignoring: !showControls,
                            child: AnimatedOpacity(
                              opacity: showControls ? 1 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: _PlayerControls(
                                isPlaying: controller.value.isPlaying,
                                onBack: () => _seekTo(_position - _skip),
                                onToggle: _togglePlaying,
                                onForward: () => _seekTo(_position + _skip),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(formatDuration(position)),
                    Expanded(
                      child: Slider(
                        value: position.inSeconds
                            .clamp(0, duration.inSeconds)
                            .toDouble(),
                        max: duration.inSeconds.toDouble(),
                        semanticFormatterCallback: (v) =>
                            formatDuration(Duration(seconds: v.round())),
                        onChanged: controller == null
                            ? null
                            : (v) => setState(
                                () => _dragPosition = Duration(
                                  seconds: v.round(),
                                ),
                              ),
                        onChangeEnd: (v) =>
                            _seekTo(Duration(seconds: v.round())),
                      ),
                    ),
                    Text(formatDuration(duration)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerControls extends StatelessWidget {
  const _PlayerControls({
    required this.isPlaying,
    required this.onBack,
    required this.onToggle,
    required this.onForward,
  });

  final bool isPlaying;
  final VoidCallback onBack;
  final VoidCallback onToggle;
  final VoidCallback onForward;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Back 10 seconds',
          color: Colors.white,
          iconSize: 36,
          icon: const Icon(Icons.replay_10),
          onPressed: onBack,
        ),
        const SizedBox(width: 16),
        IconButton(
          tooltip: isPlaying ? 'Pause' : 'Play',
          color: Colors.white,
          iconSize: 64,
          icon: Icon(isPlaying ? Icons.pause_circle : Icons.play_circle),
          onPressed: onToggle,
        ),
        const SizedBox(width: 16),
        IconButton(
          tooltip: 'Forward 10 seconds',
          color: Colors.white,
          iconSize: 36,
          icon: const Icon(Icons.forward_10),
          onPressed: onForward,
        ),
      ],
    );
  }
}

class _PlayerSpinner extends StatelessWidget {
  const _PlayerSpinner();

  @override
  Widget build(BuildContext context) =>
      const CircularProgressIndicator(color: Colors.white);
}

class _PlayerError extends StatelessWidget {
  const _PlayerError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
