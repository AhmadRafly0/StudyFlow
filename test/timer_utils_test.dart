import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/timer_utils.dart';

void main() {
  group('formatDuration', () {
    test('nol menghasilkan 00:00:00', () {
      expect(formatDuration(Duration.zero), '00:00:00');
    });

    test('menit dan detik diisi dua digit', () {
      expect(formatDuration(const Duration(minutes: 25, seconds: 30)), '00:25:30');
      expect(formatDuration(const Duration(seconds: 5)), '00:00:05');
    });

    test('jam lebih dari 99 tetap utuh', () {
      expect(
        formatDuration(const Duration(hours: 2, minutes: 3, seconds: 4)),
        '02:03:04',
      );
      expect(
        formatDuration(const Duration(hours: 100, minutes: 1, seconds: 2)),
        '100:01:02',
      );
    });
  });

  group('formatSeconds', () {
    test('total detik dikonversi ke HH:MM:SS', () {
      expect(formatSeconds(0), '00:00:00');
      expect(formatSeconds(65), '00:01:05');
      expect(formatSeconds(1530), '00:25:30');
      expect(formatSeconds(3600 + 61), '01:01:01');
    });
  });
}
