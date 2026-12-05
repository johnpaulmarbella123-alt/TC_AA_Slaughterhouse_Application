import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'condemnation_slip_screen.dart';
import '../services/livestock_fee_service.dart';
import '../widgets/resubmit_documents_sheet.dart';

class ViewStatusUpdateScreen extends StatefulWidget {
  final Map<String, dynamic>? initialRequest;
  final Function(int)? onNavigateToTab;

  const ViewStatusUpdateScreen({
    super.key,
    this.initialRequest,
    this.onNavigateToTab,
  });

  @override
  State<ViewStatusUpdateScreen> createState() => _ViewStatusUpdateScreenState();
}

class _ViewStatusUpdateScreenState extends State<ViewStatusUpdateScreen> {
  final supabase = Supabase.instance.client;
  Map<String, dynamic>? _request;
  Map<String, dynamic>? _inspection;
  Map<String, dynamic>? _payment;
  bool _isLoading = true;

  RealtimeChannel? _realtimeChannel;
  Timer? _pollingTimer;
  bool _isRefreshing = false;
  String? _lastKnownStatusKey;

  @override
  void initState() {
    super.initState();
    _request = widget.initialRequest;
    LivestockFeeService.instance.addListener(_onLiveFeesChanged);
    _loadRequestDetails().then((_) {
      if (mounted) {
        _subscribeToRealtimeUpdates();
        _pollingTimer = Timer.periodic(const Duration(seconds: 6), (_) {
          if (mounted) _loadRequestDetails(silent: true);
        });
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }
    LivestockFeeService.instance.removeListener(_onLiveFeesChanged);
    super.dispose();
  }

  void _onLiveFeesChanged() {
    if (mounted) setState(() {});
  }

  void _subscribeToRealtimeUpdates() {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final targetId = _request?['id'];
      final channelName =
          'status_live_${targetId ?? user.id}_${DateTime.now().millisecondsSinceEpoch}';

      _realtimeChannel = supabase
          .channel(channelName)
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'requests',
            filter: targetId != null
                ? PostgresChangeFilter(
                    type: PostgresChangeFilterType.eq,
                    column: 'id',
                    value: targetId,
                  )
                : PostgresChangeFilter(
                    type: PostgresChangeFilterType.eq,
                    column: 'user_id',
                    value: user.id,
                  ),
            callback: (_) {
              if (mounted) _loadRequestDetails(silent: true);
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'slaughter_inspection',
            callback: (payload) {
              if (!mounted) return;
              final recReqId = payload.newRecord['request_id'] ??
                  payload.oldRecord['request_id'];
              if (targetId == null ||
                  recReqId == null ||
                  recReqId.toString() == targetId.toString()) {
                _loadRequestDetails(silent: true);
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) {
              if (!mounted) return;
              final recReqId = payload.newRecord['request_id'] ??
                  payload.oldRecord['request_id'];
              if (targetId == null ||
                  recReqId == null ||
                  recReqId.toString() == targetId.toString()) {
                _loadRequestDetails(silent: true);
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Realtime status subscription notice: $e');
    }
  }

  String _computeStatusSignature(
    Map<String, dynamic>? req,
    Map<String, dynamic>? insp,
    Map<String, dynamic>? pay,
  ) {
    final st = (req?['status'] ?? '').toString().toLowerCase();
    final stage = (insp?['process_stage'] ?? '').toString().toLowerCase();
    final anti = (insp?['anti_mortem'] ?? '').toString().toLowerCase();
    final post = (insp?['post_mortem'] ?? '').toString().toLowerCase();
    final paySt = (pay?['status'] ?? pay?['payment_status'] ?? '')
        .toString()
        .toLowerCase();
    return '$st|$stage|$anti|$post|$paySt';
  }

  String _friendlyStatusLabel(
    Map<String, dynamic>? req,
    Map<String, dynamic>? insp,
    Map<String, dynamic>? pay,
  ) {
    final st = (req?['status'] ?? '').toString().toLowerCase();
    final paySt = (pay?['status'] ?? pay?['payment_status'] ?? '')
        .toString()
        .toLowerCase();
    final releaseNotes = (req?['release_notes'] ?? '').toString();
    final hasReadyForReleaseNotice = releaseNotes.contains('Notified ready for collection');
    if (st == 'released') return 'Meat Released / Dispatched';
    if (st == 'out_for_delivery') return 'Dispatching — Out for Delivery';
    if (hasReadyForReleaseNotice) return 'Ready for Release / Dispatch';
    if (st == 'paid' || paySt == 'paid') return 'Payment Confirmed';
    if (st == 'payment_pending') return 'Ready for Payment';
    if (st == 'releasable' || st == 'completed') return 'Processing Complete';
    if (st == 'condemned' || st == 'post_mortem_failed') return 'Condemnation Notice Issued';
    if (st == 'anti_mortem_failed') return 'Ante-Mortem Failed';
    if (st == 'slaughter_started' || st == 'in_progress') {
      final stage = (insp?['process_stage'] ?? '').toString();
      return stage.isNotEmpty ? stage : 'Slaughter Operation';
    }
    if (insp != null) {
      final stage = (insp['process_stage'] ?? '').toString();
      return stage.isNotEmpty ? 'Slaughter Inspection ($stage)' : 'Slaughter Inspection';
    }
    if (st == 'doc_rejected') return 'Documents Rejected (Resubmission Needed)';
    if (st == 'doc_verified' || st == 'doc_approved') return 'Document Verified';
    if (st == 'approved') return 'Request Approved';
    if (st == 'cancelled') return 'Request Cancelled';
    return 'Status Updated';
  }

  bool _isRequestCancellable(
    Map<String, dynamic> req,
    Map<String, dynamic>? inspection,
  ) {
    final statusLower = (req['status'] ?? '').toString().toLowerCase();
    const cancellableStatuses = {
      'pending',
      'pending_intake',
      'approved',
      'doc_verified',
      'doc_approved',
      'doc_rejected',
    };
    if (!cancellableStatuses.contains(statusLower)) return false;

    // Once Slaughter Inspection has started (inspection record exists or stage progressed),
    // cancellation is strictly disallowed.
    if (inspection != null) {
      final anti = (inspection['anti_mortem'] ?? '').toString().toLowerCase();
      final stage = (inspection['process_stage'] ?? '').toString().toLowerCase();
      final hasStartedInspection =
          (anti.isNotEmpty && anti != 'pending') ||
          (stage.isNotEmpty && stage != 'pending') ||
          inspection['id'] != null;
      if (hasStartedInspection) return false;
    }
    return true;
  }

  Future<void> _loadRequestDetails({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        if (mounted && !silent) setState(() => _isLoading = false);
        return;
      }

      int? targetId;
      if (_request != null && _request!['id'] != null) {
        targetId = int.tryParse(_request!['id'].toString());
      }

      var query = supabase
          .from('requests')
          .select('*, slaughter_inspection(*), payments(*)');

      final List<dynamic> rows;
      if (targetId != null) {
        rows = await query.eq('id', targetId).limit(1);
      } else {
        rows = await query
            .eq('user_id', user.id)
            .order('created_at', ascending: false)
            .limit(1);
      }

      if (rows.isNotEmpty) {
        final row = rows.first as Map<String, dynamic>;
        Map<String, dynamic>? nextInsp;
        final inspData = row['slaughter_inspection'];
        if (inspData is List && inspData.isNotEmpty) {
          nextInsp = Map<String, dynamic>.from(inspData.first as Map);
        } else if (inspData is Map) {
          nextInsp = Map<String, dynamic>.from(inspData);
        }

        Map<String, dynamic>? nextPay;
        final payData = row['payments'];
        if (payData is List && payData.isNotEmpty) {
          nextPay = Map<String, dynamic>.from(payData.first as Map);
        } else if (payData is Map) {
          nextPay = Map<String, dynamic>.from(payData);
        }

        final nextKey = _computeStatusSignature(row, nextInsp, nextPay);
        final didChange =
            _lastKnownStatusKey != null && _lastKnownStatusKey != nextKey;

        _request = row;
        _inspection = nextInsp;
        _payment = nextPay;
        _lastKnownStatusKey = nextKey;

        if (mounted) {
          setState(() => _isLoading = false);
          if (silent && didChange) {
            final label = _friendlyStatusLabel(_request, _inspection, _payment);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(Icons.sync_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Status updated: $label')),
                    ],
                  ),
                  backgroundColor: const Color(0xFF1E855A),
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 3),
                ),
              );
          }
        }
      } else if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Error loading request details: $e');
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    } finally {
      _isRefreshing = false;
    }
  }

  String _formatDateTime(dynamic dtStr) {
    if (dtStr == null) return '';
    try {
      final dt = DateTime.parse(dtStr.toString()).toLocal();
      return DateFormat('yyyy-MM-dd  hh:mm a').format(dt);
    } catch (_) {
      return dtStr.toString();
    }
  }

  String _formatDate(dynamic dtStr) {
    if (dtStr == null) return '';
    try {
      final dt = DateTime.parse(dtStr.toString());
      return DateFormat('MMM d, yyyy').format(dt);
    } catch (_) {
      return dtStr.toString();
    }
  }

  String _buildRefNo(Map<String, dynamic>? req) {
    if (req == null) return 'REF-2025-001';
    if (req['reference_no'] != null && req['reference_no'].toString().isNotEmpty) {
      return req['reference_no'].toString();
    }
    final id = req['id'] ?? 1;
    final year = req['created_at'] != null
        ? DateTime.tryParse(req['created_at'].toString())?.year ?? DateTime.now().year
        : DateTime.now().year;
    return 'REF-$year-${id.toString().padLeft(3, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'View Status Update',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        automaticallyImplyLeading: false,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF1E855A)),
            )
          : _request == null
              ? _buildEmptyState()
              : _buildContent(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 50, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'No active request found',
            style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              widget.onNavigateToTab?.call(1);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E855A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Submit Request', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final req = _request!;
    final refNo = _buildRefNo(req);
    final livestockType = (req['livestock_type'] ?? 'Pig').toString();
    final animalCount = req['animal_count'] ?? 1;
    final preferredDate = req['preferred_date'] ?? req['created_at'];
    final dateStr = _formatDate(preferredDate);

    // Weight determination — only use actual dressed carcass_weight recorded by Meat Inspector
    // (never show customer's optional live_weight from booking as billed carcass weight).
    String weightStr = 'Pending Weighing';
    double carcassWeightNum = 0.0;
    double condemnedWeightNum = 0.0;
    if (_inspection != null && _inspection!['condemnation_reason'] != null) {
      final cr = _inspection!['condemnation_reason'].toString();
      if (cr.contains('[Partial Condemnation')) {
        final wm = RegExp(r'Weight:\s*([0-9]+(?:\.[0-9]+)?)').firstMatch(cr);
        if (wm != null) condemnedWeightNum = double.tryParse(wm.group(1) ?? '') ?? 0.0;
      }
    }
    if (_inspection != null && _inspection!['carcass_weight'] != null) {
      final cw = _inspection!['carcass_weight'];
      carcassWeightNum = double.tryParse(cw.toString()) ?? 0.0;
      if (carcassWeightNum > 0) {
        final netWt = (carcassWeightNum - condemnedWeightNum).clamp(0.0, double.infinity);
        weightStr = condemnedWeightNum > 0
            ? '${carcassWeightNum.toStringAsFixed(0)}kg (-${condemnedWeightNum.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}kg condemned → ${netWt.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}kg net)'
            : '${carcassWeightNum.toStringAsFixed(0)}kg';
      }
    }
    final bool hasCarcassWeight = carcassWeightNum > 0;

    // Official Fee Schedule Calculation (live from LivestockFeeService)
    final schedule = LivestockFeeService.instance.getFeeSchedule(
      req['livestock_type']?.toString(),
    );
    final double baseFixedFees = schedule.totalFixedFees;
    final double billableWeightNum = (carcassWeightNum - condemnedWeightNum).clamp(0.0, double.infinity);
    final double postMortemFee = hasCarcassWeight ? billableWeightNum * schedule.postMortemRatePerKg : 0.0;
    final bool isMarket = req['request_type'] == 'market' || req['release_type'] == 'delivery';
    final double deliveryFee = isMarket ? schedule.deliveryVanFee : 0.0;
    final bool isWarningOnly = (req['process_notes'] ?? '').toString().contains('1ST OFFENSE') ||
        req['is_warning_only'] == true;
    final double penaltyFee = isWarningOnly
        ? 0.0
        : (double.tryParse(req['penalty_fee']?.toString() ?? '0') ?? 0.0);
    final double calculatedTotal = baseFixedFees + postMortemFee + deliveryFee + penaltyFee;

    final bool isPaid = req['status'] == 'paid' ||
        req['status'] == 'released' ||
        (_payment != null && _payment!['status'] == 'paid');
    double totalAmount = calculatedTotal;
    if (isPaid && _payment != null && _payment!['amount'] != null) {
      totalAmount = double.tryParse(_payment!['amount'].toString()) ?? calculatedTotal;
    }

    final bool showFinalFee = hasCarcassWeight || isPaid;
    final String feeStr = showFinalFee ? '₱${totalAmount.toStringAsFixed(2)}' : 'Pending Weighing';

    final String statusLower = (req['status'] ?? '').toString().toLowerCase();
    final bool canCancel = _isRequestCancellable(req, _inspection);
    final bool isCancelled = statusLower == 'cancelled';

    return RefreshIndicator(
      color: const Color(0xFF1E855A),
      onRefresh: () => _loadRequestDetails(silent: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── TOP ACTION BAR: BACK & SUBMIT NEW REQUEST ───────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Row(
                    children: [
                      Icon(Icons.arrow_back, size: 20, color: Colors.black87),
                      SizedBox(width: 4),
                      Text(
                        'Back',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onNavigateToTab?.call(1); // Navigate to Requests tab
                },
                icon: const Icon(Icons.add, size: 16, color: Colors.black87),
                label: const Text(
                  'Submit New Request',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          if (statusLower == 'doc_rejected') ...[
            Builder(builder: (ctx) {
              final reason = (req['doc_rejection_reason'] ?? '').toString().trim();
              final rawRej = req['rejected_documents'];
              final rejectedLabels = (rawRej is List ? rawRej : const [])
                  .map((e) => _docKeyLabel(e.toString()))
                  .where((e) => e.isNotEmpty)
                  .toList();
              return Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.upload_file_rounded, color: Color(0xFFD97706), size: 22),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Document Resubmission Required',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      reason.isNotEmpty
                          ? reason
                          : 'Your uploaded document(s) could not be verified. Please submit clear, valid replacements.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.35),
                    ),
                    if (rejectedLabels.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Documents to replace: ${rejectedLabels.join(', ')}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final ok = await showResubmitDocumentsSheet(
                            context,
                            request: req,
                          );
                          if (ok && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Documents resubmitted! Returned to Document Verification.'),
                                backgroundColor: Color(0xFF1E855A),
                              ),
                            );
                            await _loadRequestDetails(silent: true);
                          }
                        },
                        icon: const Icon(Icons.document_scanner_outlined, size: 18),
                        label: const Text(
                          'Resubmit Documents',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          if (isCancelled) ...[
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Request Cancelled',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (req['cancellation_reason'] ?? '').toString().trim().isNotEmpty
                              ? 'Reason: ${req['cancellation_reason']}'
                              : 'This slaughter request was cancelled before animal arrival.',
                          style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if ((req['status'] ?? '').toString().toLowerCase() == 'condemned' ||
              (req['status'] ?? '').toString().toLowerCase() == 'post_mortem_failed') ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                    ? const Color(0xFFFBF4F4)
                    : const Color(0xFFFFF3E5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                      ? const Color(0xFFE8C2C2)
                      : const Color(0xFFF7D2A8),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_rounded,
                        color: (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                            ? const Color(0xFFC0392B)
                            : const Color(0xFFC26E00),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                              ? 'Operation Concluded — Carcass Condemned'
                              : 'Post-Mortem Inspection Failed',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                                ? const Color(0xFFA32D2D)
                                : const Color(0xFF854F0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    (req['status'] ?? '').toString().toLowerCase() == 'condemned'
                        ? 'The carcass was condemned during post-mortem inspection. Condemnation slip has been received and this slaughter operation is concluded.'
                        : 'Health issues were detected during post-mortem examination. Please review the official condemnation slip.',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade800, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CondemnationSlipScreen(
                              data: {
                                'request_id': req['id'],
                                'customer_name': req['customer_name'],
                                'livestock_type': livestockType,
                                'animal_count': animalCount,
                                'carcass_weight': carcassWeightNum > 0 ? carcassWeightNum.toStringAsFixed(1) : '',
                                'inspector_name': _inspection?['inspector_name'] ?? '',
                                'condemnation_reason': _inspection?['condemnation_reason'] ?? 'Failed Post-Mortem Inspection',
                              },
                            ),
                          ),
                        ).then((_) => _loadRequestDetails());
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFC0392B),
                        side: const BorderSide(color: Color(0xFFC0392B)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      icon: const Icon(Icons.description_outlined, size: 14),
                      label: const Text(
                        'View Condemnation Slip',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          if ((req['status'] ?? '').toString().toLowerCase() == 'releasable' && !isPaid) ...[
            Builder(builder: (ctx) {
              final isMarket = (req['request_type'] ?? '').toString().toLowerCase() == 'market';
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isMarket ? Icons.local_shipping_outlined : Icons.payment,
                          color: const Color(0xFFB45309),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isMarket ? 'Ready for Delivery — Payment Required' : 'Waiting for Cashier Payment',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isMarket
                          ? 'Market delivery scheduled. Please settle payment via GCash or cashier to clear your carcass for delivery dispatch.'
                          : 'Your carcass has passed inspection and is hooked in the releasing bay. Under Cash-on-Pickup, please settle ₱${totalAmount.toStringAsFixed(2)} at the abattoir cashier counter upon arrival (or pay online via GCash in the Payment tab) before claiming your carcass. The dispatcher can only release the meat once payment is recorded by the cashier.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
                    ),
                    if (!isMarket) ...[
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Icon(Icons.schedule, size: 14, color: Color(0xFFB45309)),
                          SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Reminder: Claim before 5:00 PM to avoid cold storage preservation fees.',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFB45309)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),
          ],

          // ── SEPARATE FACILITY BANNER (IF APPLICABLE) ─────────────
          Builder(builder: (ctx) {
            final inspAntiMortem = (_inspection?['anti_mortem'] ?? '').toString();
            final inspStage = (_inspection?['process_stage'] ?? '').toString();
            final inspNotes = (_inspection?['process_notes'] ?? '').toString();
            final isSeparateFacility = inspAntiMortem == 'Separate Facility' ||
                inspStage.contains('Separate Facility') ||
                inspNotes.contains('SEPARATE FACILITY');
            if (!isSeparateFacility) return const SizedBox.shrink();

            String cause = 'Non-Infectious Cause (Stress / Heat Stroke / Accidental)';
            final match = RegExp(r'Cause:\s*([^\]]+)').firstMatch(inspNotes);
            if (match != null && match.group(1) != null) {
              cause = match.group(1)!.trim();
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEA580C)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.bolt_rounded, color: Color(0xFFC2410C), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Separate Facility — Immediate Slaughter ($cause)',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your livestock arrived deceased due to $cause (unrelated to infectious disease) and was routed to the Separate Facility for immediate slaughter, bypassing the standard slaughterhouse queue.',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFFC2410C), height: 1.4),
                    ),
                  ],
                ),
              ),
            );
          }),

          // ── CARD 1: REQUEST DETAILS ──────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        refNo,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    if ((_inspection?['anti_mortem'] ?? '') == 'Separate Facility' ||
                        (_inspection?['process_stage'] ?? '').toString().contains('Separate Facility') ||
                        (_inspection?['process_notes'] ?? '').toString().contains('SEPARATE FACILITY')) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFEA580C)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bolt_rounded, size: 14, color: Color(0xFFC2410C)),
                            SizedBox(width: 4),
                            Text(
                              'Separate Facility',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF9A3412),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left Column
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Animal Type',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            livestockType,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Animal Count',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$animalCount',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Request Date:',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dateStr,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Right Column
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'weight',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            weightStr,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: hasCarcassWeight ? 14 : 13,
                              fontWeight: FontWeight.bold,
                              color: hasCarcassWeight ? Colors.black : Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'slaughter fee',
                                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () => _showFeeBreakdown(
                                  baseFixedFees: baseFixedFees,
                                  weight: carcassWeightNum,
                                  postMortemFee: postMortemFee,
                                  deliveryFee: deliveryFee,
                                  penaltyFee: penaltyFee,
                                  isWarningOnly: isWarningOnly,
                                  total: totalAmount,
                                  isPaid: isPaid,
                                  hasCarcassWeight: hasCarcassWeight,
                                ),
                                child: Icon(Icons.info_outline, size: 14, color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            feeStr,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: showFinalFee ? 16 : 13.5,
                              fontWeight: FontWeight.bold,
                              color: showFinalFee
                                  ? const Color(0xFF1E855A)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isPaid
                                ? 'Paid'
                                : (showFinalFee ? 'Total to pay' : 'Computed after weighing'),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isPaid ? const Color(0xFF1E855A) : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── CARD 2: TRACK PROCESS ─────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Track Process',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Monitoring a workflow's status and progress.",
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 22),
                _buildProcessTimeline(),
              ],
            ),
          ),

          if (canCancel) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _showCancelRequestDialog(req, refNo),
              icon: const Icon(Icons.cancel_outlined, size: 18, color: Color(0xFFDC2626)),
              label: const Text(
                'Cancel Request',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDC2626),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    ),
    );
  }

  Future<void> _showCancelRequestDialog(Map<String, dynamic> req, String refNo) async {
    final reasons = [
      'Changed schedule',
      'Mistaken booking details',
      'No longer slaughtering',
      'Other',
    ];
    String selectedReason = reasons.first;
    final customController = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cancel Slaughter Request?',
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
                Text(
                  'You are about to cancel $refNo. This action cannot be undone.',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Reason for cancellation:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: reasons.map((reason) {
                    final selected = selectedReason == reason;
                    return ChoiceChip(
                      label: Text(reason, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      selectedColor: const Color(0xFFFEE2E2),
                      onSelected: (_) => setDialogState(() => selectedReason = reason),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: customController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: selectedReason == 'Other'
                        ? 'Please specify your reason...'
                        : 'Optional additional notes...',
                    hintStyle: const TextStyle(fontSize: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.all(10),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
              child: const Text('Keep Request', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final extra = customController.text.trim();
                      final finalReason = selectedReason == 'Other'
                          ? (extra.isNotEmpty ? extra : 'Cancelled by customer')
                          : (extra.isNotEmpty ? '$selectedReason — $extra' : selectedReason);

                      setDialogState(() => isSubmitting = true);
                      try {
                        final reqId = req['id'];

                        // Call atomic SECURITY DEFINER RPC (updates requests, staff_notifications,
                        // and audit_logs while enforcing Document Verified cutoff server-side).
                        bool cancelledViaRpc = false;
                        try {
                          final rpcRes = await supabase.rpc(
                            'customer_cancel_request',
                            params: {
                              'p_request_id': reqId,
                              'p_reason': finalReason,
                            },
                          );
                          if (rpcRes is Map) {
                            if (rpcRes['success'] == true) {
                              cancelledViaRpc = true;
                            } else {
                              final errMsg = (rpcRes['error'] ??
                                      'Cannot cancel this request at its current stage.')
                                  .toString();
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(errMsg),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                                await _loadRequestDetails(silent: true);
                              }
                              return;
                            }
                          }
                        } on PostgrestException catch (rpcErr) {
                          // Only fall back if the RPC hasn't been deployed yet (PGRST202 / 42883)
                          if (rpcErr.code != 'PGRST202' && rpcErr.code != '42883') {
                            rethrow;
                          }
                        }

                        if (!cancelledViaRpc) {
                          // Fallback direct update with strict .select() row verification
                          final nowIso = DateTime.now().toUtc().toIso8601String();
                          final updatedRows = await supabase
                              .from('requests')
                              .update({
                                'status': 'cancelled',
                                'cancellation_reason': finalReason,
                                'cancelled_at': nowIso,
                              })
                              .eq('id', reqId)
                              .select('id, status');

                          if (updatedRows.isEmpty) {
                            throw Exception(
                              'Database policy blocked cancellation. Please run the latest cancellation SQL migration in Supabase.',
                            );
                          }

                          try {
                            final customerName = (req['customer_name'] ?? 'Customer').toString();
                            await supabase.from('staff_notifications').insert({
                              'type': 'request_cancelled',
                              'title': 'Request Cancelled by Customer',
                              'message': '$customerName cancelled $refNo. Reason: $finalReason',
                              'reference_no': refNo,
                              'request_id': reqId,
                              'is_read': false,
                            });
                          } catch (notifErr) {
                            debugPrint('Staff cancellation notification skipped: $notifErr');
                          }
                        }

                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('$refNo has been cancelled.'),
                              backgroundColor: const Color(0xFF2D6A4F),
                            ),
                          );
                          await _loadRequestDetails(silent: true);
                        }
                      } catch (e) {
                        setDialogState(() => isSubmitting = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not cancel request: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Confirm Cancel', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    customController.dispose();
  }

  String _docKeyLabel(String key) {
    switch (key) {
      case 'barangay_certificate':
        return 'Barangay Certificate';
      case 'business_permit':
        return 'Business Permit';
      case 'proof_of_ownership':
        return 'Proof of Ownership';
      case 'vet_certificate':
        return 'Vet Health Certificate';
      default:
        return key;
    }
  }

  Widget _buildProcessTimeline() {
    final status = (_request?['status'] ?? '').toString().toLowerCase();
    final createdAt = _request?['created_at'];
    final isPaid = _payment != null &&
        ((_payment!['status'] ?? '').toString().toLowerCase() == 'paid' ||
         (_payment!['payment_status'] ?? '').toString().toLowerCase() == 'paid');
    final isMarket = (_request?['request_type'] ?? '').toString().toLowerCase() == 'market';

    final releaseNotes = (_request?['release_notes'] ?? '').toString();
    final hasReadyForReleaseNotice = releaseNotes.contains('Notified ready for collection');
    final noticeMatch = RegExp(r'Notified ready for collection at ([0-9T:\.\-\+Z]+)').firstMatch(releaseNotes);
    final noticeTimeStr = noticeMatch != null ? _formatDateTime(noticeMatch.group(1)) : '';
    final releasedTimeStr = _formatDateTime(_request?['released_at']);

    // Map status into stage completion level:
    // 0: Request Received
    // 1: Document Verified
    // 2: Slaughter Inspection
    // 3: Slaughter Operation
    // 4: Processing Complete
    // 5: Ready for Release / Ready for Dispatch
    // 6: Dispatching / Meat Released
    int currentStageIndex = 0;
    if (['doc_verified', 'doc_approved'].contains(status)) {
      currentStageIndex = 1;
    } else if (status == 'slaughter_started' || status == 'in_progress') {
      currentStageIndex = 3;
    } else if (status == 'releasable') {
      currentStageIndex = hasReadyForReleaseNotice ? 5 : 4;
    } else if (['payment_pending', 'paid'].contains(status)) {
      currentStageIndex = 5;
    } else if (['out_for_delivery', 'released', 'completed'].contains(status)) {
      currentStageIndex = 6;
    } else if (['post_mortem_failed', 'condemned'].contains(status)) {
      currentStageIndex = 3;
    } else if (_inspection != null) {
      currentStageIndex = 2;
    } else if (status == 'approved') {
      currentStageIndex = 0;
    }

    String step5Title;
    bool step5Completed;
    String step6Title;
    bool step6Completed;

    if (isMarket) {
      step5Title = (isPaid || hasReadyForReleaseNotice || status == 'out_for_delivery' || status == 'released')
          ? 'Ready for Dispatch'
          : 'Waiting for Payment (Dispatch)';
      step5Completed = isPaid || hasReadyForReleaseNotice || status == 'out_for_delivery' || status == 'released';

      if (status == 'released') {
        step6Title = 'Dispatched & Delivered to Market Stall';
        step6Completed = true;
      } else if (status == 'out_for_delivery') {
        step6Title = 'Dispatching — Out for Delivery';
        step6Completed = true;
      } else {
        step6Title = 'Dispatching / Delivery';
        step6Completed = false;
      }
    } else {
      step5Title = hasReadyForReleaseNotice
          ? 'Ready for Release (Notified)'
          : (isPaid ? 'Ready for Release / Pickup' : 'Waiting for Cashier Payment');
      step5Completed = hasReadyForReleaseNotice || (currentStageIndex >= 5 && isPaid) || status == 'released';

      if (status == 'released') {
        step6Title = 'Meat Released / Dispatched';
        step6Completed = true;
      } else if (hasReadyForReleaseNotice) {
        step6Title = 'Dispatching — Ready at Releasing Bay';
        step6Completed = true;
      } else {
        step6Title = 'Dispatching / Meat Release';
        step6Completed = false;
      }
    }

    final reqTimeStr = _formatDateTime(createdAt);
    DateTime baseDate = DateTime.tryParse(createdAt?.toString() ?? '') ?? DateTime.now();
    final isSeparateFacility = (_inspection?['anti_mortem'] ?? '') == 'Separate Facility' ||
        (_inspection?['process_stage'] ?? '').toString().contains('Separate Facility') ||
        (_inspection?['process_notes'] ?? '').toString().contains('SEPARATE FACILITY');

    final steps = [
      _ProcessStep(
        title: 'Request Received',
        time: reqTimeStr.isNotEmpty
            ? reqTimeStr
            : DateFormat('yyyy-MM-dd  hh:mm a').format(baseDate),
        isCompleted: true,
      ),
      _ProcessStep(
        title: isSeparateFacility ? 'Document Verification (Bypassed — Emergency)' : 'Document Verified',
        time: currentStageIndex >= 1
            ? DateFormat('yyyy-MM-dd  hh:mm a')
                .format(baseDate.add(const Duration(minutes: 40)))
            : '',
        isCompleted: currentStageIndex >= 1,
      ),
      _ProcessStep(
        title: isSeparateFacility ? 'Separate Facility Routing (Non-Infectious)' : 'Slaughter Inspection',
        time: currentStageIndex >= 2
            ? DateFormat('yyyy-MM-dd  hh:mm a')
                .format(baseDate.add(const Duration(hours: 24)))
            : '',
        isCompleted: currentStageIndex >= 2,
      ),
      _ProcessStep(
        title: isSeparateFacility ? 'Immediate Slaughter (Separate Facility)' : 'Slaughter Operation',
        time: currentStageIndex >= 3
            ? DateFormat('yyyy-MM-dd  hh:mm a')
                .format(baseDate.add(const Duration(hours: 38)))
            : '',
        isCompleted: currentStageIndex >= 3,
      ),
      _ProcessStep(
        title: 'Processing Complete',
        time: currentStageIndex >= 4
            ? DateFormat('yyyy-MM-dd  hh:mm a')
                .format(baseDate.add(const Duration(hours: 41)))
            : '',
        isCompleted: currentStageIndex >= 4,
      ),
      _ProcessStep(
        title: step5Title,
        time: step5Completed
            ? (noticeTimeStr.isNotEmpty
                ? noticeTimeStr
                : _formatDateTime(_payment?['updated_at'] ?? _payment?['created_at']))
            : '',
        isCompleted: step5Completed,
      ),
      _ProcessStep(
        title: step6Title,
        time: step6Completed
            ? (releasedTimeStr.isNotEmpty
                ? releasedTimeStr
                : (noticeTimeStr.isNotEmpty ? noticeTimeStr : _formatDateTime(_request?['updated_at'])))
            : '',
        isCompleted: step6Completed,
      ),
    ];

    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isLast = index == steps.length - 1;
        final nextStepCompleted =
            !isLast && steps[index + 1].isCompleted;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Indicator column: Circle + Vertical connector
            Column(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: step.isCompleted
                        ? const Color(0xFF2E7D32)
                        : Colors.white,
                    border: Border.all(
                      color: step.isCompleted
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFF81C784),
                      width: 2,
                    ),
                  ),
                  child: step.isCompleted
                      ? Center(
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : null,
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 38,
                    color: nextStepCompleted
                        ? const Color(0xFF81C784)
                        : const Color(0xFFC8E6C9),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            // Title & Timestamp
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      step.time.isNotEmpty ? step.time : 'Pending',
                      style: TextStyle(
                        fontSize: 11,
                        color: step.time.isNotEmpty
                            ? Colors.grey.shade600
                            : Colors.grey.shade400,
                      ),
                    ),
                    if (!isLast) const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  void _showFeeBreakdown({
    required double baseFixedFees,
    required double weight,
    required double postMortemFee,
    required double deliveryFee,
    double penaltyFee = 0.0,
    bool isWarningOnly = false,
    required double total,
    required bool isPaid,
    bool hasCarcassWeight = true,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.receipt_long, color: Color(0xFF1E855A), size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Slaughter Fee Breakdown',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _breakdownRow('Veterinary Health Cert.', '₱50.00'),
            _breakdownRow('Permit to Slaughter', '₱60.00'),
            _breakdownRow('Facility Fee', '₱60.00'),
            _breakdownRow('Corral Fee', '₱40.00'),
            _breakdownRow('Ante-Mortem Inspection', '₱40.00'),
            if (hasCarcassWeight && weight > 0)
              _breakdownRow(
                'Post-Mortem (${weight.toStringAsFixed(0)}kg × ₱5/kg)',
                '₱${postMortemFee.toStringAsFixed(2)}',
              )
            else if (!isPaid)
              _breakdownRow(
                'Post-Mortem (per kg)',
                'Pending Weighing',
                color: const Color(0xFFB45309),
              ),
            if (deliveryFee > 0)
              _breakdownRow('Delivery Van Fee', '₱${deliveryFee.toStringAsFixed(2)}'),
            if (penaltyFee > 0)
              _breakdownRow(
                'Missed Schedule Slot Penalty (Repeat Offense)',
                '₱${penaltyFee.toStringAsFixed(2)}',
                color: const Color(0xFFC2410C),
                isBold: true,
              )
            else if (isWarningOnly)
              _breakdownRow(
                'Missed Schedule Notice (1st Offense)',
                'Warning Issued (₱0.00 Waived)',
                color: const Color(0xFFD97706),
                isBold: false,
              ),
            const Divider(height: 20),
            _breakdownRow(
              'Total Amount to Pay',
              (hasCarcassWeight || isPaid)
                  ? '₱${total.toStringAsFixed(2)}'
                  : 'Pending Weighing',
              isBold: true,
              color: (hasCarcassWeight || isPaid)
                  ? const Color(0xFF1E855A)
                  : const Color(0xFFB45309),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isPaid ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isPaid
                    ? 'Status: Payment Cleared (Paid)'
                    : (hasCarcassWeight
                        ? 'Status: Pending payment at cashier upon releasing'
                        : 'Final slaughter fee will be computed once the Meat Inspector records the dressed carcass weight.'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isPaid ? const Color(0xFF1E855A) : const Color(0xFFB78103),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: Color(0xFF1E855A))),
          ),
        ],
      ),
    );
  }

  Widget _breakdownRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isBold ? Colors.black87 : Colors.grey.shade700,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: color ?? (isBold ? Colors.black : Colors.grey.shade800),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProcessStep {
  final String title;
  final String time;
  final bool isCompleted;

  _ProcessStep({
    required this.title,
    required this.time,
    required this.isCompleted,
  });
}
