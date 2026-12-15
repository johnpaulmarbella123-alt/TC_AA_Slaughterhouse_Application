import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_settings_service.dart';
import 'audit_log_service.dart';

/// Represents a registered floor butcher at the Tabaco City "AA" Slaughterhouse.
class ButcherRecord {
  final String id;
  final String fullName;
  final String contactNumber;
  final String specialization; // 'Hog', 'Cattle / Carabao', 'All Livestock'
  final String defaultStation; // 'Stunning & Bleeding', 'Scalding / Dehairing', 'Evisceration', 'Splitting & Dressing'
  final bool isActive;
  final String createdAt;

  const ButcherRecord({
    required this.id,
    required this.fullName,
    this.contactNumber = '',
    this.specialization = 'All Livestock',
    this.defaultStation = 'Stunning & Bleeding',
    this.isActive = true,
    this.createdAt = '',
  });

  factory ButcherRecord.fromJson(Map<String, dynamic> json) {
    return ButcherRecord(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      contactNumber: (json['contact_number'] ?? '').toString(),
      specialization: (json['specialization'] ?? 'All Livestock').toString(),
      defaultStation: (json['default_station'] ?? 'Stunning & Bleeding').toString(),
      isActive: json['is_active'] != false,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'contact_number': contactNumber,
        'specialization': specialization,
        'default_station': defaultStation,
        'is_active': isActive,
        'created_at': createdAt,
      };

  ButcherRecord copyWith({
    String? fullName,
    String? contactNumber,
    String? specialization,
    String? defaultStation,
    bool? isActive,
  }) {
    return ButcherRecord(
      id: id,
      fullName: fullName ?? this.fullName,
      contactNumber: contactNumber ?? this.contactNumber,
      specialization: specialization ?? this.specialization,
      defaultStation: defaultStation ?? this.defaultStation,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}

/// Represents a single butcher's scheduled duty assignment for a given date (`YYYY-MM-DD`).
class ButcherDailyAssignment {
  final String id;
  final String butcherId;
  final String butcherName;
  final String station;
  final String shift;
  final String notes;
  final String assignedAt;

  const ButcherDailyAssignment({
    required this.id,
    required this.butcherId,
    required this.butcherName,
    required this.station,
    required this.shift,
    this.notes = '',
    this.assignedAt = '',
  });

  factory ButcherDailyAssignment.fromJson(Map<String, dynamic> json) {
    return ButcherDailyAssignment(
      id: (json['id'] ?? '').toString(),
      butcherId: (json['butcher_id'] ?? '').toString(),
      butcherName: (json['butcher_name'] ?? '').toString(),
      station: (json['station'] ?? 'Stunning & Bleeding').toString(),
      shift: (json['shift'] ?? 'Pre-Dawn (2:00 AM - 8:00 AM)').toString(),
      notes: (json['notes'] ?? '').toString(),
      assignedAt: (json['assigned_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'butcher_id': butcherId,
        'butcher_name': butcherName,
        'station': station,
        'shift': shift,
        'notes': notes,
        'assigned_at': assignedAt,
      };
}

/// Manages slaughterhouse Butcher Records and Daily Butcher Scheduling via
/// Supabase `public.system_settings` (`butcher_records` & `butcher_daily_schedules`).
class ButcherScheduleService {
  ButcherScheduleService._internal();
  static final ButcherScheduleService instance = ButcherScheduleService._internal();

  static const List<String> stations = [
    'Stunning & Bleeding',
    'Scalding / Dehairing',
    'Evisceration',
    'Splitting & Dressing',
    'All-Around Floor',
  ];

  static const List<String> specializations = [
    'All Livestock',
    'Hog / Swine',
    'Cattle / Carabao',
    'Goat / Sheep',
  ];

  static const List<String> shifts = [
    'Pre-Dawn (2:00 AM - 8:00 AM)',
    'Morning (8:00 AM - 2:00 PM)',
    'Afternoon (2:00 PM - 6:00 PM)',
    'Full Day',
  ];

  List<ButcherRecord> _butchers = [];
  Map<String, List<ButcherDailyAssignment>> _schedulesByDate = {};
  bool _loaded = false;

  List<ButcherRecord> get butchers => List.unmodifiable(_butchers);
  List<ButcherRecord> get activeButchers =>
      _butchers.where((b) => b.isActive).toList(growable: false);

  static String dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  List<ButcherDailyAssignment> getAssignmentsForDate(DateTime date) {
    return List.unmodifiable(_schedulesByDate[dateKey(date)] ?? const []);
  }

  Future<void> init({bool force = false}) async {
    if (_loaded && !force) return;
    await reload();
  }

  Future<void> reload() async {
    try {
      await AppSettingsService.instance.ensureAdminAuthSession();
      final client = Supabase.instance.client;
      final rows = await client
          .from('system_settings')
          .select('key, value')
          .inFilter('key', ['butcher_records', 'butcher_daily_schedules']);

      List<ButcherRecord> parsedButchers = [];
      Map<String, List<ButcherDailyAssignment>> parsedSchedules = {};

      for (final row in rows) {
        final key = (row['key'] ?? '').toString();
        final rawVal = row['value'];
        if (key == 'butcher_records' && rawVal != null) {
          final decoded = rawVal is String ? jsonDecode(rawVal) : rawVal;
          if (decoded is List) {
            parsedButchers = decoded
                .whereType<Map>()
                .map((m) => ButcherRecord.fromJson(Map<String, dynamic>.from(m)))
                .where((b) => b.fullName.trim().isNotEmpty)
                .toList();
          }
        } else if (key == 'butcher_daily_schedules' && rawVal != null) {
          final decoded = rawVal is String ? jsonDecode(rawVal) : rawVal;
          if (decoded is Map) {
            decoded.forEach((k, v) {
              if (v is List) {
                parsedSchedules[k.toString()] = v
                    .whereType<Map>()
                    .map((m) => ButcherDailyAssignment.fromJson(Map<String, dynamic>.from(m)))
                    .toList();
              }
            });
          }
        }
      }

      _butchers = parsedButchers;
      _schedulesByDate = parsedSchedules;
      _loaded = true;
    } catch (e) {
      debugPrint('ButcherScheduleService.reload error: $e');
    }
  }

  Future<void> _persistButchers() async {
    await AppSettingsService.instance.ensureAdminAuthSession();
    await Supabase.instance.client.from('system_settings').upsert(
      {
        'key': 'butcher_records',
        'value': _butchers.map((b) => b.toJson()).toList(),
      },
      onConflict: 'key',
    );
  }

  Future<void> _persistSchedules() async {
    await AppSettingsService.instance.ensureAdminAuthSession();
    final serialized = <String, dynamic>{};
    _schedulesByDate.forEach((date, list) {
      if (list.isNotEmpty) {
        serialized[date] = list.map((a) => a.toJson()).toList();
      }
    });
    await Supabase.instance.client.from('system_settings').upsert(
      {
        'key': 'butcher_daily_schedules',
        'value': serialized,
      },
      onConflict: 'key',
    );
  }

  Future<void> addButcher({
    required String fullName,
    String contactNumber = '',
    String specialization = 'All Livestock',
    String defaultStation = 'Stunning & Bleeding',
  }) async {
    final record = ButcherRecord(
      id: 'b_${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim(),
      contactNumber: contactNumber.trim(),
      specialization: specialization,
      defaultStation: defaultStation,
      isActive: true,
      createdAt: DateTime.now().toIso8601String(),
    );
    _butchers = [..._butchers, record];
    await _persistButchers();
    await AuditLogService.instance.log(
      action: 'BUTCHER_ADDED',
      module: 'Settings',
      targetId: record.id,
      details: {
        'full_name': record.fullName,
        'specialization': record.specialization,
        'default_station': record.defaultStation,
      },
    );
  }

  Future<void> updateButcher(ButcherRecord updated) async {
    _butchers = _butchers.map((b) => b.id == updated.id ? updated : b).toList();
    await _persistButchers();
    await AuditLogService.instance.log(
      action: 'BUTCHER_UPDATED',
      module: 'Settings',
      targetId: updated.id,
      details: {
        'full_name': updated.fullName,
        'is_active': updated.isActive,
        'default_station': updated.defaultStation,
      },
    );
  }

  Future<void> deleteButcher(String butcherId) async {
    final existing = _butchers.where((b) => b.id == butcherId).firstOrNull;
    _butchers = _butchers.where((b) => b.id != butcherId).toList();
    await _persistButchers();
    if (existing != null) {
      await AuditLogService.instance.log(
        action: 'BUTCHER_DELETED',
        module: 'Settings',
        targetId: butcherId,
        details: {'full_name': existing.fullName},
      );
    }
  }

  Future<void> assignButcherForDate({
    required DateTime date,
    required ButcherRecord butcher,
    required String station,
    required String shift,
    String notes = '',
  }) async {
    final key = dateKey(date);
    final current = List<ButcherDailyAssignment>.from(_schedulesByDate[key] ?? const []);
    // Replace if same butcher is already assigned for this date
    current.removeWhere((a) => a.butcherId == butcher.id);
    current.add(
      ButcherDailyAssignment(
        id: 'assign_${DateTime.now().millisecondsSinceEpoch}',
        butcherId: butcher.id,
        butcherName: butcher.fullName,
        station: station,
        shift: shift,
        notes: notes.trim(),
        assignedAt: DateTime.now().toIso8601String(),
      ),
    );
    _schedulesByDate[key] = current;
    await _persistSchedules();
    await AuditLogService.instance.log(
      action: 'BUTCHER_SCHEDULED',
      module: 'Settings',
      targetId: key,
      details: {
        'date': key,
        'butcher_name': butcher.fullName,
        'station': station,
        'shift': shift,
      },
    );
  }

  Future<void> removeAssignmentForDate({
    required DateTime date,
    required String assignmentId,
  }) async {
    final key = dateKey(date);
    final current = List<ButcherDailyAssignment>.from(_schedulesByDate[key] ?? const []);
    final removed = current.where((a) => a.id == assignmentId).firstOrNull;
    current.removeWhere((a) => a.id == assignmentId);
    _schedulesByDate[key] = current;
    await _persistSchedules();
    if (removed != null) {
      await AuditLogService.instance.log(
        action: 'BUTCHER_UNASSIGNED',
        module: 'Settings',
        targetId: key,
        details: {'date': key, 'butcher_name': removed.butcherName},
      );
    }
  }
}
