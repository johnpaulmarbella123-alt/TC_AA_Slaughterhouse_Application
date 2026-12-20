import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/butcher_schedule_service.dart';
import '../utils/phone_number_formatter.dart';
import '../utils/text_capitalization_formatters.dart';
import '../theme.dart';

/// Settings tab for managing Slaughterhouse Butcher Records and Daily Butcher Scheduling.
class ButcherScheduleTab extends StatefulWidget {
  final bool isDark;
  const ButcherScheduleTab({super.key, required this.isDark});

  @override
  State<ButcherScheduleTab> createState() => _ButcherScheduleTabState();
}

class _ButcherScheduleTabState extends State<ButcherScheduleTab> {
  final _service = ButcherScheduleService.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool force = false}) async {
    setState(() => _loading = true);
    await _service.init(force: force);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _openButcherForm({ButcherRecord? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.contactNumber ?? '');
    String specialization = existing?.specialization ?? ButcherScheduleService.specializations.first;
    if (!ButcherScheduleService.specializations.contains(specialization)) {
      specialization = ButcherScheduleService.specializations.first;
    }
    String station = existing?.defaultStation ?? ButcherScheduleService.stations.first;
    if (!ButcherScheduleService.stations.contains(station)) {
      station = ButcherScheduleService.stations.first;
    }
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.person_add_alt_1_outlined, color: Color(0xFF0F5132)),
              const SizedBox(width: 8),
              Text(
                existing == null ? 'Add Butcher Record' : 'Edit Butcher Record',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  inputFormatters: const [WordsCapitalizationFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Butcher Full Name *',
                    hintText: 'e.g. Juan Dela Cruz',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [PhoneNumberFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Contact Number',
                    hintText: 'e.g. 0917-123-4567',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: specialization,
                  decoration: const InputDecoration(
                    labelText: 'Livestock Specialization',
                    border: OutlineInputBorder(),
                  ),
                  items: ButcherScheduleService.specializations
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => specialization = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: station,
                  decoration: const InputDecoration(
                    labelText: 'Default Slaughter Station',
                    border: OutlineInputBorder(),
                  ),
                  items: ButcherScheduleService.stations
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => station = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final cleanName = nameCtrl.text.trim();
                      if (cleanName.isEmpty) return;
                      setModalState(() => saving = true);
                      try {
                        if (existing == null) {
                          await _service.addButcher(
                            fullName: cleanName,
                            contactNumber: phoneCtrl.text.trim(),
                            specialization: specialization,
                            defaultStation: station,
                          );
                        } else {
                          await _service.updateButcher(
                            existing.copyWith(
                              fullName: cleanName,
                              contactNumber: phoneCtrl.text.trim(),
                              specialization: specialization,
                              defaultStation: station,
                            ),
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(existing == null
                                  ? 'Added butcher $cleanName'
                                  : 'Updated butcher $cleanName'),
                              backgroundColor: const Color(0xFF0F5132),
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error saving butcher: $e'), backgroundColor: Colors.redAccent),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F5132),
                foregroundColor: Colors.white,
              ),
              child: Text(saving ? 'Saving...' : (existing == null ? 'Save Butcher' : 'Save Changes')),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _openAssignButcherDialog() async {
    final activeList = _service.activeButchers;
    if (activeList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one active butcher record first before scheduling.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    ButcherRecord selectedButcher = activeList.first;
    String selectedStation = selectedButcher.defaultStation;
    if (!ButcherScheduleService.stations.contains(selectedStation)) {
      selectedStation = ButcherScheduleService.stations.first;
    }
    String selectedShift = ButcherScheduleService.shifts.first;
    final notesCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.event_available_outlined, color: Color(0xFF0F5132)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Assign Butcher — ${DateFormat('MMM d, yyyy').format(_selectedDate)}',
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedButcher.id,
                  decoration: const InputDecoration(
                    labelText: 'Select Active Butcher *',
                    border: OutlineInputBorder(),
                  ),
                  items: activeList
                      .map((b) => DropdownMenuItem(
                            value: b.id,
                            child: Text('${b.fullName} (${b.specialization})'),
                          ))
                      .toList(),
                  onChanged: (id) {
                    final match = activeList.where((b) => b.id == id).firstOrNull;
                    if (match != null) {
                      setModalState(() {
                        selectedButcher = match;
                        if (ButcherScheduleService.stations.contains(match.defaultStation)) {
                          selectedStation = match.defaultStation;
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedShift,
                  decoration: const InputDecoration(
                    labelText: 'Duty Shift *',
                    border: OutlineInputBorder(),
                  ),
                  items: ButcherScheduleService.shifts
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedShift = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedStation,
                  decoration: const InputDecoration(
                    labelText: 'Assigned Floor Station *',
                    border: OutlineInputBorder(),
                  ),
                  items: ButcherScheduleService.stations
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedStation = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Duty Notes (optional)',
                    hintText: 'e.g. Lead hog line, relief duty',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setModalState(() => saving = true);
                      try {
                        await _service.assignButcherForDate(
                          date: _selectedDate,
                          butcher: selectedButcher,
                          station: selectedStation,
                          shift: selectedShift,
                          notes: notesCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Assigned ${selectedButcher.fullName} for ${DateFormat('MMM d, yyyy').format(_selectedDate)}',
                              ),
                              backgroundColor: const Color(0xFF0F5132),
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error assigning butcher: $e'), backgroundColor: Colors.redAccent),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F5132),
                foregroundColor: Colors.white,
              ),
              child: Text(saving ? 'Assigning...' : 'Assign for Day'),
            ),
          ],
        ),
      ),
    );

    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assignments = _service.getAssignmentsForDate(_selectedDate);
    final allButchers = _service.butchers;
    final filteredButchers = allButchers.where((b) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      return b.fullName.toLowerCase().contains(q) ||
          b.specialization.toLowerCase().contains(q) ||
          b.defaultStation.toLowerCase().contains(q) ||
          b.contactNumber.toLowerCase().contains(q);
    }).toList();

    final isToday = ButcherScheduleService.dateKey(_selectedDate) ==
        ButcherScheduleService.dateKey(DateTime.now());

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF2D6A4F)));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── SECTION 1: DAILY BUTCHER SCHEDULE ──
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_month_outlined, color: AppColors.accentEmerald, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Daily Butcher Schedule',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                            ),
                            if (isToday) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD1FAE5),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'TODAY',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Assign and track which floor butchers are on duty for ${DateFormat('EEEE, MMMM d, yyyy').format(_selectedDate)}.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text(DateFormat('MMM d, yyyy').format(_selectedDate)),
                        ),
                        if (!isToday)
                          TextButton(
                            onPressed: () => setState(() => _selectedDate = DateTime.now()),
                            child: const Text('Today'),
                          ),
                        ElevatedButton.icon(
                          onPressed: _openAssignButcherDialog,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Assign Butcher'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F5132),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (assignments.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.surfaceBorder),
                    ),
                    child: Text(
                      'No butchers assigned yet for ${DateFormat('MMMM d, yyyy').format(_selectedDate)}. Click "Assign Butcher" to schedule floor duty.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                    ),
                  )
                else
                  Column(
                    children: assignments.map((a) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: const Color(0xFFD1FAE5),
                              child: Text(
                                a.butcherName.isNotEmpty ? a.butcherName[0].toUpperCase() : 'B',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF065F46), fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.butcherName,
                                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Station: ${a.station}  •  Shift: ${a.shift}${a.notes.isNotEmpty ? '  •  ${a.notes}' : ''}',
                                    style: TextStyle(fontSize: 11.5, color: AppColors.inkSecondary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove from this date',
                              icon: const Icon(Icons.close, size: 18, color: Colors.redAccent),
                              onPressed: () async {
                                await _service.removeAssignmentForDate(
                                  date: _selectedDate,
                                  assignmentId: a.id,
                                );
                                if (mounted) setState(() {});
                              },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── SECTION 2: BUTCHER RECORDS DIRECTORY ──
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Registered Butcher Records (${allButchers.length})',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Maintain official roster of accredited slaughterhouse floor butchers and their primary stations.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _loadData(force: true),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Refresh'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _openButcherForm(),
                          icon: const Icon(Icons.person_add, size: 16),
                          label: const Text('Add Butcher'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F5132),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 18),
                    hintText: 'Search butcher by name, specialization, or station...',
                    filled: true,
                    fillColor: AppColors.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 14),
                if (filteredButchers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        allButchers.isEmpty
                            ? 'No butcher records yet. Click "+ Add Butcher" to register floor butchers.'
                            : 'No butcher matches "$_searchQuery".',
                        style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      ),
                    ),
                  )
                else
                  Column(
                    children: filteredButchers.map((b) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        b.fullName,
                                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: b.isActive ? const Color(0xFFD1FAE5) : Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          b.isActive ? 'Active' : 'Inactive',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: b.isActive ? const Color(0xFF065F46) : Colors.grey.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Station: ${b.defaultStation}  •  Specialization: ${b.specialization}${b.contactNumber.isNotEmpty ? '  •  ${b.contactNumber}' : ''}',
                                    style: TextStyle(fontSize: 11.5, color: AppColors.inkSecondary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit Butcher',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _openButcherForm(existing: b),
                            ),
                            IconButton(
                              tooltip: b.isActive ? 'Deactivate' : 'Activate',
                              icon: Icon(
                                b.isActive ? Icons.pause_circle_outline : Icons.play_circle_outline,
                                size: 18,
                                color: Colors.orange.shade700,
                              ),
                              onPressed: () async {
                                await _service.updateButcher(b.copyWith(isActive: !b.isActive));
                                if (mounted) setState(() {});
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete Butcher',
                              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                              onPressed: () async {
                                await _service.deleteButcher(b.id);
                                if (mounted) setState(() {});
                              },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
