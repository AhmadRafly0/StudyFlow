import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/schedule_model.dart';
import '../providers/schedule_provider.dart';
import 'schedule_form_screen.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  // Daftar nama hari.
  static const List<String> _days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  // Hari yang sedang dipilih.
  late int _selectedDay;

  static ScheduleProvider? _readScheduleProvider(BuildContext context) {
    try {
      return context.read<ScheduleProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static ScheduleProvider? _watchScheduleProvider(BuildContext context) {
    try {
      return context.watch<ScheduleProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();

    // Secara default, pilih hari sesuai hari sekarang.
    _selectedDay = DateTime.now().weekday;

    // Mulai mendengarkan perubahan data Firestore.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _readScheduleProvider(context)?.startListening();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = _watchScheduleProvider(context);
    if (provider == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8F8F8),
        body: Center(
          child: Text('Silakan masuk untuk melihat jadwal.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),

      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header halaman.
            _buildHeader(),

            const SizedBox(height: 24),

            // Pemilihan hari.
            _buildDaySelector(),

            const SizedBox(height: 24),

            // Judul daftar jadwal.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Daftar Jadwal',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF222222),
                    ),
                  ),
                  Text(
                    _days[_selectedDay - 1],
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Daftar jadwal dari Provider.
            Expanded(
              child: _buildScheduleBody(provider),
            ),
          ],
        ),
      ),

      // Tombol tambah jadwal.
      floatingActionButton: FloatingActionButton(
        heroTag: 'schedule-add-fab',
        tooltip: 'Tambah jadwal',
        onPressed: _onAddSchedule,
        backgroundColor: const Color(0xFF222222),
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }

  Widget _buildScheduleBody(ScheduleProvider provider) {
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null) {
      return _buildErrorState(provider);
    }

    final schedules = provider.getSchedulesByDay(_selectedDay);

    if (schedules.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      itemCount: schedules.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _buildScheduleCard(schedules[index]);
      },
    );
  }

  // Header halaman Jadwal Kuliah.
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jadwal Kuliah',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF222222),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Atur dan pantau jadwal perkuliahanmu',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.calendar_month_outlined,
              size: 24,
              color: Color(0xFF222222),
            ),
          ),
        ],
      ),
    );
  }

  // Widget pemilihan hari Senin sampai Minggu.
  Widget _buildDaySelector() {
    return SizedBox(
      height: 76,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: _days.length,
        separatorBuilder: (context, index) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final dayNumber = index + 1;
          final isSelected = _selectedDay == dayNumber;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedDay = dayNumber;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 47,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF222222) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF222222)
                      : const Color(0xFFEAEAEA),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _days[index].substring(0, 3),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? Colors.white70 : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$dayNumber',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF222222),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Widget kartu jadwal kuliah.
  Widget _buildScheduleCard(ScheduleModel schedule) {
    final scheduleColor = Color(schedule.color);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAEAEA)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // Garis warna di sisi kiri kartu.
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: scheduleColor,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nama mata kuliah.
                    Text(
                      schedule.subject,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF222222),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Informasi waktu.
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 15,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${schedule.startTime} - ${schedule.endTime}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 7),

                    // Informasi ruangan.
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          schedule.room.isEmpty
                              ? 'Ruangan belum ditentukan'
                              : schedule.room,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Tombol opsi jadwal.
            IconButton(
              onPressed: () {
                _showScheduleOptions(schedule);
              },
              icon: const Icon(Icons.more_vert, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // Tampilan ketika belum ada jadwal.
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 35),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFEAEAEA)),
              ),
              child: Icon(
                Icons.calendar_today_outlined,
                size: 38,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Belum Ada Jadwal',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFF222222),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Belum ada jadwal kuliah untuk hari '
              '${_days[_selectedDay - 1]}. '
              'Tambahkan jadwal baru untuk mengaturnya.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Tampilan ketika terjadi error mengambil data.
  Widget _buildErrorState(ScheduleProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 40, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(provider.errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                provider.startListening(force: true);
              },
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  // Menampilkan pilihan aksi pada kartu jadwal.
  void _showScheduleOptions(ScheduleModel schedule) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit Jadwal'),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ScheduleFormScreen(
                          schedule: schedule,
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text(
                    'Hapus Jadwal',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _confirmDeleteSchedule(schedule);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Konfirmasi sebelum menghapus jadwal.
  Future<void> _confirmDeleteSchedule(ScheduleModel schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Jadwal?'),
          content: Text(
            'Apakah kamu yakin ingin menghapus '
            'jadwal ${schedule.subject}?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Hapus', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final provider = _readScheduleProvider(context);
    if (provider == null) return;

    try {
      await provider.deleteSchedule(schedule.id);

      if (!mounted) return;

      _showSnackBar('Jadwal berhasil dihapus.');
    } catch (error) {
      if (!mounted) return;

      _showSnackBar('Gagal menghapus jadwal: $error');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Buka form untuk menambahkan jadwal baru.
  Future<void> _onAddSchedule() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScheduleFormScreen(initialDay: _selectedDay),
      ),
    );
  }
}
