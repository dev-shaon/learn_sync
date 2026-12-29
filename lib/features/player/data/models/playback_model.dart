/// The `data` of the `GET /lessons/{id}/playback` response.
class PlaybackModel {
  const PlaybackModel({
    required this.lessonId,
    required this.url,
    required this.hlsUrl,
    required this.urlExpiresAt,
    required this.resumeAt,
    this.sizeBytes,
  });

  final String lessonId;

  /// The whole file. Like [hlsUrl] it holds a token, so never log it.
  final Uri url;

  /// Adapts the quality to the connection. Null when it is not available.
  final Uri? hlsUrl;
  final DateTime urlExpiresAt;
  final Duration resumeAt;

  /// Size of the file at [url]. Null when the server does not know it.
  final int? sizeBytes;

  factory PlaybackModel.fromJson(Map<String, dynamic> json) => PlaybackModel(
    lessonId: json['lessonId'] as String,
    url: Uri.parse(json['url'] as String),
    hlsUrl: switch (json['hlsUrl']) {
      final String value => Uri.parse(value),
      _ => null,
    },
    urlExpiresAt: DateTime.parse(json['urlExpiresAt'] as String),
    resumeAt: Duration(seconds: json['resumeAtSeconds'] as int? ?? 0),
    sizeBytes: json['sizeBytes'] as int?,
  );
}
