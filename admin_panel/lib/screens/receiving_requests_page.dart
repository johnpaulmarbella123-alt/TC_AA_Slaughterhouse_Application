import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/notification_service.dart';
import '../services/staff_notification_service.dart';
import '../services/app_settings_service.dart';
import '../services/admin_realtime_hub.dart';
import '../services/audit_log_service.dart';
import '../widgets/animals_in_lot_editor.dart';
import '../widgets/animated_select_dropdown.dart';
import '../services/ear_tag_registry_service.dart';
import '../services/regular_dealers_service.dart';
import '../services/walk_in_sms_service.dart';
import '../widgets/walk_in_sms_helper.dart';
import 'package:flutter/services.dart';
import '../utils/text_capitalization_formatters.dart';
import '../utils/phone_number_formatter.dart';
import '../utils/admin_responsive.dart';
import '../theme.dart';

class ReceivingRequestsPage extends StatefulWidget {
  final void Function(int moduleIndex, [String? tab])? onNavigate;
  const ReceivingRequestsPage({super.key, this.onNavigate});

  @override
  State<ReceivingRequestsPage> createState() => _ReceivingRequestsPageState();
}

class _ReceivingRequestsPageState extends State<ReceivingRequestsPage> {
  final supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _approvedRequests = [];
  List<Map<String, dynamic>> _pendingBarangay = [];
  List<Map<String, dynamic>> _pendingMarket = [];
  List<Map<String, dynamic>> _cancelledRequests = [];
  bool _isLoading = true;
  int _pendingTabIndex = 0; // 0 = Barangay, 1 = Market, 2 = Cancelled
  bool _userManuallySelectedTab = false;

  // Add scroll controllers for horizontal scrolling
  final ScrollController _approvedScrollController = ScrollController();
  final ScrollController _pendingScrollController = ScrollController();
  StreamSubscription<String>? _realtimeSub;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _loadRequests();
    _realtimeSub = AdminRealtimeHub.instance.stream.listen((table) {
      if (!mounted) return;
      if (table == 'requests') {
        _loadRequests(silent: true);
      } else if (table == 'regular_dealers') {
        RegularDealersService.instance.reload();
      }
    });
    // Safety fallback poll every 15s in case WebSocket temporarily sleeps
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) _loadRequests(silent: true);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _realtimeSub?.cancel();
    _searchController.dispose();
    _approvedScrollController.dispose();
    _pendingScrollController.dispose();
    super.dispose();
  }

  // ════════════════════════════════════════════
  //  LOAD DATA
  // ════════════════════════════════════════════
  Future<void> _loadRequests({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isLoading = true);
    try {
      if (AppSettingsService.instance.hasActiveStaffSession ||
          supabase.auth.currentSession == null) {
        await AppSettingsService.instance.ensureAdminAuthSession();
      }
      final allRequestsRaw = await supabase
          .from('requests')
          .select()
          .order('created_at', ascending: false);
      final allRequests = List<Map<String, dynamic>>.from(allRequestsRaw);

      try {
        await RegularDealersService.instance.reload();
        await RegularDealersService.instance.syncCustomersFromRequests(allRequests);
      } catch (_) {}

      // Sync walk-in claims and directory via `system_settings` so mobile customers
      // can claim walk-in orders by Reference # or Marking Tag despite `requests` RLS.
      await _syncWalkInBridge(allRequests);

      final approved = allRequests.where((r) {
        final st = (r['status'] ?? '').toString().trim().toLowerCase();
        return st == 'approved';
      }).toList();
      final pendingAll = allRequests.where((r) {
        final st = (r['status'] ?? '').toString().trim().toLowerCase();
        return st == 'pending' || st == 'pending_intake';
      }).toList();
      final cancelledAll = allRequests.where((r) {
        final st = (r['status'] ?? '').toString().trim().toLowerCase();
        return st == 'cancelled';
      }).toList()
        ..sort((a, b) {
          final da = DateTime.tryParse((a['cancelled_at'] ?? a['created_at'] ?? '').toString()) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final db = DateTime.tryParse((b['cancelled_at'] ?? b['created_at'] ?? '').toString()) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return db.compareTo(da);
        });

      if (mounted) {
        setState(() {
          _approvedRequests = List<Map<String, dynamic>>.from(approved);
          _pendingMarket = List<Map<String, dynamic>>.from(
            pendingAll.where((r) =>
                (r['request_type'] ?? '').toString().trim().toLowerCase() == 'market'),
          );
          _pendingBarangay = List<Map<String, dynamic>>.from(
            pendingAll.where((r) =>
                (r['request_type'] ?? '').toString().trim().toLowerCase() != 'market'),
          );
          _cancelledRequests = List<Map<String, dynamic>>.from(cancelledAll);

          // If the user hasn't manually selected a tab, automatically focus
          // on the tab that actually has pending items (e.g. Market if Barangay is empty)
          if (!_userManuallySelectedTab) {
            if (_pendingBarangay.isEmpty && _pendingMarket.isNotEmpty) {
              _pendingTabIndex = 1;
            } else if (_pendingMarket.isEmpty && _pendingBarangay.isNotEmpty) {
              _pendingTabIndex = 0;
            }
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('═══ ERROR loading requests: $e ═══');
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _syncWalkInBridge(List<Map<String, dynamic>> allRequests) async {
    try {
      // 1. Read any claims submitted by mobile users in `system_settings` ('walk_in_claims')
      final claimsRow = await supabase
          .from('system_settings')
          .select('value')
          .eq('key', 'walk_in_claims')
          .maybeSingle();

      Map<String, dynamic> claimsMap = {};
      if (claimsRow != null && claimsRow['value'] is Map) {
        claimsMap = Map<String, dynamic>.from(claimsRow['value']);
      }

      // Apply claimed user_ids to `requests` and `payments` using Admin privileges
      for (final req in allRequests) {
        final idStr = req['id']?.toString();
        if (idStr != null && claimsMap.containsKey(idStr)) {
          final claimedUid = claimsMap[idStr]?.toString();
          if (claimedUid != null &&
              claimedUid.isNotEmpty &&
              req['user_id']?.toString() != claimedUid) {
            req['user_id'] = claimedUid;
            try {
              await supabase
                  .from('requests')
                  .update({'user_id': claimedUid})
                  .eq('id', req['id']);
              await supabase
                  .from('payments')
                  .update({'user_id': claimedUid})
                  .eq('request_id', req['id']);
            } catch (_) {}
          }
        }
      }

      // 2. Publish active requests into `system_settings` ('walk_in_directory')
      final directoryList = allRequests.take(100).map((r) {
        return <String, dynamic>{
          'id': r['id'],
          'user_id': r['user_id'],
          'customer_name': r['customer_name'],
          'livestock_type': r['livestock_type'],
          'animal_count': r['animal_count'],
          'request_type': r['request_type'],
          'province': r['province'],
          'municipality': r['municipality'],
          'barangay': r['barangay'],
          'market_stall_number': r['market_stall_number'],
          'market_name': r['market_name'],
          'marking': r['marking'],
          'preferred_date': r['preferred_date'],
          'status': r['status'],
          'created_at': r['created_at'],
        };
      }).toList();

      await supabase.from('system_settings').upsert({
        'key': 'walk_in_directory',
        'value': directoryList,
      }, onConflict: 'key');
    } catch (e) {
      debugPrint('Walk-in bridge sync error: $e');
    }
  }

  // ════════════════════════════════════════════
  //  APPROVE REQUEST
  // ════════════════════════════════════════════
  Future<void> _approveRequest(Map<String, dynamic> request) async {
    try {
      final dealersService = RegularDealersService.instance;
      await dealersService.init();

      String customerName = (request['customer_name'] ?? '').toString().trim();
      String? existingMarking = (request['customer_marking'] ?? request['marking'])?.toString().trim();

      // Check if customer already has a locked marking in profiles or registry
      final requestedMarking = (request['customer_marking'] ?? request['marking'])?.toString().trim();
      final permanentMarking = await dealersService.getCustomerPermanentMarking(
        userId: request['user_id']?.toString(),
        customerName: customerName,
        requestedMarking: requestedMarking,
      );

      final matchedDealer = dealersService.findAuthoritativeDealer(
        userId: request['user_id']?.toString(),
        customerName: customerName,
      );
      if (matchedDealer != null) {
        customerName = matchedDealer.name; // Keep as official abattoir record name (e.g. D. CERILLO)
      }

      final specialInstruction = (request['special_instruction'] ?? '')
          .toString()
          .replaceAll(RegExp(r'\[WALK_IN\]\s*'), '')
          .replaceAll(RegExp(r'\[PHONE:[^\]]+\]\s*\|?\s*'), '')
          .trim();
      if (permanentMarking != null && permanentMarking.isNotEmpty) {
        existingMarking = permanentMarking;
        if (specialInstruction.isNotEmpty) {
          if (!mounted) return;
          final proceed = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Row(
                children: [
                  Icon(Icons.assignment_outlined, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
                  SizedBox(width: 8),
                  Text('Review Special Instructions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Customer: $customerName', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.speaker_notes, size: 14, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
                            SizedBox(width: 5),
                            Text('Customer Special Instructions:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D)))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(specialInstruction, style: const TextStyle(fontSize: 13, color: Color(0xFF78350F), height: 1.35)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Confirm and approve this slaughter request?', style: TextStyle(fontSize: 12, color: AppColors.inkPrimary)),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2D6A4F), foregroundColor: Colors.white),
                  child: const Text('Proceed & Approve'),
                ),
              ],
            ),
          );
          if (proceed != true) return;
        }
      } else {
        // This is a NEW meat dealer or initial request without a locked marking yet.
        // Prompt Admin/Clerk with the dealer's requested marking (or suggested initials) to confirm & permanently lock.
        final defaultInitialMarking = (requestedMarking != null && requestedMarking.isNotEmpty)
            ? requestedMarking.toUpperCase()
            : dealersService.suggestMarkingForName(customerName);

        final markingCtrl = TextEditingController(text: defaultInitialMarking);
        if (!mounted) return;
        final confirmed = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.label_important, color: AppColors.accentEmeraldSoft),
                SizedBox(width: 8),
                Text('Confirm Permanent Customer Marking Tag', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Customer: $customerName', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                Text(
                  'This is a new meat dealer with their initial slaughter request. Once confirmed, this marking tag will remain permanently locked for all future slaughter requests.',
                  style: TextStyle(fontSize: 12, color: AppColors.inkPrimary),
                ),
                if (specialInstruction.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.speaker_notes, size: 14, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
                            SizedBox(width: 4),
                            Text('Customer Special Instructions:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D)))),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(specialInstruction, style: const TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.3)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: markingCtrl,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: const [UpperCaseTextFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Permanent Marking Tag',
                    border: OutlineInputBorder(),
                    helperText: 'Review requested tag and confirm to lock permanently.',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, markingCtrl.text.trim().toUpperCase()),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2D6A4F), foregroundColor: Colors.white),
                child: const Text('Confirm & Permanently Lock'),
              ),
            ],
          ),
        );

        if (confirmed == null || confirmed.isEmpty) return; // User cancelled
        existingMarking = confirmed;

        // Permanently record in regular_dealers registry and profiles
        await dealersService.assignPermanentMarking(
          name: customerName,
          markings: existingMarking,
          category: (request['request_type'] ?? 'barangay').toString(),
          userId: request['user_id']?.toString(),
        );
      }

      // 1a. Allow Admin/Clerk to assign exclusive Ear-Tag # per head upon approval
      final fallbackOrigin = [
        request['barangay']?.toString().trim() ?? '',
        request['municipality']?.toString().trim() ?? '',
      ].where((s) => s.isNotEmpty).join(', ');
      final approvalLot = AnimalLotItem.parseList(
        request['animals_in_lot'],
        fallbackCount: (request['animal_count'] as num?)?.toInt() ?? 1,
        fallbackOrigin: fallbackOrigin.isNotEmpty ? fallbackOrigin : 'Tabaco City',
      );
      Map<String, String> activeEarTags = await EarTagRegistryService.fetchActiveEarTags(
        supabase,
        excludeRequestId: request['id'],
      );

      if (!mounted) return;
      final assignedLot = await showDialog<List<AnimalLotItem>>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          List<AnimalLotItem> editableLot = List<AnimalLotItem>.from(approvalLot);
          bool showEarTagErrors = false;
          bool isValidating = false;
          String? validationBanner;
          return StatefulBuilder(
            builder: (ctx, setDlgState) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Text(
                'Assign Ear-Tags & Approve (${editableLot.length} ${editableLot.length == 1 ? 'head' : 'heads'})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: 540,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Customer: $customerName • Marking: $existingMarking',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Customer livestock details are pre-filled below. Assign a unique Ear-Tag # for every head (tags cannot be duplicated while active and are reusable only after release or dispatch).',
                        style: TextStyle(fontSize: 12, color: AppColors.inkSecondary),
                      ),
                      if (validationBanner != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg(const Color(0xFFFEF2F2), const Color(0xFFEF4444)),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(
                            validationBanner!,
                            style: TextStyle(fontSize: 12, color: AppColors.badgeFg(const Color(0xFF991B1B), const Color(0xFFFCA5A5)), fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      AnimalsInLotEditor(
                        items: editableLot,
                        defaultOrigin: fallbackOrigin.isNotEmpty ? fallbackOrigin : 'Tabaco City',
                        tagOnlyMode: true,
                        activeEarTags: activeEarTags,
                        requireEarTag: true,
                        showValidationErrors: showEarTagErrors,
                        onChanged: (updated) => setDlgState(() {
                          editableLot = updated;
                          validationBanner = null;
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isValidating ? null : () => Navigator.pop(ctx, null),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: isValidating
                      ? null
                      : () async {
                          setDlgState(() {
                            isValidating = true;
                            showEarTagErrors = true;
                            validationBanner = null;
                          });
                          final freshActive = await EarTagRegistryService.fetchActiveEarTags(
                            supabase,
                            excludeRequestId: request['id'],
                          );
                          final tagErrors = EarTagRegistryService.validateLot(
                            editableLot,
                            freshActive,
                            requireEarTag: true,
                          );
                          if (tagErrors.isNotEmpty) {
                            if (ctx.mounted) {
                              setDlgState(() {
                                activeEarTags = freshActive;
                                isValidating = false;
                                validationBanner =
                                    'Please fix Ear-Tag error(s): ${tagErrors.values.first}';
                              });
                            }
                            return;
                          }
                          if (ctx.mounted) {
                            Navigator.pop(ctx, editableLot);
                          }
                        },
                  icon: isValidating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check, size: 16),
                  label: Text(isValidating ? 'Checking...' : 'Confirm & Approve'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F5132),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        },
      );

      if (assignedLot == null) return; // User cancelled approval
      final serializedLot = List.generate(
        assignedLot.length,
        (i) => assignedLot[i].toJson(i),
      );

      // 1. Update request status ('approved' -> Document Verification reviews Proof of Ownership, with permanent Role Doc auto-checked)
      try {
        await supabase
            .from('requests')
            .update({
              'status': 'approved',
              'marking': existingMarking,
              'animal_count': assignedLot.length,
              'animals_in_lot': serializedLot,
            })
            .eq('id', request['id']);
      } catch (colErr) {
        debugPrint('Retrying approve without animals_in_lot fallback: $colErr');
        await supabase
            .from('requests')
            .update({
              'status': 'approved',
              'marking': existingMarking,
              'animal_count': assignedLot.length,
            })
            .eq('id', request['id']);
      }

      AuditLogService.instance.log(
        action: 'request_approved',
        module: 'Receiving',
        targetId: request['id']?.toString(),
        targetRef: (request['reference_no'] ?? 'REQ-${request['id']}').toString(),
        details: {
          'customer': request['customer_name'] ?? '',
          'marking': existingMarking,
        },
      );

      // 2. Format the preferred date for the notification message
      String dateStr = 'your requested date';
      if (request['preferred_date'] != null) {
        try {
          final date = DateTime.parse(request['preferred_date']);
          dateStr = DateFormat('MMMM d, yyyy').format(date);
        } catch (_) {
          dateStr = request['preferred_date'].toString();
        }
      }

      // 3. Send notification to customer safely
      await NotificationService.sendNotificationSafely(
        supabase,
        userId: request['user_id'],
        title: 'Approved Request',
        message:
            'Your slaughter request has been approved for $dateStr to bring your animals',
        type: 'request_approved',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Request approved — routed to Document Verification'),
              ],
            ),
            backgroundColor: const Color(0xFF38A169),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );
      }

      _loadRequests();
    } catch (e) {
      debugPrint('Error approving request: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error approving request: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ════════════════════════════════════════════
  //  REJECT REQUEST
  // ════════════════════════════════════════════
  Future<void> _rejectRequest(Map<String, dynamic> request) async {
    // Show confirmation dialog
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => _RejectDialog(),
    );

    if (reason == null) return; // User cancelled

    try {
      // 1. Update request status
      await supabase
          .from('requests')
          .update({'status': 'rejected'})
          .eq('id', request['id']);

      AuditLogService.instance.log(
        action: 'request_rejected',
        module: 'Receiving',
        targetId: request['id']?.toString(),
        targetRef: (request['reference_no'] ?? 'REQ-${request['id']}').toString(),
        details: {
          'customer': request['customer_name'] ?? '',
        },
      );

      // 2. Send notification to customer safely
      await NotificationService.sendNotificationSafely(
        supabase,
        userId: request['user_id'],
        title: 'Request Rejected',
        message: reason.isNotEmpty
            ? reason
            : 'Request denied — fully booked. Please select another date.',
        type: 'request_rejected',
        data: {
          'request_id': request['id'],
          'reference_no': _buildRefNo(request),
          'reason': reason.isNotEmpty
              ? reason
              : 'Request denied — fully booked. Please select another date.',
          'preferred_date': request['preferred_date'],
          'livestock_type': request['livestock_type'],
          'animal_count': request['animal_count'],
        },
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Request rejected — notification sent to customer'),
              ],
            ),
            backgroundColor: const Color(0xFFE53E3E),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );
      }

      _loadRequests();
    } catch (e) {
      debugPrint('Error rejecting request: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error rejecting request: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ════════════════════════════════════════════
  //  BUILD
  // ════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // ─── CONTENT ───
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accentEmeraldSoft,
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadRequests,
                    color: AppColors.accentEmeraldSoft,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: AdminResponsive.pagePadding(context),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSearchAndActions(),
                          const SizedBox(height: 24),
                          _buildApprovedSection(),
                          const SizedBox(height: 32),
                          _buildNewRequestsSection(),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════
  //  SEARCH + NEW ENTRY BUTTON
  // ════════════════════════════════════════════
  Widget _buildSearchAndActions() {
    Widget buildSearchField() => SizedBox(
          height: 38,
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 13),
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search by reference or customer...',
              hintStyle: const TextStyle(color: Color(0xFFA0AEC0), fontSize: 13),
              prefixIcon: const Icon(Icons.search, color: Color(0xFFA0AEC0), size: 18),
              prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 38),
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.surfaceBorderInput),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.surfaceBorderInput),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFF2D6A4F), width: 1.5),
              ),
            ),
          ),
        );

    final newEntryBtn = ElevatedButton.icon(
      onPressed: () => _showNewReceivingEntryDialog(),
      icon: const Icon(Icons.add, size: 18),
      label: const Text('New Receiving Entry'),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF1A202C),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        elevation: 0,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 560) {
          return Row(
            children: [
              SizedBox(width: 260, child: buildSearchField()),
              const Spacer(),
              newEntryBtn,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            buildSearchField(),
            const SizedBox(height: 10),
            newEntryBtn,
          ],
        );
      },
    );
  }

  // ════════════════════════════════════════════
  //  APPROVED REQUESTS SECTION
  // ════════════════════════════════════════════
  Widget _buildApprovedSection() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Approve Request',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Animals received for inspection with ante-mortem examination results',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Table
          _approvedRequests.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.inbox_outlined, size: 40, color: Colors.grey.shade300),
                        const SizedBox(height: 8),
                        Text(
                          'No approved requests yet',
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final availableWidth = constraints.maxWidth;
                    final tableWidth = math.max(1000.0, availableWidth);
                    final colSpacing = (availableWidth > 1400)
                        ? 46.0
                        : (availableWidth > 1100 ? 32.0 : 20.0);

                    return Scrollbar(
                      controller: _approvedScrollController,
                      thumbVisibility: true,
                      trackVisibility: true,
                      child: SingleChildScrollView(
                        controller: _approvedScrollController,
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: tableWidth),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16.0),
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(AppColors.tableHeaderBg),
                              headingTextStyle: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkSecondary,
                                fontSize: 13,
                              ),
                              dataTextStyle: TextStyle(
                                color: AppColors.inkPrimary,
                                fontSize: 13,
                              ),
                              columnSpacing: colSpacing,
                              horizontalMargin: 24,
                              columns: const [
                                DataColumn(label: Text('Reference #')),
                                DataColumn(label: Text('Location / Market')),
                                DataColumn(label: Text('Customer')),
                                DataColumn(label: Text('Livestock')),
                                DataColumn(label: Text('Type')),
                                DataColumn(label: Text('Marking')),
                                DataColumn(label: Text('Date')),
                                DataColumn(label: Text('Actions')),
                              ],
                              rows: _approvedRequests.map((req) {
                                final refNo = _buildRefNo(req);
                                final isMarketReq = req['request_type'] == 'market';
                                final mName = (req['market_name'] ?? '').toString().trim();
                                final mStall = (req['market_stall_number'] ?? '').toString().trim();
                                final cityBrgy = '${req['municipality'] ?? ''}/ ${req['barangay'] ?? ''}'.trim();
                                final locDisplay = isMarketReq && (mName.isNotEmpty || mStall.isNotEmpty)
                                    ? '${mName.isNotEmpty ? mName : 'Public Market'}${mStall.isNotEmpty ? ' (Stall: $mStall)' : ''}'
                                    : cityBrgy;
                                return DataRow(cells: [
                                  DataCell(Text(refNo, style: const TextStyle(fontWeight: FontWeight.w600))),
                                  DataCell(Text(locDisplay)),
                                  DataCell(
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(req['customer_name'] ?? ''),
                                        _buildSpecialInstructionBadge(
                                          context,
                                          req['special_instruction']?.toString(),
                                          customerName: req['customer_name']?.toString(),
                                          refNo: refNo,
                                        ),
                                      ],
                                    ),
                                  ),
                                  DataCell(Text(
                                    '${req['animal_count'] ?? 0} head(s)\n${req['livestock_type'] ?? ''}',
                                  )),
                                  DataCell(_buildTypeBadge(req['request_type'])),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEBF8FF),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: const Color(0xFFBEE3F8)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.lock, size: 10, color: Color(0xFF2B6CB0)),
                                          const SizedBox(width: 4),
                                          Text(
                                            (req['customer_marking'] ?? req['marking'] ?? '—').toString(),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF2B6CB0)),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(_formatDate(req['preferred_date']))),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        OutlinedButton(
                                          onPressed: () => _showUpdateApprovedRequestDialog(req),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                            side: BorderSide(color: AppColors.surfaceBorderInput),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            foregroundColor: AppColors.inkPrimary,
                                            textStyle: const TextStyle(fontSize: 12),
                                          ),
                                          child: const Text('Update'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ]);
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  Future<void> _showUpdateApprovedRequestDialog(Map<String, dynamic> req) async {
    final refNo = _buildRefNo(req);
    final isMarketReq = req['request_type'] == 'market';
    final nameCtrl = TextEditingController(text: (req['customer_name'] ?? '').toString());
    final editFallbackOrigin = [
      req['barangay']?.toString().trim() ?? '',
      req['municipality']?.toString().trim() ?? '',
    ].where((s) => s.isNotEmpty).join(', ');
    List<AnimalLotItem> editLotItems = AnimalLotItem.parseList(
      req['animals_in_lot'],
      fallbackCount: (req['animal_count'] as num?)?.toInt() ?? 1,
      fallbackOrigin: editFallbackOrigin.isNotEmpty ? editFallbackOrigin : 'Tabaco City',
    );
    final markingCtrl = TextEditingController(
      text: (req['customer_marking'] ?? req['marking'] ?? '').toString(),
    );
    final marketNameCtrl = TextEditingController(text: (req['market_name'] ?? '').toString());
    final marketStallCtrl = TextEditingController(text: (req['market_stall_number'] ?? '').toString());
    final dateCtrl = TextEditingController(
      text: (req['preferred_date'] ?? DateFormat('yyyy-MM-dd').format(DateTime.now())).toString(),
    );
    final noteCtrl = TextEditingController(text: (req['special_instruction'] ?? '').toString());

    const livestockOptions = ['Pig/Hog', 'Cattle/Cow', 'Carabao', 'Goat', 'Poultry'];
    String selectedLivestock = (req['livestock_type'] ?? 'Pig/Hog').toString();
    if (!livestockOptions.contains(selectedLivestock)) {
      selectedLivestock = livestockOptions.first;
    }

    Map<String, String> activeEarTags = await EarTagRegistryService.fetchActiveEarTags(
      supabase,
      excludeRequestId: req['id'],
    );
    bool showEarTagErrors = false;
    bool isSavingUpdate = false;
    String? earTagErrorBanner;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Icon(Icons.edit_note, color: AppColors.accentEmeraldSoft),
              const SizedBox(width: 8),
              Text(
                'Update Approved Request ($refNo)',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [WordsCapitalizationFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Customer Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedLivestock,
                    decoration: const InputDecoration(
                      labelText: 'Livestock Type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: livestockOptions
                        .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedLivestock = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: markingCtrl,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: const [UpperCaseTextFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Marking Tag',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (earTagErrorBanner != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg(const Color(0xFFFEF2F2), const Color(0xFFEF4444)),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        earTagErrorBanner!,
                        style: TextStyle(fontSize: 12, color: AppColors.badgeFg(const Color(0xFF991B1B), const Color(0xFFFCA5A5)), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  AnimalsInLotEditor(
                    items: editLotItems,
                    defaultOrigin: editFallbackOrigin.isNotEmpty ? editFallbackOrigin : 'Tabaco City',
                    activeEarTags: activeEarTags,
                    requireEarTag: true,
                    showValidationErrors: showEarTagErrors,
                    onChanged: (updated) => setDialogState(() {
                      editLotItems = updated;
                      earTagErrorBanner = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  if (isMarketReq) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: marketNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [WordsCapitalizationFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Market Name',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: marketStallCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [WordsCapitalizationFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Stall Number',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: dateCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Preferred Date (YYYY-MM-DD)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [SentencesCapitalizationFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Special Instructions',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSavingUpdate ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSavingUpdate
                  ? null
                  : () async {
                      setDialogState(() {
                        isSavingUpdate = true;
                        showEarTagErrors = true;
                        earTagErrorBanner = null;
                      });
                      final freshActive = await EarTagRegistryService.fetchActiveEarTags(
                        supabase,
                        excludeRequestId: req['id'],
                      );
                      final tagErrors = EarTagRegistryService.validateLot(
                        editLotItems,
                        freshActive,
                        requireEarTag: true,
                      );
                      if (tagErrors.isNotEmpty) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            activeEarTags = freshActive;
                            isSavingUpdate = false;
                            earTagErrorBanner =
                                'Please fix Ear-Tag error(s): ${tagErrors.values.first}';
                          });
                        }
                        return;
                      }
                      final newCount = editLotItems.length;
                      final newMarking = markingCtrl.text.trim().toUpperCase();
                      final serializedLot = List.generate(
                        editLotItems.length,
                        (i) => editLotItems[i].toJson(i),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                try {
                  final payload = <String, dynamic>{
                    'customer_name': nameCtrl.text.trim(),
                    'livestock_type': selectedLivestock,
                    'animal_count': newCount,
                    'animals_in_lot': serializedLot,
                    'marking': newMarking,
                    if (isMarketReq) 'market_name': marketNameCtrl.text.trim(),
                    if (isMarketReq) 'market_stall_number': marketStallCtrl.text.trim(),
                    'preferred_date': dateCtrl.text.trim(),
                    'special_instruction': noteCtrl.text.trim().isEmpty
                        ? null
                        : noteCtrl.text.trim(),
                  };
                  try {
                    await supabase.from('requests').update(payload).eq('id', req['id']);
                  } catch (_) {
                    payload.remove('animals_in_lot');
                    await supabase.from('requests').update(payload).eq('id', req['id']);
                  }

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Updated request $refNo successfully.'),
                        backgroundColor: const Color(0xFF2D6A4F),
                      ),
                    );
                  }
                  await _loadRequests();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to update request: $e'),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D6A4F),
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════
  //  NEW REQUESTS SECTION (BARANGAY / MARKET TABS)
  // ════════════════════════════════════════════
  Widget _buildNewRequestsSection() {
    final searchQuery = _searchController.text.toLowerCase();

    List<Map<String, dynamic>> currentList = _pendingTabIndex == 0
        ? _pendingBarangay
        : (_pendingTabIndex == 1 ? _pendingMarket : _cancelledRequests);

    // Apply search filter
    if (searchQuery.isNotEmpty) {
      currentList = currentList.where((r) {
        final name = (r['customer_name'] ?? '').toString().toLowerCase();
        final refNo = _buildRefNo(r).toLowerCase();
        final cancelReason = (r['cancellation_reason'] ?? '').toString().toLowerCase();
        return name.contains(searchQuery) ||
            refNo.contains(searchQuery) ||
            cancelReason.contains(searchQuery);
      }).toList();
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tabs
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildTab('Barangay New (${_pendingBarangay.length})', 0),
                _buildTab('Market New (${_pendingMarket.length})', 1),
                _buildTab('Cancelled (${_cancelledRequests.length})', 2),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _pendingTabIndex == 0
                      ? 'Barangay New Requests'
                      : (_pendingTabIndex == 1
                          ? 'Market New Requests'
                          : 'Cancelled Slaughter Requests'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _pendingTabIndex == 0
                      ? 'Verify information and assign tags to approve requests from barangay'
                      : (_pendingTabIndex == 1
                          ? 'Verify information and assign tags to approve requests from market'
                          : 'Customer-cancelled slaughter schedules with their submitted cancellation reasons'),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Table
          currentList.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          _pendingTabIndex == 2 ? Icons.cancel_outlined : Icons.inbox_outlined,
                          size: 40,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _pendingTabIndex == 2
                              ? 'No cancelled requests recorded'
                              : 'No pending requests',
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : (_pendingTabIndex == 2
                  ? _buildCancelledRequestsTable(currentList)
                  : LayoutBuilder(
                  builder: (context, constraints) {
                    final availableWidth = constraints.maxWidth;
                    final tableWidth = math.max(1100.0, availableWidth);
                    final colSpacing = (availableWidth > 1400)
                        ? 32.0
                        : (availableWidth > 1100 ? 24.0 : 16.0);

                    return Scrollbar(
                      controller: _pendingScrollController,
                      thumbVisibility: true,
                      trackVisibility: true,
                      child: SingleChildScrollView(
                        controller: _pendingScrollController,
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: tableWidth),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16.0),
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(AppColors.tableHeaderBg),
                              headingTextStyle: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkSecondary,
                                fontSize: 13,
                              ),
                              dataTextStyle: TextStyle(
                                color: AppColors.inkPrimary,
                                fontSize: 13,
                              ),
                              columnSpacing: colSpacing,
                    horizontalMargin: 24,
                    columns: [
                      const DataColumn(label: Text('Reference #')),
                      const DataColumn(label: Text('Customer Name')),
                      DataColumn(label: Text(_pendingTabIndex == 0 ? 'Municipality' : 'Market Name')),
                      DataColumn(label: Text(_pendingTabIndex == 0 ? 'Barangay' : 'Stall #')),
                      const DataColumn(label: Text('Livestock')),
                      const DataColumn(label: Text('Marking')),
                      const DataColumn(label: Text('Schedule Date')),
                      const DataColumn(label: Text('Document')),
                      const DataColumn(label: Text('Status')),
                      const DataColumn(label: Text('Action')),
                    ],
                    rows: currentList.map((req) {
                      final refNo = _buildRefNo(req);
                      final cName = (req['customer_name'] ?? '').toString();
                      final rawMark = (req['marking'] ?? req['customer_marking'] ?? '').toString();
                      final uId = req['user_id']?.toString();
                      final matchedDealer = RegularDealersService.instance.findAuthoritativeDealer(
                        userId: uId,
                        customerName: cName,
                        marking: rawMark,
                      );
                      final mMark = (matchedDealer != null && matchedDealer.markings.trim().isNotEmpty)
                          ? matchedDealer.markings.trim()
                          : rawMark;
                      final hasLockedMarking =
                          matchedDealer != null && matchedDealer.markings.trim().isNotEmpty;
                      return DataRow(cells: [
                        DataCell(Text(refNo, style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              _buildSpecialInstructionBadge(
                                context,
                                req['special_instruction']?.toString(),
                                customerName: cName,
                                refNo: refNo,
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            _pendingTabIndex == 0
                                ? (req['municipality'] ?? '—').toString()
                                : ((req['market_name'] ?? '').toString().trim().isNotEmpty
                                    ? req['market_name'].toString()
                                    : (req['municipality'] ?? '—').toString()),
                          ),
                        ),
                        DataCell(
                          Text(
                            _pendingTabIndex == 0
                                ? (req['barangay'] ?? '—').toString()
                                : ((req['market_stall_number'] ?? '').toString().trim().isNotEmpty
                                    ? req['market_stall_number'].toString()
                                    : (req['barangay'] ?? '—').toString()),
                          ),
                        ),
                        DataCell(Text(
                          '${req['animal_count'] ?? 0} head(s)\n${req['livestock_type'] ?? ''}',
                        )),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: hasLockedMarking ? const Color(0xFFE8F5E9) : AppColors.badgeBg(const Color(0xFFFFFBEB), const Color(0xFFF59E0B)),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: hasLockedMarking ? const Color(0xFFA5D6A7) : AppColors.badgeBorder(const Color(0xFFF59E0B))),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  hasLockedMarking ? Icons.lock : Icons.edit_note,
                                  size: 11,
                                  color: hasLockedMarking ? const Color(0xFF2E7D32) : AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  mMark.isNotEmpty ? mMark : '—',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: hasLockedMarking ? const Color(0xFF2E7D32) : AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_formatDate(req['preferred_date'])),
                              if (req['rescheduled_date'] != null)
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: AppColors.badgeBorder(const Color(0xFFF59E0B))),
                                  ),
                                  child: Text('Rescheduled',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D)),
                                          fontWeight: FontWeight.bold)),
                                ),
                            ],
                          ),
                        ),
                        DataCell(_buildDocumentBadges(req)),
                        DataCell(_buildStatusBadge('Pending')),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildActionButton(
                                label: 'Reject',
                                color: const Color(0xFFE53E3E),
                                bgColor: const Color(0xFFFFF5F5),
                                onTap: () => _rejectRequest(req),
                              ),
                              const SizedBox(width: 6),
                              _buildActionButton(
                                label: 'Approve',
                                color: Colors.white,
                                bgColor: const Color(0xFF38A169),
                                onTap: () => _approveRequest(req),
                              ),
                            ],
                          ),
                        ),
                      ]);
                    }).toList(),
                  ),
                ),
              ),
            ),
          );
        },
      )),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildCancelledRequestsTable(List<Map<String, dynamic>> cancelledList) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final tableWidth = math.max(1040.0, availableWidth);
        final colSpacing = (availableWidth > 1400)
            ? 28.0
            : (availableWidth > 1100 ? 20.0 : 14.0);

        return Scrollbar(
          controller: _pendingScrollController,
          thumbVisibility: true,
          trackVisibility: true,
          child: SingleChildScrollView(
            controller: _pendingScrollController,
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: tableWidth),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(AppColors.tableHeaderBg),
                  headingTextStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkSecondary,
                    fontSize: 13,
                  ),
                  dataTextStyle: TextStyle(
                    color: AppColors.inkPrimary,
                    fontSize: 13,
                  ),
                  dataRowMinHeight: 54,
                  dataRowMaxHeight: 84,
                  columnSpacing: colSpacing,
                  horizontalMargin: 24,
                  columns: const [
                    DataColumn(label: Text('Reference #')),
                    DataColumn(label: Text('Customer Name')),
                    DataColumn(label: Text('Type')),
                    DataColumn(label: Text('Livestock')),
                    DataColumn(label: Text('Scheduled Date')),
                    DataColumn(label: Text('Cancelled On')),
                    DataColumn(label: Text('Cancellation Reason')),
                  ],
                  rows: cancelledList.map((req) {
                    final refNo = _buildRefNo(req);
                    final cName = (req['customer_name'] ?? 'Customer').toString();
                    final rType = (req['request_type'] ?? 'barangay').toString().toLowerCase();
                    final livestock = (req['livestock_type'] ?? '—').toString();
                    final heads = (req['animal_count'] ?? req['quantity'] ?? 1).toString();
                    final schedRaw = (req['preferred_date'] ?? '').toString().trim();
                    final schedLabel = schedRaw.isNotEmpty ? schedRaw : '—';
                    final cancelledRaw = (req['cancelled_at'] ?? req['updated_at'] ?? req['created_at'] ?? '').toString();
                    final cancelledDt = DateTime.tryParse(cancelledRaw)?.toLocal();
                    final cancelledLabel = cancelledDt != null
                        ? DateFormat('MMM d, yyyy • h:mm a').format(cancelledDt)
                        : '—';
                    final rawReason = (req['cancellation_reason'] ?? '').toString().trim();
                    final reasonText = rawReason.isNotEmpty
                        ? rawReason
                        : 'No cancellation reason provided';

                    return DataRow(cells: [
                      DataCell(Text(refNo, style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text(cName, style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(_buildTypeBadge(rType)),
                      DataCell(Text('$livestock ($heads hd)')),
                      DataCell(Text(schedLabel)),
                      DataCell(Text(cancelledLabel, style: const TextStyle(fontSize: 12))),
                      DataCell(
                        InkWell(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                title: Row(
                                  children: [
                                    const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 22),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Cancellation Details — $refNo',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                                content: SizedBox(
                                  width: AdminResponsive.dialogWidth(context, 440),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Customer: $cName (${rType == 'market' ? 'Market' : 'Barangay'})',
                                          style: const TextStyle(fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 4),
                                      Text('Livestock: $livestock ($heads heads) • Scheduled: $schedLabel',
                                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                                      const SizedBox(height: 4),
                                      Text('Cancelled on: $cancelledLabel',
                                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                                      const SizedBox(height: 12),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF2F2),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFFCA5A5)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Customer Cancellation Reason:',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF991B1B),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              reasonText,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                color: Color(0xFF7F1D1D),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                actions: [
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2D6A4F),
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Close'),
                                  ),
                                ],
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 320),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFCA5A5)),
                            ),
                            child: Text(
                              reasonText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF991B1B),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ]);
                  }).toList(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ════════════════════════════════════════════
  //  HELPER WIDGETS
  // ════════════════════════════════════════════

  Widget _buildSpecialInstructionBadge(BuildContext context, String? instruction, {String? customerName, String? refNo}) {
    if (instruction == null || instruction.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final text = instruction.trim();

    return Tooltip(
      message: 'Customer Special Note: $text\n(Click to view details)',
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(6),
      ),
      child: InkWell(
        onTap: () => _showSpecialInstructionDialog(context, text, customerName: customerName, refNo: refNo),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(
            color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.assignment_outlined, size: 12, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
              SizedBox(width: 4),
              Text(
                'Special Note',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSpecialInstructionDialog(BuildContext context, String text, {String? customerName, String? refNo}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.assignment_outlined, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)), size: 20),
            ),
            const SizedBox(width: 10),
            const Text('Customer Special Instructions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (refNo != null || customerName != null) ...[
              Row(
                children: [
                  if (refNo != null)
                    Text(refNo, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentEmeraldSoft)),
                  if (refNo != null && customerName != null)
                    const Text(' • ', style: TextStyle(color: Colors.grey)),
                  if (customerName != null)
                    Text(customerName, style: TextStyle(fontSize: 13, color: AppColors.inkSecondary, fontWeight: FontWeight.w500)),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.badgeBg(const Color(0xFFFFFBEB), const Color(0xFFF59E0B)),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.badgeBorder(const Color(0xFFF59E0B))),
              ),
              child: Text(
                text
                    .replaceAll(RegExp(r'\[WALK_IN\]\s*'), '')
                    .replaceAll(RegExp(r'\[PHONE:[^\]]+\]\s*\|?\s*'), '')
                    .trim(),
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF78350F), height: 1.4),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2D6A4F),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String label, int index) {
    final isActive = _pendingTabIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _userManuallySelectedTab = true;
          _pendingTabIndex = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppColors.tableHeaderBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? AppColors.surfaceBorderInput : AppColors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive ? AppColors.inkPrimary : const Color(0xFF718096),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeBadge(String? type) {
    final isBarangay = type == 'barangay';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isBarangay
            ? const Color(0xFFE6FFFA)
            : const Color(0xFFEBF4FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isBarangay ? 'Barangay' : 'Market',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isBarangay
              ? const Color(0xFF234E52)
              : const Color(0xFF2B6CB0),
        ),
      ),
    );
  }


  Widget _buildStatusBadge(String status) {
    Color bgColor;
    Color textColor;
    switch (status.toLowerCase()) {
      case 'approved':
        bgColor = const Color(0xFFC6F6D5);
        textColor = const Color(0xFF22543D);
        break;
      case 'rejected':
        bgColor = const Color(0xFFFED7D7);
        textColor = const Color(0xFF822727);
        break;
      default:
        bgColor = const Color(0xFFFEFCBF);
        textColor = const Color(0xFF744210);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildDocumentBadges(Map<String, dynamic> req) {
    final List<Widget> badges = [];

    if (req['barangay_certificate'] != null) {
      badges.add(_docBadge('Barangay Cert'));
    }
    if (req['business_permit'] != null) {
      badges.add(_docBadge('Business Permit'));
    }
    if (req['proof_of_ownership'] != null) {
      badges.add(_docBadge('Proof of Ownership'));
    }
    if (req['vet_certificate'] != null) {
      badges.add(_docBadge('Vet Certificate'));
    }

    if (badges.isEmpty) {
      return const Text('—', style: TextStyle(color: Color(0xFFA0AEC0)));
    }

    return Wrap(spacing: 4, runSpacing: 4, children: badges);
  }

  Widget _docBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.tableHeaderBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.surfaceBorderInput),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, color: AppColors.inkSecondary),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  // ════════════════════════════════════════════
  //  DATA HELPERS
  // ════════════════════════════════════════════
  String _buildRefNo(Map<String, dynamic> req) {
    final id = req['id'];
    final year = DateTime.now().year;
    return 'MI-$year-${id.toString().padLeft(3, '0')}';
  }

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return '—';
    try {
      final date = DateTime.parse(dateVal.toString());
      return DateFormat('dd/MM/yyyy').format(date);
    } catch (_) {
      return dateVal.toString();
    }
  }

  // ════════════════════════════════════════════
  //  NEW RECEIVING ENTRY DIALOG
  // ════════════════════════════════════════════
  void _showNewReceivingEntryDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _NewReceivingEntryDialog(
        supabase: supabase,
        onSaved: _loadRequests,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  NEW RECEIVING ENTRY DIALOG
// ═══════════════════════════════════════════════════════════
class _CustomerLookupItem {
  final String name;
  final String markings;
  final String category; // 'market' or 'barangay'
  final String? phone;
  final String? municipality;
  final String? barangay;
  final String? stallNumber;
  final String? storeName;
  final String? usualAnimalType;
  final bool isRegularDealer;
  final String? userId;

  _CustomerLookupItem({
    required this.name,
    required this.markings,
    required this.category,
    this.phone,
    this.municipality,
    this.barangay,
    this.stallNumber,
    this.storeName,
    this.usualAnimalType,
    this.isRegularDealer = false,
    this.userId,
  });
}

class _NewReceivingEntryDialog extends StatefulWidget {
  final dynamic supabase;
  final VoidCallback onSaved;
  const _NewReceivingEntryDialog({required this.supabase, required this.onSaved});

  @override
  State<_NewReceivingEntryDialog> createState() => _NewReceivingEntryDialogState();
}

const List<Map<String, String>> _albayMunicipalities = [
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

const List<String> _tabacoBarangays = [
  "Agnas", "Bacolod", "Bangkilingan", "Bantayan", "Baranghawon", "Basagan", "Basud (Pob.)",
  "Bogñabong", "Bombon (Pob.)", "Bonot", "San Isidro", "Buang", "Buhian", "Cabagñan",
  "Cobo", "Comon", "Cormidal", "Divino Rostro (Pob.)", "Fatima", "Guinobat", "Hacienda",
  "Magapo", "Mariroc", "Matagbac", "Oras", "Oson", "Panal", "Pawa", "Pinagbobong",
  "Quinale Cabasan (Pob.)", "Quinastillojan", "Rawis", "Sagurong", "Salvacion",
  "San Antonio", "San Carlos", "San Juan (Pob.)", "San Lorenzo", "San Ramon",
  "San Roque", "San Vicente", "Santo Cristo (Pob.)", "Sua-Igot", "Tabiguian",
  "Tagas", "Tayhi (Pob.)", "Visita"
];

class _NewReceivingEntryDialogState extends State<_NewReceivingEntryDialog> {
  bool _isBarangay = true;
  bool _isSaving = false;

  final _customerNameCtrl = TextEditingController();
  final _contactNumberCtrl = TextEditingController();
  final _animalCountCtrl = TextEditingController();
  List<AnimalLotItem> _walkInLot = [
    AnimalLotItem(headNo: 1, origin: 'Tabaco City'),
  ];
  final _markingCtrl = TextEditingController();
  final _marketNameCtrl = TextEditingController();
  final _marketStallCtrl = TextEditingController();

  final FocusNode _customerNameFocus = FocusNode();
  final FocusNode _animalCountFocus = FocusNode();

  // PSGC API address state (instant Albay defaults)
  List _municipalities = List.from(_albayMunicipalities);
  List _barangays = [];
  final String _selectedProvince = 'Albay';
  final String _selectedProvinceCode = '050500000';
  String? _selectedMunicipality;
  String? _selectedMunicipalityCode;
  String? _selectedBarangay;
  bool _isLoadingBarangays = false;

  String? _selectedAnimalType;
  final List<String> _animalTypes = ['Cattle', 'Carabao', 'Hog', 'Goat', 'Sheep'];

  String _currentOriginLabel() {
    final brgy = _selectedBarangay?.trim() ?? '';
    final mun = _selectedMunicipality?.trim() ?? '';
    if (brgy.isNotEmpty && mun.isNotEmpty) return '$brgy, $mun';
    if (mun.isNotEmpty) return mun;
    return 'Tabaco City';
  }

  void _syncOriginToUneditedHeads() {
    final nextOrigin = _currentOriginLabel();
    for (final head in _walkInLot) {
      if (!head.isOriginCustom || head.origin.trim().isEmpty) {
        head.origin = nextOrigin;
        head.isOriginCustom = false;
      }
    }
  }

  List<_CustomerLookupItem> _lookupDirectory = [];
  _CustomerLookupItem? _selectedCustomer;
  Map<String, String> _activeEarTags = {};
  bool _showEarTagValidationErrors = false;
  bool _isMarkingLocked = false;
  bool _isSeparateFacility = false;
  String _selectedEmergencyCause = 'Heat Stroke';
  final List<String> _emergencyCauses = const [
    'Heat Stroke',
    'Transit Stress',
    'Accidental / Transit Injury',
    'Other Non-Infectious Cause',
  ];

  @override
  void initState() {
    super.initState();
    _loadMunicipalities(_selectedProvinceCode);
    _loadRegisteredCustomers();
    _loadActiveEarTags();
  }

  Future<void> _loadActiveEarTags() async {
    final active = await EarTagRegistryService.fetchActiveEarTags(widget.supabase);
    if (mounted) {
      setState(() => _activeEarTags = active);
    }
  }

  Future<void> _loadRegisteredCustomers() async {
    try {
      final dealersService = RegularDealersService.instance;
      await dealersService.reload();
      final allDealers = dealersService.allDealers;

      // 1. Fetch recent requests to extract past phone, address, and animal types
      final Map<String, Map<String, dynamic>> historyByName = {};
      try {
        final reqsRes = await widget.supabase
            .from('requests')
            .select('customer_name, contact_number, livestock_type, municipality, barangay, market_stall_number, market_name, marking, customer_marking, request_type, user_id')
            .order('created_at', ascending: false)
            .limit(250);

        if (reqsRes is List) {
          for (final r in reqsRes) {
            final rawName = (r['customer_name'] ?? '').toString().trim().toUpperCase();
            if (rawName.isEmpty) continue;
            if (!historyByName.containsKey(rawName)) {
              historyByName[rawName] = Map<String, dynamic>.from(r);
            }
          }
        }
      } catch (err) {
        debugPrint('Notice loading request history: $err');
      }

      // 2. Fetch profiles
      final Map<String, Map<String, dynamic>> profilesByName = {};
      try {
        final res = await widget.supabase
            .from('profiles')
            .select('id, display_name, phone_number, address');
        if (res is List) {
          for (final p in res) {
            final dName = (p['display_name'] ?? '').toString().trim().toUpperCase();
            if (dName.isNotEmpty) {
              profilesByName[dName] = Map<String, dynamic>.from(p);
            }
          }
        }
      } catch (e) {
        debugPrint('Notice loading profiles: $e');
      }

      final List<_CustomerLookupItem> directory = [];
      final Set<String> processedNames = {};

      // A. Populate from registered Regular Dealers (all Market & Barangay dealers)
      for (final dealer in allDealers) {
        final upper = dealer.name.trim().toUpperCase();
        processedNames.add(upper);

        final hist = historyByName[upper];
        final prof = profilesByName[upper];

        final phone = dealer.phone ??
            hist?['contact_number']?.toString() ??
            prof?['phone_number']?.toString();

        final usualAnimal = hist?['livestock_type']?.toString();
        final mun = hist?['municipality']?.toString();
        final brgy = hist?['barangay']?.toString();
        final stall = hist?['market_stall_number']?.toString();
        final store = hist?['market_name']?.toString();
        final uid = dealer.userId ?? hist?['user_id']?.toString() ?? prof?['id']?.toString();

        directory.add(_CustomerLookupItem(
          name: dealer.name,
          markings: dealer.markings,
          category: dealer.category,
          phone: phone,
          municipality: mun,
          barangay: brgy,
          stallNumber: stall,
          storeName: store,
          usualAnimalType: usualAnimal,
          isRegularDealer: true,
          userId: uid,
        ));
      }

      // B. Add returning customers from requests who aren't in the default dealers roster
      //    (skip any dealer explicitly deleted/tombstoned from Meat Dealers Directory)
      historyByName.forEach((upperName, hist) {
        if (!processedNames.contains(upperName)) {
          final rawName = hist['customer_name']?.toString() ?? upperName;
          final cat = (hist['request_type'] ?? 'barangay').toString().toLowerCase();
          final uid = hist['user_id']?.toString();
          if (dealersService.isDealerTombstoned(
            userId: uid,
            name: rawName,
            category: cat,
          )) {
            return;
          }
          processedNames.add(upperName);
          final mark = (hist['customer_marking'] ?? hist['marking'] ?? '').toString();
          final phone = hist['contact_number']?.toString();
          final mun = hist['municipality']?.toString();
          final brgy = hist['barangay']?.toString();
          final stall = hist['market_stall_number']?.toString();
          final store = hist['market_name']?.toString();
          final usualAnimal = hist['livestock_type']?.toString();

          directory.add(_CustomerLookupItem(
            name: rawName,
            markings: mark,
            category: cat,
            phone: phone,
            municipality: mun,
            barangay: brgy,
            stallNumber: stall,
            storeName: store,
            usualAnimalType: usualAnimal,
            isRegularDealer: false,
            userId: uid,
          ));
        }
      });

      if (mounted) {
        setState(() {
          _lookupDirectory = directory;
        });
      }
    } catch (e) {
      debugPrint('Error loading customer directory: $e');
    }
  }

  void _onCustomerSelected(_CustomerLookupItem item) {
    setState(() {
      _selectedCustomer = item;
      _customerNameCtrl.text = item.name;

      if (item.markings.isNotEmpty) {
        _markingCtrl.text = item.markings;
        _isMarkingLocked = true;
      } else {
        _isMarkingLocked = false;
      }

      if (item.phone != null && item.phone!.isNotEmpty) {
        _contactNumberCtrl.text = item.phone!;
      }

      // Switch category
      final isBrgy = item.category != 'market';
      _isBarangay = isBrgy;

      if (isBrgy) {
        // Barangay customer
        if (item.municipality != null && item.municipality!.isNotEmpty) {
          _selectedMunicipality = item.municipality;
          final matchedMun = _municipalities.cast<Map>().where(
            (m) => (m['name'] ?? '').toString().toLowerCase() == item.municipality!.toLowerCase(),
          );
          if (matchedMun.isNotEmpty) {
            _selectedMunicipalityCode = matchedMun.first['code']?.toString();
          }
          _loadBarangays(_selectedMunicipalityCode ?? "050517000");
        }
        if (item.barangay != null && item.barangay!.isNotEmpty) {
          _selectedBarangay = item.barangay;
        }
        _syncOriginToUneditedHeads();
      } else {
        // Market customer
        if (item.storeName != null && item.storeName!.isNotEmpty) {
          _marketNameCtrl.text = item.storeName!;
        }
        if (item.stallNumber != null && item.stallNumber!.isNotEmpty) {
          _marketStallCtrl.text = item.stallNumber!;
        }
      }

      // Pre-select usual animal type
      if (item.usualAnimalType != null && item.usualAnimalType!.isNotEmpty) {
        final match = _animalTypes.firstWhere(
          (t) => t.toLowerCase() == item.usualAnimalType!.toLowerCase(),
          orElse: () => 'Hog',
        );
        _selectedAnimalType = match;
      } else {
        _selectedAnimalType ??= 'Hog';
      }
    });

    // Advance focus to animal count
    Future.microtask(() {
      if (mounted) _animalCountFocus.requestFocus();
    });
  }

  /// Checks whether the currently entered walk-in customer is registered in the
  /// authoritative Meat Dealers Directory (`RegularDealersService`).
  RegularDealer? get _matchedRegisteredDealer {
    final enteredName = _customerNameCtrl.text.trim();
    if (enteredName.isEmpty) return null;
    final dealersService = RegularDealersService.instance;
    final matched = dealersService.findAuthoritativeDealer(customerName: enteredName);
    if (matched != null) return matched;
    final upper = enteredName.toUpperCase();
    for (final d in dealersService.allDealers) {
      if (d.name.trim().toUpperCase() == upper) return d;
    }
    return null;
  }

  bool get _isRegisteredDealer => _matchedRegisteredDealer != null;

  /// Opens a quick registration modal that saves a new walk-in dealer directly
  /// into the Meat Dealers Directory (`public.regular_dealers`) and auto-fills
  /// their official name, permanent marking, category, and phone back into this form.
  Future<void> _showQuickRegisterDealerDialog() async {
    final dealersService = RegularDealersService.instance;
    final initialName = _customerNameCtrl.text.trim();
    final nameCtrl = TextEditingController(text: initialName);
    final suggestedMark = initialName.isNotEmpty
        ? dealersService.suggestMarkingForName(initialName)
        : '';
    final markingCtrl = TextEditingController(
      text: _markingCtrl.text.trim().isNotEmpty ? _markingCtrl.text.trim().toUpperCase() : suggestedMark,
    );
    final phoneCtrl = TextEditingController(text: _contactNumberCtrl.text.trim());
    String selectedCategory = _isBarangay ? 'barangay' : 'market';
    String? errorMsg;
    bool isSubmitting = false;

    final registered = await showDialog<RegularDealer>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Dialog(
              backgroundColor: AppColors.surfaceCard,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Container(
                width: 460,
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.badgeBg(const Color(0xFFECFDF5), const Color(0xFF10B981)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.person_add_alt_1_rounded, color: AppColors.accentEmerald, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Register Walk-In Meat Dealer',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                                ),
                                Text(
                                  'Add dealer to the official Meat Dealers Directory first',
                                  style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (errorMsg != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg(const Color(0xFFFEF2F2), const Color(0xFFEF4444)),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, size: 16, color: Color(0xFFDC2626)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  errorMsg!,
                                  style: TextStyle(fontSize: 12, color: AppColors.badgeFg(const Color(0xFF991B1B), const Color(0xFFFCA5A5)), fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Text('Dealer Full Name *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.inkSecondary)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: const [WordsCapitalizationFormatter()],
                        onChanged: (v) {
                          if (markingCtrl.text.trim().isEmpty && v.trim().isNotEmpty) {
                            markingCtrl.text = dealersService.suggestMarkingForName(v.trim());
                          }
                          if (errorMsg != null) setModalState(() => errorMsg = null);
                        },
                        decoration: InputDecoration(
                          hintText: 'e.g. Juan Dela Cruz',
                          filled: true,
                          fillColor: AppColors.surfaceAlt,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF0F5132), width: 1.5)),
                        ),
                        style: const TextStyle(fontSize: 13.5),
                      ),
                      const SizedBox(height: 14),
                      Text('Dealer Category *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.inkSecondary)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedCategory = 'barangay'),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedCategory == 'barangay' ? AppColors.badgeBg(const Color(0xFFECFDF5), const Color(0xFF10B981)) : AppColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selectedCategory == 'barangay' ? const Color(0xFF0F5132) : AppColors.surfaceBorderInput,
                                    width: selectedCategory == 'barangay' ? 1.5 : 1,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Barangay Dealer',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: selectedCategory == 'barangay' ? const Color(0xFF0F5132) : AppColors.inkSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedCategory = 'market'),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedCategory == 'market' ? AppColors.badgeBg(const Color(0xFFECFDF5), const Color(0xFF10B981)) : AppColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selectedCategory == 'market' ? const Color(0xFF0F5132) : AppColors.surfaceBorderInput,
                                    width: selectedCategory == 'market' ? 1.5 : 1,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Market Dealer',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: selectedCategory == 'market' ? const Color(0xFF0F5132) : AppColors.inkSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Permanent Marking *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.inkSecondary)),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: markingCtrl,
                                  textCapitalization: TextCapitalization.characters,
                                  inputFormatters: const [UpperCaseTextFormatter()],
                                  onChanged: (_) {
                                    if (errorMsg != null) setModalState(() => errorMsg = null);
                                  },
                                  decoration: InputDecoration(
                                    hintText: 'e.g. JDC',
                                    filled: true,
                                    fillColor: AppColors.surfaceAlt,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
                                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF0F5132), width: 1.5)),
                                  ),
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Contact / Phone No. *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.inkSecondary)),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  inputFormatters: [PhoneNumberFormatter()],
                                  onChanged: (_) {
                                    if (errorMsg != null) setModalState(() => errorMsg = null);
                                  },
                                  decoration: InputDecoration(
                                    hintText: 'e.g. 0917-123-4567',
                                    filled: true,
                                    fillColor: AppColors.surfaceAlt,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
                                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF0F5132), width: 1.5)),
                                  ),
                                  style: const TextStyle(fontSize: 13.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx, null),
                            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final cleanName = nameCtrl.text.trim();
                                    final cleanMark = markingCtrl.text.trim().toUpperCase();
                                    final cleanPhone = phoneCtrl.text.trim();
                                    if (cleanName.isEmpty) {
                                      setModalState(() => errorMsg = 'Please enter the dealer\'s full name.');
                                      return;
                                    }
                                    if (cleanMark.isEmpty) {
                                      setModalState(() => errorMsg = 'Please assign a unique permanent marking.');
                                      return;
                                    }
                                    if (cleanPhone.isEmpty) {
                                      setModalState(() => errorMsg = 'Please enter a contact / phone number for SMS updates.');
                                      return;
                                    }
                                    if (!PhoneNumberFormatter.isValidExact11(cleanPhone)) {
                                      setModalState(() => errorMsg = 'Contact number must be exactly 11 digits (e.g. 0917-123-4567).');
                                      return;
                                    }
                                    setModalState(() {
                                      isSubmitting = true;
                                      errorMsg = null;
                                    });
                                    try {
                                      final newDealer = await dealersService.addDealerManually(
                                        name: cleanName,
                                        markings: cleanMark,
                                        category: selectedCategory,
                                        phone: cleanPhone,
                                      );
                                      if (dialogCtx.mounted) {
                                        Navigator.pop(dialogCtx, newDealer);
                                      }
                                    } catch (e) {
                                      setModalState(() {
                                        isSubmitting = false;
                                        errorMsg = e.toString().replaceFirst('Exception: ', '');
                                      });
                                    }
                                  },
                            icon: isSubmitting
                                ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Icon(Icons.check_circle_outline, size: 16, color: Colors.white),
                            label: Text(
                              isSubmitting ? 'Registering...' : 'Register Dealer',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F5132),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    markingCtrl.dispose();
    phoneCtrl.dispose();

    if (registered != null && mounted) {
      await _loadRegisteredCustomers();
      final item = _CustomerLookupItem(
        name: registered.name,
        markings: registered.markings,
        category: registered.category,
        phone: registered.phone,
        municipality: _selectedMunicipality,
        barangay: _selectedBarangay,
        stallNumber: _marketStallCtrl.text.trim().isNotEmpty ? _marketStallCtrl.text.trim() : null,
        storeName: _marketNameCtrl.text.trim().isNotEmpty ? _marketNameCtrl.text.trim() : null,
        usualAnimalType: _selectedAnimalType,
        userId: registered.userId,
        isRegularDealer: true,
      );
      setState(() {
        _selectedCustomer = item;
        _customerNameCtrl.text = item.name;
        if (item.markings.isNotEmpty) {
          _markingCtrl.text = item.markings;
          _isMarkingLocked = true;
        }
        if (item.phone != null && item.phone!.isNotEmpty) {
          _contactNumberCtrl.text = item.phone!;
        }
        _isBarangay = item.category != 'market';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.verified_user, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${registered.name} registered in Meat Dealers Directory (Mark: ${registered.markings}). You can now save the request.'),
              ),
            ]),
            backgroundColor: const Color(0xFF0F5132),
          ),
        );
      }
    }
  }

  Future<void> _loadMunicipalities(String provinceCode) async {
    try {
      final response = await http.get(
        Uri.parse('https://psgc.gitlab.io/api/provinces/$provinceCode/cities-municipalities/'),
      ).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body);
        if (mounted && list is List && list.isNotEmpty) {
          setState(() {
            _municipalities = list;
          });
        }
      }
    } catch (e) {
      debugPrint('Notice: Using pre-bundled Albay municipalities: $e');
      if (mounted && _municipalities.isEmpty) {
        setState(() {
          _municipalities = List.from(_albayMunicipalities);
        });
      }
    }
  }

  Future<void> _loadBarangays(String municipalityCode) async {
    // If Tabaco City, use instant pre-bundled barangays
    if (municipalityCode == "050517000" || _selectedMunicipality == "City of Tabaco") {
      setState(() {
        _barangays = _tabacoBarangays.map((name) => {'name': name}).toList();
        _selectedBarangay = null;
        _isLoadingBarangays = false;
      });
      return;
    }

    setState(() {
      _isLoadingBarangays = true;
      _barangays = [];
      _selectedBarangay = null;
    });
    try {
      final response = await http.get(
        Uri.parse('https://psgc.gitlab.io/api/cities-municipalities/$municipalityCode/barangays/'),
      ).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body);
        if (mounted && list is List) {
          setState(() {
            _barangays = list;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading barangays: $e');
    } finally {
      if (mounted) setState(() => _isLoadingBarangays = false);
    }
  }

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _contactNumberCtrl.dispose();
    _animalCountCtrl.dispose();
    _markingCtrl.dispose();
    _marketNameCtrl.dispose();
    _marketStallCtrl.dispose();
    _customerNameFocus.dispose();
    _animalCountFocus.dispose();
    super.dispose();
  }

  Future<void> _saveRecord() async {
    if (!_isRegisteredDealer) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Walk-in dealer is not yet registered. Please register them in the Meat Dealers Directory first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_customerNameCtrl.text.trim().isEmpty ||
        _selectedAnimalType == null ||
        _walkInLot.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all required fields')),
      );
      return;
    }

    if (_isBarangay &&
        (_selectedMunicipality == null || _selectedBarangay == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select Municipality and Barangay')),
      );
      return;
    }

    if (!_isBarangay &&
        (_marketNameCtrl.text.trim().isEmpty || _marketStallCtrl.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both Market Name and Stall Number')),
      );
      return;
    }

    if (_markingCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a unique customer marking')),
      );
      return;
    }

    final enteredContact = _contactNumberCtrl.text.trim();
    if (enteredContact.isNotEmpty && !PhoneNumberFormatter.isValidExact11(enteredContact)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contact number must be exactly 11 digits (e.g. 0917-123-4567).'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_selectedCustomer?.userId == null && enteredContact.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Contact / Phone No. so walk-in updates can be sent via SMS or call'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

      setState(() {
        _isSaving = true;
        _showEarTagValidationErrors = true;
      });
    try {
      await AppSettingsService.instance.ensureAdminAuthSession();

      // Enforce exclusive, non-empty per-head Ear-Tags across all active (unreleased/undispatched) requests
      final freshActiveTags = await EarTagRegistryService.fetchActiveEarTags(widget.supabase);
      final earTagErrors = EarTagRegistryService.validateLot(
        _walkInLot,
        freshActiveTags,
        requireEarTag: true,
      );
      if (earTagErrors.isNotEmpty) {
        if (mounted) {
          setState(() {
            _activeEarTags = freshActiveTags;
            _isSaving = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ear-Tag validation failed: ${earTagErrors.values.first}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }
      final markingInput = _markingCtrl.text.trim();
      final currentEnteredName = _customerNameCtrl.text.trim().toUpperCase();
      final conflicting = await widget.supabase
          .from('requests')
          .select('id, marking, status, customer_name')
          .ilike('marking', markingInput)
          .not('status', 'in', '("completed","cancelled","rejected","released")')
          .limit(1);

      if (conflicting.isNotEmpty) {
        final existingName = (conflicting[0]['customer_name'] ?? '').toString().trim().toUpperCase();
        if (existingName.isNotEmpty && existingName != currentEnteredName) {
          setState(() => _isSaving = false);
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange),
                  SizedBox(width: 8),
                  Text('Marking In Use by Another Customer'),
                ],
              ),
              content: Text(
                "The marking '$markingInput' is already currently active for customer '$existingName'.\n\n"
                "Please assign a distinct marking tag to avoid confusing animals on the floor.",
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E855A)),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
          return;
        }
      }

      String? matchedUserId = _selectedCustomer?.userId;
      if (matchedUserId == null) {
        final enteredName = _customerNameCtrl.text.trim().toLowerCase();
        for (final cust in _lookupDirectory) {
          if (cust.name.trim().toLowerCase() == enteredName && cust.userId != null) {
            matchedUserId = cust.userId;
            break;
          }
        }
      }

      // Verify matchedUserId actually exists in public.profiles (prevents 23503 FK error
      // when selecting a deleted customer or stale regular_dealers entry)
      if (matchedUserId != null && matchedUserId.trim().isNotEmpty) {
        try {
          final existingProfile = await widget.supabase
              .from('profiles')
              .select('id')
              .eq('id', matchedUserId.trim())
              .maybeSingle();
          if (existingProfile == null) {
            matchedUserId = null;
          }
        } catch (_) {
          matchedUserId = null;
        }
      } else {
        matchedUserId = null;
      }

      final contactStr = _contactNumberCtrl.text.trim();
      final walkInLotJson = List.generate(
        _walkInLot.length,
        (i) => _walkInLot[i].toJson(i),
      );
      final basePayload = <String, dynamic>{
        'user_id': ?matchedUserId,
        'request_type': _isBarangay ? 'barangay' : 'market',
        'customer_name': _customerNameCtrl.text.trim(),
        'livestock_type': _selectedAnimalType,
        'animal_count': _walkInLot.length,
        'animals_in_lot': walkInLotJson,
        'province': _isBarangay ? _selectedProvince : null,
        'municipality': _isBarangay ? _selectedMunicipality : null,
        'barangay': _isBarangay ? _selectedBarangay : null,
        'market_stall_number': !_isBarangay ? _marketStallCtrl.text.trim() : null,
        'market_name': !_isBarangay ? _marketNameCtrl.text.trim() : null,
        'marking': _markingCtrl.text.trim(),
        'preferred_date': DateTime.now().toIso8601String().split('T')[0], // today's date
        'special_instruction': null,
        'status': _isSeparateFacility ? 'slaughter_started' : 'approved', // Separate Facility bypasses Doc Verification directly into Slaughter & Inspection
      };

      // Helper: resolve a guaranteed valid profile UUID if requests.user_id requires a non-null FK
      Future<String?> resolveValidFallbackUserId() async {
        await AppSettingsService.instance.ensureAdminAuthSession();
        final currentAdminUser = widget.supabase.auth.currentUser;
        final currentAdminUid = currentAdminUser?.id;
        if (currentAdminUid != null && currentAdminUid.isNotEmpty) {
          try {
            final adminProf = await widget.supabase
                .from('profiles')
                .select('id')
                .eq('id', currentAdminUid)
                .maybeSingle();
            if (adminProf != null) return currentAdminUid;
            // Auto-create missing profile row for the signed-in admin/staff user
            await widget.supabase.from('profiles').upsert({
              'id': currentAdminUid,
              'email': currentAdminUser?.email ?? '',
              'display_name': AppSettingsService.instance.profileName.isNotEmpty
                  ? AppSettingsService.instance.profileName
                  : 'Slaughterhouse Admin',
              'role': AppSettingsService.instance.currentRole.toLowerCase(),
            });
            return currentAdminUid;
          } catch (profErr) {
            debugPrint('Fallback admin profile check/upsert note: $profErr');
          }
        }
        // Last resort: pick any existing admin/staff profile row so FK never fails
        try {
          final anyAdmin = await widget.supabase
              .from('profiles')
              .select('id')
              .inFilter('role', ['admin', 'clerk', 'inspector'])
              .limit(1)
              .maybeSingle();
          if (anyAdmin != null && anyAdmin['id'] != null) {
            return anyAdmin['id'].toString();
          }
        } catch (_) {}
        return null;
      }

      Map<String, dynamic> insertedRow;
      try {
        insertedRow = await widget.supabase
            .from('requests')
            .insert({
              ...basePayload,
              if (contactStr.isNotEmpty) 'contact_number': contactStr,
            })
            .select()
            .single();
      } catch (err) {
        debugPrint('Direct insert error: $err. Trying with validated fallback user_id...');
        final fallbackUid = await resolveValidFallbackUserId();
        final safePayload = Map<String, dynamic>.from(basePayload);
        if (fallbackUid != null) {
          safePayload['user_id'] = safePayload['user_id'] ?? fallbackUid;
        } else {
          safePayload.remove('user_id');
        }
        try {
          insertedRow = await widget.supabase
              .from('requests')
              .insert({
                ...safePayload,
                if (contactStr.isNotEmpty) 'contact_number': contactStr,
              })
              .select()
              .single();
        } catch (_) {
          // Retry without contact_number (in case column is absent) and with validated fallbackUid
          final minimalPayload = Map<String, dynamic>.from(basePayload);
          if (fallbackUid != null) {
            minimalPayload['user_id'] = fallbackUid;
          } else {
            minimalPayload.remove('user_id');
          }
          insertedRow = await widget.supabase
              .from('requests')
              .insert(minimalPayload)
              .select()
              .single();
        }
      }

      final reqId = insertedRow['id'];
      final refNo = 'MI-${DateTime.now().year}-${reqId.toString().padLeft(3, '0')}';

      // If Separate Facility (Emergency Slaughter), create slaughter_inspection row & notify linked account
      if (_isSeparateFacility) {
        try {
          await widget.supabase.from('slaughter_inspection').insert({
            'request_id': reqId,
            'anti_mortem': 'Separate Facility',
            'process_stage': 'Separate Facility (Weighing)',
            'post_mortem': 'Pending',
            'process_notes':
                '[SEPARATE FACILITY - EMERGENCY SLAUGHTER | Cause: $_selectedEmergencyCause] Walk-in livestock arrived deceased due to non-infectious cause ($_selectedEmergencyCause). Routed to Separate Facility for immediate slaughter.',
          });
        } catch (inspErr) {
          debugPrint('Error inserting separate facility inspection row: $inspErr');
        }

        // Walk-in immediate slaughter customers wait on-site at the facility; mobile app notifications suppressed
        final staffCust = _customerNameCtrl.text.trim();
        await StaffNotificationService.sendStaffNotification(
          targetRole: 'Inspector',
          type: 'separate_facility',
          title: 'Ready for Slaughter & Inspection',
          message: '$refNo (${staffCust.isNotEmpty ? staffCust : 'Walk-In'}) routed to Separate Facility — ready for inspection.',
          requestId: (reqId as num).toInt(),
          referenceNo: refNo,
          dedupKey: 'req_${reqId}_separate_facility',
        );
      }

      // Ensure newly entered walk-in meat dealer is permanently locked in registry
      try {
        final dealersService = RegularDealersService.instance;
        await dealersService.init();
        await dealersService.assignPermanentMarking(
          name: _customerNameCtrl.text.trim(),
          markings: _markingCtrl.text.trim(),
          category: _isBarangay ? 'barangay' : 'market',
          phone: contactStr.isNotEmpty ? contactStr : null,
          userId: matchedUserId,
        );
      } catch (err) {
        debugPrint('Note on auto-locking walk-in dealer marking: $err');
      }

      // Auto-send immediate Walk-In Receiving confirmation SMS
      String? smsFeedback;
      if (contactStr.isNotEmpty) {
        final savedName = _customerNameCtrl.text.trim();
        final smsBody = WalkInSmsHelper.buildDefaultMessage(
          stage: 'receiving',
          refNo: refNo,
          customerName: savedName,
          marking: _markingCtrl.text.trim(),
          livestockType: _selectedAnimalType ?? 'Livestock',
          animalCount: _walkInLot.length,
        );
        final smsRes = await WalkInSmsService.sendSms(
          phone: contactStr,
          message: smsBody,
          stage: 'receiving',
          refNo: refNo,
          customerName: savedName,
          requestId: reqId?.toString(),
        );
        smsFeedback = smsRes.success
            ? 'SMS sent to $contactStr'
            : 'SMS notice: ${smsRes.message}';
      }

      if (mounted) {
        final savedCustomerName = _customerNameCtrl.text.trim();
        final messenger = ScaffoldMessenger.of(context);

        widget.onSaved();
        Navigator.pop(context);

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              smsFeedback != null
                  ? 'Walk-in request $refNo saved for $savedCustomerName • $smsFeedback'
                  : 'Walk-in request $refNo saved for $savedCustomerName.',
            ),
            backgroundColor: const Color(0xFF0F5132),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving record: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 560,
        padding: const EdgeInsets.all(28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──
              Text(
                'New Animal Receiving & Inspection',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
              ),
              const SizedBox(height: 4),
              const Text(
                'Enter customer and animal details for the new receiving entry.',
                style: TextStyle(fontSize: 13, color: Color(0xFF718096)),
              ),
              const SizedBox(height: 24),

              // ── Request Type Toggle ──
              Text('Request Type', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkPrimary)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _buildTypeButton('Barangay', 'For barangay customer', true)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildTypeButton('Market', 'For market customer', false)),
                ],
              ),
              const SizedBox(height: 20),

              // ── Customer Name & Contact Number ──
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Customer Name *'),
                        const SizedBox(height: 6),
                        _buildCustomerNameField(),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Contact / Phone No. *'),
                        const SizedBox(height: 6),
                        _buildTextField(
                          _contactNumberCtrl,
                          'e.g. 0917-123-4567',
                          keyboardType: TextInputType.phone,
                          inputFormatters: [PhoneNumberFormatter()],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_customerNameCtrl.text.trim().isEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: AppColors.inkSecondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Select a registered meat dealer from the directory, or register a new walk-in dealer first.',
                          style: TextStyle(fontSize: 12, color: AppColors.inkSecondary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: _showQuickRegisterDealerDialog,
                        icon: Icon(Icons.person_add_alt_1_rounded, size: 15, color: AppColors.accentEmerald),
                        label: Text(
                          'Register New Dealer',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentEmerald),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (!_isRegisteredDealer) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.badgeBg(const Color(0xFFFFFBEB), const Color(0xFFF59E0B)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 20, color: Color(0xFFD97706)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dealer Not Registered in Meat Dealers Directory',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D))),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Walk-in meat dealers must be registered in the Meat Dealers Directory first before saving a slaughter request.',
                              style: TextStyle(fontSize: 11.5, color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D))),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: _showQuickRegisterDealerDialog,
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 15, color: Colors.white),
                        label: const Text(
                          'Register Dealer',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F5132),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.badgeBg(const Color(0xFFECFDF5), const Color(0xFF10B981)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF6EE7B7)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified, size: 16, color: Color(0xFF059669)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Registered Meat Dealer: ${_matchedRegisteredDealer!.name}'
                          '${_matchedRegisteredDealer!.markings.isNotEmpty ? ' • Permanent Marking: ${_matchedRegisteredDealer!.markings}' : ''}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.accentEmerald),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // ── Animal Type ──
              _buildLabel('Animal Type'),
              const SizedBox(height: 6),
              AnimatedSelectDropdown<String?>(
                value: _selectedAnimalType,
                items: _animalTypes,
                labelBuilder: (t) => t ?? 'Select Type',
                placeholder: 'Select Type',
                isExpanded: true,
                backgroundColor: AppColors.surfaceCard,
                borderColor: AppColors.surfaceBorderInput,
                textColor: AppColors.inkPrimary,
                iconColor: AppColors.inkMuted,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onChanged: (v) => setState(() => _selectedAnimalType = v),
              ),
              const SizedBox(height: 16),

              // ── Animals in Lot (Per-Head with Ear-Tag #) ──
              AnimalsInLotEditor(
                items: _walkInLot,
                defaultOrigin: _currentOriginLabel(),
                activeEarTags: _activeEarTags,
                requireEarTag: true,
                showValidationErrors: _showEarTagValidationErrors,
                onChanged: (updated) => setState(() => _walkInLot = updated),
              ),
              const SizedBox(height: 16),

              // ── Location fields (conditional) ──
              if (_isBarangay) ...[
                ..._buildBarangayFields(),
                const SizedBox(height: 16),
              ] else ...[
                ..._buildMarketFields(),
                const SizedBox(height: 16),
              ],

              // ── Marking ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildLabel('Marking (Unique Tag) *'),
                  if (_isMarkingLocked)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F9F0),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFF2D6A4F).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, size: 14, color: AppColors.accentEmeraldSoft),
                          const SizedBox(width: 4),
                          Text(
                            'Verified Permanent Marking',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentEmeraldSoft),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => setState(() => _isMarkingLocked = false),
                            child: const Text(
                              'Unlock',
                              style: TextStyle(fontSize: 11, color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              _buildTextField(
                _markingCtrl,
                'Enter unique marking (e.g., MK, MK-1)..',
                readOnly: _isMarkingLocked,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: const [UpperCaseTextFormatter()],
              ),
              const SizedBox(height: 18),

              // ── Separate Facility (Emergency Slaughter) Toggle ──
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _isSeparateFacility ? const Color(0xFFFFF7ED) : AppColors.tableHeaderBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isSeparateFacility ? const Color(0xFFEA580C) : AppColors.surfaceBorderInput,
                    width: _isSeparateFacility ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bolt_rounded,
                          color: _isSeparateFacility ? const Color(0xFFC2410C) : AppColors.inkMuted,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Separate Facility — Emergency Slaughter',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: _isSeparateFacility ? const Color(0xFF9A3412) : AppColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'For livestock that died due to stress, heat stroke, or accidental (non-infectious) causes. Bypasses standard slaughterhouse queue for immediate slaughter.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _isSeparateFacility ? const Color(0xFFC2410C) : AppColors.inkMuted,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isSeparateFacility,
                          activeThumbColor: const Color(0xFFC2410C),
                          onChanged: (val) => setState(() => _isSeparateFacility = val),
                        ),
                      ],
                    ),
                    if (_isSeparateFacility) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Non-Infectious Cause of Death *',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF9A3412)),
                      ),
                      const SizedBox(height: 6),
                      AnimatedSelectDropdown<String>(
                        value: _selectedEmergencyCause,
                        items: _emergencyCauses,
                        labelBuilder: (c) => c,
                        isExpanded: true,
                        openUpward: true,
                        backgroundColor: AppColors.surfaceCard,
                        borderColor: AppColors.surfaceBorderInput,
                        textColor: AppColors.inkPrimary,
                        iconColor: AppColors.inkMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        onChanged: (v) => setState(() => _selectedEmergencyCause = v),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Actions ──
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!_isRegisteredDealer) ...[
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 15, color: Color(0xFFD97706)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Register dealer above to enable saving',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  OutlinedButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      side: BorderSide(color: AppColors.surfaceBorderInput),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      foregroundColor: const Color(0xFF4A5568),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: (_isSaving || !_isRegisteredDealer) ? null : _saveRecord,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1A202C),
                      disabledBackgroundColor: Colors.grey.shade300,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Save Record'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBarangayFields() {
    return [
      // Province (Fixed to Albay)
      _buildLabel('Province'),
      const SizedBox(height: 6),
      TextFormField(
        initialValue: 'Albay',
        readOnly: true,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        decoration: _dropdownDecoration().copyWith(
          prefixIcon: Icon(Icons.location_on, color: AppColors.accentEmeraldSoft, size: 18),
          suffixIcon: const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Tooltip(
              message: 'Fixed to Albay (Local facility jurisdiction)',
              child: Icon(Icons.lock_outline, size: 16, color: Colors.grey),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),

      // Municipality
      _buildLabel('City / Municipality'),
      const SizedBox(height: 6),
      AnimatedSelectDropdown<String?>(
        value: _selectedMunicipality,
        items: _municipalities.map<String>((m) => m['name'] as String).toList(),
        labelBuilder: (m) => m ?? 'Select Municipality',
        placeholder: 'Select Municipality',
        isExpanded: true,
        backgroundColor: AppColors.surfaceCard,
        borderColor: AppColors.surfaceBorderInput,
        textColor: AppColors.inkPrimary,
        iconColor: AppColors.inkMuted,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onChanged: (value) {
          if (value == null) return;
          final selected = _municipalities.firstWhere((m) => m['name'] == value);
          setState(() {
            _selectedMunicipality = value;
            _selectedMunicipalityCode = selected['code'] as String;
            _selectedBarangay = null;
            _syncOriginToUneditedHeads();
          });
          _loadBarangays(_selectedMunicipalityCode!);
        },
      ),
      const SizedBox(height: 16),

      // Barangay
      _buildLabel('Barangay'),
      const SizedBox(height: 6),
      _isLoadingBarangays
          ? SizedBox(
              height: 48,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentEmeraldSoft)),
            )
          : AnimatedSelectDropdown<String?>(
              value: _selectedBarangay,
              items: _barangays.map<String>((b) => b['name'] as String).toList(),
              labelBuilder: (b) => b ?? 'Select Barangay',
              placeholder: 'Select Barangay',
              isExpanded: true,
              enabled: _selectedMunicipality != null,
              backgroundColor: AppColors.surfaceCard,
              borderColor: AppColors.surfaceBorderInput,
              textColor: AppColors.inkPrimary,
              iconColor: AppColors.inkMuted,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onChanged: (value) {
                setState(() {
                  _selectedBarangay = value;
                  _syncOriginToUneditedHeads();
                });
              },
            ),
    ];
  }

  List<Widget> _buildMarketFields() {
    return [
      Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLabel('Market Name *'),
                const SizedBox(height: 6),
                _buildTextField(
                  _marketNameCtrl,
                  'e.g. Tabaco City Public Market',
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: const [WordsCapitalizationFormatter()],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLabel('Stall Number *'),
                const SizedBox(height: 6),
                _buildTextField(
                  _marketStallCtrl,
                  'e.g. Stall #12',
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: const [WordsCapitalizationFormatter()],
                ),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  Widget _buildTypeButton(String label, String sub, bool isBarangay) {
    final isActive = _isBarangay == isBarangay;
    return GestureDetector(
      onTap: () => setState(() => _isBarangay = isBarangay),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: isActive
              ? (isBarangay ? const Color(0xFFEBFFF5) : const Color(0xFFEBF4FF))
              : Colors.white,
          border: Border.all(
            color: isActive
                ? (isBarangay ? const Color(0xFF38A169) : const Color(0xFF3182CE))
                : AppColors.surfaceBorderInput,
            width: isActive ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: isActive
                    ? (isBarangay ? const Color(0xFF276749) : const Color(0xFF2B6CB0))
                    : const Color(0xFF718096),
              ),
            ),
            Text(
              sub,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkPrimary));
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String hint, {
    TextInputType keyboardType = TextInputType.text,
    FocusNode? focusNode,
    bool readOnly = false,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextField(
      controller: ctrl,
      focusNode: focusNode,
      readOnly: readOnly,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      style: TextStyle(
        fontSize: 13,
        fontWeight: readOnly ? FontWeight.bold : FontWeight.normal,
        color: readOnly ? const Color(0xFF2D6A4F) : AppColors.inkPrimary,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
        filled: true,
        fillColor: readOnly ? const Color(0xFFF0FFF4) : AppColors.tableHeaderBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: readOnly ? const Color(0xFF81C784) : AppColors.surfaceBorderInput)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF2D6A4F), width: 1.5)),
      ),
    );
  }

  Widget _buildCustomerNameField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            return RawAutocomplete<_CustomerLookupItem>(
              textEditingController: _customerNameCtrl,
              focusNode: _customerNameFocus,
              optionsBuilder: (TextEditingValue textEditingValue) {
                final query = textEditingValue.text.trim().toLowerCase();
                if (query.isEmpty) {
                  return _lookupDirectory.take(6);
                }
                return _lookupDirectory.where((item) {
                  final nameMatch = item.name.toLowerCase().contains(query);
                  final markingMatch = item.markings.toLowerCase().contains(query);
                  final phoneMatch = item.phone != null && item.phone!.contains(query);
                  return nameMatch || markingMatch || phoneMatch;
                });
              },
              displayStringForOption: (_CustomerLookupItem option) => option.name,
              onSelected: (_CustomerLookupItem selection) {
                _onCustomerSelected(selection);
              },
              fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: const [WordsCapitalizationFormatter()],
                  style: const TextStyle(fontSize: 13),
                  onChanged: (value) {
                    setState(() {
                      if (_selectedCustomer != null &&
                          _selectedCustomer!.name.trim().toUpperCase() != value.trim().toUpperCase()) {
                        _selectedCustomer = null;
                        _isMarkingLocked = false;
                      }
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Type surname, full name, or marking (e.g. Bondad, 4)...',
                    hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                    filled: true,
                    fillColor: AppColors.tableHeaderBg,
                    prefixIcon: Icon(Icons.search, size: 18, color: AppColors.accentEmeraldSoft),
                    suffixIcon: controller.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              controller.clear();
                              setState(() {
                                _selectedCustomer = null;
                                _isMarkingLocked = false;
                              });
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF2D6A4F), width: 1.5)),
                  ),
                );
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: AppColors.surfaceCard,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth,
                        maxHeight: 260,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: options.length,
                        separatorBuilder: (context, index) => Divider(height: 1, color: AppColors.surfaceBorder),
                        itemBuilder: (context, index) {
                          final item = options.elementAt(index);
                          final isMarket = item.category == 'market';
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.inkPrimary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (item.markings.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE6F9F0),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: const Color(0xFF2D6A4F).withValues(alpha: 0.4)),
                                    ),
                                    child: Text(
                                      'Mark: ${item.markings}',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.accentEmeraldSoft),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              '${isMarket ? 'Market Dealer' : 'Barangay Dealer'}'
                              '${item.phone != null && item.phone!.isNotEmpty ? ' • ${item.phone}' : ''}'
                              '${item.usualAnimalType != null ? ' • Usual: ${item.usualAnimalType}' : ''}',
                              style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
                            ),
                            leading: Icon(
                              isMarket ? Icons.storefront : Icons.home_work_outlined,
                              size: 20,
                              color: isMarket ? const Color(0xFF2B6CB0) : const Color(0xFFD69E2E),
                            ),
                            onTap: () => onSelected(item),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
        if (_selectedCustomer != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEBF8FF),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF3182CE).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user, size: 16, color: Color(0xFF2B6CB0)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Registered Customer Loaded: ${_selectedCustomer!.name} (Marking: ${_selectedCustomer!.markings}, ${_selectedCustomer!.category.toUpperCase()})',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF2B6CB0)),
                  ),
                ),
                InkWell(
                  onTap: () {
                    setState(() {
                      _selectedCustomer = null;
                      _isMarkingLocked = false;
                      _customerNameCtrl.clear();
                      _contactNumberCtrl.clear();
                      _markingCtrl.clear();
                    });
                  },
                  child: const Text('Reset', style: TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  InputDecoration _dropdownDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.tableHeaderBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.surfaceBorderInput)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF2D6A4F), width: 1.5)),
    );
  }
}
class _RejectDialog extends StatefulWidget {
  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _controller = TextEditingController(
    text: 'Request denied — fully booked. Please select another date.',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5F5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.block, color: Color(0xFFE53E3E), size: 22),
          ),
          const SizedBox(width: 12),
          Text(
            'Reject Request',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.inkPrimary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Reason for rejection (this will be sent to the customer):',
              style: TextStyle(fontSize: 13, color: Color(0xFF718096)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [SentencesCapitalizationFormatter()],
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.tableHeaderBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.surfaceBorderInput),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.surfaceBorderInput),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE53E3E), width: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: Color(0xFF718096))),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE53E3E),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            elevation: 0,
          ),
          child: const Text('Reject & Notify'),
        ),
      ],
    );
  }
}
