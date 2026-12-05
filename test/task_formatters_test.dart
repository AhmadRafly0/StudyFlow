import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/tasks/task_formatters.dart';
import 'package:studyflow/models/task_model.dart';

void main() {
  group('formatTaskDeadline', () {
    final fixedNow = DateTime(2026, 5, 12, 10, 0);

    test('tanggal hari ini memakai awalan Hari ini', () {
      final deadline = DateTime(2026, 5, 12, 23, 59);
      expect(formatTaskDeadline(deadline, now: fixedNow), 'Hari ini, 23.59');
    });

    test('tanggal besok memakai awalan Besok', () {
      final deadline = DateTime(2026, 5, 13, 8, 5);
      expect(formatTaskDeadline(deadline, now: fixedNow), 'Besok, 08.05');
    });

    test('tanggal lain menampilkan tanggal lengkap Indonesia dan jam', () {
      final later = DateTime(2026, 8, 20, 14, 30);
      final earlier = DateTime(2026, 5, 11, 9, 0);
      expect(formatTaskDeadline(later, now: fixedNow), '20 Agu 2026, 14.30');
      expect(formatTaskDeadline(earlier, now: fixedNow), '11 Mei 2026, 09.00');
    });
  });

  group('formatTaskDate', () {
    test('memformat tanggal memakai singkatan bulan Indonesia', () {
      expect(formatTaskDate(DateTime(2026, 1, 5)), '5 Jan 2026');
      expect(formatTaskDate(DateTime(2026, 5, 12)), '12 Mei 2026');
      expect(formatTaskDate(DateTime(2026, 8, 17)), '17 Agu 2026');
      expect(formatTaskDate(DateTime(2026, 10, 28)), '28 Okt 2026');
      expect(formatTaskDate(DateTime(2026, 12, 31)), '31 Des 2026');
    });
  });

  group('taskPriorityLabel', () {
    test('memetakan semua nilai prioritas beserta fallback default', () {
      expect(taskPriorityLabel(TaskPriority.low), 'Rendah');
      expect(taskPriorityLabel(TaskPriority.medium), 'Sedang');
      expect(taskPriorityLabel(TaskPriority.high), 'Tinggi');
      expect(taskPriorityLabel('unknown'), 'Sedang');
    });
  });
}
