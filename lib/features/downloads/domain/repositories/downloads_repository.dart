import 'dart:io';

abstract interface class DownloadsRepository {
  /// Downloads the video of a lesson and completes when it can be watched
  /// offline, or when it was removed. A lost connection only pauses it. Throws
  /// a `Failure` when it cannot continue.
  Future<void> download(String lessonId);

  /// Continues every unfinished download, such as after a restart or when the
  /// connection is back.
  Future<void> resume();

  /// Cancels a running download or deletes a finished one.
  Future<void> remove(String lessonId);

  /// Stops every transfer. What was received is kept for [resume].
  Future<void> pause();

  /// Cancels and deletes every download.
  Future<void> removeAll();

  /// The downloaded video, or null when it has to be watched online.
  Future<File?> downloadedVideo(String lessonId);
}
