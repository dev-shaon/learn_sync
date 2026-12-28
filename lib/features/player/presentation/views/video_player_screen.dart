import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/content_width.dart';
import '../../../../core/widgets/status_message.dart';
import '../../../courses/domain/entities/lesson.dart';
import '../../../courses/presentation/viewmodels/courses_viewmodel.dart';

class VideoPlayerScreen extends ConsumerWidget {
  const VideoPlayerScreen({
    super.key,
    required this.courseId,
    required this.lessonId,
  });

  final String courseId;
  final String lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider(courseId));
    final lesson = course?.lessonById(lessonId);
    if (course == null || lesson == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const StatusMessage(
          icon: Icons.error_outline,
          title: 'Lesson not found',
          message: 'This lesson is not in your library.',
        ),
      );
    }

    final theme = Theme.of(context);
    final viewModel = ref.read(coursesViewModelProvider.notifier);

    void toggleCompleted() =>
        viewModel.setCompleted(lesson.id, completed: !lesson.isCompleted);

    return Scaffold(
      appBar: AppBar(title: Text(course.title)),
      body: ContentWidth(
        child: ListView(
          children: [
            _PlayerPreview(
              lesson: lesson,
              onPositionChanged: (p) => viewModel.savePosition(lesson.id, p),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(lesson.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        lesson.isDownloaded ? Icons.download_done : Icons.wifi,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          lesson.isDownloaded
                              ? 'Available offline'
                              : 'Online video',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (lesson.isCompleted)
                    OutlinedButton.icon(
                      onPressed: toggleCompleted,
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Completed'),
                    )
                  else
                    FilledButton(
                      onPressed: toggleCompleted,
                      child: const Text('Mark as completed'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Static player controls. No video is loaded, so play only changes the icon.
class _PlayerPreview extends StatefulWidget {
  const _PlayerPreview({required this.lesson, required this.onPositionChanged});

  final Lesson lesson;
  final ValueChanged<Duration> onPositionChanged;

  @override
  State<_PlayerPreview> createState() => _PlayerPreviewState();
}

class _PlayerPreviewState extends State<_PlayerPreview> {
  static const _skip = Duration(seconds: 10);

  late Duration _position = widget.lesson.lastPosition;
  bool _isPlaying = false;

  void _seekTo(Duration target) {
    final max = widget.lesson.duration;
    setState(() {
      _position = target < Duration.zero
          ? Duration.zero
          : target > max
          ? max
          : target;
    });
    widget.onPositionChanged(_position);
  }

  @override
  Widget build(BuildContext context) {
    final duration = widget.lesson.duration;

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
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Back 10 seconds',
                      color: Colors.white,
                      iconSize: 36,
                      icon: const Icon(Icons.replay_10),
                      onPressed: () => _seekTo(_position - _skip),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      tooltip: _isPlaying ? 'Pause' : 'Play',
                      color: Colors.white,
                      iconSize: 64,
                      icon: Icon(
                        _isPlaying ? Icons.pause_circle : Icons.play_circle,
                      ),
                      onPressed: () => setState(() => _isPlaying = !_isPlaying),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      tooltip: 'Forward 10 seconds',
                      color: Colors.white,
                      iconSize: 36,
                      icon: const Icon(Icons.forward_10),
                      onPressed: () => _seekTo(_position + _skip),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(formatDuration(_position)),
                    Expanded(
                      child: Slider(
                        value: _position.inSeconds.toDouble(),
                        max: duration.inSeconds.toDouble(),
                        semanticFormatterCallback: (v) =>
                            formatDuration(Duration(seconds: v.round())),
                        onChanged: (v) => setState(
                          () => _position = Duration(seconds: v.round()),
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
