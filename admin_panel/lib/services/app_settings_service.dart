import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'audit_log_service.dart';

// ═══════════════════════════════════════════════════════════
//  MODEL: ANIMAL FEE SCHEDULE
// ═══════════════════════════════════════════════════════════
class AnimalFeeSchedule {
  final String animalType; // 'hog', 'cattle', 'carabao', 'goat', 'sheep'
  double facilityFee; // Slaughter / Facility fee
  double permitToSlaughterFee;
  double vetHealthCertFee;
  double corralFee;
  double anteMortemFee;
  double postMortemRatePerKg;
  double deliveryVanFee;
  double additionalFee;
  String additionalFeeLabel;

  AnimalFeeSchedule({
    required this.animalType,
    required this.facilityFee,
    required this.permitToSlaughterFee,
    required this.vetHealthCertFee,
    required this.corralFee,
    required this.anteMortemFee,
    required this.postMortemRatePerKg,
    required this.deliveryVanFee,
    this.additionalFee = 0.0,
    this.additionalFeeLabel = 'Additional Regulatory Surcharge',
  });

  Map<String, dynamic> toJson() => {
        'animalType': animalType,
        'facilityFee': facilityFee,
        'permitToSlaughterFee': permitToSlaughterFee,
        'vetHealthCertFee': vetHealthCertFee,
        'corralFee': corralFee,
        'anteMortemFee': anteMortemFee,
        'postMortemRatePerKg': postMortemRatePerKg,
        'deliveryVanFee': deliveryVanFee,
        'additionalFee': additionalFee,
        'additionalFeeLabel': additionalFeeLabel,
      };

  factory AnimalFeeSchedule.fromJson(Map<String, dynamic> json) =>
      AnimalFeeSchedule(
        animalType: (json['animalType'] ?? 'hog').toString().toLowerCase(),
        facilityFee: (json['facilityFee'] as num?)?.toDouble() ?? 60.0,
        permitToSlaughterFee:
            (json['permitToSlaughterFee'] as num?)?.toDouble() ?? 60.0,
        vetHealthCertFee:
            (json['vetHealthCertFee'] as num?)?.toDouble() ?? 50.0,
        corralFee: (json['corralFee'] as num?)?.toDouble() ?? 40.0,
        anteMortemFee: (json['anteMortemFee'] as num?)?.toDouble() ?? 40.0,
        postMortemRatePerKg:
            (json['postMortemRatePerKg'] as num?)?.toDouble() ?? 5.0,
        deliveryVanFee: (json['deliveryVanFee'] as num?)?.toDouble() ?? 60.0,
        additionalFee: (json['additionalFee'] as num?)?.toDouble() ?? 0.0,
        additionalFeeLabel: json['additionalFeeLabel']?.toString() ??
            'Additional Regulatory Surcharge',
      );

  AnimalFeeSchedule copyWith({
    double? facilityFee,
    double? permitToSlaughterFee,
    double? vetHealthCertFee,
    double? corralFee,
    double? anteMortemFee,
    double? postMortemRatePerKg,
    double? deliveryVanFee,
    double? additionalFee,
    String? additionalFeeLabel,
  }) {
    return AnimalFeeSchedule(
      animalType: animalType,
      facilityFee: facilityFee ?? this.facilityFee,
      permitToSlaughterFee: permitToSlaughterFee ?? this.permitToSlaughterFee,
      vetHealthCertFee: vetHealthCertFee ?? this.vetHealthCertFee,
      corralFee: corralFee ?? this.corralFee,
      anteMortemFee: anteMortemFee ?? this.anteMortemFee,
      postMortemRatePerKg: postMortemRatePerKg ?? this.postMortemRatePerKg,
      deliveryVanFee: deliveryVanFee ?? this.deliveryVanFee,
      additionalFee: additionalFee ?? this.additionalFee,
      additionalFeeLabel: additionalFeeLabel ?? this.additionalFeeLabel,
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  MODEL: STAFF ACCOUNT
// ═══════════════════════════════════════════════════════════
class StaffAccount {
  final String id;
  String fullName;
  String email;
  String role; // 'Admin', 'Clerk', 'Inspector'
  bool isActive;
  DateTime createdAt;
  String? avatarUrl;
  String? password;

  static const List<String> availableRoles = ['Admin', 'Clerk', 'Inspector'];

  StaffAccount({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.isActive = true,
    required this.createdAt,
    this.avatarUrl,
    this.password,
  });

  static String normalizeRole(String rawRole) {
    final r = rawRole.trim().toLowerCase();
    if (r == 'super admin' || r == 'superadmin' || r == 'super_admin' || r == 'admin') return 'Admin';
    if (r.contains('inspector')) return 'Inspector';
    if (r == 'clerk' ||
        r == 'receiving clerk' ||
        r == 'document verifier' ||
        r == 'cashier' ||
        r == 'releasing officer') {
      return 'Clerk';
    }
    return 'Admin';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'email': email,
        'role': normalizeRole(role),
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
        'avatarUrl': avatarUrl,
        if (password != null && password!.isNotEmpty) 'password': password,
      };

  factory StaffAccount.fromJson(Map<String, dynamic> json) => StaffAccount(
        id: json['id']?.toString() ?? UniqueKey().toString(),
        fullName: json['fullName']?.toString() ?? 'Staff Member',
        email: json['email']?.toString() ?? '',
        role: normalizeRole(json['role']?.toString() ?? 'Admin'),
        isActive: json['isActive'] as bool? ?? true,
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
            : DateTime.now(),
        avatarUrl: json['avatarUrl']?.toString(),
        password: json['password']?.toString(),
      );
}

// ═══════════════════════════════════════════════════════════
//  MODEL: SLAUGHTER SCHEDULE & CAPACITY
// ═══════════════════════════════════════════════════════════
class SlaughterScheduleCapacity {
  List<String> operatingDays;
  String openingTime; // '05:00'
  String closingTime; // '17:00'
  String cutoffTime; // '15:00'
  int maxHeadsPerDay;
  int maxHogPerDay;
  int maxCattlePerDay;
  int maxCarabaoPerDay;
  int maxGoatPerDay;
  int maxPoultryPerDay;
  bool isOperational;
  String noticeMessage;

  SlaughterScheduleCapacity({
    required this.operatingDays,
    required this.openingTime,
    required this.closingTime,
    required this.cutoffTime,
    required this.maxHeadsPerDay,
    required this.maxHogPerDay,
    required this.maxCattlePerDay,
    required this.maxCarabaoPerDay,
    required this.maxGoatPerDay,
    this.maxPoultryPerDay = 50,
    this.isOperational = true,
    this.noticeMessage = 'Standard operating schedule active.',
  });

  Map<String, dynamic> toJson() => {
        'operatingDays': operatingDays,
        'openingTime': openingTime,
        'closingTime': closingTime,
        'cutoffTime': cutoffTime,
        'maxHeadsPerDay': maxHeadsPerDay,
        'maxHogPerDay': maxHogPerDay,
        'maxCattlePerDay': maxCattlePerDay,
        'maxCarabaoPerDay': maxCarabaoPerDay,
        'maxGoatPerDay': maxGoatPerDay,
        'maxPoultryPerDay': maxPoultryPerDay,
        'isOperational': isOperational,
        'noticeMessage': noticeMessage,
      };

  factory SlaughterScheduleCapacity.fromJson(Map<String, dynamic> json) =>
      SlaughterScheduleCapacity(
        operatingDays: (json['operatingDays'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'],
        openingTime: json['openingTime']?.toString() ?? '05:00',
        closingTime: json['closingTime']?.toString() ?? '17:00',
        cutoffTime: json['cutoffTime']?.toString() ?? '15:00',
        maxHeadsPerDay: (json['maxHeadsPerDay'] as num?)?.toInt() ?? 300,
        maxHogPerDay: (json['maxHogPerDay'] as num?)?.toInt() ?? 60,
        maxCattlePerDay: (json['maxCattlePerDay'] as num?)?.toInt() ?? 20,
        maxCarabaoPerDay: (json['maxCarabaoPerDay'] as num?)?.toInt() ?? 10,
        maxGoatPerDay: (json['maxGoatPerDay'] as num?)?.toInt() ?? 10,
        maxPoultryPerDay: (json['maxPoultryPerDay'] as num?)?.toInt() ?? 50,
        isOperational: json['isOperational'] as bool? ?? true,
        noticeMessage: json['noticeMessage']?.toString() ??
            'Standard operating schedule active.',
      );
}

// ═══════════════════════════════════════════════════════════
//  APP SETTINGS SERVICE (SINGLETON & CHANGENOTIFIER)
// ═══════════════════════════════════════════════════════════
class AppSettingsService extends ChangeNotifier {
  static final AppSettingsService _instance = AppSettingsService._internal();
  static AppSettingsService get instance => _instance;

  AppSettingsService._internal();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  // 1. Fees & Rates per animal type
  final Map<String, AnimalFeeSchedule> _feeSchedules = {
    'hog': AnimalFeeSchedule(
      animalType: 'hog',
      facilityFee: 60.0,
      permitToSlaughterFee: 60.0,
      vetHealthCertFee: 50.0,
      corralFee: 40.0,
      anteMortemFee: 40.0,
      postMortemRatePerKg: 5.0,
      deliveryVanFee: 60.0,
    ),
    'cattle': AnimalFeeSchedule(
      animalType: 'cattle',
      facilityFee: 120.0,
      permitToSlaughterFee: 80.0,
      vetHealthCertFee: 50.0,
      corralFee: 60.0,
      anteMortemFee: 50.0,
      postMortemRatePerKg: 6.0,
      deliveryVanFee: 100.0,
    ),
    'carabao': AnimalFeeSchedule(
      animalType: 'carabao',
      facilityFee: 120.0,
      permitToSlaughterFee: 80.0,
      vetHealthCertFee: 50.0,
      corralFee: 60.0,
      anteMortemFee: 50.0,
      postMortemRatePerKg: 6.0,
      deliveryVanFee: 100.0,
    ),
    'goat': AnimalFeeSchedule(
      animalType: 'goat',
      facilityFee: 40.0,
      permitToSlaughterFee: 40.0,
      vetHealthCertFee: 30.0,
      corralFee: 25.0,
      anteMortemFee: 25.0,
      postMortemRatePerKg: 4.0,
      deliveryVanFee: 40.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    ),
    'sheep': AnimalFeeSchedule(
      animalType: 'sheep',
      facilityFee: 40.0,
      permitToSlaughterFee: 40.0,
      vetHealthCertFee: 30.0,
      corralFee: 25.0,
      anteMortemFee: 25.0,
      postMortemRatePerKg: 4.0,
      deliveryVanFee: 40.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    ),
  };

  Map<String, AnimalFeeSchedule> get feeSchedules =>
      Map.unmodifiable(_feeSchedules);

  AnimalFeeSchedule getFeeRatesForAnimal(String? animalType) {
    if (animalType == null) return _feeSchedules['hog']!;
    final normalized = animalType.toLowerCase().trim();
    if (_feeSchedules.containsKey(normalized)) {
      return _feeSchedules[normalized]!;
    }
    // Partial matches
    if (normalized.contains('sheep') || normalized.contains('ovine')) {
      return _feeSchedules['sheep'] ?? _feeSchedules['goat']!;
    }
    if (normalized.contains('goat') || normalized.contains('caprine')) {
      return _feeSchedules['goat']!;
    }
    if (normalized.contains('cat') ||
        normalized.contains('cow') ||
        normalized.contains('bovine')) {
      return _feeSchedules['cattle']!;
    }
    if (normalized.contains('cara') || normalized.contains('buffalo')) {
      return _feeSchedules['carabao']!;
    }
    if (normalized.contains('hog') ||
        normalized.contains('pig') ||
        normalized.contains('swine')) {
      return _feeSchedules['hog']!;
    }
    return _feeSchedules['hog']!;
  }

  Future<void> updateFeeSchedule(AnimalFeeSchedule schedule) async {
    _feeSchedules[schedule.animalType.toLowerCase()] = schedule;
    notifyListeners();
    await _saveFeesToPrefs();
  }

  Future<void> resetFeesToDefaults() async {
    _feeSchedules['hog'] = AnimalFeeSchedule(
      animalType: 'hog',
      facilityFee: 60.0,
      permitToSlaughterFee: 60.0,
      vetHealthCertFee: 50.0,
      corralFee: 40.0,
      anteMortemFee: 40.0,
      postMortemRatePerKg: 5.0,
      deliveryVanFee: 60.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    );
    _feeSchedules['cattle'] = AnimalFeeSchedule(
      animalType: 'cattle',
      facilityFee: 120.0,
      permitToSlaughterFee: 80.0,
      vetHealthCertFee: 50.0,
      corralFee: 60.0,
      anteMortemFee: 50.0,
      postMortemRatePerKg: 6.0,
      deliveryVanFee: 100.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    );
    _feeSchedules['carabao'] = AnimalFeeSchedule(
      animalType: 'carabao',
      facilityFee: 120.0,
      permitToSlaughterFee: 80.0,
      vetHealthCertFee: 50.0,
      corralFee: 60.0,
      anteMortemFee: 50.0,
      postMortemRatePerKg: 6.0,
      deliveryVanFee: 100.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    );
    _feeSchedules['goat'] = AnimalFeeSchedule(
      animalType: 'goat',
      facilityFee: 40.0,
      permitToSlaughterFee: 40.0,
      vetHealthCertFee: 30.0,
      corralFee: 25.0,
      anteMortemFee: 25.0,
      postMortemRatePerKg: 4.0,
      deliveryVanFee: 40.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    );
    _feeSchedules['sheep'] = AnimalFeeSchedule(
      animalType: 'sheep',
      facilityFee: 40.0,
      permitToSlaughterFee: 40.0,
      vetHealthCertFee: 30.0,
      corralFee: 25.0,
      anteMortemFee: 25.0,
      postMortemRatePerKg: 4.0,
      deliveryVanFee: 40.0,
      additionalFee: 0.0,
      additionalFeeLabel: 'Additional Regulatory Surcharge',
    );
    notifyListeners();
    await _saveFeesToPrefs();
  }

  Future<void>? _authInFlight;
  DateTime? _lastAuthAttemptAt;

  Future<void> _ensureAdminAuth({bool force = false}) async {
    final client = Supabase.instance.client;
    final session = client.auth.currentSession;
    final isExpired = session?.isExpired ?? true;

    if (session != null && !isExpired) return;

    // Coalesce concurrent callers into a single in-flight auth attempt
    if (_authInFlight != null) {
      return _authInFlight;
    }

    // Prevent polling loops from hammering /auth/v1/token on repeated failures
    if (!force && _lastAuthAttemptAt != null) {
      final elapsed = DateTime.now().difference(_lastAuthAttemptAt!);
      if (elapsed < const Duration(seconds: 30)) {
        return;
      }
    }

    _authInFlight = _performAdminAuth(session, isExpired);
    try {
      await _authInFlight;
    } finally {
      _authInFlight = null;
    }
  }

  Future<void> _performAdminAuth(Session? session, bool isExpired) async {
    _lastAuthAttemptAt = DateTime.now();
    final client = Supabase.instance.client;

    // 1. If we have an existing session that is simply expired, try refreshing first
    if (session != null && isExpired) {
      try {
        final refreshed = await client.auth.refreshSession();
        if (refreshed.session != null) {
          debugPrint('AppSettingsService: Active session refreshed.');
          return;
        }
      } catch (_) {}
    }

    // 2. Collect candidate credentials (active staff override first, then prefs, staff_accounts, and primary default)
    final List<Map<String, String>> candidates = [];
    if (hasActiveStaffSession && _activeStaffOverrideEmail != null) {
      for (final s in _staffAccounts) {
        if (s.email.trim().toLowerCase() == _activeStaffOverrideEmail!.trim().toLowerCase() &&
            (s.password?.isNotEmpty ?? false)) {
          candidates.add({'email': s.email.trim(), 'password': s.password!});
        }
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString('admin_auth_email')?.trim() ?? '';
      final savedPass = prefs.getString('admin_auth_password') ?? '';
      if (savedEmail.isNotEmpty && savedPass.isNotEmpty) {
        candidates.add({'email': savedEmail, 'password': savedPass});
      }
    } catch (_) {}

    for (final s in _staffAccounts) {
      if (StaffAccount.normalizeRole(s.role) == 'Admin' &&
          s.email.trim().isNotEmpty &&
          s.email.toLowerCase() != 'admin.mendoza@tabaco.gov.ph' &&
          s.email.toLowerCase() != 'admin@tabaco.gov.ph' &&
          (s.password?.isNotEmpty ?? false)) {
        candidates.add({'email': s.email.trim(), 'password': s.password!});
      }
    }

    // Guarantee primary admin credentials are always attempted
    candidates.add({'email': 'tcaaslaughterhouse@gmail.com', 'password': 'admin123'});

    for (final cred in candidates) {
      try {
        final res = await client.auth.signInWithPassword(
          email: cred['email']!,
          password: cred['password']!,
        );
        if (res.session != null) {
          debugPrint('AppSettingsService: Background Admin RLS session authenticated (${cred['email']}).');
          return;
        }
      } catch (_) {}
    }
  }

  Future<void> ensureAdminAuthSession({bool force = false}) =>
      _ensureAdminAuth(force: force);

  Future<void> reloadFromSupabase() async {
    try {
      await _ensureAdminAuth();
      final client = Supabase.instance.client;

      // 1. Reload Fee Schedules
      try {
        final feeRow = await client
            .from('system_settings')
            .select('value')
            .eq('key', 'fee_schedules')
            .maybeSingle();
        if (feeRow != null && feeRow['value'] != null) {
          final rawVal = feeRow['value'];
          final Map<String, dynamic> decoded = rawVal is String
              ? jsonDecode(rawVal) as Map<String, dynamic>
              : Map<String, dynamic>.from(rawVal as Map);
          decoded.forEach((key, val) {
            if (val is Map<String, dynamic>) {
              _feeSchedules[key.toLowerCase()] = AnimalFeeSchedule.fromJson(val);
            } else if (val is Map) {
              _feeSchedules[key.toLowerCase()] =
                  AnimalFeeSchedule.fromJson(Map<String, dynamic>.from(val));
            }
          });
          final prefs = await SharedPreferences.getInstance();
          final map = _feeSchedules.map((k, v) => MapEntry(k, v.toJson()));
          await prefs.setString('app_fees_json', jsonEncode(map));
        }
      } catch (e) {
        debugPrint('reloadFromSupabase fee error: $e');
      }

      // 2. Reload Staff Accounts
      try {
        final staffRow = await client
            .from('system_settings')
            .select('value')
            .eq('key', 'staff_accounts')
            .maybeSingle();
        if (staffRow != null && staffRow['value'] != null) {
          final rawVal = staffRow['value'];
          final List decoded = rawVal is String
              ? jsonDecode(rawVal) as List
              : (rawVal as List);
          _staffAccounts.clear();
          bool normalizedLegacyRoles = false;
          for (var item in decoded) {
            StaffAccount? acct;
            if (item is Map<String, dynamic>) {
              acct = StaffAccount.fromJson(item);
            } else if (item is Map) {
              acct = StaffAccount.fromJson(Map<String, dynamic>.from(item));
            }
            if (acct != null) {
              final rawRole = (item is Map ? (item['role']?.toString() ?? '') : acct.role);
              final normalized = StaffAccount.normalizeRole(acct.role);
              if (acct.email.trim().toLowerCase() == 'tcaaslaughterhouse@gmail.com' &&
                  normalized != 'Admin') {
                acct.role = 'Admin';
                normalizedLegacyRoles = true;
              } else if (rawRole.trim().toLowerCase() == 'super admin' ||
                  rawRole.trim().toLowerCase() == 'superadmin' ||
                  rawRole.trim().toLowerCase() == 'super_admin') {
                acct.role = 'Admin';
                normalizedLegacyRoles = true;
              }
              _staffAccounts.add(acct);
            }
          }
          if (_profileEmail.trim().toLowerCase() == 'tcaaslaughterhouse@gmail.com') {
            _currentRole = 'Admin';
          } else {
            _currentRole = StaffAccount.normalizeRole(_currentRole);
          }
          final prefs = await SharedPreferences.getInstance();
          final list = _staffAccounts.map((s) => s.toJson()).toList();
          await prefs.setString('app_staff_json', jsonEncode(list));
          if (normalizedLegacyRoles) {
            await _saveStaffToPrefs();
          }
          debugPrint('reloadFromSupabase: Loaded ${_staffAccounts.length} staff accounts.');
          await _ensureAdminAuth();
        }
      } catch (e) {
        debugPrint('reloadFromSupabase staff error: $e');
      }

      // 3. Reload Schedule & Capacity
      try {
        final schedRow = await client
            .from('system_settings')
            .select('value')
            .eq('key', 'schedule_capacity')
            .maybeSingle();
        if (schedRow != null && schedRow['value'] != null) {
          final rawVal = schedRow['value'];
          final Map<String, dynamic> decoded = rawVal is String
              ? jsonDecode(rawVal) as Map<String, dynamic>
              : Map<String, dynamic>.from(rawVal as Map);
          _scheduleCapacity = SlaughterScheduleCapacity.fromJson(decoded);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('app_schedule_json', jsonEncode(_scheduleCapacity.toJson()));
          debugPrint('reloadFromSupabase: Loaded schedule capacity maxHeads=${_scheduleCapacity.maxHeadsPerDay}.');
        }
      } catch (e) {
        debugPrint('reloadFromSupabase schedule error: $e');
      }

      // 4. Reload Appearance & Branding
      try {
        final appRow = await client
            .from('system_settings')
            .select('value')
            .eq('key', 'appearance')
            .maybeSingle();
        if (appRow != null && appRow['value'] != null) {
          final rawVal = appRow['value'];
          final Map<String, dynamic> decoded = rawVal is String
              ? jsonDecode(rawVal) as Map<String, dynamic>
              : Map<String, dynamic>.from(rawVal as Map);
          final logo = decoded['cityLogoPath']?.toString().trim();
          final title = decoded['headerTitle']?.toString().trim();
          final subtitle = decoded['headerSubtitle']?.toString().trim();
          if (logo != null && logo.isNotEmpty) _cityLogoPath = logo;
          bool migratedLegacyTitle = false;
          if (title != null && title.isNotEmpty) {
            if (title.toLowerCase() == 'city abattoir system') {
              _headerTitle = 'TC "AA" Slaughterhouse';
              migratedLegacyTitle = true;
            } else {
              _headerTitle = title;
            }
          }
          if (subtitle != null && subtitle.isNotEmpty) _headerSubtitle = subtitle;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('app_city_logo', _cityLogoPath);
          await prefs.setString('app_header_title', _headerTitle);
          await prefs.setString('app_header_subtitle', _headerSubtitle);
          if (migratedLegacyTitle) {
            try {
              await client.from('system_settings').upsert({
                'key': 'appearance',
                'value': {
                  'cityLogoPath': _cityLogoPath,
                  'headerTitle': _headerTitle,
                  'headerSubtitle': _headerSubtitle,
                },
                'updated_at': DateTime.now().toIso8601String(),
              });
            } catch (_) {}
          }
        }
      } catch (e) {
        debugPrint('reloadFromSupabase appearance error: $e');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('reloadFromSupabase general error: $e');
    }
  }

  // 2. Staff Accounts & Roles
  final List<StaffAccount> _staffAccounts = [
    StaffAccount(
      id: '8361ee85-bbb1-43fa-bf73-4b9daa9dcfe6',
      fullName: 'TCAASLAUGHTERHOUSE',
      email: 'tcaaslaughterhouse@gmail.com',
      role: 'Admin',
      isActive: true,
      createdAt: DateTime(2026, 11, 8),
      password: 'admin123',
    ),
    StaffAccount(
      id: 'staff-1794127875274',
      fullName: 'Tan Bino',
      email: 'jonathanbino63@gmail.com',
      role: 'Clerk',
      isActive: true,
      createdAt: DateTime(2026, 11, 8),
      password: 'clerk123',
    ),
    StaffAccount(
      id: 'staff-1794127966718',
      fullName: 'Drie Barasona',
      email: 'andriebarasona46@gmail.com',
      role: 'Inspector',
      isActive: true,
      createdAt: DateTime(2026, 11, 8),
      password: 'inspector123',
    ),
  ];

  List<StaffAccount> get staffAccounts => List.unmodifiable(_staffAccounts);

  String? _activeStaffOverrideEmail;
  String? get activeStaffOverrideEmail => _activeStaffOverrideEmail;
  bool get hasActiveStaffSession =>
      _activeStaffOverrideEmail != null && _activeStaffOverrideEmail!.isNotEmpty;

  /// Returns all active inspector names based on staff accounts & roles configured in the system.
  List<String> get configuredInspectors {
    final inspectors = _staffAccounts
        .where((s) => s.isActive && s.role.trim().toLowerCase() == 'inspector')
        .map((s) => s.fullName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    if (inspectors.isNotEmpty) return inspectors;

    // Fallback: search for any staff whose role contains 'inspector'
    final fallback = _staffAccounts
        .where((s) => s.isActive && s.role.toLowerCase().contains('inspector'))
        .map((s) => s.fullName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();
    if (fallback.isNotEmpty) return fallback;

    // Standard default if no staff has inspector role yet
    return ['Dr. Maria Clara Reyes'];
  }

  String _currentRole = 'Admin';
  String get currentRole => StaffAccount.normalizeRole(_currentRole);
  bool get isAdmin =>
      StaffAccount.normalizeRole(_currentRole) == 'Admin';
  bool get isSuperAdmin => isAdmin;
  bool get isAdminOrSuperAdmin => isAdmin;

  void setCurrentRole(String role) {
    _currentRole = StaffAccount.normalizeRole(role);
    notifyListeners();
    _saveProfileToPrefs();
  }

  Future<void> setActiveStaffSession(StaffAccount? staff) async {
    final prefs = await SharedPreferences.getInstance();
    if (staff == null) {
      _activeStaffOverrideEmail = null;
      await prefs.remove('active_staff_override_email');
    } else {
      _activeStaffOverrideEmail = staff.email;
      _profileName = staff.fullName;
      _profileEmail = staff.email;
      _currentRole = staff.email.trim().toLowerCase() == 'tcaaslaughterhouse@gmail.com'
          ? 'Admin'
          : StaffAccount.normalizeRole(staff.role);
      await prefs.setString('active_staff_override_email', staff.email);
      await _saveProfileToPrefs();
      notifyListeners();
    }
  }

  Future<void> addStaffAccount(StaffAccount staff) async {
    _staffAccounts.add(staff);
    notifyListeners();
    await _saveStaffToPrefs();
    AuditLogService.instance.log(
      action: 'staff_created',
      module: 'Staff & Roles',
      targetId: staff.id,
      targetRef: staff.email,
      details: {'full_name': staff.fullName, 'role': staff.role},
    );
  }

  Future<void> toggleStaffStatus(String id) async {
    final idx = _staffAccounts.indexWhere((s) => s.id == id);
    if (idx != -1) {
      _staffAccounts[idx].isActive = !_staffAccounts[idx].isActive;
      notifyListeners();
      await _saveStaffToPrefs();
      final s = _staffAccounts[idx];
      AuditLogService.instance.log(
        action: s.isActive ? 'staff_activated' : 'staff_deactivated',
        module: 'Staff & Roles',
        targetId: s.id,
        targetRef: s.email,
        details: {'full_name': s.fullName, 'role': s.role},
      );
    }
  }

  Future<void> updateStaffRole(String id, String newRole) async {
    final idx = _staffAccounts.indexWhere((s) => s.id == id);
    if (idx != -1) {
      final oldRole = _staffAccounts[idx].role;
      _staffAccounts[idx].role = StaffAccount.normalizeRole(newRole);
      notifyListeners();
      await _saveStaffToPrefs();
      final s = _staffAccounts[idx];
      try {
        await Supabase.instance.client.rpc('super_admin_update_staff_role', params: {
          'p_target_email': s.email,
          'p_new_role': s.role.toLowerCase(),
        });
      } catch (_) {
        try {
          await Supabase.instance.client.rpc('super_admin_sync_staff_profile', params: {
            'p_target_email': s.email,
            'p_full_name': s.fullName,
            'p_role': s.role,
            'p_is_active': s.isActive,
          });
        } catch (e) {
          debugPrint('super_admin_sync_staff_profile notice: $e');
        }
      }
      AuditLogService.instance.log(
        action: 'staff_role_updated',
        module: 'Staff & Roles',
        targetId: s.id,
        targetRef: s.email,
        details: {'from': oldRole, 'to': s.role},
      );
    }
  }

  Future<void> updateStaffPassword(String id, String newPassword) async {
    final idx = _staffAccounts.indexWhere((s) => s.id == id);
    if (idx != -1) {
      _staffAccounts[idx].password = newPassword;
      notifyListeners();
      await _saveStaffToPrefs();
      final s = _staffAccounts[idx];
      try {
        await Supabase.instance.client.rpc('super_admin_set_staff_password', params: {
          'p_target_email': s.email,
          'p_new_password': newPassword,
        });
      } catch (e) {
        debugPrint('super_admin_set_staff_password notice: $e');
      }
      AuditLogService.instance.log(
        action: 'staff_password_reset',
        module: 'Staff & Roles',
        targetId: s.id,
        targetRef: s.email,
        details: {'full_name': s.fullName, 'role': s.role},
      );
    }
  }

  Future<bool> deleteStaffAccount(String id) async {
    final idx = _staffAccounts.indexWhere((s) => s.id == id);
    final removed = idx != -1 ? _staffAccounts[idx] : null;
    bool deletedFromDatabase = false;

    if (removed != null && removed.email.trim().isNotEmpty) {
      try {
        await _ensureAdminAuth();
        final res = await Supabase.instance.client.rpc(
          'super_admin_delete_staff_account',
          params: {'p_target_email': removed.email.trim()},
        );
        if (res is Map) {
          deletedFromDatabase = res['ok'] == true;
        } else {
          deletedFromDatabase = true;
        }
      } catch (e) {
        debugPrint('super_admin_delete_staff_account RPC note: $e');
      }
    }

    _staffAccounts.removeWhere((s) => s.id == id);
    notifyListeners();
    await _saveStaffToPrefs();
    if (removed != null) {
      AuditLogService.instance.log(
        action: 'staff_deleted',
        module: 'Staff & Roles',
        targetId: removed.id,
        targetRef: removed.email,
        details: {
          'full_name': removed.fullName,
          'role': removed.role,
          'deleted_from_database': deletedFromDatabase,
        },
      );
    }
    return deletedFromDatabase;
  }

  Future<void> removeStaffAccountWhere(bool Function(StaffAccount) test) async {
    _staffAccounts.removeWhere(test);
    notifyListeners();
    await _saveStaffToPrefs();
  }

  /// Determines whether a sidebar navigation index is permitted for the active role.
  /// Module indices:
  /// 0: Dashboard (Role-specific: Admin Dashboard, Clerk Dashboard, or Inspector Dashboard)
  /// 1: Receiving & New Requests
  /// 2: Document Verification
  /// 3: Slaughter & Inspection
  /// 4: Payment & Cashiering
  /// 5: Meat Releasing
  /// 6: Reports & Records
  /// 7: Settings (Full Settings for Admin, My Profile for Clerk/Inspector)
  /// 8: Illegal Slaughter Reports (Admin only)
  bool isModuleAllowed(int moduleIndex) {
    final normalized = StaffAccount.normalizeRole(_currentRole);
    if (normalized == 'Admin') return true;

    // All roles can access Dashboard (0) and Settings / My Profile (7)
    if (moduleIndex == 0 || moduleIndex == 7) return true;

    switch (normalized) {
      case 'Clerk':
        // Clerk handles: Receiving (1), Document Verification (2), Payment & Cashiering (4), Meat Releasing (5)
        return moduleIndex == 1 || moduleIndex == 2 || moduleIndex == 4 || moduleIndex == 5;
      case 'Inspector':
        // Inspector handles: Slaughter & Inspection (3)
        return moduleIndex == 3;
      default:
        return true;
    }
  }

  // 3. Slaughter Schedule & Capacity
  SlaughterScheduleCapacity _scheduleCapacity = SlaughterScheduleCapacity(
    operatingDays: [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday'
    ],
    openingTime: '05:00',
    closingTime: '17:00',
    cutoffTime: '15:00',
    maxHeadsPerDay: 300,
    maxHogPerDay: 60,
    maxCattlePerDay: 20,
    maxCarabaoPerDay: 10,
    maxGoatPerDay: 10,
    maxPoultryPerDay: 50,
    isOperational: true,
    noticeMessage: 'Regular slaughter operations on schedule.',
  );

  SlaughterScheduleCapacity get scheduleCapacity => _scheduleCapacity;

  Future<void> updateScheduleCapacity(SlaughterScheduleCapacity newSchedule) async {
    _scheduleCapacity = newSchedule;
    notifyListeners();
    await _saveScheduleToPrefs();
  }

  // 4. My Profile
  String _profileName = 'Slaughterhouse Administrator';
  String get profileName => _profileName;

  String _profileEmail = '';
  String get profileEmail {
    if (_activeStaffOverrideEmail != null && _activeStaffOverrideEmail!.isNotEmpty) {
      return _activeStaffOverrideEmail!;
    }
    if (_profileEmail.isNotEmpty) {
      return _profileEmail;
    }
    return Supabase.instance.client.auth.currentUser?.email ?? '';
  }

  String? _profilePhotoUrl;
  String? get profilePhotoUrl => _profilePhotoUrl;

  Future<void> updateProfileName(String newName) async {
    _profileName = newName.trim();
    notifyListeners();
    await _saveProfileToPrefs();

    // Sync with Supabase Auth user metadata & profiles table if user is signed in
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'full_name': _profileName}),
        );
        try {
          await Supabase.instance.client
              .from('profiles')
              .update({'full_name': _profileName}).eq('id', user.id);
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<void> updateProfilePhoto(String? photoUrl) async {
    _profilePhotoUrl = photoUrl;
    notifyListeners();
    await _saveProfileToPrefs();

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null && photoUrl != null) {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'avatar_url': photoUrl}),
        );
        try {
          await Supabase.instance.client
              .from('profiles')
              .update({'avatar_url': photoUrl}).eq('id', user.id);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void syncWithAuthUser([User? authUser]) {
    // If a Clerk or Inspector logged in using their StaffAccount session override,
    // keep their exclusive staff identity and role locked.
    if (_activeStaffOverrideEmail != null && _activeStaffOverrideEmail!.isNotEmpty) {
      final idx = _staffAccounts.indexWhere(
        (s) => s.email.toLowerCase() == _activeStaffOverrideEmail!.toLowerCase(),
      );
      if (idx != -1) {
        final staff = _staffAccounts[idx];
        _profileName = staff.fullName;
        _profileEmail = staff.email;
        _currentRole = StaffAccount.normalizeRole(staff.role);
        notifyListeners();
        return;
      }
    }

    final user = authUser ?? Supabase.instance.client.auth.currentUser;
    if (user != null) {
      if (user.email != null && user.email!.isNotEmpty) {
        _profileEmail = user.email!;
      }

      // Check if the authenticated user's email matches a StaffAccount in Settings -> Staff & Roles
      final matchedIdx = _staffAccounts.indexWhere(
        (s) => s.email.toLowerCase() == _profileEmail.toLowerCase(),
      );
      if (matchedIdx != -1) {
        final staff = _staffAccounts[matchedIdx];
        _profileName = staff.fullName;
        _currentRole = StaffAccount.normalizeRole(staff.role);
        if (staff.avatarUrl != null && staff.avatarUrl!.isNotEmpty) {
          _profilePhotoUrl = staff.avatarUrl;
        }
        notifyListeners();
        return;
      }

      final meta = user.userMetadata;
      if (meta != null) {
        if (meta['full_name'] != null && meta['full_name'].toString().trim().isNotEmpty) {
          _profileName = meta['full_name'].toString().trim();
        }
        if (meta['avatar_url'] != null && meta['avatar_url'].toString().trim().isNotEmpty) {
          _profilePhotoUrl = meta['avatar_url'].toString().trim();
        }
        if (_profileEmail.trim().toLowerCase() == 'tcaaslaughterhouse@gmail.com') {
          _currentRole = 'Admin';
        } else if (meta['role'] != null) {
          _currentRole = StaffAccount.normalizeRole(meta['role'].toString());
        }
      }
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    // A) If a StaffAccount session override is active (e.g. Clerk or Inspector)
    if (_activeStaffOverrideEmail != null && _activeStaffOverrideEmail!.isNotEmpty) {
      final idx = _staffAccounts.indexWhere(
        (s) => s.email.toLowerCase() == _activeStaffOverrideEmail!.toLowerCase(),
      );

      if (idx != -1) {
        final staff = _staffAccounts[idx];
        final configuredPass = staff.password?.trim() ?? '';

        if (configuredPass.isNotEmpty && currentPassword != configuredPass) {
          throw const AuthException('The existing / current password you entered is incorrect.');
        }

        // 1. Update the StaffAccount's configured password in local and Supabase system_settings
        staff.password = newPassword;
        notifyListeners();
        await _saveStaffToPrefs();

        // 2. Also try updating their Supabase Auth password if their email exists as an independent Auth user
        final client = Supabase.instance.client;
        try {
          final res = await client.auth.signInWithPassword(
            email: staff.email,
            password: currentPassword,
          );
          if (res.user != null) {
            await client.auth.updateUser(UserAttributes(password: newPassword));
          }
        } catch (_) {
          // If not a separate Supabase Auth user, the StaffAccount update above is authoritative.
        }

        debugPrint('Staff password updated successfully for: ${staff.email}');
        return true;
      }
    }

    // B) Standard Supabase Auth sign-in / Admin account
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null || user.email == null || user.email!.isEmpty) {
      throw const AuthException(
        'No active session found. Please log in again to change password.',
      );
    }

    try {
      // 1. Re-authenticate user with existing password to verify identity and refresh token
      await client.auth.signInWithPassword(
        email: user.email!,
        password: currentPassword,
      );

      // 2. Apply new password
      final response = await client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      if (response.user == null) {
        throw const AuthException('Failed to update password in Supabase.');
      }

      // 3. Keep StaffAccount in sync if matching
      final matchIdx = _staffAccounts.indexWhere(
        (s) => s.email.toLowerCase() == user.email!.toLowerCase(),
      );
      if (matchIdx != -1) {
        _staffAccounts[matchIdx].password = newPassword;
        notifyListeners();
        await _saveStaffToPrefs();
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('admin_auth_password', newPassword);

      debugPrint('Password updated successfully for: ${user.email}');
      return true;
    } on AuthException catch (e) {
      debugPrint('Change password auth error: ${e.message}');
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials') || msg.contains('invalid credentials')) {
        throw const AuthException('The existing / current password you entered is incorrect.');
      }
      rethrow;
    } catch (e) {
      debugPrint('Change password error: $e');
      rethrow;
    }
  }

  // 5. Appearance
  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  String _cityLogoPath = 'assets/images/logo1.png';
  String get cityLogoPath => _cityLogoPath;

  String _headerTitle = 'TC "AA" Slaughterhouse';
  String get headerTitle => _headerTitle;

  String _headerSubtitle = 'CITY OF TABACO, ALBAY';
  String get headerSubtitle => _headerSubtitle;

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_mode', mode == ThemeMode.dark ? 'dark' : 'light');
  }

  Future<bool> updateAppearance({
    String? cityLogoPath,
    String? headerTitle,
    String? headerSubtitle,
  }) async {
    if (cityLogoPath != null && cityLogoPath.trim().isNotEmpty) {
      _cityLogoPath = cityLogoPath.trim();
    }
    if (headerTitle != null && headerTitle.trim().isNotEmpty) {
      _headerTitle = headerTitle.trim();
    }
    if (headerSubtitle != null && headerSubtitle.trim().isNotEmpty) {
      _headerSubtitle = headerSubtitle.trim();
    }
    notifyListeners();
    return await _saveAppearanceToPrefs();
  }

  Future<bool> resetAppearance() async {
    _cityLogoPath = 'assets/images/logo1.png';
    _headerTitle = 'TC "AA" Slaughterhouse';
    _headerSubtitle = 'CITY OF TABACO, ALBAY';
    _themeMode = ThemeMode.light;
    notifyListeners();
    return await _saveAppearanceToPrefs();
  }

  // ═══════════════════════════════════════════════════════════
  //  PERSISTENCE METHODS
  // ═══════════════════════════════════════════════════════════
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();

      // Load Theme
      final savedTheme = prefs.getString('app_theme_mode');
      if (savedTheme == 'dark') {
        _themeMode = ThemeMode.dark;
      } else {
        _themeMode = ThemeMode.light;
      }

      // Load Appearance
      final savedLogo = prefs.getString('app_city_logo');
      if (savedLogo != null && savedLogo.isNotEmpty) {
        _cityLogoPath = savedLogo;
      }
      final savedTitle = prefs.getString('app_header_title');
      if (savedTitle != null && savedTitle.isNotEmpty) {
        _headerTitle = savedTitle.trim() == 'City Abattoir System'
            ? 'TC "AA" Slaughterhouse'
            : savedTitle;
      }
      final savedSubtitle = prefs.getString('app_header_subtitle');
      if (savedSubtitle != null && savedSubtitle.isNotEmpty) {
        _headerSubtitle = savedSubtitle;
      }

      // Load Profile
      final savedProfileName = prefs.getString('app_profile_name');
      if (savedProfileName != null && savedProfileName.isNotEmpty) {
        _profileName = savedProfileName;
      }
      final savedPhotoUrl = prefs.getString('app_profile_photo');
      if (savedPhotoUrl != null && savedPhotoUrl.isNotEmpty) {
        _profilePhotoUrl = savedPhotoUrl;
      }
      final savedRole = prefs.getString('app_current_role');
      if (savedRole != null && savedRole.isNotEmpty) {
        _currentRole = savedRole;
      }

      final savedStaffEmail = prefs.getString('active_staff_override_email');
      if (savedStaffEmail != null && savedStaffEmail.isNotEmpty) {
        _activeStaffOverrideEmail = savedStaffEmail;
        final idx = _staffAccounts.indexWhere(
          (s) => s.email.toLowerCase() == savedStaffEmail.toLowerCase(),
        );
        if (idx != -1) {
          final staff = _staffAccounts[idx];
          _profileName = staff.fullName;
          _profileEmail = staff.email;
          _currentRole = StaffAccount.normalizeRole(staff.role);
        }
      }

      // Check current Supabase auth user
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        if (_activeStaffOverrideEmail == null) {
          _profileEmail = user.email ?? _profileEmail;
        }
        final meta = user.userMetadata;
        if (meta != null && _activeStaffOverrideEmail == null) {
          if (meta['full_name'] != null && _profileName == 'Slaughterhouse Administrator') {
            _profileName = meta['full_name'].toString();
          }
          if (meta['avatar_url'] != null && _profilePhotoUrl == null) {
            _profilePhotoUrl = meta['avatar_url'].toString();
          }
          if (meta['role'] != null) {
            _currentRole = StaffAccount.normalizeRole(meta['role'].toString());
          }
        }
      }

      // Purge any legacy 'admin@tabaco.gov.ph' or 'Super Admin'
      _staffAccounts.removeWhere((s) => s.email.toLowerCase() == 'admin@tabaco.gov.ph');
      for (final s in _staffAccounts) {
        s.role = StaffAccount.normalizeRole(s.role);
      }
      if (_profileEmail.toLowerCase() == 'admin@tabaco.gov.ph') {
        _profileEmail = '';
      }
      _currentRole = StaffAccount.normalizeRole(_currentRole);

      await _ensureAdminAuth();

      // Load Fees (Try Supabase system_settings first, then local fallback)
      try {
        final feeRow = await Supabase.instance.client
            .from('system_settings')
            .select('value')
            .eq('key', 'fee_schedules')
            .maybeSingle();
        if (feeRow != null && feeRow['value'] != null) {
          final rawVal = feeRow['value'];
          final Map<String, dynamic> decoded = rawVal is String
              ? jsonDecode(rawVal) as Map<String, dynamic>
              : Map<String, dynamic>.from(rawVal as Map);
          decoded.forEach((key, val) {
            if (val is Map<String, dynamic>) {
              _feeSchedules[key.toLowerCase()] = AnimalFeeSchedule.fromJson(val);
            } else if (val is Map) {
              _feeSchedules[key.toLowerCase()] =
                  AnimalFeeSchedule.fromJson(Map<String, dynamic>.from(val));
            }
          });
        } else {
          final feesJsonStr = prefs.getString('app_fees_json');
          if (feesJsonStr != null) {
            final Map<String, dynamic> decoded = jsonDecode(feesJsonStr);
            decoded.forEach((key, val) {
              if (val is Map<String, dynamic>) {
                _feeSchedules[key.toLowerCase()] = AnimalFeeSchedule.fromJson(val);
              }
            });
          }
        }
      } catch (e) {
        final feesJsonStr = prefs.getString('app_fees_json');
        if (feesJsonStr != null) {
          final Map<String, dynamic> decoded = jsonDecode(feesJsonStr);
          decoded.forEach((key, val) {
            if (val is Map<String, dynamic>) {
              _feeSchedules[key.toLowerCase()] = AnimalFeeSchedule.fromJson(val);
            }
          });
        }
      }

      // Load Staff (Try Supabase system_settings first, then local fallback)
      try {
        final staffRow = await Supabase.instance.client
            .from('system_settings')
            .select('value')
            .eq('key', 'staff_accounts')
            .maybeSingle();
        if (staffRow != null && staffRow['value'] != null) {
          final rawVal = staffRow['value'];
          final List decoded = rawVal is String
              ? jsonDecode(rawVal) as List
              : (rawVal as List);
          _staffAccounts.clear();
          for (var item in decoded) {
            if (item is Map<String, dynamic>) {
              _staffAccounts.add(StaffAccount.fromJson(item));
            } else if (item is Map) {
              _staffAccounts.add(StaffAccount.fromJson(Map<String, dynamic>.from(item)));
            }
          }
          final list = _staffAccounts.map((s) => s.toJson()).toList();
          await prefs.setString('app_staff_json', jsonEncode(list));
          await _ensureAdminAuth();
        } else {
          final staffJsonStr = prefs.getString('app_staff_json');
          if (staffJsonStr != null) {
            final List decoded = jsonDecode(staffJsonStr);
            _staffAccounts.clear();
            for (var item in decoded) {
              if (item is Map<String, dynamic>) {
                _staffAccounts.add(StaffAccount.fromJson(item));
              }
            }
          }
        }
      } catch (e) {
        final staffJsonStr = prefs.getString('app_staff_json');
        if (staffJsonStr != null) {
          final List decoded = jsonDecode(staffJsonStr);
          _staffAccounts.clear();
          for (var item in decoded) {
            if (item is Map<String, dynamic>) {
              _staffAccounts.add(StaffAccount.fromJson(item));
            }
          }
        }
      }

      // Load Schedule (Try Supabase system_settings first, then local fallback)
      try {
        final schedRow = await Supabase.instance.client
            .from('system_settings')
            .select('value')
            .eq('key', 'schedule_capacity')
            .maybeSingle();
        if (schedRow != null && schedRow['value'] != null) {
          final rawVal = schedRow['value'];
          final Map<String, dynamic> decoded = rawVal is String
              ? jsonDecode(rawVal) as Map<String, dynamic>
              : Map<String, dynamic>.from(rawVal as Map);
          _scheduleCapacity = SlaughterScheduleCapacity.fromJson(decoded);
          await prefs.setString('app_schedule_json', jsonEncode(_scheduleCapacity.toJson()));
        } else {
          final scheduleJsonStr = prefs.getString('app_schedule_json');
          if (scheduleJsonStr != null) {
            _scheduleCapacity = SlaughterScheduleCapacity.fromJson(jsonDecode(scheduleJsonStr));
          }
        }
      } catch (e) {
        final scheduleJsonStr = prefs.getString('app_schedule_json');
        if (scheduleJsonStr != null) {
          _scheduleCapacity = SlaughterScheduleCapacity.fromJson(jsonDecode(scheduleJsonStr));
        }
      }

      // Load Appearance (Try Supabase system_settings first, keep local fallback)
      try {
        final appRow = await Supabase.instance.client
            .from('system_settings')
            .select('value')
            .eq('key', 'appearance')
            .maybeSingle();
        if (appRow != null && appRow['value'] != null) {
          final rawVal = appRow['value'];
          final Map<String, dynamic> decoded = rawVal is String
              ? jsonDecode(rawVal) as Map<String, dynamic>
              : Map<String, dynamic>.from(rawVal as Map);
          final logo = decoded['cityLogoPath']?.toString().trim();
          final title = decoded['headerTitle']?.toString().trim();
          final subtitle = decoded['headerSubtitle']?.toString().trim();
          if (logo != null && logo.isNotEmpty) _cityLogoPath = logo;
          if (title != null && title.isNotEmpty) {
            _headerTitle = title.toLowerCase() == 'city abattoir system'
                ? 'TC "AA" Slaughterhouse'
                : title;
          }
          if (subtitle != null && subtitle.isNotEmpty) _headerSubtitle = subtitle;
          await prefs.setString('app_city_logo', _cityLogoPath);
          await prefs.setString('app_header_title', _headerTitle);
          await prefs.setString('app_header_subtitle', _headerSubtitle);
        }
      } catch (e) {
        debugPrint('AppSettingsService init appearance load error: $e');
      }

      _initialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('AppSettingsService init error: $e');
      _initialized = true;
    }
  }

  Future<void> _saveFeesToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = _feeSchedules.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString('app_fees_json', jsonEncode(map));

      // Persist to Supabase system_settings
      final client = Supabase.instance.client;
      try {
        await _ensureAdminAuth();
        await client.from('system_settings').upsert({
          'key': 'fee_schedules',
          'value': map,
          'updated_at': DateTime.now().toIso8601String(),
        });
        debugPrint('Saved fee_schedules to Supabase system_settings successfully.');
      } catch (authErr) {
        debugPrint('Admin auth upsert error, attempting fallback: $authErr');
        await client.from('system_settings').upsert({
          'key': 'fee_schedules',
          'value': map,
          'updated_at': DateTime.now().toIso8601String(),
        });
        debugPrint('Saved fee_schedules to Supabase system_settings without admin auth.');
      }
    } catch (e) {
      debugPrint('Error saving fees to Supabase: $e');
      rethrow;
    }
  }

  Future<void> _saveStaffToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _staffAccounts.map((s) => s.toJson()).toList();
      await prefs.setString('app_staff_json', jsonEncode(list));

      // Persist to Supabase system_settings
      await _ensureAdminAuth();
      final client = Supabase.instance.client;
      try {
        await client.from('system_settings').upsert({
          'key': 'staff_accounts',
          'value': list,
          'updated_at': DateTime.now().toIso8601String(),
        });
        debugPrint('Saved staff_accounts to Supabase system_settings successfully.');
      } catch (upsertErr) {
        debugPrint('Error upserting staff_accounts to Supabase: $upsertErr');
      }
    } catch (e) {
      debugPrint('Error saving staff: $e');
    }
  }

  Future<void> _saveScheduleToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_schedule_json', jsonEncode(_scheduleCapacity.toJson()));

      // Persist to Supabase system_settings
      await _ensureAdminAuth();
      final client = Supabase.instance.client;
      if (client.auth.currentSession != null) {
        await client.from('system_settings').upsert({
          'key': 'schedule_capacity',
          'value': _scheduleCapacity.toJson(),
          'updated_at': DateTime.now().toIso8601String(),
        });
        debugPrint('Saved schedule_capacity to Supabase system_settings successfully.');
      }
    } catch (e) {
      debugPrint('Error saving schedule: $e');
    }
  }

  Future<void> _saveProfileToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_profile_name', _profileName);
      if (_profilePhotoUrl != null) {
        await prefs.setString('app_profile_photo', _profilePhotoUrl!);
      }
      await prefs.setString('app_current_role', _currentRole);
    } catch (e) {
      debugPrint('Error saving profile: $e');
    }
  }

  Future<bool> _saveAppearanceToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_city_logo', _cityLogoPath);
      await prefs.setString('app_header_title', _headerTitle);
      await prefs.setString('app_header_subtitle', _headerSubtitle);

      // Persist to Supabase system_settings
      await _ensureAdminAuth();
      final client = Supabase.instance.client;
      if (client.auth.currentSession != null) {
        await client.from('system_settings').upsert(
          {
            'key': 'appearance',
            'value': {
              'cityLogoPath': _cityLogoPath,
              'headerTitle': _headerTitle,
              'headerSubtitle': _headerSubtitle,
            },
            'updated_at': DateTime.now().toIso8601String(),
          },
          onConflict: 'key',
        );
        debugPrint('Saved appearance to Supabase system_settings successfully.');
        return true;
      }
      debugPrint('Appearance saved locally only: no active Supabase session.');
      return false;
    } catch (e) {
      debugPrint('Error saving appearance to Supabase: $e');
      return false;
    }
  }
}
