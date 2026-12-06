import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../services/auth_service.dart';
import '../models/stats_summary.dart';
import '../providers/stats_provider.dart';
import '../theme/stats_style.dart';
import '../utils/stats_utils.dart';

/// Fungsi pemuat data profil berdasarkan `uid` user.
///
/// Dipakai untuk injeksi pada widget test agar layar tidak perlu menyentuh
/// Firebase; implementasi default membaca dokumen `users/{uid}`.
typedef ProfileLoader = Future<UserProfileData> Function(String uid);

/// Halaman **Profil & Akun**: ringkasan identitas user dan aksi logout.
///
/// Sumber data utama adalah [AuthService.currentUser] (`displayName` dan
/// `email`). Bila data tersebut belum diisi, layar mencoba membaca dokumen
/// `users/{uid}` dari Firestore sebagai fallback read-only. Semua kegagalan
/// baca diabaikan (try/catch) sehingga halaman tidak pernah crash dan tetap
/// menampilkan data seadanya dengan nama jatuh ke "Pengguna".
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.authService,
    this.profileLoader,
    this.statsProvider,
  });

  /// Layanan auth yang dipakai halaman ini.
  ///
  /// Bila `null`, diambil dari `Provider<AuthService>` terdekat; parameter ini
  /// disediakan agar widget test dapat memakai fake [AuthService].
  final AuthService? authService;

  /// Pemuat profil alternatif untuk widget test.
  ///
  /// Bila `null`, halaman membaca dokumen `users/{uid}` dari Firestore.
  final ProfileLoader? profileLoader;

  /// Provider statistik untuk kartu metrik ringkas.
  ///
  /// Bila `null`, layar mencoba membaca `Provider<StatsProvider>` dari ancestor
  /// lalu membuat [StatsProvider] sendiri bila belum tersedia.
  final StatsProvider? statsProvider;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  AuthService? _auth;
  UserProfileData _profile = const UserProfileData(name: '', email: '');
  bool _isLoggingOut = false;
  late final StatsProvider _stats;
  late final bool _ownsStats;

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? _readAuthService(context);
    // Tampilkan data dari Auth lebih dulu agar layar langsung terisi.
    _profile = _profileFromAuth();
    _loadRemoteProfile();
    final externalStats = widget.statsProvider ?? _readStatsProvider(context);
    _stats = externalStats ?? StatsProvider();
    _ownsStats = externalStats == null;
    _stats.startListening();
  }

  @override
  void dispose() {
    // Provider yang disuntikkan tetap dimiliki pemanggil (widget test).
    if (_ownsStats) {
      _stats.dispose();
    }
    super.dispose();
  }

  /// Membaca [AuthService] dari provider; `null` bila tidak tersedia.
  ///
  /// Dipakai agar halaman tetap dapat dirender (dengan data kosong) pada
  /// lingkungan test yang tidak memasang provider.
  static AuthService? _readAuthService(BuildContext context) {
    try {
      return context.read<AuthService>();
    } catch (_) {
      return null;
    }
  }

  /// Membaca [StatsProvider] dari ancestor provider; `null` bila tidak ada.
  static StatsProvider? _readStatsProvider(BuildContext context) {
    try {
      return context.read<StatsProvider>();
    } catch (_) {
      return null;
    }
  }

  /// Data profil sementara dari sesi Firebase Auth yang sedang aktif.
  UserProfileData _profileFromAuth() {
    final user = _auth?.currentUser;
    return UserProfileData(
      name: user?.displayName ?? '',
      email: user?.email ?? '',
    );
  }

  /// Melengkapi profil dari [ProfileLoader] (default: Firestore).
  ///
  /// Nama/email dari Auth selalu diprioritaskan; nilai dari Firestore hanya
  /// mengisi bagian yang masih kosong sekaligus mengambil `createdAt`.
  Future<void> _loadRemoteProfile() async {
    final uid = _auth?.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    final loader = widget.profileLoader ?? _loadProfileFromFirestore;
    final UserProfileData remote;
    try {
      remote = await loader(uid);
    } catch (_) {
      // Fallback read-only bersifat opsional; kegagalan diabaikan.
      return;
    }
    if (!mounted) return;

    setState(() {
      _profile = UserProfileData(
        name: _profile.name.trim().isEmpty ? remote.name : _profile.name,
        email: _profile.email.trim().isEmpty ? remote.email : _profile.email,
        joinedAt: remote.joinedAt,
      );
    });
  }

  /// Loader default: membaca dokumen `users/{uid}` sekali (read-only).
  static Future<UserProfileData> _loadProfileFromFirestore(String uid) async {
    final snapshot = await FirebaseFirestore.instance
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    final name = data['name'];
    final email = data['email'];
    return UserProfileData(
      name: name is String ? name.trim() : '',
      email: email is String ? email.trim() : '',
      joinedAt: _parseJoinedAt(data['createdAt']),
    );
  }

  /// Mengubah nilai `createdAt` Firestore menjadi [DateTime] bila dikenali.
  static DateTime? _parseJoinedAt(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  /// Menampilkan dialog konfirmasi lalu menjalankan logout bila disetujui.
  Future<void> _askLogout() async {
    if (_isLoggingOut) return;
    final colors = Theme.of(context).colorScheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar dari akun?'),
          content: const Text('Anda akan keluar dari sesi ini. Lanjutkan?'),
          actions: [
            TextButton(
              key: const Key('profile-logout-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('profile-logout-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await _performLogout();
  }

  /// Menjalankan `signOut()` dengan indikator loading dan penanganan gagal.
  Future<void> _performLogout() async {
    if (_isLoggingOut) return;
    // Navigator disimpan sebelum await agar aman dari perubahan konteks.
    final navigator = Navigator.of(context);
    final auth = _auth;
    if (auth == null) {
      _showLogoutError();
      return;
    }

    setState(() => _isLoggingOut = true);
    if (_ownsStats) {
      _stats.clear();
    }
    try {
      await auth.signOut();
    } catch (_) {
      if (!mounted) return;
      if (_ownsStats) {
        _stats.startListening();
      }
      setState(() => _isLoggingOut = false);
      _showLogoutError();
      return;
    }
    if (!mounted) return;

    // Lepas status loading sebelum menutup layar agar tidak ada indikator yang
    // tertinggal seandainya layar ini merupakan route pertama (mis. pada test).
    setState(() => _isLoggingOut = false);
    // AuthGate mendengarkan authStateChanges sehingga otomatis menampilkan
    // LoginScreen; popUntil menutup layar ini beserta layar di atasnya.
    navigator.popUntil((route) => route.isFirst);
  }

  /// Menampilkan pesan gagal logout tanpa membocorkan detail teknis.
  void _showLogoutError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Gagal keluar. Coba lagi.')));
  }

  @override
  Widget build(BuildContext context) {
    final email = _profile.email.trim();
    final joinedAt = _profile.joinedAt;

    return Scaffold(
      backgroundColor: StatsStyle.pageBackgroundOf(context),
      appBar: AppBar(
        title: const Text('Profil & Akun'),
        backgroundColor: StatsStyle.pageBackgroundOf(context),
        foregroundColor: StatsStyle.titleOf(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(StatsStyle.pagePadding),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(context, email, joinedAt),
                        const SizedBox(height: StatsStyle.sectionGap),
                        _buildMetricsCard(context),
                        const SizedBox(height: StatsStyle.sectionGap),
                        Divider(
                          color: StatsStyle.dividerOf(context),
                          height: 1,
                        ),
                        const SizedBox(height: StatsStyle.sectionGap),
                        Text(
                          'Informasi Akun',
                          style: StatsStyle.sectionTitleStyle(context),
                        ),
                        const SizedBox(height: StatsStyle.elementGap),
                        _buildInfoRow(
                          context,
                          label: 'Nama',
                          value: _profile.displayName,
                        ),
                        const SizedBox(height: StatsStyle.elementGap),
                        _buildInfoRow(
                          context,
                          label: 'Email',
                          value: email.isEmpty ? '-' : email,
                        ),
                        if (joinedAt != null) ...[
                          const SizedBox(height: StatsStyle.elementGap),
                          _buildInfoRow(
                            context,
                            label: 'Bergabung sejak',
                            value: formatLongDateId(joinedAt),
                          ),
                        ],
                        const SizedBox(height: StatsStyle.sectionGap),
                        _buildInfoPanel(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Tombol logout dipin di bawah agar selalu terjangkau tanpa perlu
            // menggulir, sedangkan konten profil di atasnya tetap scrollable.
            Divider(color: StatsStyle.dividerOf(context), height: 1),
            Padding(
              padding: const EdgeInsets.all(StatsStyle.pagePadding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _buildLogoutButton(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartu metrik ringkas bergaya desain asli layar Profil.
  ///
  /// Angka diambil dari [StatsProvider] yang juga dipakai layar Statistik,
  /// sehingga total jam belajar tidak dihitung ulang di halaman ini.
  Widget _buildMetricsCard(BuildContext context) {
    return ListenableBuilder(
      listenable: _stats,
      builder: (context, _) {
        final summary = _stats.summary;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(StatsStyle.cardPadding),
          decoration: StatsStyle.cardDecorationOf(context),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MetricColumn(
                columnKey: const Key('profile-metric-total-hours'),
                value: formatStudyDurationCompact(summary.allTimeDuration),
                label: 'Total Jam',
              ),
              const SizedBox(width: StatsStyle.elementGap),
              _MetricColumn(
                columnKey: const Key('profile-metric-tasks'),
                value: '${summary.completedTasks}',
                label: 'Tugas Selesai',
              ),
              const SizedBox(width: StatsStyle.elementGap),
              _MetricColumn(
                columnKey: const Key('profile-metric-sessions'),
                value: '${summary.allTimeSessions}',
                label: 'Sesi Belajar',
              ),
              const SizedBox(width: StatsStyle.elementGap),
              _MetricColumn(
                columnKey: const Key('profile-metric-week'),
                value: formatStudyDurationCompact(summary.totalDuration),
                label: 'Minggu Ini',
              ),
            ],
          ),
        );
      },
    );
  }

  /// Avatar inisial, nama, email, dan tanggal bergabung.
  Widget _buildHeader(BuildContext context, String email, DateTime? joinedAt) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        CircleAvatar(
          key: const Key('profile-avatar'),
          radius: 48,
          backgroundColor: colors.primaryContainer,
          child: Text(
            _profile.initials,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: colors.primary,
            ),
          ),
        ),
        const SizedBox(height: StatsStyle.elementGap),
        Text(
          _profile.displayName,
          key: const Key('profile-name'),
          textAlign: TextAlign.center,
          style: StatsStyle.sectionTitleStyle(context).copyWith(fontSize: 24),
        ),
        const SizedBox(height: 4),
        Text(
          email,
          key: const Key('profile-email'),
          textAlign: TextAlign.center,
          style: StatsStyle.bodyStyle(context),
        ),
        if (joinedAt != null) ...[
          const SizedBox(height: StatsStyle.elementGap),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: StatsStyle.iconMutedOf(context),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Bergabung sejak ${formatLongDateId(joinedAt)}',
                  style: StatsStyle.captionStyle(context),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Satu baris label/nilai pada seksi "Informasi Akun".
  ///
  /// Tingginya minimal [StatsStyle.minTouchTarget] agar mudah dibaca dan tetap
  /// nyaman pada layar sempit 360dp.
  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: StatsStyle.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 128,
              child: Text(
                label,
                style: StatsStyle.bodyStyle(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: StatsStyle.labelMutedOf(context),
                ),
              ),
            ),
            const SizedBox(width: StatsStyle.elementGap),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: StatsStyle.bodyStyle(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Panel informasi ringkas tentang penyimpanan data (tanpa data dummy).
  Widget _buildInfoPanel(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(StatsStyle.cardPadding),
      decoration: StatsStyle.cardDecorationOf(
        context,
        color: StatsStyle.panelSurfaceOf(context),
        radius: StatsStyle.radiusPanel,
        bordered: false,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 20,
            color: StatsStyle.iconMutedOf(context),
          ),
          const SizedBox(width: StatsStyle.elementGap),
          Expanded(
            child: Text(
              'Data belajar Anda tersimpan pada akun Firebase ini.',
              style: StatsStyle.bodyStyle(context),
            ),
          ),
        ],
      ),
    );
  }

  /// Tombol logout penuh lebar dengan indikator loading saat proses.
  Widget _buildLogoutButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      height: StatsStyle.minTouchTarget,
      child: FilledButton.icon(
        key: const Key('profile-logout-button'),
        onPressed: _isLoggingOut ? null : _askLogout,
        style: FilledButton.styleFrom(
          backgroundColor: colors.error,
          foregroundColor: colors.onError,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(StatsStyle.radiusButton),
          ),
        ),
        icon: _isLoggingOut
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  key: const Key('profile-logout-loading'),
                  strokeWidth: 2,
                  color: colors.onError,
                ),
              )
            : const Icon(Icons.logout_rounded),
        label: const Text('Logout'),
      ),
    );
  }
}

/// Satu kolom metrik ringkas pada kartu metrik profil.
class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.columnKey,
    required this.value,
    required this.label,
  });

  /// Key kolom agar mudah ditemukan widget test.
  final Key columnKey;

  /// Nilai utama, mis. `60 Jam`.
  final String value;

  /// Label pendukung, mis. `Total Jam`.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        key: columnKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: StatsStyle.sectionTitleStyle(context)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: StatsStyle.captionStyle(context), maxLines: 2),
        ],
      ),
    );
  }
}
