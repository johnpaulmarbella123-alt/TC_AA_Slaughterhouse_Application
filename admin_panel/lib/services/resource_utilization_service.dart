import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_settings_service.dart';
import 'audit_log_service.dart';

/// Configurable physical facility capacities for Tabaco City "AA" Slaughterhouse.
class FacilityCapacities {
  final int holdingPenHeads;
  final int slaughterBays;
  final int coldStorageCarcasses;
  final int deliveryVans;

  const FacilityCapacities({
    this.holdingPenHeads = 300,
    this.slaughterBays = 10,
    this.coldStorageCarcasses = 80,
    this.deliveryVans = 2,
  });

  factory FacilityCapacities.fromJson(Map<String, dynamic> json) {
    return FacilityCapacities(
      holdingPenHeads: (json['holding_pen_heads'] as num?)?.toInt() ?? 300,
      slaughterBays: (json['slaughter_bays'] as num?)?.toInt() ?? 10,
      coldStorageCarcasses: (json['cold_storage_carcasses'] as num?)?.toInt() ?? 80,
      deliveryVans: (json['delivery_vans'] as num?)?.toInt() ?? 2,
    );
  }

  Map<String, dynamic> toJson() => {
        'holding_pen_heads': holdingPenHeads,
        'slaughter_bays': slaughterBays,
        'cold_storage_carcasses': coldStorageCarcasses,
        'delivery_vans': deliveryVans,
      };
}

/// Represents a physical equipment/asset unit in the slaughterhouse.
class FacilityEquipmentItem {
  final String id;
  final String name;
  final String category; // 'Slaughter Floor', 'Inspection & Weighing', 'Cold Storage', 'Logistics'
  final String status; // 'Operational', 'In Use', 'Under Maintenance'
  final String lastChecked;
  final String notes;

  const FacilityEquipmentItem({
    required this.id,
    required this.name,
    required this.category,
    this.status = 'Operational',
    this.lastChecked = '',
    this.notes = '',
  });

  factory FacilityEquipmentItem.fromJson(Map<String, dynamic> json) {
    return FacilityEquipmentItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? 'Slaughter Floor').toString(),
      status: (json['status'] ?? 'Operational').toString(),
      lastChecked: (json['last_checked'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'status': status,
        'last_checked': lastChecked,
        'notes': notes,
      };

  FacilityEquipmentItem copyWith({
    String? name,
    String? category,
    String? status,
    String? lastChecked,
    String? notes,
  }) {
    return FacilityEquipmentItem(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      status: status ?? this.status,
      lastChecked: lastChecked ?? this.lastChecked,
      notes: notes ?? this.notes,
    );
  }
}

/// Daily utility or consumable usage entry (Water, Electricity, Disinfectant, Ear-Tags, Fuel).
class ResourceUsageLog {
  final String id;
  final String date; // YYYY-MM-DD
  final String resourceType;
  final double quantity;
  final String unit;
  final double costPhp;
  final String loggedBy;
  final String notes;

  const ResourceUsageLog({
    required this.id,
    required this.date,
    required this.resourceType,
    required this.quantity,
    required this.unit,
    this.costPhp = 0,
    this.loggedBy = '',
    this.notes = '',
  });

  factory ResourceUsageLog.fromJson(Map<String, dynamic> json) {
    return ResourceUsageLog(
      id: (json['id'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      resourceType: (json['resource_type'] ?? 'Water Supply').toString(),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      unit: (json['unit'] ?? 'units').toString(),
      costPhp: (json['cost_php'] as num?)?.toDouble() ?? 0,
      loggedBy: (json['logged_by'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'resource_type': resourceType,
        'quantity': quantity,
        'unit': unit,
        'cost_php': costPhp,
        'logged_by': loggedBy,
        'notes': notes,
      };
}

/// Live facility utilization snapshot computed from active Supabase requests.
class LiveResourceMetrics {
  final int holdingPenUsed;
  final int holdingPenCap;
  final int slaughterBaysUsed;
  final int slaughterBaysCap;
  final int coldStorageUsed;
  final int coldStorageCap;
  final int deliveryVansUsed;
  final int deliveryVansCap;

  const LiveResourceMetrics({
    required this.holdingPenUsed,
    required this.holdingPenCap,
    required this.slaughterBaysUsed,
    required this.slaughterBaysCap,
    required this.coldStorageUsed,
    required this.coldStorageCap,
    required this.deliveryVansUsed,
    required this.deliveryVansCap,
  });

  double get holdingPenRatio =>
      holdingPenCap > 0 ? (holdingPenUsed / holdingPenCap).clamp(0.0, 1.0) : 0.0;
  double get slaughterBaysRatio =>
      slaughterBaysCap > 0 ? (slaughterBaysUsed / slaughterBaysCap).clamp(0.0, 1.0) : 0.0;
  double get coldStorageRatio =>
      coldStorageCap > 0 ? (coldStorageUsed / coldStorageCap).clamp(0.0, 1.0) : 0.0;
  double get deliveryVansRatio =>
      deliveryVansCap > 0 ? (deliveryVansUsed / deliveryVansCap).clamp(0.0, 1.0) : 0.0;
}

/// Centralized service for SOP #4 Facility Resource Utilization, Equipment Status,
/// and Daily Utilities/Consumables Usage logs persisted in `public.system_settings`.
class ResourceUtilizationService {
  ResourceUtilizationService._internal();
  static final ResourceUtilizationService instance =
      ResourceUtilizationService._internal();

  static const List<String> equipmentCategories = [
    'Slaughter Floor',
    'Inspection & Weighing',
    'Cold Storage',
    'Logistics & Dispatch',
    'Sanitation & Utilities',
  ];

  static const List<String> equipmentStatuses = [
    'Operational',
    'In Use',
    'Under Maintenance',
  ];

  static const Map<String, String> defaultResourceUnits = {
    'Water Supply': 'm3',
    'Electricity': 'kWh',
    'Disinfectant / Sanitizer': 'Liters',
    'Livestock Ear-Tags': 'pcs',
    'Scalding Fuel / LPG': 'kg',
    'Delivery Van Fuel': 'Liters',
    'Other Consumables': 'units',
  };

  static final List<FacilityEquipmentItem> _defaultEquipment = [
    FacilityEquipmentItem(
      id: 'eq_hog_stunner',
      name: 'Electric Hog Stunner',
      category: 'Slaughter Floor',
      status: 'Operational',
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: 'RA 8485 humane slaughter primary hog stunning unit',
    ),
    FacilityEquipmentItem(
      id: 'eq_cattle_stunner',
      name: 'Captive-Bolt Cattle Stunner',
      category: 'Slaughter Floor',
      status: 'Operational',
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: 'Used for cattle & carabao humane stunning',
    ),
    FacilityEquipmentItem(
      id: 'eq_scalding_vat',
      name: 'Scalding Vat & Dehairing Machine',
      category: 'Slaughter Floor',
      status: 'Operational',
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: '60-65 C controlled hot-water tank',
    ),
    FacilityEquipmentItem(
      id: 'eq_carcass_scale',
      name: 'Calibrated Overhead Carcass Scale',
      category: 'Inspection & Weighing',
      status: 'Operational',
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: 'Post-mortem dressed carcass weight station',
    ),
    FacilityEquipmentItem(
      id: 'eq_cold_storage',
      name: 'Chiller / Cold Storage Unit',
      category: 'Cold Storage',
      status: 'Operational',
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: '0-4 C overnight carcass preservation room',
    ),
    FacilityEquipmentItem(
      id: 'eq_delivery_van',
      name: 'Abattoir Meat Delivery Van',
      category: 'Logistics & Dispatch',
      status: 'Operational',
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: 'Enclosed refrigerated transport for Tabaco Public Market',
    ),
  ];

  FacilityCapacities _capacities = const FacilityCapacities();
  List<FacilityEquipmentItem> _equipment = List.from(_defaultEquipment);
  List<ResourceUsageLog> _usageLogs = [];
  bool _loaded = false;

  FacilityCapacities get capacities => _capacities;
  int get effectiveHoldingPenCap {
    final dailyLimit = AppSettingsService.instance.scheduleCapacity.maxHeadsPerDay;
    return dailyLimit > 0 ? dailyLimit : (_capacities.holdingPenHeads > 0 ? _capacities.holdingPenHeads : 300);
  }
  List<FacilityEquipmentItem> get equipment => List.unmodifiable(_equipment);
  List<ResourceUsageLog> get usageLogs => List.unmodifiable(_usageLogs);

  int get operationalEquipmentCount =>
      _equipment.where((e) => e.status != 'Under Maintenance').length;

  Future<void> init({bool force = false}) async {
    if (_loaded && !force) return;
    await reload();
  }

  Future<void> reload() async {
    try {
      await AppSettingsService.instance.ensureAdminAuthSession();
      final rows = await Supabase.instance.client
          .from('system_settings')
          .select('key, value')
          .inFilter('key', [
        'facility_resource_capacities',
        'facility_equipment_log',
        'facility_resource_logs',
      ]);

      bool hasEquipRow = false;
      for (final row in rows) {
        final key = (row['key'] ?? '').toString();
        final rawVal = row['value'];
        if (rawVal == null) continue;
        final decoded = rawVal is String ? jsonDecode(rawVal) : rawVal;

        if (key == 'facility_resource_capacities' && decoded is Map) {
          _capacities = FacilityCapacities.fromJson(Map<String, dynamic>.from(decoded));
        } else if (key == 'facility_equipment_log' && decoded is List) {
          hasEquipRow = true;
          _equipment = decoded
              .whereType<Map>()
              .map((m) => FacilityEquipmentItem.fromJson(Map<String, dynamic>.from(m)))
              .where((e) => e.name.trim().isNotEmpty)
              .toList();
        } else if (key == 'facility_resource_logs' && decoded is List) {
          _usageLogs = decoded
              .whereType<Map>()
              .map((m) => ResourceUsageLog.fromJson(Map<String, dynamic>.from(m)))
              .toList()
            ..sort((a, b) => b.date.compareTo(a.date));
        }
      }

      if (!hasEquipRow) {
        _equipment = List.from(_defaultEquipment);
      }
      _loaded = true;
    } catch (e) {
      debugPrint('ResourceUtilizationService.reload error: $e');
    }
  }

  LiveResourceMetrics computeLiveMetrics(List<Map<String, dynamic>> requests) {
    int pensUsed = 0;
    int baysUsed = 0;
    int coldUsed = 0;
    int vansUsed = 0;

    for (final r in requests) {
      final st = (r['status'] ?? '').toString().trim().toLowerCase();
      final heads = int.tryParse((r['animal_count'] ?? 1).toString()) ?? 1;

      if (st == 'approved' || st == 'doc_verified' || st == 'anti_mortem_failed') {
        pensUsed += heads;
      } else if (st == 'slaughter_started' || st == 'in_progress') {
        baysUsed += 1;
      } else if (st == 'releasable' || st == 'payment_pending' || st == 'paid') {
        coldUsed += heads;
      } else if (st == 'out_for_delivery') {
        vansUsed += 1;
      }
    }

    return LiveResourceMetrics(
      holdingPenUsed: pensUsed,
      holdingPenCap: effectiveHoldingPenCap,
      slaughterBaysUsed: baysUsed,
      slaughterBaysCap: _capacities.slaughterBays,
      coldStorageUsed: coldUsed,
      coldStorageCap: _capacities.coldStorageCarcasses,
      deliveryVansUsed: vansUsed,
      deliveryVansCap: _capacities.deliveryVans,
    );
  }

  Future<void> saveCapacities(FacilityCapacities updated) async {
    _capacities = updated;
    await AppSettingsService.instance.ensureAdminAuthSession();
    // Keep Settings -> Schedule & Capacity (Daily Handling Limit) in sync
    final curSched = AppSettingsService.instance.scheduleCapacity;
    if (curSched.maxHeadsPerDay != updated.holdingPenHeads && updated.holdingPenHeads > 0) {
      await AppSettingsService.instance.updateScheduleCapacity(
        SlaughterScheduleCapacity(
          operatingDays: List<String>.from(curSched.operatingDays),
          openingTime: curSched.openingTime,
          closingTime: curSched.closingTime,
          cutoffTime: curSched.cutoffTime,
          maxHeadsPerDay: updated.holdingPenHeads,
          maxHogPerDay: curSched.maxHogPerDay,
          maxCattlePerDay: curSched.maxCattlePerDay,
          maxCarabaoPerDay: curSched.maxCarabaoPerDay,
          maxGoatPerDay: curSched.maxGoatPerDay,
          maxPoultryPerDay: curSched.maxPoultryPerDay,
          isOperational: curSched.isOperational,
          noticeMessage: curSched.noticeMessage,
        ),
      );
    }
    await Supabase.instance.client.from('system_settings').upsert(
      {'key': 'facility_resource_capacities', 'value': updated.toJson()},
      onConflict: 'key',
    );
    await AuditLogService.instance.log(
      action: 'RESOURCE_CAPACITIES_UPDATED',
      module: 'Reports & Records',
      targetId: 'facility_resource_capacities',
      details: updated.toJson(),
    );
  }

  Future<void> _persistEquipment() async {
    await AppSettingsService.instance.ensureAdminAuthSession();
    await Supabase.instance.client.from('system_settings').upsert(
      {
        'key': 'facility_equipment_log',
        'value': _equipment.map((e) => e.toJson()).toList(),
      },
      onConflict: 'key',
    );
  }

  Future<void> addEquipment({
    required String name,
    required String category,
    required String status,
    String notes = '',
  }) async {
    final item = FacilityEquipmentItem(
      id: 'eq_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      category: category,
      status: status,
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      notes: notes.trim(),
    );
    _equipment = [..._equipment, item];
    await _persistEquipment();
    await AuditLogService.instance.log(
      action: 'EQUIPMENT_ADDED',
      module: 'Reports & Records',
      targetId: item.id,
      details: {'name': item.name, 'status': item.status},
    );
  }

  Future<void> updateEquipment(FacilityEquipmentItem updated) async {
    final stamped = updated.copyWith(
      lastChecked: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );
    _equipment = _equipment.map((e) => e.id == stamped.id ? stamped : e).toList();
    await _persistEquipment();
    await AuditLogService.instance.log(
      action: 'EQUIPMENT_UPDATED',
      module: 'Reports & Records',
      targetId: stamped.id,
      details: {'name': stamped.name, 'status': stamped.status},
    );
  }

  Future<void> deleteEquipment(String id) async {
    _equipment = _equipment.where((e) => e.id != id).toList();
    await _persistEquipment();
  }

  Future<void> _persistUsageLogs() async {
    await AppSettingsService.instance.ensureAdminAuthSession();
    await Supabase.instance.client.from('system_settings').upsert(
      {
        'key': 'facility_resource_logs',
        'value': _usageLogs.map((l) => l.toJson()).toList(),
      },
      onConflict: 'key',
    );
  }

  Future<void> addUsageLog({
    required DateTime date,
    required String resourceType,
    required double quantity,
    required String unit,
    double costPhp = 0,
    String notes = '',
  }) async {
    final entry = ResourceUsageLog(
      id: 'res_${DateTime.now().millisecondsSinceEpoch}',
      date: DateFormat('yyyy-MM-dd').format(date),
      resourceType: resourceType,
      quantity: quantity,
      unit: unit,
      costPhp: costPhp,
      loggedBy: AppSettingsService.instance.profileName.isNotEmpty
          ? AppSettingsService.instance.profileName
          : 'Admin',
      notes: notes.trim(),
    );
    _usageLogs = [entry, ..._usageLogs]..sort((a, b) => b.date.compareTo(a.date));
    await _persistUsageLogs();
    await AuditLogService.instance.log(
      action: 'RESOURCE_USAGE_LOGGED',
      module: 'Reports & Records',
      targetId: entry.id,
      details: {
        'date': entry.date,
        'resource_type': entry.resourceType,
        'quantity': entry.quantity,
        'unit': entry.unit,
      },
    );
  }

  Future<void> deleteUsageLog(String id) async {
    _usageLogs = _usageLogs.where((l) => l.id != id).toList();
    await _persistUsageLogs();
  }
}
