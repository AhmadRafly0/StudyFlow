import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/stats_summary.dart';
import '../theme/stats_style.dart';
import '../utils/stats_utils.dart';

/// Dua kartu ringkasan statistik belajar 7 hari terakhir.
///
/// Kartu disusun vertikal dengan jarak [StatsStyle.elementGap] dan memakai
/// gaya flat tanpa shadow. Kartu pertama merangkum total durasi belajar,
/// sedangkan kartu kedua menampilkan persentase tugas selesai beserta progress
/// bar tipis. Kedua kartu aman ditampilkan saat data masih kosong (0 menit /
/// 0 tugas).
class StatsSummaryCards extends StatelessWidget {
  const StatsSummaryCards({super.key, required this.summary});

  /// Ringkasan statistik yang ditampilkan pada kedua kartu.
  final StudyStatsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final categories = AppCategoryColors.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SummaryCard(
          cardKey: const Key('stats-summary-study-card'),
          icon: Icons.timer_outlined,
          iconBackgroundColor: categories.focusContainer,
          iconColor: categories.focusOnContainer,
          title: 'Total Jam Belajar Minggu Ini',
          value: formatStudyDuration(summary.totalDuration),
          caption: '${summary.totalSessions} sesi • 7 hari terakhir',
        ),
        const SizedBox(height: StatsStyle.elementGap),
        _SummaryCard(
          cardKey: const Key('stats-summary-tasks-card'),
          icon: Icons.checklist_rounded,
          iconBackgroundColor: colors.primaryContainer,
          iconColor: colors.primary,
          title: 'Persentase Tugas Selesai',
          value: '${summary.completionPercentage}%',
          caption: summary.totalTasks == 0
              ? 'Belum ada tugas'
              : '${summary.completedTasks} dari ${summary.totalTasks} tugas',
          progress: summary.completionPercentage / 100,
        ),
      ],
    );
  }
}

/// Satu kartu ringkasan flat berisi ikon, judul, nilai besar, caption, dan
/// progress bar opsional.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.cardKey,
    required this.icon,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.caption,
    this.progress,
  });

  /// Key kartu, dipakai widget test QA untuk menemukan kartu tertentu.
  final Key cardKey;

  /// Ikon dekoratif di sisi kiri judul.
  final IconData icon;

  /// Warna latar kotak ikon.
  final Color iconBackgroundColor;

  /// Warna ikon di dalam kotak ikon.
  final Color iconColor;

  /// Judul kartu, mis. "Total Jam Belajar Minggu Ini".
  final String title;

  /// Nilai utama yang ditonjolkan, mis. "2 jam 30 mnt" atau "75%".
  final String value;

  /// Keterangan pendukung di bawah nilai.
  final String caption;

  /// Nilai progress 0..1; `null` bila kartu tidak menampilkan progress bar.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    // Nilai dari provider sudah 0..100, tetapi tetap dijepit agar progress
    // bar tidak pernah menerima nilai di luar rentang yang valid.
    final progressValue = progress?.clamp(0.0, 1.0).toDouble();

    return Container(
      key: cardKey,
      width: double.infinity,
      padding: const EdgeInsets.all(StatsStyle.cardPadding),
      decoration: StatsStyle.cardDecorationOf(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: StatsStyle.minTouchTarget,
                height: StatsStyle.minTouchTarget,
                decoration: BoxDecoration(
                  color: iconBackgroundColor,
                  borderRadius: BorderRadius.circular(StatsStyle.radiusPanel),
                ),
                child: Icon(icon, size: 24, color: iconColor),
              ),
              const SizedBox(width: StatsStyle.elementGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: StatsStyle.bodyStyle(context).copyWith(
                        color: StatsStyle.labelMutedOf(context),
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: StatsStyle.valueStyle(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: StatsStyle.elementGap),
          Text(
            caption,
            style: StatsStyle.captionStyle(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (progressValue != null) ...[
            const SizedBox(height: 8),
            _SegmentedProgressBar(
              key: const Key('stats-tasks-progress'),
              value: progressValue,
            ),
          ],
        ],
      ),
    );
  }
}

/// Progress bar bersegmen (4 bagian) mengikuti desain asli layar Statistik.
///
/// Tiap segmen diisi sebagian sesuai proporsi [value] (0..1) sehingga tetap
/// tampak kontinu, bukan hanya penuh/kosong per segmen.
class _SegmentedProgressBar extends StatelessWidget {
  const _SegmentedProgressBar({super.key, required this.value});

  /// Nilai progress 0..1.
  final double value;

  /// Jumlah segmen pada desain asli.
  static const int _segmentCount = 4;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final valueColor = StatsStyle.progressValueOf(context);
    final trackColor = StatsStyle.progressTrackOf(context);

    return Row(
      children: List<Widget>.generate(_segmentCount, (index) {
        final filledFactor = (clamped * _segmentCount - index)
            .clamp(0.0, 1.0)
            .toDouble();
        final filled = (filledFactor * 1000).round();
        final empty = 1000 - filled;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == _segmentCount - 1 ? 0 : 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: Row(
                  children: [
                    if (filled > 0)
                      Expanded(
                        flex: filled,
                        child: Container(color: valueColor),
                      ),
                    if (empty > 0)
                      Expanded(
                        flex: empty,
                        child: Container(color: trackColor),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
