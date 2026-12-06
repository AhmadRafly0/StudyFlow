import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/schedule_model.dart';
import '../providers/schedule_provider.dart';

class ScheduleFormScreen extends StatefulWidget {
  final ScheduleModel? schedule;
  final int? initialDay;

  const ScheduleFormScreen({
    super.key,
    this.schedule,
    this.initialDay,
  });

  @override
  State<ScheduleFormScreen> createState() => _ScheduleFormScreenState();
}

class _ScheduleFormScreenState extends State<ScheduleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _subjectController;
  late final TextEditingController _roomController;

  int _selectedDay = 1;
  int _selectedColor = AppColors.defaultScheduleColor;

  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 9, minute: 0);

  bool _isSaving = false;

  final List<String> _days = const [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  bool get _isEditing => widget.schedule != null;

  @override
  void initState() {
    super.initState();

    final schedule = widget.schedule;

    _subjectController = TextEditingController(
      text: schedule?.subject ?? '',
    );

    _roomController = TextEditingController(
      text: schedule?.room ?? '',
    );

    if (schedule != null) {
      _selectedDay = schedule.day;
      _selectedColor = schedule.color;
      _startTime = _parseTime(schedule.startTime);
      _endTime = _parseTime(schedule.endTime);
    } else if (widget.initialDay != null &&
        widget.initialDay! >= 1 &&
        widget.initialDay! <= 7) {
      _selectedDay = widget.initialDay!;
    }
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      return const TimeOfDay(hour: 8, minute: 0);
    }

    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts[1]) ?? 0,
    );
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  int _timeToMinutes(TimeOfDay time) {
    return time.hour * 60 + time.minute;
  }

  Future<void> _selectTime({required bool isStart}) async {
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            alwaysUse24HourFormat: true,
          ),
          child: child!,
        );
      },
    );

    if (selectedTime == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startTime = selectedTime;
      } else {
        _endTime = selectedTime;
      }
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveSchedule() async {
    if (!_formKey.currentState!.validate()) return;

    if (_timeToMinutes(_endTime) <= _timeToMinutes(_startTime)) {
      _showSnackBar('Jam selesai harus lebih besar dari jam mulai.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final schedule = ScheduleModel(
      id: widget.schedule?.id ?? '',
      subject: _subjectController.text.trim(),
      day: _selectedDay,
      startTime: _formatTime(_startTime),
      endTime: _formatTime(_endTime),
      color: _selectedColor,
      room: _roomController.text.trim(),
    );

    try {
      final provider = context.read<ScheduleProvider>();

      if (_isEditing) {
        await provider.updateSchedule(schedule);
      } else {
        await provider.addSchedule(schedule);
      }

      if (!mounted) return;

      _showSnackBar(
        _isEditing
            ? 'Jadwal berhasil diperbarui.'
            : 'Jadwal berhasil ditambahkan.',
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      _showSnackBar('Gagal menyimpan jadwal: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = AppColors.schedulePalette.contains(_selectedColor)
        ? AppColors.schedulePalette
        : <int>[_selectedColor, ...AppColors.schedulePalette];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Jadwal' : 'Tambah Jadwal'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildSectionTitle(context, 'Informasi Mata Kuliah'),
              const SizedBox(height: 12),

              _buildLabel(context, 'Nama Mata Kuliah'),
              TextFormField(
                controller: _subjectController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  context,
                  hint: 'Contoh: Pemrograman Mobile',
                  icon: Icons.menu_book_outlined,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama mata kuliah wajib diisi.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              _buildLabel(context, 'Hari'),
              DropdownButtonFormField<int>(
                initialValue: _selectedDay,
                decoration: _inputDecoration(
                  context,
                  hint: 'Pilih hari',
                  icon: Icons.calendar_today_outlined,
                ),
                items: List.generate(
                  _days.length,
                  (index) => DropdownMenuItem(
                    value: index + 1,
                    child: Text(_days[index]),
                  ),
                ),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedDay = value;
                    });
                  }
                },
              ),

              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Waktu Perkuliahan'),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildTimeField(
                      context,
                      label: 'Jam Mulai',
                      time: _startTime,
                      onTap: () => _selectTime(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTimeField(
                      context,
                      label: 'Jam Selesai',
                      time: _endTime,
                      onTap: () => _selectTime(isStart: false),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Lokasi Perkuliahan'),
              const SizedBox(height: 12),

              _buildLabel(context, 'Ruangan'),
              TextFormField(
                controller: _roomController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  context,
                  hint: 'Contoh: Lab A / Ruang 301',
                  icon: Icons.location_on_outlined,
                ),
              ),

              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Warna Jadwal'),
              const SizedBox(height: 12),

              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: palette.map((colorValue) {
                  final isSelected = _selectedColor == colorValue;
                  final swatch = Color(colorValue);
                  final isDarkSwatch =
                      ThemeData.estimateBrightnessForColor(swatch) ==
                      Brightness.dark;

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedColor = colorValue;
                      });
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: swatch,
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(
                                color: colors.onSurface,
                                width: 3,
                              )
                            : null,
                      ),
                      child: isSelected
                          ? Icon(
                              Icons.check,
                              color: isDarkSwatch
                                  ? colors.onPrimary
                                  : colors.onSurface,
                              size: 20,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 36),

              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _isSaving ? null : _saveSchedule,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: colors.onPrimary,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _isEditing ? 'Simpan Perubahan' : 'Simpan Jadwal',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    final colors = Theme.of(context).colorScheme;
    return Text(
      title,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    );
  }

  Widget _buildLabel(BuildContext context, String label) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(
        icon,
        size: 20,
        color: colors.secondary,
      ),
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(
          color: colors.primary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        borderSide: BorderSide(color: colors.error),
      ),
    );
  }

  Widget _buildTimeField(
    BuildContext context, {
    required String label,
    required TimeOfDay time,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(context, label),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 16,
            ),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 19,
                  color: colors.secondary,
                ),
                const SizedBox(width: 8),
                Text(
                  _formatTime(time),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
