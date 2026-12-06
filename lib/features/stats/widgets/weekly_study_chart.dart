import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/stats_summary.dart';
import '../theme/stats_style.dart';
import '../utils/stats_utils.dart';

/// Grafik batang durasi belajar tujuh hari terakhir.
///
/// Setiap hari direpresentasikan satu batang setinggi `durationMinutes`.
/// Batang hari ini disorot dengan warna aksen, hari lain memakai warna batang
/// netral. Bila seluruh durasi bernilai nol, widget menampilkan empty state
/// yang bersih alih-alih grafik kosong.
class WeeklyStudyChart extends StatelessWidget {
  const WeeklyStudyChart({super.key, required this.dailyStats});

  /// Tujuh titik data harian, kronologis dari hari tertua sampai hari ini.
  final List<DailyStudyStat> dailyStats;

  @override
  Widget build(BuildContext context) {
    if (!_hasData) {
      return const _ChartEmptyState();
    }

    final chartMaxY = _resolveChartMaxY();
    final interval = _resolveChartInterval(chartMaxY);
    final todayIndex = _resolveTodayIndex();

    return Semantics(
      label: 'Grafik durasi belajar 7 hari terakhir',
      value: _buildSemanticsValue(),
      container: true,
      child: SizedBox(
        height: StatsStyle.chartHeight,
        child: BarChart(
          _buildChartData(
            context,
            chartMaxY: chartMaxY,
            interval: interval,
            todayIndex: todayIndex,
          ),
          key: const Key('weekly-study-chart'),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        ),
      ),
    );
  }

  /// `true` bila ada minimal satu hari dengan durasi belajar di atas nol.
  bool get _hasData => dailyStats.any((day) => day.durationMinutes > 0);

  /// Batas atas sumbu Y adaptif terhadap durasi harian terpanjang.
  ///
  /// Aturan yang dipakai: maksimum 30/60/120 menit untuk data pendek, lalu
  /// dibulatkan ke kelipatan 60 menit berikutnya agar label sumbu tetap rapi.
  double _resolveChartMaxY() {
    var maxMinutes = 0;
    for (final day in dailyStats) {
      if (day.durationMinutes > maxMinutes) maxMinutes = day.durationMinutes;
    }
    if (maxMinutes <= 0) return 60;
    if (maxMinutes <= 30) return 30;
    if (maxMinutes <= 60) return 60;
    if (maxMinutes <= 120) return 120;
    return ((maxMinutes / 60).ceil() * 60).toDouble();
  }

  /// Interval garis grid dan label sumbu Y; dijaga tetap lebih dari nol agar
  /// `FlGridData` tidak melanggar assert.
  double _resolveChartInterval(double chartMaxY) {
    if (chartMaxY <= 0) return 20;
    return chartMaxY / 3;
  }

  /// Indeks batang "hari ini".
  ///
  /// Bila tanggal hari ini tidak ada pada daftar (mis. data statis pada widget
  /// test), batang terakhir dianggap sebagai hari ini agar tetap ada sorotan.
  int _resolveTodayIndex() {
    if (dailyStats.isEmpty) return -1;
    final now = DateTime.now();
    for (var index = dailyStats.length - 1; index >= 0; index--) {
      if (isSameLocalDay(dailyStats[index].date, now)) return index;
    }
    return dailyStats.length - 1;
  }

  /// Tinggi batang untuk satu hari dalam satuan menit (tidak pernah negatif).
  double _minutesOf(DailyStudyStat day) =>
      day.durationMinutes <= 0 ? 0 : day.durationMinutes.toDouble();

  /// Ringkasan singkat untuk pembaca layar.
  String _buildSemanticsValue() {
    var totalMinutes = 0;
    var totalSessions = 0;
    for (final day in dailyStats) {
      totalMinutes += day.durationMinutes < 0 ? 0 : day.durationMinutes;
      totalSessions += day.sessionCount < 0 ? 0 : day.sessionCount;
    }
    return 'Total ${formatStudyDuration(Duration(minutes: totalMinutes))} '
        'dalam $totalSessions sesi';
  }

  /// Merakit konfigurasi [BarChartData] sesuai token visual [StatsStyle].
  BarChartData _buildChartData(
    BuildContext context, {
    required double chartMaxY,
    required double interval,
    required int todayIndex,
  }) {
    final barColor = StatsStyle.chartBarOf(context);
    final highlightColor = StatsStyle.chartBarHighlightOf(context);
    final highlightLabelColor = StatsStyle.chartHighlightLabelOf(context);
    final trackColor = StatsStyle.progressTrackOf(context);
    final gridColor = StatsStyle.chartGridOf(context);
    final axisLabelColor = StatsStyle.chartAxisLabelOf(context);
    final tooltipBg = StatsStyle.chartTooltipBackgroundOf(context);
    final tooltipFg = StatsStyle.chartTooltipForegroundOf(context);

    final groups = <BarChartGroupData>[
      for (var index = 0; index < dailyStats.length; index++)
        BarChartGroupData(
          x: index,
          barRods: [
            BarChartRodData(
              toY: _minutesOf(dailyStats[index]),
              width: StatsStyle.chartBarWidth,
              color: index == todayIndex ? highlightColor : barColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(StatsStyle.chartBarRadius),
              ),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: chartMaxY,
                color: trackColor,
              ),
            ),
          ],
        ),
    ];

    return BarChartData(
      alignment: BarChartAlignment.spaceAround,
      minY: 0,
      maxY: chartMaxY,
      barGroups: groups,
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: interval,
        getDrawingHorizontalLine: (_) => FlLine(
          color: gridColor,
          strokeWidth: 1,
        ),
      ),
      titlesData: FlTitlesData(
        show: true,
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 34,
            interval: interval,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              space: 6,
              child: Text(
                '${value.toInt()}m',
                style: StatsStyle.captionStyle(context).copyWith(
                  color: axisLabelColor,
                ),
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            interval: 1,
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= dailyStats.length) {
                return const SizedBox.shrink();
              }
              final isToday = index == todayIndex;
              return SideTitleWidget(
                meta: meta,
                space: 8,
                child: Text(
                  weekdayShortLabel(dailyStats[index].date),
                  style: StatsStyle.captionStyle(context).copyWith(
                    color: isToday ? highlightLabelColor : axisLabelColor,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              );
            },
          ),
        ),
      ),
      barTouchData: BarTouchData(
        enabled: true,
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => tooltipBg,
          tooltipPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final index = group.x;
            if (index < 0 || index >= dailyStats.length) return null;
            final day = dailyStats[index];
            return BarTooltipItem(
              '${formatChartTooltipDate(day.date)}\n'
              '${formatStudyDuration(Duration(minutes: rod.toY.round()))}',
              TextStyle(
                color: tooltipFg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Empty state saat seluruh durasi tujuh hari bernilai nol.
///
/// Tinggi minimum disamakan dengan [StatsStyle.chartHeight] agar tinggi kartu
/// tidak melompat ketika data pertama kali muncul. Tinggi memakai batas
/// minimum (bukan tinggi mati) supaya teks tetap muat pada layar sempit
/// sehingga tidak pernah terjadi overflow.
class _ChartEmptyState extends StatelessWidget {
  const _ChartEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('chart-empty-state'),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: StatsStyle.chartHeight),
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: StatsStyle.minTouchTarget,
            height: StatsStyle.minTouchTarget,
            decoration: BoxDecoration(
              color: StatsStyle.panelSurfaceOf(context),
              borderRadius: BorderRadius.circular(StatsStyle.radiusPanel),
            ),
            child: Icon(
              Icons.insights_outlined,
              color: StatsStyle.iconMutedOf(context),
              size: 24,
            ),
          ),
          const SizedBox(height: StatsStyle.elementGap),
          Text(
            'Belum ada sesi belajar',
            style: StatsStyle.cardTitleStyle(context).copyWith(fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Selesaikan sesi fokus di Timer untuk melihat grafik.',
              style: StatsStyle.captionStyle(context),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
