enum DownloadStatus { none, downloading, downloaded }

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.duration,
    required this.sizeMb,
    this.lastPosition = Duration.zero,
    this.isCompleted = false,
    this.downloadStatus = DownloadStatus.none,
    this.downloadProgress = 0,
    this.isArticle = false,
    this.content,
  });

  final String id;
  final String title;
  final Duration duration;

  /// Zero when the size is unknown.
  final int sizeMb;
  final Duration lastPosition;
  final bool isCompleted;
  final DownloadStatus downloadStatus;

  /// From 0 to 1; only meaningful while downloading.
  final double downloadProgress;

  /// Has [content] to read instead of something to play.
  final bool isArticle;
  final String? content;

  bool get isDownloaded => downloadStatus == DownloadStatus.downloaded;

  Lesson copyWith({
    Duration? lastPosition,
    bool? isCompleted,
    DownloadStatus? downloadStatus,
    double? downloadProgress,
  }) {
    return Lesson(
      id: id,
      title: title,
      duration: duration,
      sizeMb: sizeMb,
      lastPosition: lastPosition ?? this.lastPosition,
      isCompleted: isCompleted ?? this.isCompleted,
      downloadStatus: downloadStatus ?? this.downloadStatus,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      isArticle: isArticle,
      content: content,
    );
  }
}
