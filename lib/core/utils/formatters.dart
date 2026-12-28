String formatDuration(Duration value) {
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = value.inMinutes.remainder(60);
  final seconds = two(value.inSeconds.remainder(60));
  return value.inHours > 0
      ? '${value.inHours}:${two(minutes)}:$seconds'
      : '$minutes:$seconds';
}

String formatPercent(double fraction) => '${(fraction * 100).round()}%';
