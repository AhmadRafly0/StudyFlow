/// Format durasi menjadi 'HH:MM:SS' (mis. 25 menit 30 detik -> '00:25:30').
String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(hours)}:${two(minutes)}:${two(seconds)}';
}

/// Format durasi dari total detik (dipakai untuk riwayat sesi).
String formatSeconds(int totalSeconds) =>
    formatDuration(Duration(seconds: totalSeconds));
