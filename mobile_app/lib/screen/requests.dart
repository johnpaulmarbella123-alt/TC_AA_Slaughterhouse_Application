import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'how_it_works.dart';
import '../services/document_verifier.dart';
import '../utils/text_capitalization_formatters.dart';
import '../widgets/animated_select_dropdown.dart';

class RequestsContent extends StatefulWidget {
  final ValueNotifier<String?>? preselectedLivestockNotifier;

  const RequestsContent({super.key, this.preselectedLivestockNotifier});

  @override
  State<RequestsContent> createState() => _RequestsContentState();
}

const List<Map<String, String>> albayMunicipalities = [
  {"code": "050517000", "name": "City of Tabaco"},
  {"code": "050501000", "name": "Bacacay"},
  {"code": "050502000", "name": "Camalig"},
  {"code": "050503000", "name": "Daraga"},
  {"code": "050504000", "name": "Guinobatan"},
  {"code": "050505000", "name": "Jovellar"},
  {"code": "050506000", "name": "City of Legazpi"},
  {"code": "050507000", "name": "Libon"},
  {"code": "050508000", "name": "City of Ligao"},
  {"code": "050509000", "name": "Malilipot"},
  {"code": "050510000", "name": "Malinao"},
  {"code": "050511000", "name": "Manito"},
  {"code": "050512000", "name": "Oas"},
  {"code": "050513000", "name": "Pio Duran"},
  {"code": "050514000", "name": "Polangui"},
  {"code": "050515000", "name": "Rapu-Rapu"},
  {"code": "050516000", "name": "Santo Domingo"},
  {"code": "050518000", "name": "Tiwi"},
];

const List<Map<String, String>> firstDistrictAlbayMunicipalities = [
  {"code": "050517000", "name": "City of Tabaco"},
  {"code": "050501000", "name": "Bacacay"},
  {"code": "050509000", "name": "Malilipot"},
  {"code": "050510000", "name": "Malinao"},
  {"code": "050516000", "name": "Santo Domingo"},
  {"code": "050518000", "name": "Tiwi"},
];

const List<String> tabacoBarangays = [
  "Agnas", "Bacolod", "Bangkilingan", "Bantayan", "Baranghawon", "Basagan", "Basud (Pob.)",
  "Bogñabong", "Bombon (Pob.)", "Bonot", "San Isidro", "Buang", "Buhian", "Cabagñan",
  "Cobo", "Comon", "Cormidal", "Divino Rostro (Pob.)", "Fatima", "Guinobat", "Hacienda",
  "Magapo", "Mariroc", "Matagbac", "Oras", "Oson", "Panal", "Pawa", "Pinagbobong",
  "Quinale Cabasan (Pob.)", "Quinastillojan", "Rawis", "Sagurong", "Salvacion",
  "San Antonio", "San Carlos", "San Juan (Pob.)", "San Lorenzo", "San Ramon",
  "San Roque", "San Vicente", "Santo Cristo (Pob.)", "Sua-Igot", "Tabiguian",
  "Tagas", "Tayhi (Pob.)", "Visita"
];

class _RequestsContentState extends State<RequestsContent>
    with WidgetsBindingObserver {
  final supabase = Supabase.instance.client;

  // moved out of top-level globals into proper state
  bool isSubmitted = false;
  bool isLoading = false;

  bool isBarangay = true; // Requests is active
  final ImagePicker picker = ImagePicker();

  // --- controllers for the fields that were not wired up before ---
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _animalCountController = TextEditingController();
  final List<_MobileAnimalLotEntry> _animalLotEntries = [
    _MobileAnimalLotEntry(origin: 'Tabaco City'),
  ];

  String _currentDefaultOrigin() {
    final brgy = selectedBarangay?.trim() ?? '';
    final mun = selectedMunicipality?.trim() ?? '';
    if (brgy.isNotEmpty && mun.isNotEmpty) return '$brgy, $mun';
    if (mun.isNotEmpty) return mun;
    return 'Tabaco City';
  }

  void _syncDefaultOriginToEmptyHeads() {
    final def = _currentDefaultOrigin();
    for (final entry in _animalLotEntries) {
      final cur = entry.originCtrl.text.trim();
      if (cur.isEmpty || cur == 'Tabaco City' || cur == 'City of Tabaco') {
        entry.originCtrl.text = def;
      }
    }
  }
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _marketStallController = TextEditingController();
  final TextEditingController _marketNameController = TextEditingController();
  final TextEditingController _specialInstructionsController = TextEditingController();
  final TextEditingController _markingController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();

  String _customerName = '';
  String _savedMarketName = '';
  String _savedStallNumber = '';
  String _savedMunicipality = '';
  String _savedBarangay = '';
  bool _isLoadingBarangays = false;
  bool _isMarkingLocked = false;
  bool _isCustomerNameLocked = false;
  bool _isRegularDealer = false;
  bool? _isRoleLocked = false;
  bool? _isProfileLoading = true;
  Map<String, dynamic>? _activeRoleChangeRequest;
  bool _isSubmittingRoleChange = false;
  String? _pendingSelectedRole = 'barangay';
  bool get _roleLocked => _isRoleLocked ?? false;
  bool get _profileLoading => _isProfileLoading ?? false;
  String get _selectedRoleKey => _pendingSelectedRole ?? 'barangay';
  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _roleChangeChannel;
  String? _subscribedRoleChangeUserId;
  Timer? _pendingRoleChangePollTimer;
  bool _isFacilityOperational = true;
  int _maxHeadsPerDay = 300;
  Map<String, int>? _selectedDateUsage;
  bool _isLoadingDateCapacity = false;
  RealtimeChannel? _facilityStatusChannel;

  String? selectedLivestock;

  List municipalities = List.from(albayMunicipalities);
  List barangays = [];

  String? selectedProvince = "Albay";
  String? selectedProvinceCode = "050500000";

  String? selectedMunicipality;
  String? selectedMunicipalityCode;

  String? selectedBarangay;

  String? barangayCertificateUrl;
  String? businessPermitUrl;
  String? ownershipUrl;
  String? vetCertificateUrl;
  String? _savedRoleDocumentUrl;
  bool _documentsVerified = false;
  bool _roleDocRenewalRequired = false;
  String? _roleDocRenewalReason;
  DateTime? _roleDocumentUpdatedAt;
  DateTime? _globalDocRenewalMandatedAt;
  String? _globalDocRenewalReason;
  String selectedDocType = "Proof of Ownership";

  bool get _needsRoleDocRenewal {
    final activeDocUrl = isBarangay ? barangayCertificateUrl : businessPermitUrl;
    final hasSaved = (_savedRoleDocumentUrl ?? '').trim().isNotEmpty ||
        (activeDocUrl ?? '').trim().isNotEmpty;
    if (!hasSaved) return true;
    if (_roleDocRenewalRequired) return true;
    if (_globalDocRenewalMandatedAt != null) {
      if (_roleDocumentUpdatedAt == null ||
          _roleDocumentUpdatedAt!.isBefore(_globalDocRenewalMandatedAt!)) {
        return true;
      }
    }
    return false;
  }

  String get _effectiveRenewalReason {
    if (_roleDocRenewalRequired && (_roleDocRenewalReason ?? '').trim().isNotEmpty) {
      return _roleDocRenewalReason!.trim();
    }
    if ((_globalDocRenewalReason ?? '').trim().isNotEmpty) {
      return _globalDocRenewalReason!.trim();
    }
    return 'The administrator requires an updated copy of your certificate before your next booking.';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadMunicipalities(selectedProvinceCode!);
    _loadCustomerProfile();
    _loadFacilityOperationalStatus();
    _subscribeFacilityStatusRealtime();
    final initialUserId = supabase.auth.currentUser?.id;
    if (initialUserId != null) {
      _subscribeRoleChangeRealtime(initialUserId);
    }

    if (widget.preselectedLivestockNotifier?.value != null) {
      selectedLivestock = widget.preselectedLivestockNotifier!.value;
      _showPreselectedLivestockToast(selectedLivestock!);
    }
    widget.preselectedLivestockNotifier?.addListener(_handleLivestockPreselection);

    _authSubscription = supabase.auth.onAuthStateChange.listen((data) {
      final uid = data.session?.user.id;
      if (uid != null) {
        _loadCustomerProfile();
        _subscribeRoleChangeRealtime(uid);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshRoleChangeStatus(showToastOnTransition: true);
      _loadFacilityOperationalStatus();
    }
  }

  Future<void> _loadFacilityOperationalStatus() async {
    try {
      final row = await supabase
          .from('system_settings')
          .select('value')
          .eq('key', 'schedule_capacity')
          .maybeSingle();
      if (!mounted) return;
      final val = row?['value'];
      if (val is Map) {
        final operational = val.containsKey('isOperational') ? val['isOperational'] != false : true;
        final maxTotal = (val['maxHeadsPerDay'] as num?)?.toInt() ?? 300;
        setState(() {
          _isFacilityOperational = operational;
          _maxHeadsPerDay = maxTotal > 0 ? maxTotal : 300;
        });
      }
    } catch (e) {
      debugPrint('Facility operational status load notice: $e');
    }
  }

  DateTime? _parseSelectedDateText() {
    final parts = _dateController.text.trim().split('/');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  Future<Map<String, int>?> _loadCapacityForDate(DateTime date) async {
    final iso =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    if (mounted) setState(() => _isLoadingDateCapacity = true);
    try {
      final res = await supabase.rpc(
        'get_daily_capacity_usage',
        params: {'p_date': iso},
      );
      if (res is Map) {
        final parsed = <String, int>{
          'total': (res['total_booked'] as num?)?.toInt() ?? 0,
          'hog': (res['hog_booked'] as num?)?.toInt() ?? 0,
          'cattle': (res['cattle_booked'] as num?)?.toInt() ?? 0,
          'carabao': (res['carabao_booked'] as num?)?.toInt() ?? 0,
          'goat': (res['goat_booked'] as num?)?.toInt() ?? 0,
        };
        if (mounted) {
          setState(() {
            _selectedDateUsage = parsed;
            _isLoadingDateCapacity = false;
          });
        }
        return parsed;
      }
    } catch (e) {
      debugPrint('Daily capacity RPC notice: $e');
    }
    if (mounted) setState(() => _isLoadingDateCapacity = false);
    return null;
  }

  ({int booked, int max, int remaining}) _computeRemainingSlots(Map<String, int> usage) {
    final totalBooked = usage['total'] ?? 0;
    final maxCap = _maxHeadsPerDay > 0 ? _maxHeadsPerDay : 300;
    return (
      booked: totalBooked,
      max: maxCap,
      remaining: (maxCap - totalBooked).clamp(0, maxCap),
    );
  }

  void _subscribeFacilityStatusRealtime() {
    try {
      _facilityStatusChannel = supabase
          .channel('public:system_settings_facility_status')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'system_settings',
            callback: (payload) {
              if (!mounted) return;
              final key = payload.newRecord['key']?.toString() ??
                  payload.oldRecord['key']?.toString();
              if (key == null || key == 'schedule_capacity') {
                _loadFacilityOperationalStatus();
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Facility status realtime notice: $e');
    }
  }

  @override
  void didUpdateWidget(covariant RequestsContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preselectedLivestockNotifier != widget.preselectedLivestockNotifier) {
      oldWidget.preselectedLivestockNotifier?.removeListener(_handleLivestockPreselection);
      widget.preselectedLivestockNotifier?.addListener(_handleLivestockPreselection);
      if (widget.preselectedLivestockNotifier?.value != null) {
        _handleLivestockPreselection();
      }
    }
  }

  void _handleLivestockPreselection() {
    final target = widget.preselectedLivestockNotifier?.value;
    if (target != null && mounted) {
      setState(() {
        selectedLivestock = target;
      });
      _showPreselectedLivestockToast(target);
    }
  }

  void _showPreselectedLivestockToast(String livestock) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pre-selected $livestock based on your booking selection.',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1E855A),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      widget.preselectedLivestockNotifier?.value = null;
    });
  }

  Future<void> _loadCustomerProfile() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        if (mounted) setState(() => _isProfileLoading = false);
        return;
      }

      // 1. Try immediate load from user metadata
      final meta = user.userMetadata;
      String? resolvedName = (meta?['display_name'] ?? meta?['full_name'] ?? meta?['name'])?.toString().trim();
      String? resolvedMarking;
      String? resolvedRole;
      bool isLocked = false;
      bool isCustNameLocked = false;
      bool isRegular = false;
      bool hasAuthoritativeRoleLock =
          meta?['role_confirmed'] == true || meta?['role_confirmed']?.toString() == 'true';
      String? officialDealerName;

      final metaRole = meta?['dealer_category']?.toString().trim().toLowerCase();
      if (hasAuthoritativeRoleLock && (metaRole == 'barangay' || metaRole == 'market')) {
        resolvedRole = metaRole;
      }

      // 2. Fetch latest profile from DB using actual public.profiles columns
      Map<String, dynamic>? profile;
      try {
        final res = await supabase
            .from('profiles')
            .select('display_name, address, assigned_marking, marking_locked, dealer_category, role_confirmed, barangay, market_name, stall_number, role_document_url, documents_verified, role_doc_renewal_required, role_doc_renewal_reason, role_document_updated_at')
            .eq('id', user.id)
            .maybeSingle();
        if (res != null) profile = Map<String, dynamic>.from(res);
      } catch (_) {
        try {
          final res = await supabase
              .from('profiles')
              .select('display_name, address, assigned_marking, marking_locked, dealer_category, role_confirmed, barangay, market_name, stall_number, role_document_url')
              .eq('id', user.id)
              .maybeSingle();
          if (res != null) profile = Map<String, dynamic>.from(res);
        } catch (_) {
          try {
            final res = await supabase
                .from('profiles')
                .select('display_name, address')
                .eq('id', user.id)
                .maybeSingle();
            if (res != null) profile = Map<String, dynamic>.from(res);
          } catch (_) {}
        }
      }

      // Fetch global document requirement / renewal mandate from system_settings
      try {
        final docReqRow = await supabase
            .from('system_settings')
            .select('value')
            .eq('key', 'document_requirements')
            .maybeSingle();
        final val = docReqRow?['value'];
        if (val is Map) {
          final mandatedRaw = val['renewal_mandated_at']?.toString().trim();
          _globalDocRenewalMandatedAt =
              (mandatedRaw != null && mandatedRaw.isNotEmpty) ? DateTime.tryParse(mandatedRaw)?.toUtc() : null;
          _globalDocRenewalReason = val['renewal_reason']?.toString().trim();
        }
      } catch (_) {}

      if (profile != null) {
        if (profile['display_name'] != null && profile['display_name'].toString().trim().isNotEmpty) {
          resolvedName ??= profile['display_name'].toString().trim();
        }
        if (profile['official_dealer_name'] != null && profile['official_dealer_name'].toString().trim().isNotEmpty) {
          officialDealerName = profile['official_dealer_name'].toString().trim();
        }
        if (profile['assigned_marking'] != null && profile['assigned_marking'].toString().trim().isNotEmpty) {
          resolvedMarking = profile['assigned_marking'].toString().trim().toUpperCase();
        }
        if (profile['marking_locked'] == true || profile['marking_locked'].toString() == 'true') {
          isLocked = true;
        }
        if (profile['customer_type'] == 'regular' || isLocked) {
          isRegular = true;
          isCustNameLocked = true;
        }
        if (profile['role_confirmed'] == true || profile['role_confirmed'].toString() == 'true') {
          hasAuthoritativeRoleLock = true;
        }
        final profCategory = profile['dealer_category']?.toString().trim().toLowerCase();
        // NOTE: `profiles.dealer_category` has a DB column default of 'barangay' on sign-up,
        // so only trust `profCategory` if the user already has a locked marking or confirmed their role.
        if ((isLocked || hasAuthoritativeRoleLock) &&
            (profCategory == 'barangay' || profCategory == 'market')) {
          resolvedRole ??= profCategory;
          hasAuthoritativeRoleLock = true;
        }
        final metaMun = user.userMetadata?['municipality']?.toString().trim();
        final profMun = profile['municipality']?.toString().trim();
        final resolvedMun = (profMun != null && profMun.isNotEmpty) ? profMun : metaMun;
        if (resolvedMun != null && resolvedMun.isNotEmpty) {
          _savedMunicipality = resolvedMun;
          selectedMunicipality ??= resolvedMun;
          final matchedMun = albayMunicipalities.cast<Map<String, String>?>().firstWhere(
                (m) => m?['name'] == selectedMunicipality,
                orElse: () => null,
              );
          if (matchedMun != null) {
            selectedMunicipalityCode ??= matchedMun['code'];
          }
        }
        final metaBrgy = user.userMetadata?['barangay']?.toString().trim();
        final profBrgy = profile['barangay']?.toString().trim();
        final resolvedBrgy = (profBrgy != null && profBrgy.isNotEmpty) ? profBrgy : metaBrgy;
        if (resolvedBrgy != null && resolvedBrgy.isNotEmpty) {
          _savedBarangay = resolvedBrgy;
          selectedBarangay ??= resolvedBrgy;
        }
        if (selectedMunicipalityCode != null && selectedMunicipalityCode!.isNotEmpty) {
          unawaited(loadBarangays(selectedMunicipalityCode!, preserveSelection: true));
        }
        final metaMarket = user.userMetadata?['market_name']?.toString().trim();
        final profMarket = profile['market_name']?.toString().trim();
        final resolvedMarket = (profMarket != null && profMarket.isNotEmpty) ? profMarket : metaMarket;
        if (resolvedMarket != null && resolvedMarket.isNotEmpty) {
          _savedMarketName = resolvedMarket;
          if (_marketNameController.text.isEmpty) {
            _marketNameController.text = resolvedMarket;
          }
        }
        final metaStall = user.userMetadata?['stall_number']?.toString().trim();
        final profStall = profile['stall_number']?.toString().trim();
        final resolvedStall = (profStall != null && profStall.isNotEmpty) ? profStall : metaStall;
        if (resolvedStall != null && resolvedStall.isNotEmpty) {
          _savedStallNumber = resolvedStall;
          if (_marketStallController.text.isEmpty) {
            _marketStallController.text = resolvedStall;
          }
        }
        final profDocUrl = profile['role_document_url']?.toString().trim();
        final profDocsVerified = profile['documents_verified'] == true ||
            profile['documents_verified']?.toString() == 'true';
        final profRenewalReq = profile['role_doc_renewal_required'] == true ||
            profile['role_doc_renewal_required']?.toString() == 'true';
        final profRenewalReason = profile['role_doc_renewal_reason']?.toString().trim();
        final profDocUpdatedRaw = profile['role_document_updated_at']?.toString().trim();
        _documentsVerified = profDocsVerified;
        _roleDocRenewalRequired = profRenewalReq;
        _roleDocRenewalReason = profRenewalReason;
        _roleDocumentUpdatedAt = (profDocUpdatedRaw != null && profDocUpdatedRaw.isNotEmpty)
            ? DateTime.tryParse(profDocUpdatedRaw)?.toUtc()
            : null;
        if (profDocUrl != null && profDocUrl.isNotEmpty) {
          _savedRoleDocumentUrl = profDocUrl;
          // Only auto-attach the permanent role document when no Admin renewal is required
          if (!_needsRoleDocRenewal) {
            if (profCategory == 'market') {
              businessPermitUrl ??= profDocUrl;
            } else if (profCategory == 'barangay') {
              barangayCertificateUrl ??= profDocUrl;
            }
          }
        }
      }

      // 3. Check if linked to an official regular dealer in system_settings (authoritative Admin record)
      try {
        final regRow = await supabase
            .from('system_settings')
            .select('value')
            .eq('key', 'regular_dealers')
            .maybeSingle();

        if (regRow != null && regRow['value'] != null) {
          final rawVal = regRow['value'];
          final List<dynamic> regList = rawVal is String
              ? List<dynamic>.from(jsonDecode(rawVal))
              : (rawVal is List ? List<dynamic>.from(rawVal) : []);

          final normCandidateName = (officialDealerName ?? resolvedName ?? '').trim().toLowerCase();
          for (var item in regList) {
            if (item is Map) {
              final uId = (item['user_id'] ?? item['userId'])?.toString().trim();
              final itemName = (item['name'] ?? '').toString().trim();
              final itemMarking = (item['markings'] ?? item['marking'] ?? '').toString().trim().toUpperCase();
              final itemCat = (item['category'] ?? '').toString().trim().toLowerCase();
              if (uId != null && uId.isNotEmpty && uId != user.id) {
                continue; // Belongs to a different user account
              }
              final matchesUser = uId != null && uId.isNotEmpty && uId == user.id;
              final matchesName = (uId == null || uId.isEmpty) &&
                  normCandidateName.isNotEmpty &&
                  itemName.toLowerCase() == normCandidateName;
              if (matchesUser || matchesName) {
                if (itemName.isNotEmpty) officialDealerName = itemName;
                if (itemMarking.isNotEmpty) resolvedMarking = itemMarking;
                if (itemCat == 'barangay' || itemCat == 'market') {
                  resolvedRole = itemCat;
                  hasAuthoritativeRoleLock = true;
                }
                isRegular = true;
                isLocked = true;
                isCustNameLocked = true;
                break;
              }
            }
          }
        }
      } catch (_) {}

      // 4. Always check user's first submitted request for marking or request_type (barangay vs market)
      if (resolvedMarking == null || resolvedMarking.isEmpty || !hasAuthoritativeRoleLock) {
        try {
          final pastReq = await supabase
              .from('requests')
              .select('marking, customer_name, request_type')
              .eq('user_id', user.id)
              .not('status', 'in', '("rejected","cancelled")')
              .order('created_at', ascending: true)
              .limit(1)
              .maybeSingle();
          if (pastReq != null) {
            final m = pastReq['marking']?.toString().trim().toUpperCase();
            if (m != null && m.isNotEmpty) {
              resolvedMarking ??= m;
              isLocked = true;
              isCustNameLocked = true;
              isRegular = true;
            }
            final rType = pastReq['request_type']?.toString().trim().toLowerCase();
            if (rType == 'barangay' || rType == 'market') {
              resolvedRole = rType;
              hasAuthoritativeRoleLock = true;
            }
            final cName = pastReq['customer_name']?.toString().trim();
            if ((officialDealerName == null || officialDealerName.isEmpty) && cName != null && cName.isNotEmpty) {
              officialDealerName = cName;
            }
          }
        } catch (_) {}
      }

      // 5. Fallback to userMetadata assigned_marking if locked earlier
      if ((resolvedMarking == null || resolvedMarking.isEmpty) && meta != null) {
        final metaMark = meta['assigned_marking']?.toString().trim().toUpperCase();
        if (metaMark != null && metaMark.isNotEmpty) {
          resolvedMarking = metaMark;
          isLocked = true;
          isCustNameLocked = true;
          isRegular = true;
        }
      }

      // Reconcile official name
      if (officialDealerName != null && officialDealerName.isNotEmpty) {
        resolvedName = officialDealerName;
      }

      // Fallback if still empty: email username
      if ((resolvedName == null || resolvedName.isEmpty) && user.email != null) {
        resolvedName = user.email!.split('@').first;
      }

      if (resolvedName != null && resolvedName.isNotEmpty && mounted) {
        setState(() {
          _customerName = resolvedName!;
          _customerNameController.text = resolvedName;
          _isCustomerNameLocked = isCustNameLocked;
          _isRegularDealer = isRegular;
        });
      }

      // Also pre-fill address if available and field is empty
      if (profile != null && profile['address'] != null && profile['address'].toString().trim().isNotEmpty) {
        final profileAddress = profile['address'].toString().trim();
        if (_addressController.text.trim().isEmpty && mounted) {
          setState(() {
            _addressController.text = profileAddress;
          });
        }
      }

      // 6. Check for active Barangay <-> Market dealer role change request
      Map<String, dynamic>? activeRoleReq;
      try {
        final roleReqRow = await supabase
            .from('dealer_role_change_requests')
            .select()
            .eq('user_id', user.id)
            .inFilter('status', ['pending', 'approved_awaiting_verification'])
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        if (roleReqRow != null) {
          activeRoleReq = Map<String, dynamic>.from(roleReqRow);
        }
      } catch (_) {}

      // NOTE: Do NOT pre-fill initials for first-time dealers!
      // Only populate _markingController when the user already has a locked marking.
      if (mounted) {
        setState(() {
          _activeRoleChangeRequest = activeRoleReq;
          if (resolvedMarking != null && resolvedMarking.isNotEmpty) {
            _markingController.text = resolvedMarking;
            _isMarkingLocked = true;
          } else {
            _markingController.clear();
            _isMarkingLocked = false;
          }
          if (activeRoleReq != null &&
              activeRoleReq['status'] == 'approved_awaiting_verification') {
            // Admin approved the switch: re-open formal Role Verification form
            // pre-selected to the approved target role so customer completes verification.
            final targetRole = (activeRoleReq['requested_role'] ?? 'barangay').toString().toLowerCase();
            _isRoleLocked = false;
            _pendingSelectedRole = (targetRole == 'market') ? 'market' : 'barangay';
            isBarangay = (_pendingSelectedRole == 'barangay');
          } else if (hasAuthoritativeRoleLock && (resolvedRole == 'barangay' || resolvedRole == 'market')) {
            _isRoleLocked = true;
            isBarangay = (resolvedRole == 'barangay');
            _pendingSelectedRole = resolvedRole!;
          } else {
            _isRoleLocked = false;
          }
          _isProfileLoading = false;
        });
        _syncPendingRoleChangePolling();
      }
    } catch (e) {
      debugPrint('Error loading customer profile: $e');
      if (mounted) setState(() => _isProfileLoading = false);
    }
  }

  void _syncPendingRoleChangePolling() {
    final isPending = _activeRoleChangeRequest?['status']?.toString() == 'pending';
    if (isPending) {
      _pendingRoleChangePollTimer ??= Timer.periodic(
        const Duration(seconds: 4),
        (_) {
          if (!mounted) {
            _pendingRoleChangePollTimer?.cancel();
            _pendingRoleChangePollTimer = null;
            return;
          }
          if (_activeRoleChangeRequest?['status']?.toString() != 'pending') {
            _pendingRoleChangePollTimer?.cancel();
            _pendingRoleChangePollTimer = null;
            return;
          }
          _refreshRoleChangeStatus(showToastOnTransition: true);
        },
      );
    } else {
      _pendingRoleChangePollTimer?.cancel();
      _pendingRoleChangePollTimer = null;
    }
  }

  void _subscribeRoleChangeRealtime(String userId) {
    if (_subscribedRoleChangeUserId == userId && _roleChangeChannel != null) {
      return;
    }
    if (_roleChangeChannel != null) {
      try {
        supabase.removeChannel(_roleChangeChannel!);
      } catch (_) {}
      _roleChangeChannel = null;
    }
    _subscribedRoleChangeUserId = userId;
    try {
      _roleChangeChannel = supabase
          .channel('public:dealer_role_change_requests_user_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'dealer_role_change_requests',
            callback: (payload) {
              if (!mounted) return;
              final recUserId = payload.newRecord['user_id']?.toString() ??
                  payload.oldRecord['user_id']?.toString();
              if (recUserId != null && recUserId != userId) return;
              _refreshRoleChangeStatus(showToastOnTransition: true);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Role change realtime subscribe notice: $e');
    }
  }

  Future<void> _refreshRoleChangeStatus({bool showToastOnTransition = false}) async {
    final user = supabase.auth.currentUser;
    if (user == null || !mounted) return;

    final prevStatus = _activeRoleChangeRequest?['status']?.toString();
    final prevId = _activeRoleChangeRequest?['id'];

    try {
      final latestRow = await supabase
          .from('dealer_role_change_requests')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (!mounted) return;

      if (latestRow == null) {
        if (_activeRoleChangeRequest != null) {
          setState(() => _activeRoleChangeRequest = null);
        }
        _syncPendingRoleChangePolling();
        return;
      }

      final row = Map<String, dynamic>.from(latestRow);
      final newStatus = row['status']?.toString();

      if (newStatus == 'pending') {
        setState(() => _activeRoleChangeRequest = row);
      } else if (newStatus == 'approved_awaiting_verification') {
        final targetRole = (row['requested_role'] ?? 'barangay').toString().toLowerCase();
        setState(() {
          _activeRoleChangeRequest = row;
          _isRoleLocked = false;
          _pendingSelectedRole = (targetRole == 'market') ? 'market' : 'barangay';
          isBarangay = (_pendingSelectedRole == 'barangay');
        });
        if (showToastOnTransition && prevStatus == 'pending') {
          final label = targetRole == 'market' ? 'Market Dealer' : 'Barangay Dealer';
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.verified_outlined, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Role switch to $label approved! Please complete the formal verification below.',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF1E855A),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else if (newStatus == 'rejected') {
        final wasPending = prevStatus == 'pending' && (prevId == null || prevId == row['id']);
        if (_activeRoleChangeRequest != null) {
          setState(() => _activeRoleChangeRequest = null);
        }
        if (showToastOnTransition && wasPending) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your role switch request was declined by the Admin.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.orange.shade800,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else if (newStatus == 'completed') {
        if (_activeRoleChangeRequest != null) {
          setState(() => _activeRoleChangeRequest = null);
          _loadCustomerProfile();
        }
      }
      _syncPendingRoleChangePolling();
    } catch (e) {
      debugPrint('Role change refresh notice: $e');
    }
  }

  @override
  void dispose() {
    _pendingRoleChangePollTimer?.cancel();
    _pendingRoleChangePollTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    if (_roleChangeChannel != null) {
      try {
        supabase.removeChannel(_roleChangeChannel!);
      } catch (_) {}
      _roleChangeChannel = null;
    }
    if (_facilityStatusChannel != null) {
      try {
        supabase.removeChannel(_facilityStatusChannel!);
      } catch (_) {}
      _facilityStatusChannel = null;
    }
    widget.preselectedLivestockNotifier?.removeListener(_handleLivestockPreselection);
    _authSubscription?.cancel();
    _customerNameController.dispose();
    _animalCountController.dispose();
    for (final entry in _animalLotEntries) {
      entry.dispose();
    }
    _addressController.dispose();
    _marketStallController.dispose();
    _marketNameController.dispose();
    _specialInstructionsController.dispose();
    _markingController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  // ---------------- SUBMIT ----------------

  Future<void> submitRequest() async {
    if (!_isFacilityOperational) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Slaughterhouse bookings are currently paused (Facility Temporarily Suspended / On Holiday).',
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }
    // basic validation so you don't send empty junk to Supabase
    if (_customerNameController.text.trim().isEmpty ||
        selectedLivestock == null ||
        _animalLotEntries.isEmpty ||
        selectedProvince == null ||
        selectedMunicipality == null ||
        selectedBarangay == null ||
        _addressController.text.trim().isEmpty ||
        _dateController.text.trim().isEmpty ||
        _markingController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill in all required fields (including Livestock Marking)")),
      );
      return;
    }

    for (int i = 0; i < _animalLotEntries.length; i++) {
      final entry = _animalLotEntries[i];
      if (entry.colorCtrl.text.trim().isEmpty ||
          entry.originCtrl.text.trim().isEmpty ||
          entry.sex.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Please fill in Color, Origin, and Sex for Head #${i + 1}",
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    if (!isBarangay &&
        (_marketNameController.text.trim().isEmpty ||
            _marketStallController.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter both Market Name and Stall Number for Market requests"),
        ),
      );
      return;
    }

    final hasRoleDoc = isBarangay ? barangayCertificateUrl != null : businessPermitUrl != null;
    if (!hasRoleDoc || _needsRoleDocRenewal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBarangay
                ? "Please upload an updated Barangay Certificate as required by the administrator"
                : "Please upload an updated Business Permit as required by the administrator",
          ),
        ),
      );
      return;
    }
    if (ownershipUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please upload Proof of Livestock Ownership for this booking")),
      );
      return;
    }

    // Live Daily Capacity Quota Enforcement (SOP Q4 — Resources Utilization)
    final parsedDate = _parseSelectedDateText();
    if (parsedDate != null) {
      final freshUsage = await _loadCapacityForDate(parsedDate);
      if (!mounted) return;
      if (freshUsage != null) {
        final slots = _computeRemainingSlots(freshUsage);
        final requestedHeads = _animalLotEntries.length;
        if (requestedHeads > slots.remaining) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                slots.remaining == 0
                    ? 'Daily handling capacity (${slots.max} heads) is full for ${_dateController.text}. Please select another date.'
                    : 'Only ${slots.remaining} slot(s) remaining out of ${slots.max} heads on ${_dateController.text} (you requested $requestedHeads).',
              ),
              backgroundColor: Colors.red.shade700,
            ),
          );
          return;
        }
      }
    }

    // Confirmation warning prompt before finalizing submission
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Confirm Submission',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to submit this request? Please review your details and uploaded documents to make sure everything is accurate.',
          style: TextStyle(fontSize: 13.5, height: 1.4, color: Color(0xFF334155)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E855A),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => isLoading = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please login first")),
        );
        setState(() => isLoading = false);
        return;
      }

      final markingInput = _markingController.text.trim().toUpperCase();

      // For a new dealer entering their own marking on their first request,
      // enforce 1 to 5 alphanumeric characters (letters or numbers).
      if (!_isMarkingLocked) {
        if (!RegExp(r'^[A-Z0-9]{1,5}$').hasMatch(markingInput)) {
          setState(() => isLoading = false);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Livestock Marking must be 1 to 5 letters or numbers (e.g., PAUL, BINO, MK1)."),
            ),
          );
          return;
        }

        // Also check if another registered dealer in system_settings already owns this marking
        try {
          final regRow = await supabase
              .from('system_settings')
              .select('value')
              .eq('key', 'regular_dealers')
              .maybeSingle();
          if (regRow != null && regRow['value'] != null) {
            final rawVal = regRow['value'];
            final List<dynamic> regList = rawVal is String
                ? List<dynamic>.from(jsonDecode(rawVal))
                : (rawVal is List ? List<dynamic>.from(rawVal) : []);
            final normMyName = _customerNameController.text.trim().toLowerCase();
            final takenByOther = regList.any((item) {
              if (item is! Map) return false;
              final m = (item['markings'] ?? item['marking'] ?? '').toString().trim().toUpperCase();
              if (m != markingInput) return false;
              final uId = (item['user_id'] ?? item['userId'])?.toString().trim();
              final iName = (item['name'] ?? '').toString().trim().toLowerCase();
              if (uId != null && uId.isNotEmpty && uId == user.id) return false;
              if (iName == normMyName) return false;
              return true;
            });
            if (takenByOther) {
              setState(() => isLoading = false);
              if (!mounted) return;
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  icon: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 48),
                  title: const Text("Marking Already Registered", style: TextStyle(fontWeight: FontWeight.bold)),
                  content: Text(
                    "The marking '$markingInput' is already permanently registered to another dealer.\n\n"
                    "Please enter a different unique combination of 1 to 5 letters or numbers.",
                  ),
                  actions: [
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E855A)),
                      child: const Text("Change Marking"),
                    ),
                  ],
                ),
              );
              return;
            }
          }
        } catch (_) {}
      }

      // Check if marking is already used by another user's active request
      final conflicting = await supabase
          .from('requests')
          .select('id, marking, status, user_id')
          .ilike('marking', markingInput)
          .neq('user_id', user.id)
          .not('status', 'in', '("completed","cancelled","rejected","released")')
          .limit(1);

      if (conflicting.isNotEmpty) {
        setState(() => isLoading = false);
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 48),
            title: const Text("Marking Already In Use", style: TextStyle(fontWeight: FontWeight.bold)),
            content: Text(
              "The livestock marking '$markingInput' is currently assigned to another dealer's active request.\n\n"
              "To prevent animal mix-ups during slaughter and holding, please choose a unique marking (1 to 5 letters or numbers).",
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E855A)),
                child: const Text("Change Marking"),
              ),
            ],
          ),
        );
        return;
      }

      // convert dd/mm/yyyy -> yyyy-mm-dd for a Postgres `date` column
      final parts = _dateController.text.split('/');
      final preferredDateIso =
          "${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}";
      final parsedPreferred = DateTime.tryParse(preferredDateIso);
      final nowLocal = DateTime.now();
      final todayStart = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
      final maxBookingDate = todayStart.add(const Duration(days: 7));
      if (parsedPreferred == null || parsedPreferred.isBefore(todayStart)) {
        setState(() => isLoading = false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Preferred date cannot be in the past. Please select today or a future date."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      if (parsedPreferred.isAfter(maxBookingDate)) {
        setState(() => isLoading = false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Preferred date cannot be more than 7 days from today."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final finalMarking = markingInput;
      final finalCustomerName = _customerNameController.text.trim();

      // Persist permanent marking & dealer_category in user_metadata & profiles so it stays locked across sessions
      try {
        await supabase.auth.updateUser(
          UserAttributes(
            data: {
              'assigned_marking': finalMarking,
              'marking_locked': true,
              'official_dealer_name': finalCustomerName,
              'dealer_category': isBarangay ? 'barangay' : 'market',
              'role_confirmed': true,
            },
          ),
        );
      } catch (_) {}

      try {
        await supabase.from('profiles').update({
          'assigned_marking': finalMarking,
          'marking_locked': true,
          'dealer_category': isBarangay ? 'barangay' : 'market',
        }).eq('id', user.id);
      } catch (_) {}

      // Also sync into system_settings ('regular_dealers') with strict user_id isolation
      try {
        final regRow = await supabase
            .from('system_settings')
            .select('value')
            .eq('key', 'regular_dealers')
            .maybeSingle();
        List<dynamic> regList = [];
        if (regRow != null && regRow['value'] != null) {
          final rawVal = regRow['value'];
          regList = rawVal is String
              ? List<dynamic>.from(jsonDecode(rawVal))
              : (rawVal is List ? List<dynamic>.from(rawVal) : []);
        }
        final existingIdx = regList.indexWhere((item) {
          if (item is! Map) return false;
          final uId = (item['user_id'] ?? item['userId'])?.toString().trim();
          final iName = (item['name'] ?? '').toString().trim().toLowerCase();
          if (uId != null && uId.isNotEmpty && uId != user.id) return false;
          return (uId != null && uId.isNotEmpty && uId == user.id) ||
              iName == finalCustomerName.toLowerCase();
        });
        final categoryStr = isBarangay ? 'barangay' : 'market';
        if (existingIdx >= 0) {
          final mapItem = Map<String, dynamic>.from(regList[existingIdx] as Map);
          mapItem['user_id'] = user.id;
          if ((mapItem['markings'] ?? '').toString().trim().isEmpty) {
            mapItem['markings'] = finalMarking;
          }
          regList[existingIdx] = mapItem;
        } else {
          int maxNum = 0;
          for (final item in regList) {
            if (item is Map && (item['category'] ?? 'barangay') == categoryStr) {
              final numVal = int.tryParse((item['dealer_number'] ?? '0').toString()) ?? 0;
              if (numVal > maxNum) maxNum = numVal;
            }
          }
          regList.add({
            'id': 'dlr-${DateTime.now().millisecondsSinceEpoch}',
            'dealer_number': maxNum + 1,
            'name': finalCustomerName.toUpperCase(),
            'markings': finalMarking,
            'category': categoryStr,
            'phone': '',
            'user_id': user.id,
            'is_active': true,
            'created_at': DateTime.now().toIso8601String(),
          });
        }
        await supabase.from('system_settings').upsert({
          'key': 'regular_dealers',
          'value': jsonEncode(regList),
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (_) {}

      // 1. Insert request with per-head animals_in_lot (ear_tag assigned later by Admin/Clerk)
      final animalsInLotPayload = List.generate(
        _animalLotEntries.length,
        (i) => _animalLotEntries[i].toJson(i),
      );
      final double totalLiveWt = _animalLotEntries.fold<double>(
        0.0,
        (sum, e) => sum + (double.tryParse(e.liveWeightCtrl.text.trim()) ?? 0.0),
      );

      final baseInsertPayload = <String, dynamic>{
        'user_id': user.id,
        'request_type': isBarangay ? 'barangay' : 'market',
        'customer_name': _customerNameController.text.trim(),
        'livestock_type': selectedLivestock,
        'animal_count': _animalLotEntries.length,
        'animals_in_lot': animalsInLotPayload,
        if (totalLiveWt > 0) 'live_weight': totalLiveWt,
        'province': selectedProvince,
        'municipality': selectedMunicipality,
        'barangay': selectedBarangay,
        'address': _addressController.text.trim(),
        'market_stall_number': !isBarangay ? _marketStallController.text.trim() : null,
        'market_name': !isBarangay ? _marketNameController.text.trim() : null,
        'preferred_date': preferredDateIso,
        'marking': finalMarking,
        'special_instruction': _specialInstructionsController.text.trim().isEmpty
            ? null
            : _specialInstructionsController.text.trim(),
        'barangay_certificate': barangayCertificateUrl,
        'business_permit': businessPermitUrl,
        'proof_of_ownership': ownershipUrl,
        'vet_certificate': vetCertificateUrl,
        'status': 'pending',
      };

      Map<String, dynamic> request;
      try {
        request = await supabase
            .from('requests')
            .insert(baseInsertPayload)
            .select()
            .single();
      } catch (insertErr) {
        // Only strip optional top-level live_weight if that column isn't present yet;
        // NEVER silently drop animals_in_lot so customer head details are never lost.
        if (baseInsertPayload.containsKey('live_weight') &&
            insertErr.toString().toLowerCase().contains('live_weight')) {
          baseInsertPayload.remove('live_weight');
          request = await supabase
              .from('requests')
              .insert(baseInsertPayload)
              .select()
              .single();
        } else {
          rethrow;
        }
      }

      // 2. Reference number, e.g. MI-2026-001, built from the new row's id
      final refNo = "MI-${DateTime.now().year}-${request['id'].toString().padLeft(3, '0')}";

      // 3. Insert notification — using the REAL columns from your schema
      //    (title, message, is_read, type) — not 'body' / 'reference_no'
      try {
        await supabase.from('notifications').insert({
          'user_id': user.id,
          'title': 'Request submitted successfully',
          'message':
              'Your slaughter request is being processed. wait for approval\nRef: $refNo',
          'is_read': false,
          'type': 'request_submitted',
        });
        debugPrint('NOTIF INSERT: Success for $refNo');
      } catch (notifError) {
        debugPrint('NOTIF INSERT FAILED: $notifError');
        // Don't block request success — just log the error
      }

      setState(() {
        isSubmitted = true;
        isLoading = false;
        _isMarkingLocked = true;
        _isCustomerNameLocked = true;
        _isRegularDealer = true;
        _isRoleLocked = true;
        _customerName = finalCustomerName;
        _markingController.text = finalMarking;
      });

      if (!mounted) return;
      _showSuccessBanner(refNo);
      _resetForm();
    } catch (e) {
      setState(() => isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error submitting request: $e")),
      );
    }
  }

  void _resetForm() {
    if (_customerName.isNotEmpty) {
      _customerNameController.text = _customerName;
    } else {
      _customerNameController.clear();
    }
    _animalCountController.clear();
    for (final entry in _animalLotEntries) {
      entry.dispose();
    }
    _animalLotEntries
      ..clear()
      ..add(_MobileAnimalLotEntry(origin: _currentDefaultOrigin()));
    _addressController.clear();
    if (!isBarangay && _savedStallNumber.isNotEmpty) {
      _marketStallController.text = _savedStallNumber;
    } else {
      _marketStallController.clear();
    }
    if (!isBarangay && _savedMarketName.isNotEmpty) {
      _marketNameController.text = _savedMarketName;
    } else {
      _marketNameController.clear();
    }
    _specialInstructionsController.clear();
    if (!_isMarkingLocked) {
      _markingController.clear();
    }
    _dateController.clear();
    setState(() {
      selectedLivestock = null;
      selectedProvince = "Albay";
      selectedProvinceCode = "050500000";
      municipalities = List.from(albayMunicipalities);
      if (isBarangay && _savedMunicipality.isNotEmpty) {
        selectedMunicipality = _savedMunicipality;
        final matched = albayMunicipalities.cast<Map<String, String>?>().firstWhere(
              (m) => m?['name'] == _savedMunicipality,
              orElse: () => null,
            );
        selectedMunicipalityCode = matched?['code'];
        selectedBarangay = _savedBarangay.isNotEmpty ? _savedBarangay : null;
      } else {
        selectedMunicipality = null;
        selectedMunicipalityCode = null;
        selectedBarangay = null;
      }
      // Keep saved profile role document attached for subsequent bookings; clear per-batch docs
      barangayCertificateUrl = isBarangay ? (_savedRoleDocumentUrl ?? barangayCertificateUrl) : null;
      businessPermitUrl = !isBarangay ? (_savedRoleDocumentUrl ?? businessPermitUrl) : null;
      ownershipUrl = null;
      vetCertificateUrl = null;
    });
    if (isBarangay && selectedMunicipalityCode != null && selectedMunicipalityCode!.isNotEmpty) {
      unawaited(loadBarangays(selectedMunicipalityCode!, preserveSelection: true));
    }
  }

  // Success popup styled like the "Request submitted successfully" card
  void _showSuccessBanner(String refNo) {
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 10,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF1E855A), size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Request submitted successfully",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Your slaughter request is being processed. wait for approved.\nRef: $refNo",
                        style: const TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  "Just now",
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(entry);
    Future.delayed(const Duration(seconds: 4), () {
      entry.remove();
    });
  }

  // ---------------- DOCUMENT PICKER ----------------

  Future<void> _pickDocument(String type) async {
    // 1. Choose source: Camera, Gallery, or Device Files
    final selection = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                "Upload $type",
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                child: Text(
                  "Please provide a scanned copy or clear photo of the official document.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Color(0xFF1E855A)),
                title: const Text("Take Photo"),
                subtitle: const Text("Capture the physical certificate directly"),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Color(0xFF1E855A)),
                title: const Text("Select from Gallery"),
                subtitle: const Text("Choose image from your photo album"),
                onTap: () => Navigator.pop(context, 'gallery'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (selection == null) return;

    File? selectedFile;
    Uint8List? selectedBytes;

    try {
      if (selection == 'camera') {
        final XFile? image = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 70,
        );
        if (image != null) {
          selectedBytes = await image.readAsBytes();
          if (!kIsWeb) {
            try {
              selectedFile = File(image.path);
            } catch (_) {}
          }
        }
      } else if (selection == 'gallery') {
        final XFile? image = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 70,
        );
        if (image != null) {
          selectedBytes = await image.readAsBytes();
          if (!kIsWeb) {
            try {
              selectedFile = File(image.path);
            } catch (_) {}
          }
        }
      }

      if (selectedBytes == null || selectedBytes.isEmpty) return;
      if (!mounted) return;

      // 2. File size check
      final int fileSize = selectedBytes.length;
      if (fileSize < 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Selected file is too small. Please provide a clear scanned certificate."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // 3. Display Analyzing Dialog
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => WillPopScope(
          onWillPop: () async => false,
          child: AlertDialog(
            content: Row(
              children: const [
                CircularProgressIndicator(color: Color(0xFF1E855A)),
                SizedBox(width: 20),
                Expanded(
                  child: Text(
                    "Verifying certificate authenticity...",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // 4. Perform On-Device OCR & Document Verification
      final verification = await DocumentVerifier.verifyCertificate(
        imageFile: selectedFile,
        imageBytes: selectedBytes,
        documentType: type,
      );

      // Dismiss analyzing dialog
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (!mounted) return;

      // 5. If rejected, display clear alert & block upload
      if (!verification.isValid) {
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 52),
            title: const Text(
              "Certificate Not Detected",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  verification.message,
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Icon(Icons.info_outline, color: Colors.red, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Photos of people, random objects, animals, or illegible scans cannot be accepted. Please ensure the official header, certificate title, and seal are visible.",
                          style: TextStyle(fontSize: 12, color: Colors.red, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Try Again", style: TextStyle(color: Color(0xFF1E855A))),
              ),
            ],
          ),
        );
        return;
      }

      // 6. If verified, show preview confirmation before final upload
      final bool? proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.verified, color: Color(0xFF1E855A), size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Legitimate Certificate",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    selectedBytes!,
                    height: 190,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  "Target: $type",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Detected Official Markers:",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: verification.detectedKeywords.take(6).map((k) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF81C784)),
                      ),
                      child: Text(
                        k,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                const Text(
                  "Click 'Upload' to attach this verified document to your request.",
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E855A),
                foregroundColor: Colors.white,
              ),
              child: const Text("Upload Document"),
            ),
          ],
        ),
      );

      if (proceed != true) return;

      final user = supabase.auth.currentUser;
      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please login first")),
        );
        return;
      }

      // 7. Upload to Supabase Storage
      final fileName = "${DateTime.now().millisecondsSinceEpoch}.jpg";
      final filePath = "${user.id}/$fileName";

      await supabase.storage.from('request-documents').uploadBinary(
        filePath,
        selectedBytes,
        fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
      );
      String url;
      try {
        url = await supabase.storage
            .from('request-documents')
            .createSignedUrl(filePath, 60 * 60 * 24 * 365);
      } catch (_) {
        url = supabase.storage.from('request-documents').getPublicUrl(filePath);
      }

      final effectiveIsBarangay = _roleLocked ? isBarangay : (_selectedRoleKey == 'barangay');
      final isRoleDocUpload =
          (effectiveIsBarangay && type == "Barangay Certificate") ||
          (!effectiveIsBarangay && type == "Business Permit");
      bool replacedVerifiedRoleDoc = false;

      if (isRoleDocUpload && _roleLocked) {
        final nowIso = DateTime.now().toUtc().toIso8601String();
        try {
          await supabase.from('profiles').update({
            'role_document_url': url,
            'role_document_updated_at': nowIso,
            'role_doc_renewal_required': false,
            'role_doc_renewal_reason': null,
            'documents_verified': false,
            'documents_verified_at': null,
          }).eq('id', user.id);
          replacedVerifiedRoleDoc = _documentsVerified || _roleDocRenewalRequired;
          _savedRoleDocumentUrl = url;
          _roleDocumentUpdatedAt = DateTime.now().toUtc();
          _roleDocRenewalRequired = false;
          _roleDocRenewalReason = null;
          _documentsVerified = false;
        } catch (_) {}
      } else if (isRoleDocUpload) {
        _savedRoleDocumentUrl = url;
        _roleDocumentUpdatedAt = DateTime.now().toUtc();
      }

      setState(() {
        if (type == "Barangay Certificate") {
          barangayCertificateUrl = url;
        } else if (type == "Business Permit") {
          businessPermitUrl = url;
        } else if (type == "Proof of Ownership") {
          ownershipUrl = url;
        } else if (type == "Health certificate from veterinarian(optional)") {
          vetCertificateUrl = url;
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              replacedVerifiedRoleDoc
                  ? "✓ $type updated on your profile — it will be re-verified once on your next booking"
                  : "✓ $type verified and uploaded successfully",
            ),
            backgroundColor: const Color(0xFF1E855A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Upload Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }


  Future<void> loadMunicipalities(String provinceCode) async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://psgc.gitlab.io/api/provinces/$provinceCode/cities-municipalities/',
        ),
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body);
        if (mounted && list is List && list.isNotEmpty) {
          setState(() {
            municipalities = list;
          });
        }
      }
    } catch (e) {
      debugPrint('Notice: using pre-bundled Albay municipalities: $e');
      if (mounted && municipalities.isEmpty) {
        setState(() {
          municipalities = List.from(albayMunicipalities);
        });
      }
    }
  }

  Future<void> loadBarangays(String municipalityCode, {bool preserveSelection = false}) async {
    // If Tabaco City or name matches, use instant preloaded barangays
    if (municipalityCode == "050517000" || selectedMunicipality == "City of Tabaco") {
      setState(() {
        barangays = tabacoBarangays.map((name) => {'name': name}).toList();
        _isLoadingBarangays = false;
        if (!preserveSelection) selectedBarangay = null;
      });
      return;
    }

    setState(() {
      _isLoadingBarangays = true;
      if (!preserveSelection) {
        barangays = [];
        selectedBarangay = null;
      }
    });

    try {
      final response = await http.get(
        Uri.parse(
          'https://psgc.gitlab.io/api/cities-municipalities/$municipalityCode/barangays/',
        ),
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body);
        if (mounted && list is List) {
          setState(() {
            barangays = list;
            _isLoadingBarangays = false;
            if (!preserveSelection) selectedBarangay = null;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('Error loading barangays: $e');
    }
    if (mounted) {
      setState(() => _isLoadingBarangays = false);
    }
  }

  Future<void> _showRoleConfirmationDialog() async {
    final bool isChoosingBarangay = _selectedRoleKey == 'barangay';
    final String roleTitle = isChoosingBarangay ? 'Barangay Dealer' : 'Market Dealer';

    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Color(0xFFFFF8E1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFD97706),
            size: 36,
          ),
        ),
        title: const Text(
          "Confirm Permanent Dealer Role",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF81C784)),
              ),
              child: Row(
                children: [
                  Icon(
                    isChoosingBarangay ? Icons.home_work_outlined : Icons.storefront_outlined,
                    color: const Color(0xFF1E855A),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Selected Role:",
                          style: TextStyle(fontSize: 11, color: Colors.black54),
                        ),
                        Text(
                          roleTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, color: Color(0xFFB45309), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Reminder: Once you confirm this choice, your account will be permanently assigned to this dealer role for this and all future bookings. You will not be able to switch between Barangay and Market later.",
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF92400E),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.black87,
                    side: BorderSide(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text("Go Back"),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E855A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text(
                    "Confirm Role",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final chosenDocUrl = isChoosingBarangay ? barangayCertificateUrl : businessPermitUrl;
    final nowUtc = DateTime.now().toUtc();
    setState(() {
      isBarangay = isChoosingBarangay;
      _isRoleLocked = true;
      _savedRoleDocumentUrl = chosenDocUrl;
      _roleDocumentUpdatedAt = nowUtc;
      _roleDocRenewalRequired = false;
      _roleDocRenewalReason = null;
      if (isChoosingBarangay) {
        _savedMunicipality = (selectedMunicipality ?? '').trim();
        _savedBarangay = (selectedBarangay ?? '').trim();
      } else {
        _savedMarketName = _marketNameController.text.trim();
        _savedStallNumber = _marketStallController.text.trim();
      }
    });

    final user = supabase.auth.currentUser;
    final chosenRole = _selectedRoleKey;
    if (user != null) {
      try {
        await supabase.auth.updateUser(
          UserAttributes(
            data: {
              'dealer_category': chosenRole,
              'role_confirmed': true,
              if (isChoosingBarangay) 'municipality': _savedMunicipality,
              if (isChoosingBarangay) 'barangay': _savedBarangay,
              if (!isChoosingBarangay) 'market_name': _savedMarketName,
              if (!isChoosingBarangay) 'stall_number': _savedStallNumber,
            },
          ),
        );
      } catch (_) {}

      try {
        await supabase.from('profiles').update({
          'dealer_category': chosenRole,
          'role_confirmed': true,
          'barangay': isChoosingBarangay ? selectedBarangay : null,
          'market_name': !isChoosingBarangay ? _marketNameController.text.trim() : null,
          'stall_number': !isChoosingBarangay ? _marketStallController.text.trim() : null,
          'role_document_url': chosenDocUrl,
          'role_document_updated_at': nowUtc.toIso8601String(),
          'role_doc_renewal_required': false,
          'role_doc_renewal_reason': null,
        }).eq('id', user.id);
      } catch (_) {
        try {
          await supabase.from('profiles').update({
            'dealer_category': chosenRole,
            'role_confirmed': true,
            'barangay': isChoosingBarangay ? selectedBarangay : null,
            'market_name': !isChoosingBarangay ? _marketNameController.text.trim() : null,
            'stall_number': !isChoosingBarangay ? _marketStallController.text.trim() : null,
            'role_document_url': chosenDocUrl,
          }).eq('id', user.id);
        } catch (_) {}
      }
      // If completing an Admin-approved Barangay <-> Market role switch,
      // finalize the switch atomically via RPC so Meat Dealers Directory updates too.
      final pendingSwitch = _activeRoleChangeRequest;
      if (pendingSwitch != null &&
          pendingSwitch['status'] == 'approved_awaiting_verification') {
        try {
          await supabase.rpc(
            'complete_dealer_role_switch',
            params: {
              'p_request_id': pendingSwitch['id'],
              'p_new_role': chosenRole,
            },
          );
        } catch (e) {
          debugPrint('complete_dealer_role_switch RPC notice: $e');
        }
        if (mounted) {
          setState(() => _activeRoleChangeRequest = null);
        }
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Role verified and set to $roleTitle. You may now create your request."),
        backgroundColor: const Color(0xFF1E855A),
      ),
    );
  }

  Future<void> _showLockedRolePrompt() async {
    if (_isSubmittingRoleChange) return;
    final currentLabel = isBarangay ? 'Barangay Dealer' : 'Market Dealer';
    final targetLabel = isBarangay ? 'Market Dealer' : 'Barangay Dealer';

    if (_activeRoleChangeRequest?['status'] == 'pending') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Your request to switch to $targetLabel is already pending Admin approval.',
          ),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
      return;
    }

    final wantSwitch = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFF1E855A), size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Account Role Locked',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          'Your account is permanently locked as a $currentLabel based on your initial role selection.\n\nDo you want to request a role change to $targetLabel?',
          style: const TextStyle(fontSize: 13.5, height: 1.45, color: Color(0xFF334155)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E855A),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Request Role Change'),
          ),
        ],
      ),
    );

    if (wantSwitch == true && mounted) {
      await _showRequestRoleChangeDialog();
    }
  }

  Future<void> _showRequestRoleChangeDialog() async {
    final currentRole = isBarangay ? 'barangay' : 'market';
    final targetRole = isBarangay ? 'market' : 'barangay';
    final currentLabel = isBarangay ? 'Barangay Dealer' : 'Market Dealer';
    final targetLabel = isBarangay ? 'Market Dealer' : 'Barangay Dealer';
    final reasonCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.swap_horiz_rounded, color: Color(0xFF1E855A), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Request Switch to $targetLabel',
                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your account is currently registered as a $currentLabel. Submit a request to the Slaughterhouse Admin to switch to $targetLabel.\n\nOnce approved, you will complete the formal role verification form (with updated details and supporting document) before the change takes effect.',
                style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                minLines: 2,
                decoration: InputDecoration(
                  labelText: 'Reason for role switch (optional)',
                  hintText: 'e.g., Now operating a registered stall at Tabaco Public Market...',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E855A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Send Request'),
          ),
        ],
      ),
    );

    if (submitted != true || !mounted) return;

    final user = supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isSubmittingRoleChange = true);
    try {
      final customerName = _customerNameController.text.trim().isNotEmpty
          ? _customerNameController.text.trim()
          : (_customerName.isNotEmpty ? _customerName : (user.email ?? 'Dealer'));
      final inserted = await supabase
          .from('dealer_role_change_requests')
          .insert({
            'user_id': user.id,
            'customer_name': customerName,
            'from_role': currentRole,
            'requested_role': targetRole,
            'reason': reasonCtrl.text.trim(),
            'status': 'pending',
          })
          .select()
          .single();

      // Notify Admin staff bell (best-effort)
      try {
        await supabase.from('staff_notifications').insert({
          'target_role': 'Admin',
          'type': 'dealer_role_change',
          'title': 'Dealer Role Change Request',
          'message': '$customerName requested to switch from $currentLabel to $targetLabel.',
        });
      } catch (_) {}

      if (mounted) {
        setState(() {
          _activeRoleChangeRequest = Map<String, dynamic>.from(inserted);
        });
        _syncPendingRoleChangePolling();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Request to switch to $targetLabel sent to Admin for approval.'),
            backgroundColor: const Color(0xFF1E855A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not submit role change request: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmittingRoleChange = false);
    }
  }

  Widget _buildRoleSelectionView(BuildContext context) {
    final bool isChoosingBarangay = _selectedRoleKey == 'barangay';
    final bool isApprovedRoleSwitch =
        _activeRoleChangeRequest?['status'] == 'approved_awaiting_verification';
    final String approvedTargetLabel =
        (_activeRoleChangeRequest?['requested_role'] == 'market')
            ? 'Market Dealer'
            : 'Barangay Dealer';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isApprovedRoleSwitch) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF34D399)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_user_outlined, color: Color(0xFF047857), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Role Switch Approved — Verify as $approvedTargetLabel',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF065F46),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Admin approved your request to become a $approvedTargetLabel. Complete this formal verification step and upload the required document to finalize your new role.',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF047857), height: 1.35),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Stepper indicator: Choose Role -> Create Request -> Submit
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStepPill("1", "Choose Role", true),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                  ),
                  _buildStepPill("2", "Create Request", false),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                  ),
                  _buildStepPill("3", "Submit", false),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Choose Your Dealer Role",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Since you are new to booking, please select whether you are registering as a Barangay Dealer or a Market Dealer.",
                  style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.35),
                ),
                const SizedBox(height: 18),

                // Option 1: Barangay
                _buildRoleOptionCard(
                  roleKey: 'barangay',
                  title: "Barangay Dealer",
                  subtitle: "For barangay residents, livestock owners, and community meat dealers",
                  requirements: "Requires: Barangay Address, Barangay Certificate, Proof of Ownership, and optional Vet Health Certificate.",
                  icon: Icons.home_work_outlined,
                  isSelected: isChoosingBarangay,
                ),
                const SizedBox(height: 14),

                // Option 2: Market
                _buildRoleOptionCard(
                  roleKey: 'market',
                  title: "Market Dealer",
                  subtitle: "For public market stallholders and commercial meat vendors",
                  requirements: "Requires: Market Name, Stall Number, Business Permit, Proof of Ownership, and optional Vet Health Certificate.",
                  icon: Icons.storefront_outlined,
                  isSelected: !isChoosingBarangay,
                ),
                const SizedBox(height: 18),

                // Required Role Verification Fields & Document Upload
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isChoosingBarangay
                            ? "Barangay Role Requirements"
                            : "Market Role Requirements",
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isChoosingBarangay
                            ? "Select your municipality and barangay, then upload a valid Barangay Certificate to unlock this role."
                            : "Enter your market name, stall number, and upload a valid Business Permit to unlock this role.",
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 12),
                      if (isChoosingBarangay) ...[
                        const Text(
                          "City / Municipality *",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 6),
                        AnimatedSelectDropdown<String?>(
                          value: firstDistrictAlbayMunicipalities.any((m) => m['name'] == selectedMunicipality)
                              ? selectedMunicipality
                              : null,
                          items: firstDistrictAlbayMunicipalities.map((m) => m['name']!).toList(),
                          labelBuilder: (m) => m ?? 'Select City / Municipality',
                          placeholder: 'Select City / Municipality',
                          isExpanded: true,
                          backgroundColor: Colors.white,
                          borderColor: const Color(0xFFCBD5E1),
                          textColor: const Color(0xFF1E293B),
                          iconColor: const Color(0xFF64748B),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          onChanged: (val) {
                            if (val == null) return;
                            final selected = firstDistrictAlbayMunicipalities.firstWhere(
                              (m) => m['name'] == val,
                            );
                            setState(() {
                              selectedMunicipality = val;
                              selectedMunicipalityCode = selected['code'];
                              selectedBarangay = null;
                            });
                            loadBarangays(selected['code']!);
                          },
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          "Barangay Name *",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 6),
                        AnimatedSelectDropdown<String?>(
                          value: barangays.any((b) => b['name'] == selectedBarangay)
                              ? selectedBarangay
                              : null,
                          items: barangays
                              .map((b) => b['name']?.toString() ?? '')
                              .where((n) => n.isNotEmpty)
                              .toList(),
                          labelBuilder: (b) => b ?? (selectedMunicipality == null
                              ? 'Select Municipality first'
                              : (_isLoadingBarangays ? 'Loading barangays...' : 'Select Barangay')),
                          placeholder: selectedMunicipality == null
                              ? 'Select Municipality first'
                              : (_isLoadingBarangays ? 'Loading barangays...' : 'Select Barangay'),
                          isExpanded: true,
                          enabled: selectedMunicipality != null && !_isLoadingBarangays,
                          backgroundColor: selectedMunicipality == null ? Colors.grey.shade100 : Colors.white,
                          borderColor: const Color(0xFFCBD5E1),
                          textColor: const Color(0xFF1E293B),
                          iconColor: const Color(0xFF64748B),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          onChanged: (val) => setState(() => selectedBarangay = val),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _pickDocument("Barangay Certificate"),
                            icon: Icon(
                              barangayCertificateUrl != null ? Icons.verified_outlined : Icons.upload_file,
                              color: barangayCertificateUrl != null ? const Color(0xFF1E855A) : Colors.black87,
                            ),
                            label: Text(
                              barangayCertificateUrl != null
                                  ? "Barangay Certificate Verified & Uploaded"
                                  : "Upload Barangay Certificate *",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: barangayCertificateUrl != null ? const Color(0xFF1E855A) : Colors.black87,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: barangayCertificateUrl != null ? const Color(0xFFF0FDF4) : Colors.white,
                              side: BorderSide(
                                color: barangayCertificateUrl != null ? const Color(0xFF1E855A) : Colors.grey.shade400,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ] else ...[
                        TextField(
                          controller: _marketNameController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: "Market Name *",
                            hintText: "e.g., Tabaco City Public Market",
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _marketStallController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: "Stall Number *",
                            hintText: "e.g., Stall #14",
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _pickDocument("Business Permit"),
                            icon: Icon(
                              businessPermitUrl != null ? Icons.verified_outlined : Icons.upload_file,
                              color: businessPermitUrl != null ? const Color(0xFF1E855A) : Colors.black87,
                            ),
                            label: Text(
                              businessPermitUrl != null
                                  ? "Business Permit Verified & Uploaded"
                                  : "Upload Business Permit *",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: businessPermitUrl != null ? const Color(0xFF1E855A) : Colors.black87,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: businessPermitUrl != null ? const Color(0xFFF0FDF4) : Colors.white,
                              side: BorderSide(
                                color: businessPermitUrl != null ? const Color(0xFF1E855A) : Colors.grey.shade400,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Permanent Role Reminder Banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: Color(0xFFD97706), size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Important Reminder: The role you choose will be permanently assigned to your account. All of your future slaughter requests will be locked to this role.",
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF92400E),
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Helper Link to FAQ
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const HowItWorksScreen(initialTabIndex: 2),
                        ),
                      );
                    },
                    icon: const Icon(Icons.help_outline_rounded, size: 18, color: Color(0xFF1E855A)),
                    label: const Text(
                      "How do I choose Barangay vs. Market? Read FAQ",
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E855A),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                Builder(
                  builder: (context) {
                    final bool hasBarangayReqs = (selectedMunicipality != null && selectedMunicipality!.trim().isNotEmpty) &&
                        (selectedBarangay != null && selectedBarangay!.trim().isNotEmpty) &&
                        barangayCertificateUrl != null;
                    final bool hasMarketReqs = _marketNameController.text.trim().isNotEmpty &&
                        _marketStallController.text.trim().isNotEmpty &&
                        businessPermitUrl != null;
                    final bool canContinue = isChoosingBarangay ? hasBarangayReqs : hasMarketReqs;

                    return SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: canContinue
                            ? _showRoleConfirmationDialog
                            : () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isChoosingBarangay
                                          ? "Please select your Municipality, Barangay, and upload a valid Barangay Certificate first."
                                          : "Please enter Market Name, Stall Number, and upload a valid Business Permit first.",
                                    ),
                                    backgroundColor: Colors.red.shade700,
                                  ),
                                );
                              },
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(
                          "Continue as ${isChoosingBarangay ? 'Barangay' : 'Market'} Dealer",
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: canContinue ? const Color(0xFF1E855A) : Colors.grey.shade400,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepPill(String stepNum, String label, bool isActive) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF1E855A) : Colors.grey.shade300,
            shape: BoxShape.circle,
          ),
          child: Text(
            stepNum,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isActive ? Colors.white : Colors.black54,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            color: isActive ? const Color(0xFF1B5E20) : Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildRoleOptionCard({
    required String roleKey,
    required String title,
    required String subtitle,
    required String requirements,
    required IconData icon,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () => setState(() => _pendingSelectedRole = roleKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F5E9) : const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF1E855A) : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF1E855A) : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade700,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? const Color(0xFF1B5E20) : Colors.black87,
                          ),
                        ),
                      ),
                      Icon(
                        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: isSelected ? const Color(0xFF1E855A) : Colors.grey,
                        size: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12.5, color: Colors.black87, height: 1.3),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    requirements,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700, height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _profileLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF1E855A)),
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Page Header & Title
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                      decoration: const BoxDecoration(
                        color: Color(0xFFC8E6C9), // Light green background
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _roleLocked ? "Create New Requests" : "Choose Dealer Role",
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _roleLocked
                                ? "Submit your processing request with required documents."
                                : "Select your permanent dealer role before creating a request.",
                            style: const TextStyle(fontSize: 11, color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (!_isFacilityOperational) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 24),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Facility Temporarily Suspended / On Holiday',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Slaughterhouse intake and new mobile bookings are temporarily paused. Please check back once normal operations resume.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF78350F),
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (!_roleLocked) ...[
                      _buildRoleSelectionView(context),
                      const SizedBox(height: 40),
                    ] else ...[
                      const Center(
                        child: Text(
                          "Create New Request",
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Center(
                        child: Text(
                          "Fill details below to quickly submit a service request.",
                          style: TextStyle(
                            fontSize: 12,
                            color: Color.fromARGB(255, 41, 40, 40),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // 2. Main Form Container & Locked Role Toggle
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              // Custom Toggle (Locked to chosen dealer role)
                              Container(
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          if (!isBarangay) {
                                            _showLockedRolePrompt();
                                          }
                                        },
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: isBarangay ? const Color(0xFF1E855A) : Colors.transparent,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Center(
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (isBarangay) ...[
                                                  const Icon(Icons.lock, size: 14, color: Colors.white),
                                                  const SizedBox(width: 5),
                                                ],
                                                Text(
                                                  "Barangay",
                                                  style: TextStyle(
                                                    color: isBarangay ? Colors.white : Colors.black38,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          if (isBarangay) {
                                            _showLockedRolePrompt();
                                          }
                                        },
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: !isBarangay ? const Color(0xFF1E855A) : Colors.transparent,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Center(
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (!isBarangay) ...[
                                                  const Icon(Icons.lock, size: 14, color: Colors.white),
                                                  const SizedBox(width: 5),
                                                ],
                                                Text(
                                                  "Market",
                                                  style: TextStyle(
                                                    color: !isBarangay ? Colors.white : Colors.black38,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.lock_outline, size: 13, color: Color(0xFF1E855A)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      "Permanent Role: ${isBarangay ? 'Barangay Dealer' : 'Market Dealer'}",
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E855A),
                                      ),
                                    ),
                                  ),
                                  if (_activeRoleChangeRequest?['status'] == 'pending')
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFF59E0B)),
                                      ),
                                      child: const Text(
                                        'Switch Pending Admin',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 20),

                      if (_isRegularDealer) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF81C784)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified, color: Color(0xFF1E855A), size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Verified Regular Meat Dealer',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1B5E20),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Official Record: ${_customerNameController.text.isNotEmpty ? _customerNameController.text : _customerName} • Permanent Tag: ${_markingController.text}',
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF2E7D32)),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.lock, size: 16, color: Color(0xFF1E855A)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // 3. Form Fields
                      _buildTextField(
                        "Customer Name",
                        _customerName.isNotEmpty ? _customerName : "Enter customer name",
                        controller: _customerNameController,
                        readOnly: _isCustomerNameLocked || _customerNameController.text.isNotEmpty,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: const [WordsCapitalizationFormatter()],
                        prefixIcon: const Icon(Icons.person_outline, size: 20, color: Color(0xFF1E855A)),
                        suffixIcon: _customerNameController.text.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _isRegularDealer ? Icons.verified : Icons.check_circle,
                                      size: 16,
                                      color: const Color(0xFF1E855A),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _isRegularDealer ? "Regular Dealer" : "Verified",
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E855A),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : null,
                        helperText: _isRegularDealer
                            ? "Official verified abattoir record name (Locked to prevent duplicates)"
                            : (_customerNameController.text.isNotEmpty
                                ? "Auto-filled from your registered account"
                                : null),
                      ),

                      const SizedBox(height: 16),

                      _buildDropdownField(
                        "Livestock Type",
                        ["Pig/Hog", "Cow/Cattle", "Goat", "Sheep", "Carabao"],
                      ),

                      const SizedBox(height: 16),

                      _buildAnimalsInLotSection(),

                      const SizedBox(height: 16),

                      // PROVINCE (Fixed to Albay)
                      TextFormField(
                        initialValue: "Albay",
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: "Province",
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          prefixIcon: const Icon(
                            Icons.location_on_outlined,
                            color: Color(0xFF2D6A4F),
                          ),
                          suffixIcon: const Padding(
                            padding: EdgeInsets.only(right: 12),
                            child: Tooltip(
                              message: "Fixed to Albay (Local facility jurisdiction)",
                              child: Icon(Icons.lock_outline, size: 18, color: Colors.grey),
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // MUNICIPALITY
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Municipality",
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF1E293B)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedSelectDropdown<String?>(
                        value: selectedMunicipality,
                        items: municipalities.map<String>((city) => city['name'].toString()).toList(),
                        labelBuilder: (c) => c ?? 'Select Municipality',
                        placeholder: 'Select Municipality',
                        isExpanded: true,
                        backgroundColor: Colors.grey.shade100,
                        borderColor: const Color(0xFFE2E8F0),
                        textColor: const Color(0xFF1E293B),
                        iconColor: const Color(0xFF64748B),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        onChanged: (value) {
                          if (value == null) return;
                          final selected = municipalities.firstWhere(
                            (m) => m['name'] == value,
                          );

                          setState(() {
                            selectedMunicipality = value;
                            selectedMunicipalityCode = selected['code'];
                          });

                          loadBarangays(selectedMunicipalityCode!);
                        },
                      ),

                      const SizedBox(height: 16),

                      // BARANGAY
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Barangay",
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF1E293B)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedSelectDropdown<String?>(
                        value: barangays.any((b) => b['name'] == selectedBarangay)
                            ? selectedBarangay
                            : null,
                        items: barangays
                            .map<String>((b) => b['name']?.toString() ?? '')
                            .where((n) => n.isNotEmpty)
                            .toList(),
                        labelBuilder: (b) => b ?? 'Select Barangay',
                        placeholder: selectedMunicipality == null
                            ? 'Select Municipality first'
                            : (_isLoadingBarangays ? 'Loading barangays...' : 'Select Barangay'),
                        isExpanded: true,
                        enabled: selectedMunicipality != null && !_isLoadingBarangays,
                        backgroundColor: Colors.grey.shade100,
                        borderColor: const Color(0xFFE2E8F0),
                        textColor: const Color(0xFF1E293B),
                        iconColor: const Color(0xFF64748B),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        onChanged: (value) {
                          setState(() {
                            selectedBarangay = value;
                            _syncDefaultOriginToEmptyHeads();
                          });
                        },
                      ),

                      const SizedBox(height: 16),

                      _buildTextField(
                        "Complete Address",
                        "House No. / Street",
                        controller: _addressController,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: const [WordsCapitalizationFormatter()],
                      ),

                      if (!isBarangay) ...[
                        const SizedBox(height: 16),
                        _buildTextField(
                          "Market Name *",
                          "e.g. Tabaco City Public Market",
                          controller: _marketNameController,
                          textCapitalization: TextCapitalization.words,
                          inputFormatters: const [WordsCapitalizationFormatter()],
                          prefixIcon: const Icon(
                            Icons.storefront_outlined,
                            size: 20,
                            color: Color(0xFF1E855A),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          "Stall Number *",
                          "e.g. Stall #12 or Meat Section A-4",
                          controller: _marketStallController,
                          textCapitalization: TextCapitalization.words,
                          inputFormatters: const [WordsCapitalizationFormatter()],
                          prefixIcon: const Icon(
                            Icons.confirmation_number_outlined,
                            size: 20,
                            color: Color(0xFF1E855A),
                          ),
                        ),
                      ],

                      const SizedBox(height: 32),

                      // 4. Preferred Schedule Section
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Preferred Schedule",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildDateField("Preferred Date"),
                      const SizedBox(height: 16),
                      _buildTextField(
                        "Special Instructions (Optional)",
                        "Any specific requests or requirements...",
                        maxLines: 3,
                        controller: _specialInstructionsController,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: const [SentencesCapitalizationFormatter()],
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        "Marking *",
                        _isMarkingLocked
                            ? "Official assigned marking"
                            : "Enter your permanent marking (1–5 letters/numbers, e.g., PAUL)",
                        controller: _markingController,
                        readOnly: _isMarkingLocked,
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: _isMarkingLocked
                            ? null
                            : [
                                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                                LengthLimitingTextInputFormatter(5),
                                const UpperCaseTextFormatter(),
                              ],
                        prefixIcon: _isMarkingLocked
                            ? const Icon(Icons.lock, color: Color(0xFF2D6A4F), size: 18)
                            : null,
                        helperText: _isRegularDealer || _isMarkingLocked
                            ? "Official permanent marking for ${_customerNameController.text} (Permanently locked — only Admin can modify)."
                            : "Enter 1 to 5 letters or numbers. Once submitted, this marking is permanently locked to your account.",
                      ),
                      const SizedBox(height: 32),

                      // 5. Required Documents Section
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Required Documents",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildUploadBox(),
                      const SizedBox(height: 16),
                      _buildRequiredDocsList(),
                      const SizedBox(height: 32),

                      // 6. Footer Buttons
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: isLoading
                                  ? null
                                  : () {
                                      _resetForm();
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey.shade200,
                                foregroundColor: Colors.black87,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text("Cancel"),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: (isLoading || !_isFacilityOperational) ? null : submitRequest,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1E855A),
                                disabledBackgroundColor: Colors.grey.shade400,
                                foregroundColor: Colors.white,
                                disabledForegroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isFacilityOperational
                                          ? "Submit Requests"
                                          : "Bookings Suspended",
                                      textAlign: TextAlign.center,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
            ],
          ),
        ),
      ),
    );
  }

  // --- WIDGET BUILDERS ---

  Widget _buildTextField(
    String label,
    String hint, {
    bool isNumber = false,
    int maxLines = 1,
    TextEditingController? controller,
    bool readOnly = false,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? helperText,
    List<TextInputFormatter>? inputFormatters,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          maxLines: maxLines,
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            filled: true,
            fillColor: readOnly ? const Color(0xFFF3F4F6) : Colors.grey.shade100,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            helperText: helperText,
            helperStyle: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField(String label, List<String> options) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 8),
        AnimatedSelectDropdown<String?>(
          value: selectedLivestock,
          items: options,
          labelBuilder: (v) => v ?? 'Select type',
          placeholder: 'Select type',
          isExpanded: true,
          backgroundColor: Colors.grey.shade100,
          borderColor: const Color(0xFFE2E8F0),
          textColor: const Color(0xFF1E293B),
          iconColor: const Color(0xFF64748B),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          onChanged: (newValue) {
            setState(() {
              selectedLivestock = newValue;
            });
          },
        ),
      ],
    );
  }

  Widget _buildDateField(String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: _dateController,
          readOnly: true,
          onTap: () async {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final maxDate = today.add(const Duration(days: 7));
            DateTime initial = today;
            final existingParts = _dateController.text.trim().split('/');
            if (existingParts.length == 3) {
              final d = int.tryParse(existingParts[0]);
              final m = int.tryParse(existingParts[1]);
              final y = int.tryParse(existingParts[2]);
              if (d != null && m != null && y != null) {
                final parsed = DateTime(y, m, d);
                if (!parsed.isBefore(today) && !parsed.isAfter(maxDate)) {
                  initial = parsed;
                }
              }
            }
            DateTime? pickedDate = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: today,
              lastDate: maxDate,
              helpText: 'SELECT PREFERRED DATE (MAX 7 DAYS)',
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: Color(0xFF1E855A),
                      onPrimary: Colors.white,
                      onSurface: Colors.black,
                    ),
                  ),
                  child: child!,
                );
              },
            );
            if (pickedDate != null) {
              String formattedDate = "${pickedDate.day.toString().padLeft(2, '0')}/${pickedDate.month.toString().padLeft(2, '0')}/${pickedDate.year}";
              setState(() {
                _dateController.text = formattedDate;
              });
              _loadCapacityForDate(pickedDate);
            }
          },
          decoration: InputDecoration(
            hintText: "dd/mm/yyyy",
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            filled: true,
            fillColor: Colors.grey.shade100,
            suffixIcon: const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "You can book up to 7 days in advance.",
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        if (_isLoadingDateCapacity) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.8, color: Color(0xFF1E855A)),
              ),
              const SizedBox(width: 6),
              Text(
                'Checking daily slaughter capacity...',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ] else if (_selectedDateUsage != null && _dateController.text.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Builder(builder: (_) {
            final slots = _computeRemainingSlots(_selectedDateUsage!);
            final effectiveLeft = slots.remaining;
            final isFull = effectiveLeft <= 0;
            final isLow = !isFull && effectiveLeft <= 30;
            final bg = isFull
                ? const Color(0xFFFEF2F2)
                : (isLow ? const Color(0xFFFFFBEB) : const Color(0xFFF0FDF4));
            final border = isFull
                ? const Color(0xFFFCA5A5)
                : (isLow ? const Color(0xFFFCD34D) : const Color(0xFF86EFAC));
            final fg = isFull
                ? const Color(0xFFB91C1C)
                : (isLow ? const Color(0xFFB45309) : const Color(0xFF15803D));
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Icon(
                    isFull
                        ? Icons.event_busy_outlined
                        : (isLow ? Icons.warning_amber_rounded : Icons.event_available_outlined),
                    size: 15,
                    color: fg,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isFull
                          ? 'Daily handling capacity full on ${_dateController.text} — please pick another date.'
                          : 'Available slots on ${_dateController.text}: $effectiveLeft / ${slots.max} heads left',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  String _friendlyDocLabel(String rawType) {
    if (rawType.startsWith('Health certificate')) return 'Veterinary Health Certificate';
    return rawType;
  }

  Future<void> _pickAndAutoDetectDocuments({required bool fromCamera}) async {
    try {
      final List<XFile> pickedFiles = [];
      if (fromCamera) {
        final XFile? shot = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 70,
        );
        if (shot != null) pickedFiles.add(shot);
      } else {
        final List<XFile> multi = await picker.pickMultiImage(
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 70,
        );
        pickedFiles.addAll(multi);
      }

      if (pickedFiles.isEmpty || !mounted) return;

      final roleDocLabel = isBarangay ? "Barangay Certificate" : "Business Permit";
      final allowedTypes = <String>[
        if (_needsRoleDocRenewal) roleDocLabel,
        "Proof of Ownership",
        "Health certificate from veterinarian(optional)",
      ];

      // Show OCR scanning progress dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Row(
            children: [
              const CircularProgressIndicator(color: Color(0xFF1E855A)),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  pickedFiles.length == 1
                      ? 'Scanning & detecting document type...'
                      : 'Scanning & auto-detecting ${pickedFiles.length} documents...',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      );

      final List<Map<String, dynamic>> scanned = [];
      final Set<String> seenTypes = {};

      try {
        for (final xf in pickedFiles) {
          final bytes = await xf.readAsBytes();
          final file = kIsWeb ? null : File(xf.path);
          final res = await DocumentVerifier.autoDetectCertificate(
            imageFile: file,
            imageBytes: bytes,
            allowedTypes: allowedTypes,
          );

          bool isDuplicate = false;
          if (res.isValid && res.detectedType != null) {
            if (seenTypes.contains(res.detectedType)) {
              isDuplicate = true;
            } else {
              seenTypes.add(res.detectedType!);
            }
          }

          scanned.add({
            'xfile': xf,
            'bytes': bytes,
            'detectedType': isDuplicate ? null : res.detectedType,
            'isValid': res.isValid && !isDuplicate,
            'message': isDuplicate
                ? 'Duplicate ${_friendlyDocLabel(res.detectedType!)} selected — keeping first one.'
                : res.message,
          });
        }
      } finally {
        if (mounted) Navigator.of(context, rootNavigator: true).pop();
      }

      if (!mounted) return;

      final validItems = scanned.where((e) => e['isValid'] == true).toList();

      // Single confirmation dialog showing all auto-detected documents
      final bool? proceed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Icon(
                validItems.isNotEmpty ? Icons.document_scanner_outlined : Icons.error_outline,
                color: validItems.isNotEmpty ? const Color(0xFF1E855A) : Colors.red.shade700,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Auto-Detected Documents',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 340,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: scanned.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, idx) {
                  final item = scanned[idx];
                  final isValid = item['isValid'] == true;
                  final bytes = item['bytes'] as Uint8List;
                  final label = item['detectedType'] != null
                      ? _friendlyDocLabel(item['detectedType'].toString())
                      : 'Not Recognized (Skipped)';
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isValid ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isValid ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.memory(
                            bytes,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isValid ? Icons.check_circle : Icons.cancel,
                                    size: 15,
                                    color: isValid ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: isValid ? const Color(0xFF166534) : const Color(0xFF991B1B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!isValid) ...[
                                const SizedBox(height: 4),
                                Text(
                                  item['message'].toString(),
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF991B1B), height: 1.25),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            if (validItems.isNotEmpty)
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.cloud_upload_outlined, size: 16, color: Colors.white),
                label: Text(
                  validItems.length == 1 ? 'Upload (1)' : 'Upload All (${validItems.length})',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E855A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
          ],
        ),
      );

      if (proceed != true || validItems.isEmpty || !mounted) return;

      final user = supabase.auth.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please login first")),
        );
        return;
      }

      // Upload all valid auto-detected documents
      final List<String> uploadedLabels = [];
      for (int i = 0; i < validItems.length; i++) {
        final item = validItems[i];
        final type = item['detectedType'].toString();
        final bytes = item['bytes'] as Uint8List;
        final fileName = "${DateTime.now().millisecondsSinceEpoch}_$i.jpg";
        final filePath = "${user.id}/$fileName";

        await supabase.storage.from('request-documents').uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
        String url;
        try {
          url = await supabase.storage
              .from('request-documents')
              .createSignedUrl(filePath, 60 * 60 * 24 * 365);
        } catch (_) {
          url = supabase.storage.from('request-documents').getPublicUrl(filePath);
        }

        final isRoleDocUpload =
            (isBarangay && type == "Barangay Certificate") ||
            (!isBarangay && type == "Business Permit");
        if (isRoleDocUpload) {
          final nowUtc = DateTime.now().toUtc();
          try {
            await supabase.from('profiles').update({
              'role_document_url': url,
              'role_document_updated_at': nowUtc.toIso8601String(),
              'role_doc_renewal_required': false,
              'role_doc_renewal_reason': null,
              'documents_verified': false,
              'documents_verified_at': null,
            }).eq('id', user.id);
          } catch (_) {}
          _savedRoleDocumentUrl = url;
          _roleDocumentUpdatedAt = nowUtc;
          _roleDocRenewalRequired = false;
          _roleDocRenewalReason = null;
          _documentsVerified = false;
        }

        setState(() {
          if (type == "Barangay Certificate") {
            barangayCertificateUrl = url;
          } else if (type == "Business Permit") {
            businessPermitUrl = url;
          } else if (type == "Proof of Ownership") {
            ownershipUrl = url;
          } else if (type == "Health certificate from veterinarian(optional)") {
            vetCertificateUrl = url;
          }
        });
        uploadedLabels.add(_friendlyDocLabel(type));
      }

      if (mounted && uploadedLabels.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Auto-detected & uploaded: ${uploadedLabels.join(', ')}'),
            backgroundColor: const Color(0xFF1E855A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _showAutoDetectSourceChooser() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              "Upload Documents",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              child: Text(
                "Please provide a scanned copy or clear photo of the official document.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFF1E855A)),
              title: const Text("Take Photo"),
              subtitle: const Text("Capture the physical certificate directly"),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Color(0xFF1E855A)),
              title: const Text("Select from Gallery"),
              subtitle: const Text("Choose image from your photo album"),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == 'gallery') {
      await _pickAndAutoDetectDocuments(fromCamera: false);
    } else if (source == 'camera') {
      await _pickAndAutoDetectDocuments(fromCamera: true);
    }
  }

  Widget _buildUploadBox() {
    final roleDocLabel = isBarangay ? "Barangay Certificate" : "Business Permit";
    final hasPermanentRoleDoc = !_needsRoleDocRenewal &&
        (isBarangay ? barangayCertificateUrl != null : businessPermitUrl != null);

    return Column(
      children: [
        if (hasPermanentRoleDoc) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF86EFAC)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded, color: Color(0xFF15803D), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "$roleDocLabel — Permanent on File ✓",
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        "Saved permanently on your account — just upload Proof of Ownership (+ optional Vet Cert) below.",
                        style: TextStyle(fontSize: 11, color: Color(0xFF15803D), height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Action Required: Upload Updated $roleDocLabel",
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _effectiveRenewalReason,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF92400E), height: 1.3),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _pickDocument(roleDocLabel),
                    icon: const Icon(Icons.upload_file, size: 16, color: Colors.white),
                    label: Text(
                      "Upload Updated $roleDocLabel",
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        CustomPaint(
          painter: DashRectPainter(color: Colors.grey.shade400, strokeWidth: 1, gap: 4),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Icon(Icons.cloud_upload_outlined, size: 36, color: Colors.grey.shade400),
                const SizedBox(height: 10),
                Text(
                  hasPermanentRoleDoc
                      ? "Upload proof of ownership and optional veterinary health certificate"
                      : "Upload your updated $roleDocLabel, proof of ownership, and optional veterinary health certificate",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _showAutoDetectSourceChooser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black87,
                    elevation: 0,
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text("Choose files"),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRequiredDocsList() {
    final roleDocLabel = isBarangay ? "Barangay Certificate" : "Business Permit";
    final docs = [
      roleDocLabel,
      "Proof of Ownership",
      "Health certificate from veterinarian(optional)",
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: docs.map((doc) {
          final isRoleDoc = doc == roleDocLabel;
          final isAttached = isRoleDoc
              ? (!_needsRoleDocRenewal && (isBarangay ? barangayCertificateUrl != null : businessPermitUrl != null))
              : (doc == "Proof of Ownership" && ownershipUrl != null) ||
                (doc == "Health certificate from veterinarian(optional)" && vetCertificateUrl != null);
          String displayLabel = doc;
          if (isRoleDoc) {
            displayLabel = isAttached
                ? "$doc (Permanent on file)"
                : "$doc (Renewal required by Admin)";
          } else if (doc == "Proof of Ownership") {
            displayLabel = isAttached
                ? "Proof of Ownership (Uploaded)"
                : "Proof of Ownership (Required per booking)";
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  isAttached
                      ? Icons.check_circle
                      : (isRoleDoc ? Icons.warning_amber_rounded : Icons.info_outline),
                  size: 16,
                  color: isAttached
                      ? Colors.green
                      : (isRoleDoc ? const Color(0xFFD97706) : const Color(0xFF1976D2)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    displayLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: isAttached
                          ? const Color(0xFF166534)
                          : (isRoleDoc ? const Color(0xFF92400E) : const Color(0xFF1976D2)),
                      fontWeight: isAttached || isRoleDoc ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (isAttached) const Icon(Icons.check_circle, color: Colors.green, size: 18),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAnimalsInLotSection() {
    final count = _animalLotEntries.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Animals in Lot ($count ${count == 1 ? 'head' : 'heads'})',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A202C),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _animalLotEntries.add(
                    _MobileAnimalLotEntry(origin: _currentDefaultOrigin()),
                  );
                });
              },
              icon: const Icon(Icons.add, size: 17, color: Color(0xFF1A202C)),
              label: const Text(
                'Add Head',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A202C),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFF1F5F9),
                side: BorderSide(color: Colors.grey.shade300),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(_animalLotEntries.length, (index) {
          final entry = _animalLotEntries[index];
          return Container(
            key: ObjectKey(entry),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFD),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2D6A4F).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Head #${index + 1}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1B4332),
                        ),
                      ),
                    ),
                    Text(
                      'Ear-Tag assigned upon receiving',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Color *', style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: entry.colorCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              hintText: 'e.g. White',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Origin (Brgy/Mun) *', style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: entry.originCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              hintText: 'Tabaco City',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Sex *', style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          AnimatedSelectDropdown<String>(
                            value: const ['', 'Male', 'Female'].contains(entry.sex) ? entry.sex : '',
                            items: const ['', 'Male', 'Female'],
                            labelBuilder: (s) => s.isEmpty ? 'Select' : s,
                            isExpanded: true,
                            backgroundColor: Colors.white,
                            borderColor: const Color(0xFFCBD5E1),
                            textColor: const Color(0xFF1E293B),
                            iconColor: const Color(0xFF64748B),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                            onChanged: (val) => setState(() => entry.sex = val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Live Wt (kg, opt.)', style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: entry.liveWeightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                            decoration: InputDecoration(
                              hintText: '0.0',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_animalLotEntries.length > 1) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            final removed = _animalLotEntries.removeAt(index);
                            removed.dispose();
                          });
                        },
                        tooltip: 'Remove head',
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFFEF2F2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _MobileAnimalLotEntry {
  final TextEditingController colorCtrl;
  final TextEditingController originCtrl;
  final TextEditingController liveWeightCtrl;
  String sex;

  _MobileAnimalLotEntry({
    String color = '',
    String origin = 'Tabaco City',
    this.sex = '',
    String liveWeight = '',
  })  : colorCtrl = TextEditingController(text: color),
        originCtrl = TextEditingController(text: origin),
        liveWeightCtrl = TextEditingController(text: liveWeight);

  Map<String, dynamic> toJson(int index) {
    final wt = double.tryParse(liveWeightCtrl.text.trim()) ?? 0.0;
    return {
      'head_no': index + 1,
      'ear_tag': '', // Assigned by Admin/Clerk in Receiving & New Requests
      'color': colorCtrl.text.trim(),
      'origin': originCtrl.text.trim(),
      'sex': sex.trim(),
      'live_weight': wt,
    };
  }

  void dispose() {
    colorCtrl.dispose();
    originCtrl.dispose();
    liveWeightCtrl.dispose();
  }
}

// --- HELPERS ---

class DashRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  DashRectPainter({required this.color, required this.strokeWidth, required this.gap});

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    Path path = Path();
    path.addRRect(RRect.fromLTRBR(0, 0, size.width, size.height, const Radius.circular(10)));

    double dashWidth = gap;
    double dashSpace = gap;
    double distance = 0.0;

    for (var i = 0; i < path.computeMetrics().length; i++) {
      var metric = path.computeMetrics().elementAt(i);
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dashWidth),
          paint,
        );
        distance += dashWidth + dashSpace;
      }
      distance = 0.0;
    }
  }

  @override
  bool shouldRepaint(DashRectPainter oldDelegate) => false;
}