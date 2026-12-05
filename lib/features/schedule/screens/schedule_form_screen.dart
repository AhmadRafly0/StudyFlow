import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
  int _selectedColor = 0xFF2196F3;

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

  final List<int> _colors = const [
    0xFF2196F3,
    0xFF4CAF50,
    0xFFFF9800,
    0xFFE57373,
    0xFF9575CD,
    0xFF26A69A,
    0xFFEC407A,
    0xFF78909C,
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
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F8F8),
        elevation: 0,
        foregroundColor: const Color(0xFF222222),
        title: Text(
          _isEditing ? 'Edit Jadwal' : 'Tambah Jadwal',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildSectionTitle('Informasi Mata Kuliah'),
              const SizedBox(height: 12),

              _buildLabel('Nama Mata Kuliah'),
              TextFormField(
                controller: _subjectController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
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

              _buildLabel('Hari'),
              DropdownButtonFormField<int>(
                initialValue: _selectedDay,
                decoration: _inputDecoration(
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
              _buildSectionTitle('Waktu Perkuliahan'),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildTimeField(
                      label: 'Jam Mulai',
                      time: _startTime,
                      onTap: () => _selectTime(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTimeField(
                      label: 'Jam Selesai',
                      time: _endTime,
                      onTap: () => _selectTime(isStart: false),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              _buildSectionTitle('Lokasi Perkuliahan'),
              const SizedBox(height: 12),

              _buildLabel('Ruangan'),
              TextFormField(
                controller: _roomController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  hint: 'Contoh: Lab A / Ruang 301',
                  icon: Icons.location_on_outlined,
                ),
              ),

              const SizedBox(height: 24),
              _buildSectionTitle('Warna Jadwal'),
              const SizedBox(height: 12),

              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: _colors.map((colorValue) {
                  final isSelected = _selectedColor == colorValue;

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
                        color: Color(colorValue),
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(
                                color: const Color(0xFF222222),
                                width: 3,
                              )
                            : null,
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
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
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveSchedule,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF222222),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Color(0xFF222222),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Color(0xFF555555),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(
        icon,
        size: 20,
        color: const Color(0xFF777777),
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: Color(0xFF222222),
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _buildTimeField({
    required String label,
    required TimeOfDay time,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 16,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E5E5)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time,
                  size: 19,
                  color: Color(0xFF777777),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatTime(time),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF222222),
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
