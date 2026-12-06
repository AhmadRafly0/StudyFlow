import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/task_model.dart';
import '../providers/stats_provider.dart';
import '../theme/stats_style.dart';
import '../utils/stats_utils.dart';
import '../widgets/stats_summary_cards.dart';
import '../widgets/weekly_study_chart.dart';

/// Layar Statistik: ringkasan belajar 7 hari terakhir dan grafik aktivitas.
///
/// Provider dapat disuntikkan lewat [provider] atau `Provider<StatsProvider>`
/// ancestor untuk kebutuhan widget test. Bila tidak tersedia, layar membuat
/// [StatsProvider] sendiri dan bertanggung jawab membuangnya saat di-dispose.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, this.provider});

  /// Provider statistik opsional; dipakai widget test agar tidak bergantung
  /// pada Firebase.
  final StatsProvider? provider;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late final StatsProvider _provider;

  /// `true` bila provider dibuat oleh layar ini sehingga layar juga pemilik
  /// siklus hidupnya (harus di-dispose sendiri).
  late final bool _ownsProvider;

  @override
  void initState() {
    super.initState();
    final externalProvider = widget.provider ?? _readStatsProvider(context);
    _provider = externalProvider ?? StatsProvider();
    _ownsProvider = externalProvider == null;
    _provider.startListening();
  }

  /// Membaca [StatsProvider] dari ancestor provider; `null` bila tidak ada.
  static StatsProvider? _readStatsProvider(BuildContext context) {
    try {
      return context.read<StatsProvider>();
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    // Provider yang disuntikkan tetap dimiliki pemanggil, jadi tidak dibuang
    // di sini agar tidak terjadi double dispose pada widget test.
    if (_ownsProvider) {
      _provider.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StatsProvider>.value(
      value: _provider,
      child: Scaffold(
        backgroundColor: StatsStyle.pageBackgroundOf(context),
        appBar: AppBar(
          title: const Text('Statistik'),
          backgroundColor: StatsStyle.pageBackgroundOf(context),
          foregroundColor: StatsStyle.titleOf(context),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(
          top: false,
          child: Consumer<StatsProvider>(
            builder: (context, provider, _) => _buildBody(context, provider),
          ),
        ),
      ),
    );
  }

  /// Memilih tampilan sesuai state provider dengan urutan prioritas:
  /// error, loading awal, lalu konten.
  Widget _buildBody(BuildContext context, StatsProvider provider) {
    final errorMessage = provider.errorMessage;
    if (errorMessage != null) {
      return _StatsErrorState(message: errorMessage, onRetry: provider.refresh);
    }

    if (!provider.hasLoadedOnce) {
      return const Center(
        child: CircularProgressIndicator(key: Key('stats-loading')),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.refresh,
      color: StatsStyle.solidButtonOf(context),
      backgroundColor: StatsStyle.cardSurfaceOf(context),
      child: ListView(
        key: const Key('stats-content'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(StatsStyle.pagePadding),
        children: [
          StatsSummaryCards(summary: provider.summary),
          const SizedBox(height: StatsStyle.sectionGap),
          Text(
            'Aktivitas 7 Hari Terakhir',
            style: StatsStyle.sectionTitleStyle(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: StatsStyle.elementGap),
          Container(
            decoration: StatsStyle.cardDecorationOf(context),
            padding: const EdgeInsets.all(StatsStyle.cardPadding),
            child: WeeklyStudyChart(dailyStats: provider.dailyStats),
          ),
          const SizedBox(height: StatsStyle.sectionGap),
          Text(
            'History Tugas',
            style: StatsStyle.sectionTitleStyle(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: StatsStyle.elementGap),
          _TaskHistorySection(tasks: provider.tasks),
        ],
      ),
    );
  }
}

/// Seksi "History Tugas": ringkasan maksimal tiga tugas terakhir.
///
/// Data berasal langsung dari koleksi tugas milik user (read-only) sehingga
/// tidak ada data contoh/dummy.
class _TaskHistorySection extends StatelessWidget {
  const _TaskHistorySection({required this.tasks});

  /// Daftar tugas milik user, terbaru lebih dulu.
  final List<TaskModel> tasks;

  /// Maksimal baris tugas yang ditampilkan agar kartu tetap ringkas.
  static const int _maxItems = 3;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return Container(
        key: const Key('task-history-empty'),
        width: double.infinity,
        padding: const EdgeInsets.all(StatsStyle.cardPadding),
        decoration: StatsStyle.cardDecorationOf(context),
        child: Row(
          children: [
            Icon(
              Icons.assignment_outlined,
              size: 20,
              color: StatsStyle.iconMutedOf(context),
            ),
            const SizedBox(width: StatsStyle.elementGap),
            Expanded(
              child: Text(
                'Belum ada tugas untuk ditampilkan.',
                style: StatsStyle.bodyStyle(context),
              ),
            ),
          ],
        ),
      );
    }

    final items = tasks.take(_maxItems).toList(growable: false);
    return Container(
      key: const Key('task-history-section'),
      width: double.infinity,
      padding: const EdgeInsets.all(StatsStyle.cardPadding),
      decoration: StatsStyle.cardDecorationOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const SizedBox(height: StatsStyle.elementGap),
            _TaskHistoryRow(index: index + 1, task: items[index]),
          ],
        ],
      ),
    );
  }
}

/// Satu baris tugas pada seksi "History Tugas".
class _TaskHistoryRow extends StatelessWidget {
  const _TaskHistoryRow({required this.index, required this.task});

  /// Nomor urut tampilan (1..3).
  final int index;

  /// Data tugas yang ditampilkan.
  final TaskModel task;

  @override
  Widget build(BuildContext context) {
    final categories = AppCategoryColors.of(context);
    final selesai = task.isDone;
    final judul = task.title.trim();
    final mapel = task.subject.trim();
    final keterangan = mapel.isEmpty
        ? formatShortDateId(task.deadline)
        : '$mapel • ${formatShortDateId(task.deadline)}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: StatsStyle.panelSurfaceOf(context),
            borderRadius: BorderRadius.circular(StatsStyle.radiusBadge),
          ),
          child: Text(
            '$index',
            style: StatsStyle.captionStyle(context)
                .copyWith(fontWeight: FontWeight.w700, color: StatsStyle.inkOf(context)),
          ),
        ),
        const SizedBox(width: StatsStyle.elementGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                judul.isEmpty ? 'Tanpa judul' : judul,
                style: StatsStyle.bodyStyle(
                  context,
                ).copyWith(fontWeight: FontWeight.w600, color: StatsStyle.inkOf(context)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                keterangan,
                style: StatsStyle.captionStyle(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: selesai
                ? categories.focusContainer
                : StatsStyle.panelSurfaceOf(context),
            borderRadius: BorderRadius.circular(StatsStyle.radiusBadge),
          ),
          child: Text(
            selesai ? 'Selesai' : 'Belum selesai',
            style: StatsStyle.captionStyle(context).copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: selesai
                  ? categories.focusOnContainer
                  : StatsStyle.labelMutedOf(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tampilan error saat stream statistik gagal dimuat.
class _StatsErrorState extends StatelessWidget {
  const _StatsErrorState({required this.message, required this.onRetry});

  /// Pesan error ramah pengguna dari provider.
  final String message;

  /// Aksi memuat ulang data statistik.
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      key: const Key('stats-error'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(StatsStyle.sectionGap),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(StatsStyle.radiusCard),
              ),
              child: Icon(
                Icons.cloud_off_rounded,
                size: 28,
                color: colors.error,
              ),
            ),
            const SizedBox(height: StatsStyle.elementGap),
            Text(
              'Gagal memuat statistik',
              style: StatsStyle.cardTitleStyle(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: StatsStyle.bodyStyle(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: StatsStyle.sectionGap),
            FilledButton(
              key: const Key('stats-retry-button'),
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: StatsStyle.solidButtonOf(context),
                foregroundColor: StatsStyle.onPrimaryOf(context),
                minimumSize: const Size(0, StatsStyle.minTouchTarget),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(StatsStyle.radiusButton),
                ),
              ),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
