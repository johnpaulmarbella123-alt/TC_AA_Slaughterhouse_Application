import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/illegal_slaughter_pdf_generator.dart';
import '../services/notification_service.dart';
import '../utils/text_capitalization_formatters.dart';
import '../utils/phone_number_formatter.dart';
import '../theme.dart';

class IllegalSlaughterReportsView extends StatefulWidget {
  final VoidCallback? onReportsUpdated;
  const IllegalSlaughterReportsView({super.key, this.onReportsUpdated});

  @override
  State<IllegalSlaughterReportsView> createState() => _IllegalSlaughterReportsViewState();
}

class _IllegalSlaughterReportsViewState extends State<IllegalSlaughterReportsView> {
  final supabase = Supabase.instance.client;

  bool _isLoading = true;
  Timer? _pollingTimer;
  List<Map<String, dynamic>> _reports = [];

  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadReports();
    // Auto-poll every 4 seconds to sync updates in real-time
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _loadReports(silent: true);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _pendingCount => _reports.where((r) {
        final s = normalizeStatus(r['status']);
        return s == 'Pending Review';
      }).length;

  // ═══════════════════════════════════════════════════════════
  // STATUS NORMALIZATION & BADGE HELPERS
  // ═══════════════════════════════════════════════════════════
  static String normalizeStatus(String? rawStatus) {
    if (rawStatus == null || rawStatus.trim().isEmpty) return 'Pending Review';
    final s = rawStatus.trim().toLowerCase();
    if (s == 'pending' || s == 'unreviewed' || s == 'submitted' || s == 'new' ||
        s == 'pending review' || s == 'pending_review' || s == 'under review' ||
        s == 'under_review') {
      return 'Pending Review';
    }
    if (s == 'acknowledged' || s == 'verified' || s == 'validated') {
      return 'Acknowledged';
    }
    if (s == 'investigating' || s == 'under investigation' ||
        s == 'under_investigation' || s == 'inspection' || s == 'dispatched') {
      return 'Investigating';
    }
    if (s == 'report compiled' || s == 'report_compiled' || s == 'compiled' ||
        s == 'filed' || s == 'resolved' || s == 'closed' || s == 'completed' ||
        s == 'endorsed' || s == 'action taken' || s == 'action_taken') {
      return 'Report Compiled';
    }
    return rawStatus;
  }

  static Color getStatusBgColor(String status) {
    switch (normalizeStatus(status)) {
      case 'Pending Review':
        return const Color(0xFFFEF3C7); // Warm light yellow
      case 'Acknowledged':
        return const Color(0xFFDBEAFE); // Soft sky blue
      case 'Investigating':
        return const Color(0xFFFCE7F3); // Soft pink / lavender
      case 'Report Compiled':
        return const Color(0xFFD1FAE5); // Mint green
      default:
        return AppColors.surfaceAlt;
    }
  }

  static Color getStatusTextColor(String status) {
    switch (normalizeStatus(status)) {
      case 'Pending Review':
        return const Color(0xFFB45309); // Amber brown
      case 'Acknowledged':
        return const Color(0xFF1D4ED8); // Royal blue
      case 'Investigating':
        return const Color(0xFFC026D3); // Magenta / pink-purple
      case 'Report Compiled':
        return const Color(0xFF059669); // Forest mint green
      default:
        return AppColors.inkSecondary;
    }
  }

  static String detectSeverity(dynamic descRaw) {
    final desc = (descRaw ?? '').toString();
    if (desc.contains('Dog and Cat Meat') || desc.contains('Cruelty') || desc.contains('Severe')) {
      return 'Severe';
    } else if (desc.contains('Hot Meat') || desc.contains('Prohibited Livestock') || desc.contains('Carabao')) {
      return 'Moderate';
    }
    return 'Mild';
  }

  static Widget buildSeverityBadge(String? severity) {
    final sev = severity ?? 'Mild';
    Color bg;
    Color text;
    IconData icon;
    switch (sev) {
      case 'Severe':
        bg = const Color(0xFFFEE2E2);
        text = const Color(0xFFDC2626);
        icon = Icons.warning_amber_rounded;
        break;
      case 'Moderate':
        bg = const Color(0xFFFEF3C7);
        text = const Color(0xFFD97706);
        icon = Icons.info_outline;
        break;
      case 'Mild':
      default:
        bg = const Color(0xFFEFF6FF);
        text = const Color(0xFF2563EB);
        icon = Icons.health_and_safety_outlined;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: text),
          const SizedBox(width: 4),
          Text(
            sev,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: text,
            ),
          ),
        ],
      ),
    );
  }

  static String formatTableDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'No date';
    try {
      final dt = DateTime.parse(raw).toLocal();
      if (raw.length == 10 && !raw.contains('T')) {
        return DateFormat('MMM d, yyyy').format(dt);
      }
      return DateFormat('MMM d, yyyy h:mm a').format(dt);
    } catch (_) {
      return raw;
    }
  }

  static String formatDetailDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'No date';
    try {
      final dt = DateTime.parse(raw).toLocal();
      if (raw.length == 10 && !raw.contains('T')) {
        return DateFormat('MMMM d, yyyy').format(dt);
      }
      return DateFormat('MMMM d, yyyy - h:mm a').format(dt);
    } catch (_) {
      return raw;
    }
  }

  // ═══════════════════════════════════════════════════════════
  // DATA FETCHING
  // ═══════════════════════════════════════════════════════════
  Future<void> _loadReports({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isLoading = true);

    try {
      final List<Map<String, dynamic>> loaded = [];

      // 1. Fetch genuine filed records from 'reports' table in Supabase
      try {
        final reportsData = await supabase.from('reports').select();
        for (var r in (reportsData as List)) {
          final m = Map<String, dynamic>.from(r);
          final idStr = m['id']?.toString() ?? '';
          final shortId = idStr.length >= 8 ? idStr.substring(0, 8).toUpperCase() : idStr.toUpperCase();
          final year = (m['incident_date'] ?? '2026').toString().split('-').first;

          m['reference_no'] = m['reference_no'] ?? 'RPT-$year-$shortId';
          m['source'] = m['source'] ?? 'Mobile App';
          m['status'] = normalizeStatus(m['status']?.toString() ?? 'Pending Review');
          m['created_at'] = m['created_at'] ?? m['incident_date'] ?? DateTime.now().toIso8601String();
          final isAnon = m['is_anonymous'] == true;
          m['reporter_name'] = isAnon ? 'Anonymous' : (m['reporter_name'] ?? 'Citizen');
          loaded.add(m);
        }
      } catch (e) {
        debugPrint('Reports table fetch error: $e');
      }

      // 2. Fetch notifications table to merge workflow updates or add mobile reports
      try {
        final notifData = await supabase
            .from('notifications')
            .select()
            .inFilter('type', [
              'admin_illegal_report',
              'report_filed',
              'report_investigating',
              'report_status_update',
              'report_resolved',
            ])
            .order('created_at', ascending: true);

        for (var n in (notifData as List)) {
          final data = n['data'] is Map ? Map<String, dynamic>.from(n['data']) : <String, dynamic>{};
          String refNo = n['reference_no']?.toString() ?? data['reference_no']?.toString() ?? '';
          if (refNo.isEmpty) {
            final idStr = (data['report_id'] ?? n['id'] ?? '').toString();
            if (idStr.isNotEmpty) {
              final shortId = idStr.length >= 8 ? idStr.substring(0, 8).toUpperCase() : idStr.toUpperCase();
              final year = (data['incident_date'] ?? '2026').toString().split('-').first;
              refNo = 'RPT-$year-$shortId';
            }
          }
          if (refNo.isEmpty) continue;
          if (refNo.startsWith('REP-2024') || refNo.startsWith('ISR-2024')) continue;

          final existingIdx = loaded.indexWhere((item) {
            final itemRef = (item['reference_no'] ?? '').toString();
            final itemId = (item['id'] ?? '').toString();
            final nReportId = (data['report_id'] ?? '').toString();
            if (itemRef.isNotEmpty && refNo.isNotEmpty && itemRef == refNo) return true;
            if (itemId.isNotEmpty && nReportId.isNotEmpty && itemId == nReportId) return true;
            if (itemId.length >= 8 && refNo.contains(itemId.substring(0, 8).toUpperCase())) return true;
            if (nReportId.length >= 8 && itemRef.contains(nReportId.substring(0, 8).toUpperCase())) return true;
            return false;
          });

          if (existingIdx >= 0) {
            final current = loaded[existingIdx];
            if (data['status'] != null) current['status'] = normalizeStatus(data['status'].toString());
            if (data['assigned_to'] != null) current['assigned_to'] = data['assigned_to'];
            if (data['findings'] != null) current['findings'] = data['findings'];
            if (data['endorsed_to'] != null) current['endorsed_to'] = data['endorsed_to'];
            if (data['resolved_at'] != null) current['resolved_at'] = data['resolved_at'];
            if (data['location'] != null && (current['location'] == null || current['location'] == 'Tabaco City' || current['location'] == '')) {
              current['location'] = data['location'];
            }
            if (data['description'] != null && (current['description'] == null || current['description'] == '')) {
              current['description'] = data['description'];
            }
            if (data['photo_url'] != null && (current['photo_url'] == null || current['photo_url'] == '')) {
              current['photo_url'] = data['photo_url'];
            }
            if (data['reporter_name'] != null && (current['reporter_name'] == null || current['reporter_name'] == 'Citizen')) {
              current['reporter_name'] = data['reporter_name'];
            }
            if (data['contact_number'] != null && current['contact_number'] == null) {
              current['contact_number'] = data['contact_number'];
            }
            current['notification_id'] = n['id'];
          } else {
            // Report from mobile notification not yet in loaded list (e.g. RLS on reports table)
            final isAnon = data['is_anonymous'] == true || n['is_anonymous'] == true;
            loaded.add({
              'id': data['report_id'] ?? n['id'],
              'reference_no': refNo,
              'user_id': isAnon ? null : (data['user_id'] ?? n['user_id']),
              'location': (data['location'] != null && data['location'].toString().trim().isNotEmpty)
                  ? data['location'].toString().trim()
                  : 'Tabaco City',
              'incident_date': data['incident_date']?.toString() ?? n['created_at']?.toString() ?? DateTime.now().toIso8601String(),
              'description': (data['description'] != null && data['description'].toString().trim().isNotEmpty)
                  ? data['description'].toString().trim()
                  : (n['message']?.toString() ?? ''),
              'photo_url': data['photo_url']?.toString(),
              'is_anonymous': isAnon,
              'reporter_name': isAnon
                  ? 'Anonymous'
                  : ((data['reporter_name'] != null && data['reporter_name'].toString().trim().isNotEmpty)
                      ? data['reporter_name'].toString().trim()
                      : 'Citizen'),
              'contact_number': isAnon ? null : data['contact_number']?.toString(),
              'status': normalizeStatus(data['status']?.toString() ?? 'Pending Review'),
              'priority': data['priority']?.toString() ?? 'High',
              'assigned_to': data['assigned_to']?.toString(),
              'findings': data['findings']?.toString(),
              'endorsed_to': data['endorsed_to']?.toString(),
              'resolved_at': data['resolved_at']?.toString(),
              'created_at': data['created_at']?.toString() ?? n['created_at']?.toString() ?? DateTime.now().toIso8601String(),
              'source': 'Mobile App',
              'notification_id': n['id'],
            });
          }
        }
      } catch (e) {
        debugPrint('Notifications table fetch note: $e');
      }

      // 3. Sort by incident date descending
      loaded.sort((a, b) {
        final da = a['incident_date']?.toString() ?? a['created_at']?.toString() ?? '';
        final db = b['incident_date']?.toString() ?? b['created_at']?.toString() ?? '';
        return db.compareTo(da);
      });

      // 4. Exclude any mock items
      loaded.removeWhere((item) {
        final ref = (item['reference_no'] ?? '').toString();
        return ref.startsWith('REP-2024') || ref.startsWith('ISR-2024');
      });

      if (mounted) {
        setState(() {
          _reports = loaded;
          _isLoading = false;
        });
        widget.onReportsUpdated?.call();
      }
    } catch (e) {
      debugPrint('Error loading illegal slaughter reports: $e');
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // CENTER POPUP MODAL WITH BLURRED BACKDROP
  // ═══════════════════════════════════════════════════════════
  void _openReportCenterModal(Map<String, dynamic> report) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Report Action Dialog',
      barrierColor: Colors.black.withValues(alpha: 0.38),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return Center(
          child: _ReportActionCenterModal(
            initialReport: report,
            supabase: supabase,
            onReportUpdated: () {
              _loadReports(silent: true);
              widget.onReportsUpdated?.call();
            },
          ),
        );
      },
      transitionBuilder: (dialogCtx, anim1, anim2, child) {
        final curvedVal = CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic).value;
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 5.5 * curvedVal,
            sigmaY: 5.5 * curvedVal,
          ),
          child: FadeTransition(
            opacity: anim1,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(
                CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════
  // LOG WALK-IN REPORT DIALOG TRIGGER
  // ═══════════════════════════════════════════════════════════
  void _showLogWalkInReportDialog() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Walk-In Report Dialog',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return Center(
          child: _WalkInReportDialog(
            supabase: supabase,
            onReportSubmitted: () {
              _loadReports(silent: true);
              widget.onReportsUpdated?.call();
            },
          ),
        );
      },
      transitionBuilder: (dialogCtx, anim1, anim2, child) {
        final curvedVal = CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic).value;
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 5.5 * curvedVal,
            sigmaY: 5.5 * curvedVal,
          ),
          child: FadeTransition(
            opacity: anim1,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(
                CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════
  // MAIN BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    // Filter reports based on search
    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredReports = _reports.where((r) {
      if (query.isEmpty) return true;
      final ref = (r['reference_no'] ?? '').toString().toLowerCase();
      final loc = (r['location'] ?? '').toString().toLowerCase();
      final rep = (r['reporter_name'] ?? '').toString().toLowerCase();
      final desc = (r['description'] ?? '').toString().toLowerCase();
      final stat = (r['status'] ?? '').toString().toLowerCase();
      return ref.contains(query) ||
          loc.contains(query) ||
          rep.contains(query) ||
          desc.contains(query) ||
          stat.contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top App Bar row with Warning icon + Title & Search
        _buildTopBar(),
        const SizedBox(height: 28),

        // Incoming Mobile Reports sub-header with real-time pending alert badge
        _buildSubHeader(),
        const SizedBox(height: 18),

        // Clean Full-Width Table Card
        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(60),
              child: CircularProgressIndicator(color: Color(0xFF0F172A)),
            ),
          )
        else
          _buildReportsTableCard(filteredReports),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════
  // TOP APP BAR (Icon + Title + Search bar + Walk-In Button)
  // ═══════════════════════════════════════════════════════════
  Widget _buildTopBar() {
    final isCompact = MediaQuery.sizeOf(context).width < 720;
    final titleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          child: const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFEF4444), // Coral Red Hazard
            size: 26,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'Illegal Slaughter Reports',
            style: TextStyle(
              fontSize: isCompact ? 18 : 20,
              fontWeight: FontWeight.w700,
              color: AppColors.inkPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );

    final walkInBtn = ElevatedButton.icon(
      onPressed: _showLogWalkInReportDialog,
      icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
      label: const Text(
        'Log Walk-In Report',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFEF4444),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );

    final searchBox = Container(
      width: isCompact ? double.infinity : 260,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (_) => setState(() {}),
        style: TextStyle(fontSize: 13, color: AppColors.inkPrimary),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          prefixIcon: const Icon(
            Icons.search,
            size: 18,
            color: Color(0xFF94A3B8),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 18),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 16, color: Color(0xFF94A3B8)),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() {});
                  },
                )
              : null,
          hintText: 'Search reports...',
          hintStyle: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
          border: InputBorder.none,
          focusedBorder: InputBorder.none,
          enabledBorder: InputBorder.none,
        ),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleRow,
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: walkInBtn),
          const SizedBox(height: 10),
          searchBox,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        titleRow,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            walkInBtn,
            const SizedBox(width: 12),
            searchBox,
          ],
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════
  // SUB-HEADER
  // ═══════════════════════════════════════════════════════════
  Widget _buildSubHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Incoming Mobile Reports',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.inkPrimary,
              ),
            ),
            if (_pendingCount > 0) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.notifications_active, size: 11, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      '$_pendingCount New Tip${_pendingCount > 1 ? 's' : ''}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Manage and investigate hot meat tips submitted by customers.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════
  // TABLE CARD (Matching user's Screenshot 1)
  // ═══════════════════════════════════════════════════════════
  Widget _buildReportsTableCard(List<Map<String, dynamic>> reports) {
    final isMobile = MediaQuery.sizeOf(context).width < 700;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Desktop Table Header (hidden on mobile stacked cards)
          if (!isMobile)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                border: Border(bottom: BorderSide(color: AppColors.surfaceBorder)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Report ID / Date',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      'Location',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Reporter',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Status',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 50,
                    child: Text(
                      'Action',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Table Rows or Stacked Mobile Cards
          if (reports.isEmpty)
            Padding(
              padding: const EdgeInsets.all(48),
              child: Column(
                children: [
                  Icon(Icons.inbox_outlined, size: 40, color: Color(0xFF94A3B8)),
                  SizedBox(height: 12),
                  Text(
                    'No reports found',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.inkMuted),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Try adjusting your search criteria or wait for incoming citizen tips.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reports.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 1,
                color: AppColors.surfaceAlt,
              ),
              itemBuilder: (context, index) {
                final report = reports[index];
                return isMobile ? _buildMobileReportCard(report) : _buildTableRow(report);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildMobileReportCard(Map<String, dynamic> report) {
    final ref = (report['reference_no'] ?? 'REP-UNKNOWN').toString();
    final dateStr = formatTableDate(report['incident_date'] ?? report['created_at']);
    final location = (report['location'] ?? 'Location not specified').toString();
    final isAnon = report['is_anonymous'] == true || report['reporter_name'] == 'Anonymous';
    final reporterName = isAnon ? 'Anonymous' : (report['reporter_name'] ?? 'Citizen').toString();
    final status = normalizeStatus(report['status']);
    final isWalkIn = report['report_source'] == 'walk_in' ||
        ref.startsWith('WI-') ||
        (report['description'] ?? '').toString().contains('[Walk-In');

    return InkWell(
      onTap: () => _openReportCenterModal(report),
      child: Container(
        padding: const EdgeInsets.all(14),
        color: AppColors.surfaceCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        ref,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkPrimary,
                        ),
                      ),
                      if (isWalkIn)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.badgeBorder(const Color(0xFFF59E0B))),
                          ),
                          child: Text(
                            'Walk-In',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.inkMuted),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: getStatusBgColor(status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: getStatusTextColor(status),
                    ),
                  ),
                ),
                buildSeverityBadge(report['severity_level'] ?? detectSeverity(report['description'])),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 14, color: AppColors.inkMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: AppColors.inkSecondary, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 14, color: Color(0xFF94A3B8)),
                const SizedBox(width: 4),
                Text(
                  reporterName,
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: isAnon ? FontStyle.italic : FontStyle.normal,
                    color: AppColors.inkMuted,
                  ),
                ),
                const Text('  •  ', style: TextStyle(color: Color(0xFF94A3B8))),
                const Icon(Icons.access_time_outlined, size: 13, color: Color(0xFF94A3B8)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    dateStr,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableRow(Map<String, dynamic> report) {
    final ref = report['reference_no'] ?? 'REP-UNKNOWN';
    final dateStr = formatTableDate(report['incident_date'] ?? report['created_at']);
    final location = report['location'] ?? 'Location not specified';
    final isAnon = report['is_anonymous'] == true || report['reporter_name'] == 'Anonymous';
    final reporterName = isAnon ? 'Anonymous' : (report['reporter_name'] ?? 'Citizen');
    final status = normalizeStatus(report['status']);
    final isWalkIn = report['report_source'] == 'walk_in' ||
        ref.toString().startsWith('WI-') ||
        (report['description'] ?? '').toString().contains('[Walk-In');

    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: () => _openReportCenterModal(report),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        color: AppColors.surfaceCard,
        child: Row(
          children: [
            // Column 1: Report ID / Date
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ref,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkPrimary,
                        ),
                      ),
                      if (isWalkIn) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.badgeBorder(const Color(0xFFF59E0B))),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.directions_walk_rounded, size: 10, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
                              SizedBox(width: 2),
                              Text(
                                'Walk-In',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_outlined,
                        size: 13,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        dateStr,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Column 2: Location
            Expanded(
              flex: 4,
              child: Text(
                location,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.inkSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            // Column 3: Reporter
            Expanded(
              flex: 2,
              child: Text(
                reporterName,
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: isAnon ? FontStyle.italic : FontStyle.normal,
                  color: isAnon ? const Color(0xFF94A3B8) : AppColors.inkSecondary,
                  fontWeight: isAnon ? FontWeight.w400 : FontWeight.w500,
                ),
              ),
            ),

            // Column 4: Status (Pill Badge) & Severity
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: getStatusBgColor(status),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: getStatusTextColor(status),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    buildSeverityBadge(report['severity_level'] ?? detectSeverity(report['description'])),
                  ],
                ),
              ),
            ),

            // Column 5: Action (Arrow button)
            SizedBox(
              width: 50,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  child: const Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// REPORT ACTION CENTER MODAL (CENTER POPUP WITH BLURRED BG)
// ═══════════════════════════════════════════════════════════
class _ReportActionCenterModal extends StatefulWidget {
  final Map<String, dynamic> initialReport;
  final SupabaseClient supabase;
  final VoidCallback onReportUpdated;

  const _ReportActionCenterModal({
    required this.initialReport,
    required this.supabase,
    required this.onReportUpdated,
  });

  @override
  State<_ReportActionCenterModal> createState() => _ReportActionCenterModalState();
}

class _ReportActionCenterModalState extends State<_ReportActionCenterModal> {
  late Map<String, dynamic> _report;
  final TextEditingController _findingsCtrl = TextEditingController();
  String _selectedAgency = 'NMIS (National Meat Inspection Service)';
  String _severityLevel = 'Mild';
  bool _isSubmittingAction = false;
  bool _isEditingCompiled = false;
  bool _isExportingPdf = false;

  final List<String> _agencyOptions = [
    'Tabaco City Slaughterhouse / CVO Internal Unit',
    'NMIS (National Meat Inspection Service)',
    'Philippine National Police (PNP)',
    'City Veterinary Office Enforcement Task Force',
    'Bureau of Animal Industry (BAI)',
    'Animal Welfare NGOs (PAWS / AKF)',
    'Barangay Captain / Local Officials',
    'City Legal Office',
  ];

  @override
  void initState() {
    super.initState();
    _report = Map<String, dynamic>.from(widget.initialReport);
    _findingsCtrl.text = _report['findings'] ?? '';

    // Initialize severity level from report or auto-detect from category/description
    final rawSev = _report['severity_level']?.toString();
    if (rawSev != null && ['Mild', 'Moderate', 'Severe'].contains(rawSev)) {
      _severityLevel = rawSev;
    } else {
      _severityLevel = _IllegalSlaughterReportsViewState.detectSeverity(_report['description']);
    }

    if (_report['endorsed_to'] != null && _agencyOptions.contains(_report['endorsed_to'])) {
      _selectedAgency = _report['endorsed_to'];
    } else {
      _selectedAgency = _defaultAgencyForSeverity(_severityLevel);
    }
  }

  String _defaultAgencyForSeverity(String severity) {
    switch (severity) {
      case 'Severe':
        return 'Philippine National Police (PNP)';
      case 'Moderate':
        return 'NMIS (National Meat Inspection Service)';
      case 'Mild':
      default:
        return 'Tabaco City Slaughterhouse / CVO Internal Unit';
    }
  }

  void _onSeverityChanged(String newSev) {
    setState(() {
      _severityLevel = newSev;
      _selectedAgency = _defaultAgencyForSeverity(newSev);
    });
  }

  @override
  void dispose() {
    _findingsCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateStatus(
    String newStatus, {
    String? findings,
    String? endorsedTo,
  }) async {
    final ref = _report['reference_no'] ?? 'Report';
    final isAnon = _report['is_anonymous'] == true;
    final userId = _report['user_id'];

    setState(() => _isSubmittingAction = true);

    // Optimistically update
    setState(() {
      _report['status'] = newStatus;
      _report['severity_level'] = _severityLevel;
      if (findings != null) _report['findings'] = findings;
      if (endorsedTo != null) _report['endorsed_to'] = endorsedTo;
      if (newStatus == 'Report Compiled') {
        _report['resolved_at'] = DateTime.now().toIso8601String();
      }
    });

    try {
      final updateData = <String, dynamic>{
        'status': newStatus,
        'severity_level': _severityLevel,
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (findings != null) updateData['findings'] = findings;
      if (endorsedTo != null) updateData['endorsed_to'] = endorsedTo;
      if (newStatus == 'Report Compiled') {
        updateData['resolved_at'] = DateTime.now().toIso8601String();
      }

      // 1. Update reports table (only columns that exist in public.reports schema)
      try {
        final rId = _report['id']?.toString() ?? _report['report_id']?.toString();
        final repUpdate = <String, dynamic>{
          'status': newStatus,
          if (ref.isNotEmpty && ref != 'Report') 'reference_no': ref,
        };
        if (rId != null && rId.length > 10) {
          try {
            await widget.supabase.from('reports').update(repUpdate).eq('id', rId);
          } catch (_) {
            try {
              await widget.supabase
                  .from('reports')
                  .update({'status': newStatus}).eq('id', rId);
            } catch (_) {}
          }
        }
        if (ref.isNotEmpty && ref != 'Report') {
          try {
            await widget.supabase.from('reports').update(repUpdate).eq('reference_no', ref);
          } catch (_) {}
        }
      } catch (e) {
        debugPrint('Reports table update fallback: $e');
      }

      // 2. Mark and update ONLY admin/staff notifications matching reference_no as read and updated
      try {
        await widget.supabase
            .from('notifications')
            .update({
              'is_read': true,
              'data': {
                ..._report,
                ...updateData,
              },
            })
            .eq('reference_no', ref)
            .eq('type', 'admin_illegal_report');
      } catch (_) {}

      try {
        final notifId = _report['notification_id'];
        if (notifId != null) {
          await widget.supabase.from('notifications').update({
            'is_read': true,
            'data': {
              ..._report,
              ...updateData,
            },
          }).eq('id', notifId);
        }
      } catch (_) {}

      // 3. Dispatch status update notification & SMS alert for citizen whistleblowers
      try {
        dynamic targetUserId = userId;
        String? targetPhone = isAnon ? null : _report['contact_number']?.toString();
        final rId = _report['id']?.toString() ?? _report['report_id']?.toString();

        // Lookup user_id (and phone for non-anonymous) from reports table by id or reference_no
        if (targetUserId == null || (!isAnon && targetPhone == null)) {
          try {
            Map<String, dynamic>? repRow;
            if (rId != null && rId.length > 10) {
              repRow = await widget.supabase
                  .from('reports')
                  .select('user_id, contact_number')
                  .eq('id', rId)
                  .maybeSingle();
            }
            if (repRow == null && ref.isNotEmpty && ref != 'Report') {
              repRow = await widget.supabase
                  .from('reports')
                  .select('user_id, contact_number')
                  .eq('reference_no', ref)
                  .maybeSingle();
            }
            if (repRow != null) {
              if (targetUserId == null && repRow['user_id'] != null) {
                targetUserId = repRow['user_id'];
              }
              if (!isAnon && targetPhone == null && repRow['contact_number'] != null) {
                targetPhone = repRow['contact_number']?.toString();
              }
            }
          } catch (_) {}
        }

        // Fallback: recover user_id from the customer's report_filed notification if reports RLS/payload lacked it
        if (targetUserId == null && ref.isNotEmpty && ref != 'Report') {
          try {
            final filedNotif = await widget.supabase
                .from('notifications')
                .select('user_id')
                .eq('reference_no', ref)
                .eq('type', 'report_filed')
                .not('user_id', 'is', null)
                .limit(1)
                .maybeSingle();
            if (filedNotif != null && filedNotif['user_id'] != null) {
              targetUserId = filedNotif['user_id'];
            }
          } catch (_) {}
        }

        String notifTitle = '🚨 Illegal Slaughter Status: $newStatus';
        String msg = '';
        String smsMsg = '';

        final effectiveAgency = endorsedTo ?? _selectedAgency;

        if (newStatus == 'Acknowledged') {
          notifTitle = '🚨 Tip Acknowledged ($ref)';
          msg = 'Your hot meat tip ($ref) has been officially reviewed and acknowledged by the Tabaco City Slaughterhouse administration. Triage Level: $_severityLevel. An inspection unit is being assigned.';
          smsMsg = '[TABACO SLAUGHTERHOUSE] Notice: Report $ref has been officially ACKNOWLEDGED (Triage: $_severityLevel). Our veterinary task force is preparing verification. Thank you for your vigilance.';
        } else if (newStatus == 'Investigating') {
          notifTitle = '🔍 Investigation Dispatched ($ref)';
          msg = 'An on-site inspection team has been dispatched to investigate report ($ref) under $_severityLevel priority in coordination with $effectiveAgency. Thank you for safeguarding public meat safety.';
          smsMsg = '[TABACO SLAUGHTERHOUSE] Update ($ref): On-site inspection team dispatched (Severity: $_severityLevel) with $effectiveAgency. Investigation is actively in progress.';
        } else if (newStatus == 'Report Compiled') {
          notifTitle = '📋 Case Outcome & Action Taken ($ref)';
          final finalFindings = findings ?? 'On-site verification completed and appropriate statutory actions enforced.';
          msg = 'The investigation for report ($ref) has concluded under $_severityLevel priority.\n\nAssigned Authority: $effectiveAgency\n\nOfficial Abattoir Findings & Action Taken:\n$finalFindings\n\nThank you for your civic contribution to public health and animal welfare in Tabaco City.';
          smsMsg = '[TABACO SLAUGHTERHOUSE] Resolved ($ref): Action taken (Triage: $_severityLevel) with $effectiveAgency. Summary: $finalFindings';
        }

        final notifDataPayload = <String, dynamic>{
          'reference_no': ref,
          'status': newStatus,
          'severity_level': _severityLevel,
          'updated_at': DateTime.now().toIso8601String(),
          'sms_alert': smsMsg,
          'sms_sent': true,
          if (targetPhone != null && targetPhone.isNotEmpty) 'contact_number': targetPhone,
          'findings': ?findings,
          'endorsed_to': ?endorsedTo,
        };

        // Dispatch in-app notification for Acknowledged, Investigating, and Report Compiled
        // to the reporter's private user_id (including anonymous reporters, while keeping identity masked in Admin UI)
        final shouldNotifyCustomer = newStatus == 'Acknowledged' ||
            newStatus == 'Investigating' ||
            newStatus == 'Report Compiled';
        if (shouldNotifyCustomer && targetUserId != null && targetUserId.toString().trim().isNotEmpty) {
          await NotificationService.sendNotificationSafely(
            widget.supabase,
            userId: targetUserId,
            title: notifTitle,
            message: msg,
            type: 'report_status_update',
            referenceNo: ref,
            data: notifDataPayload,
          );
        } else if (shouldNotifyCustomer) {
          // Fallback for legacy unlinked or admin-logged reports without a user_id
          await widget.supabase.from('notifications').insert({
            'user_id': null,
            'title': notifTitle,
            'message': msg,
            'is_read': false,
            'type': 'report_status_update',
            'reference_no': ref,
            'data': notifDataPayload,
          });
        }

        // Simulate cellular SMS gateway dispatch log
        if (targetPhone != null && targetPhone.isNotEmpty) {
          debugPrint('📱 [SMS DISPATCH] Sent SMS to $targetPhone: "$smsMsg"');
        }
      } catch (e) {
        debugPrint('Notification broadcast note: $e');
      }

      widget.onReportUpdated();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report $ref updated to "$newStatus"!'),
            backgroundColor: _IllegalSlaughterReportsViewState.getStatusTextColor(newStatus),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error transitioning status: $e');
    } finally {
      if (mounted) setState(() => _isSubmittingAction = false);
    }
  }

  Future<void> _exportPdfReport() async {
    setState(() => _isExportingPdf = true);
    try {
      final pdfBytes = await IllegalSlaughterPdfGenerator.generate(report: _report);
      final ref = _report['reference_no'] ?? 'Report';
      await Printing.layoutPdf(
        name: 'Illegal_Slaughter_Report_$ref.pdf',
        onLayout: (format) async => pdfBytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating PDF: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  void _confirmDeleteReport() {
    final ref = _report['reference_no'] ?? 'Report';
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Report?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.inkPrimary)),
        content: Text('Are you sure you want to permanently delete report $ref? This will remove it from the database.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.of(dCtx).pop();
              try {
                final rId = _report['id']?.toString() ?? _report['report_id']?.toString();
                if (rId != null && rId.length > 10) {
                  try {
                    await widget.supabase.from('reports').delete().eq('id', rId);
                  } catch (_) {}
                }
                await widget.supabase.from('reports').delete().eq('reference_no', ref);
                await widget.supabase.from('notifications').delete().eq('reference_no', ref);
                final notifId = _report['notification_id'];
                if (notifId != null) {
                  await widget.supabase.from('notifications').delete().eq('id', notifId);
                }
              } catch (_) {}
              widget.onReportUpdated();
              if (mounted) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Report $ref has been deleted.'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ref = _report['reference_no'] ?? 'REP-UNKNOWN';
    final status = _IllegalSlaughterReportsViewState.normalizeStatus(_report['status']);
    final dateFormatted = _IllegalSlaughterReportsViewState.formatDetailDate(
      _report['incident_date'] ?? _report['created_at'],
    );
    final location = _report['location'] ?? 'Location not specified';
    final description = _report['description'] ?? 'No description provided.';
    final isAnon = _report['is_anonymous'] == true || _report['reporter_name'] == 'Anonymous';
    final reporterName = isAnon ? 'Anonymous Submission' : (_report['reporter_name'] ?? 'Citizen');
    final contactNum = _report['contact_number'];
    final photoUrl = _report['photo_url']?.toString();
    final isWalkIn = _report['report_source'] == 'walk_in' ||
        ref.toString().startsWith('WI-') ||
        (description).toString().contains('[Walk-In');

    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth < 620 ? screenWidth * 0.94 : 560.0;

    return Material(
      color: Colors.transparent,
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Modal Header: [REP-2024-001] [Status Pill]  ...... [Delete] [✕] ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          ref,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: _IllegalSlaughterReportsViewState.getStatusBgColor(status),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _IllegalSlaughterReportsViewState.getStatusTextColor(status),
                            ),
                          ),
                        ),
                        _IllegalSlaughterReportsViewState.buildSeverityBadge(_severityLevel),
                        if (isWalkIn)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.badgeBorder(const Color(0xFFF59E0B))),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.directions_walk_rounded, size: 12, color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D))),
                                SizedBox(width: 3),
                                Text(
                                  'Walk-In Intake',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFEF4444)),
                        tooltip: 'Delete Report',
                        splashRadius: 18,
                        onPressed: _confirmDeleteReport,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(Icons.close, size: 20, color: AppColors.inkMuted),
                        splashRadius: 18,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: AppColors.surfaceBorder),

            // ── Modal Body (Scrollable) ──
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // SECTION 1: SUBMISSION DETAILS
                    Text(
                      'SUBMISSION DETAILS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Evidence Image Container
                    _buildEvidenceBox(photoUrl),
                    const SizedBox(height: 14),

                    // Incident Details Card (Date, Location, Description, Reporter)
                    _buildIncidentCard(
                      dateFormatted: dateFormatted,
                      location: location,
                      description: description,
                      isAnon: isAnon,
                      reporterName: reporterName,
                      contactNum: contactNum,
                    ),
                    const SizedBox(height: 24),

                    // SECTION 2: ADMIN WORKFLOW & SEVERITY TRIAGE
                    Text(
                      'ADMIN WORKFLOW & SEVERITY TRIAGE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // First-look Severity Triage & Statutory Escalation Routing
                    _buildSeverityTriageCard(),
                    const SizedBox(height: 8),

                    // 3-Step Guided Stepper
                    _buildStepper(status),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // SEVERITY TRIAGE & STATUTORY GUIDANCE CARD
  // ═══════════════════════════════════════════════════════════
  Widget _buildSeverityTriageCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.policy_outlined, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'INCIDENT SEVERITY & TRIAGE LEVEL',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppColors.inkPrimary,
                      ),
                    ),
                    Text(
                      'Admin First-Look Triage: Internal Abattoir vs. Statutory Escalation',
                      style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Triage Level Selection Chips
          Row(
            children: [
              _buildSeverityChip(
                label: 'Mild',
                sublabel: 'Internal CVO',
                level: 'Mild',
                activeColor: const Color(0xFF2563EB),
                activeBg: const Color(0xFFEFF6FF),
                icon: Icons.health_and_safety_outlined,
              ),
              const SizedBox(width: 8),
              _buildSeverityChip(
                label: 'Moderate',
                sublabel: 'NMIS Crackdown',
                level: 'Moderate',
                activeColor: const Color(0xFFD97706),
                activeBg: const Color(0xFFFFFBEB),
                icon: Icons.warning_amber_rounded,
              ),
              const SizedBox(width: 8),
              _buildSeverityChip(
                label: 'Severe',
                sublabel: 'PNP Emergency',
                level: 'Severe',
                activeColor: const Color(0xFFDC2626),
                activeBg: const Color(0xFFFEF2F2),
                icon: Icons.local_police_outlined,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Dynamic Guidance Box according to _severityLevel
          _buildTriageGuidanceBox(),
        ],
      ),
    );
  }

  Widget _buildSeverityChip({
    required String label,
    required String sublabel,
    required String level,
    required Color activeColor,
    required Color activeBg,
    required IconData icon,
  }) {
    final isSelected = _severityLevel == level;
    return Expanded(
      child: InkWell(
        onTap: () => _onSeverityChanged(level),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? activeColor : AppColors.surfaceBorder,
              width: isSelected ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 14, color: isSelected ? activeColor : AppColors.inkMuted),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? activeColor : AppColors.inkSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                sublabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected ? activeColor.withValues(alpha: 0.85) : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTriageGuidanceBox() {
    if (_severityLevel == 'Severe') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.badgeBg(const Color(0xFFFEF2F2), const Color(0xFFEF4444)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.badgeBorder(const Color(0xFFEF4444))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_police, size: 16, color: Color(0xFFDC2626)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'PNP & Law Enforcement Direct Escalation (Active Crime)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.badgeFg(const Color(0xFF991B1B), const Color(0xFFFCA5A5))),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'For ongoing dog/cat meat trade (RA 9482), active animal torture/cruelty (RA 8485 / RA 10631), or clandestine operations requiring immediate field intervention and rescue.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF7F1D1D), height: 1.35),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• 1. Emergency Call: Contact Tabaco PNP directly for immediate police dispatch.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.badgeFg(const Color(0xFF991B1B), const Color(0xFFFCA5A5)))),
                  SizedBox(height: 2),
                  Text('• 2. Police Blotter: File formal incident blotter citing RA 8485/10631 or RA 9482.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                  SizedBox(height: 2),
                  Text('• 3. SMS Alternative: Text PNP <message> to 2920 for non-emergencies.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                  SizedBox(height: 2),
                  Text('• 4. Coordination: Alert BAI and Animal Welfare NGOs (PAWS/AKF) for animal custody.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: const [
                Icon(Icons.check_circle_outline, size: 13, color: Color(0xFFDC2626)),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Recommended Action: Endorse to Philippine National Police (PNP)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else if (_severityLevel == 'Moderate') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.badgeBg(const Color(0xFFFFFBEB), const Color(0xFFF59E0B)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.badgeBorder(const Color(0xFFF59E0B))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.business_center_outlined, size: 16, color: Color(0xFFD97706)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'NMIS Administrative & Regulatory Crackdown',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D))),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'For commercial backyard slaughterhouses, transport of uninspected "hot meat" (mane-mane), undocumented frozen goods, or prohibited slaughter of carabaos (EO 626-A) / horses.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF78350F), height: 1.35),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFCD34D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• 1. Official Complaint Form: Fill out NMIS ADR Form No. 1 (Information Sheet).', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.badgeFg(const Color(0xFF92400E), const Color(0xFFFCD34D)))),
                  SizedBox(height: 2),
                  Text('• 2. Formal Submission: Email completed dossier to nmis@nmis.gov.ph.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                  SizedBox(height: 2),
                  Text('• 3. Phone Hotline: Reach NMIS Central Office at (02) 8924-7980.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                  SizedBox(height: 2),
                  Text('• 4. Regional Deployment: Coordinate with RTOC Region 5 for field raid.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: const [
                Icon(Icons.check_circle_outline, size: 13, color: Color(0xFFD97706)),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Recommended Action: Endorse to NMIS (National Meat Inspection Service)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else {
      // Mild
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.badgeBg(const Color(0xFFF0FDF4), const Color(0xFF10B981)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFBBF7D0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.verified_outlined, size: 16, color: Color(0xFF16A34A)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Slaughterhouse & CVO Internal Resolution',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF166534)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'The situation is not severe: minor non-compliances, neighbor inquiries, or isolated non-commercial home slaughter. Handled directly by the Tabaco City Slaughterhouse administration.',
              style: TextStyle(fontSize: 11.5, color: AppColors.accentEmerald, height: 1.35),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• 1. Routine Verification: Abattoir inspectors visit the site during routine patrol.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF166534))),
                  SizedBox(height: 2),
                  Text('• 2. Corrective Advisory: Provide livestock owner with official Slaughterhouse Ordinance guidelines.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                  SizedBox(height: 2),
                  Text('• 3. Internal Logging: Record findings in local abattoir logs without external police action.', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: const [
                Icon(Icons.check_circle_outline, size: 13, color: Color(0xFF16A34A)),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Recommended Action: Tabaco City Slaughterhouse / CVO Internal Unit',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF166534)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
  }

  // ═══════════════════════════════════════════════════════════
  // EVIDENCE BOX
  // ═══════════════════════════════════════════════════════════
  Widget _buildEvidenceBox(String? photoUrl) {
    if (photoUrl != null && photoUrl.isNotEmpty) {
      return Container(
        height: 190,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              photoUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _buildPlaceholderEvidence(),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_camera, size: 12, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Evidence Photo',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildPlaceholderEvidence();
  }

  Widget _buildPlaceholderEvidence() {
    return Container(
      height: 170,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.image_outlined, size: 16, color: Color(0xFF94A3B8)),
              SizedBox(width: 6),
              Text(
                'Evidence',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkMuted,
                ),
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.photo_outlined, size: 36, color: AppColors.surfaceBorderInput),
                  SizedBox(height: 6),
                  Text(
                    'No photo evidence uploaded',
                    style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // INCIDENT DETAILS CARD
  // ═══════════════════════════════════════════════════════════
  Widget _buildIncidentCard({
    required String dateFormatted,
    required String location,
    required String description,
    required bool isAnon,
    required String reporterName,
    String? contactNum,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date & Time
          Row(
            children: [
              Icon(Icons.access_time, size: 14, color: AppColors.inkMuted),
              SizedBox(width: 6),
              Text(
                'Date & Time',
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            dateFormatted,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 14),

          // Location
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 14, color: AppColors.inkMuted),
              SizedBox(width: 6),
              Text(
                'Location',
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            location,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 14),

          // Description
          Text(
            'Description',
            style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Text(
              description,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSecondary,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),

          Divider(height: 1, thickness: 1, color: AppColors.surfaceBorder),
          const SizedBox(height: 12),

          // Reporter Information
          Text(
            'Reporter Information',
            style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                isAnon ? Icons.shield_outlined : Icons.person_outline,
                size: 16,
                color: AppColors.inkMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reporterName + (contactNum != null && contactNum.isNotEmpty ? ' ($contactNum)' : ''),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // 3-STEP ADMIN WORKFLOW STEPPER
  // ═══════════════════════════════════════════════════════════
  Widget _buildStepper(String currentStatus) {
    final isAcknowledged = currentStatus == 'Acknowledged' ||
        currentStatus == 'Investigating' ||
        currentStatus == 'Report Compiled';
    final isInvestigating = currentStatus == 'Investigating' || currentStatus == 'Report Compiled';
    final isCompiled = currentStatus == 'Report Compiled';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── STEP 1: Acknowledge Report ──
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepCircle(
              isCompleted: isAcknowledged,
              color: const Color(0xFF2563EB),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. Acknowledge Report',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Mark this report as received by the admin team.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                  if (currentStatus == 'Pending Review') ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 38,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A), // Dark Navy
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _isSubmittingAction
                            ? null
                            : () => _updateStatus('Acknowledged'),
                        child: _isSubmittingAction
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text(
                                'Acknowledge Now',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),

        // Connecting Line
        Padding(
          padding: const EdgeInsets.only(left: 11),
          child: Container(
            width: 2,
            height: currentStatus == 'Pending Review' ? 44 : 32,
            color: AppColors.surfaceBorder,
          ),
        ),

        // ── STEP 2: Start Investigation ──
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepCircle(
              isCompleted: isInvestigating,
              color: const Color(0xFFD946EF), // Magenta
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '2. Start Investigation',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Assign inspectors to verify the claims on-site.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                  if (currentStatus == 'Acknowledged') ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 38,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF000B8), // Bright Magenta
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _isSubmittingAction
                            ? null
                            : () => _updateStatus('Investigating'),
                        child: _isSubmittingAction
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text(
                                'Begin Investigation',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),

        // Connecting Line
        Padding(
          padding: const EdgeInsets.only(left: 11),
          child: Container(
            width: 2,
            height: currentStatus == 'Acknowledged' ? 44 : 32,
            color: AppColors.surfaceBorder,
          ),
        ),

        // ── STEP 3: Compile Formal Report ──
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepCircle(
              isCompleted: isCompiled,
              color: const Color(0xFF10B981), // Mint / Green
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '3. Compile Formal Report',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Document findings and forward to authorities.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),

                  // If currently Investigating: Show input card + File button
                  if (currentStatus == 'Investigating') ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Investigation Findings',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _findingsCtrl,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            inputFormatters: const [SentencesCapitalizationFormatter()],
                            style: TextStyle(fontSize: 13, color: AppColors.inkPrimary),
                            decoration: InputDecoration(
                              hintText: 'Enter details from the on-site visit...',
                              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                              fillColor: AppColors.surfaceAlt,
                              filled: true,
                              isDense: true,
                              contentPadding: const EdgeInsets.all(12),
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
                                borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          Text(
                            'Forward To',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceCard,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.surfaceBorderInput),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedAgency,
                                isExpanded: true,
                                icon: Icon(Icons.keyboard_arrow_down, color: AppColors.inkMuted),
                                style: TextStyle(fontSize: 13, color: AppColors.inkPrimary),
                                items: _agencyOptions.map((agency) {
                                  return DropdownMenuItem<String>(
                                    value: agency,
                                    child: Text(agency),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedAgency = val);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Complete & File Report Button
                          SizedBox(
                            width: double.infinity,
                            height: 42,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
                              label: _isSubmittingAction
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text(
                                      'Complete & File Report',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF34D399), // Mint Green
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: _isSubmittingAction
                                  ? null
                                  : () {
                                      final findings = _findingsCtrl.text.trim();
                                      _updateStatus(
                                        'Report Compiled',
                                        findings: findings.isEmpty
                                            ? 'Investigation completed and verified on-site.'
                                            : findings,
                                        endorsedTo: _selectedAgency,
                                      );
                                    },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // ── If Report Compiled: Show completed dossier card + ACTIONS ──
                  if (currentStatus == 'Report Compiled') ...[
                    const SizedBox(height: 14),
                    if (!_isEditingCompiled) ...[
                      // Summary Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.badgeBg(const Color(0xFFF0FDF4), const Color(0xFF10B981)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: const [
                                Icon(Icons.check_circle, size: 18, color: Color(0xFF16A34A)),
                                SizedBox(width: 8),
                                Text(
                                  'Report Completed & Officially Filed',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ],
                            ),
                            if (_report['findings'] != null && _report['findings'].toString().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(
                                'Investigation Findings:',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.inkSecondary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_report['findings']}',
                                style: TextStyle(fontSize: 12.5, color: AppColors.inkPrimary, height: 1.35),
                              ),
                            ],
                            if (_report['endorsed_to'] != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    'Forwarded To: ',
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.inkSecondary),
                                  ),
                                  Expanded(
                                    child: Text(
                                      '${_report['endorsed_to']}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── Report Compiled ACTIONS ──
                      // 1. Primary Action: Print / Download Official PDF Report
                      SizedBox(
                        width: double.infinity,
                        height: 42,
                        child: ElevatedButton.icon(
                          icon: _isExportingPdf
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                          label: Text(
                            _isExportingPdf ? 'Preparing Document...' : 'Print / Export Official Dossier (PDF)',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A), // Dark navy
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _isExportingPdf ? null : _exportPdfReport,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 2. Secondary Actions: Edit Findings & Reopen Investigation
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.edit_note, size: 18),
                              label: const Text('Edit Findings', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF334155),
                                side: BorderSide(color: AppColors.surfaceBorderInput),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () {
                                setState(() {
                                  _findingsCtrl.text = _report['findings'] ?? '';
                                  _isEditingCompiled = true;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.refresh, size: 16, color: Color(0xFFC026D3)),
                              label: const Text('Reopen Case', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFFC026D3))),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFF0ABFC)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () {
                                _updateStatus('Investigating');
                              },
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      // ── Edit Mode for Compiled Report ──
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Edit Investigation Findings',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _findingsCtrl,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              inputFormatters: const [SentencesCapitalizationFormatter()],
                              style: TextStyle(fontSize: 13, color: AppColors.inkPrimary),
                              decoration: InputDecoration(
                                hintText: 'Update findings from the case...',
                                fillColor: AppColors.surfaceAlt,
                                filled: true,
                                isDense: true,
                                contentPadding: const EdgeInsets.all(12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: AppColors.surfaceBorderInput),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Forward To',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceCard,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.surfaceBorderInput),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedAgency,
                                  isExpanded: true,
                                  icon: Icon(Icons.keyboard_arrow_down, color: AppColors.inkMuted),
                                  style: TextStyle(fontSize: 13, color: AppColors.inkPrimary),
                                  items: _agencyOptions.map((agency) {
                                    return DropdownMenuItem<String>(
                                      value: agency,
                                      child: Text(agency),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedAgency = val);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    onPressed: () {
                                      _updateStatus(
                                        'Report Compiled',
                                        findings: _findingsCtrl.text.trim(),
                                        endorsedTo: _selectedAgency,
                                      );
                                      setState(() => _isEditingCompiled = false);
                                    },
                                    child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () => setState(() => _isEditingCompiled = false),
                                  child: const Text('Cancel'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepCircle({
    required bool isCompleted,
    required Color color,
  }) {
    if (isCompleted) {
      return Icon(
        Icons.check_circle_outline,
        color: color,
        size: 24,
      );
    }
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.surfaceBorderInput, width: 2),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// LOG WALK-IN REPORT MODAL DIALOG
// ═══════════════════════════════════════════════════════════════
class _WalkInReportDialog extends StatefulWidget {
  final SupabaseClient supabase;
  final VoidCallback onReportSubmitted;

  const _WalkInReportDialog({
    required this.supabase,
    required this.onReportSubmitted,
  });

  @override
  State<_WalkInReportDialog> createState() => _WalkInReportDialogState();
}

class _WalkInReportDialogState extends State<_WalkInReportDialog> {
  final _formKey = GlobalKey<FormState>();

  static const List<String> _violationCategories = [
    '"Hot Meat" Operations (Clandestine Slaughter)',
    'The Dog and Cat Meat Trade',
    'Slaughter of Prohibited Livestock (Carabao/Horse)',
    'Severe Animal Cruelty & Torture During Slaughter',
    'General / Other Illegal Slaughter Violation',
  ];

  static const List<String> _initialStatuses = [
    'Acknowledged',
    'Pending Review',
    'Investigating',
  ];

  bool _isRegisteredClient = true;
  bool _isLoadingClients = true;
  List<Map<String, dynamic>> _allClients = [];
  List<Map<String, dynamic>> _filteredClients = [];
  Map<String, dynamic>? _selectedClient;

  final TextEditingController _clientSearchCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _idTypeCtrl = TextEditingController();

  late String _selectedCategory;
  late String _selectedStatus;
  final TextEditingController _locationCtrl = TextEditingController();
  final TextEditingController _dateCtrl = TextEditingController();
  final TextEditingController _descriptionCtrl = TextEditingController();
  final TextEditingController _receivingOfficerCtrl = TextEditingController();

  Uint8List? _evidenceBytes;
  String? _evidenceFileName;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = _violationCategories.first;
    _selectedStatus = 'Acknowledged'; // Standard for in-person walk-ins
    _dateCtrl.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
    _initOfficerName();
    _fetchClients();
  }

  @override
  void dispose() {
    _clientSearchCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _idTypeCtrl.dispose();
    _locationCtrl.dispose();
    _dateCtrl.dispose();
    _descriptionCtrl.dispose();
    _receivingOfficerCtrl.dispose();
    super.dispose();
  }

  void _initOfficerName() {
    final user = widget.supabase.auth.currentUser;
    final metaName = user?.userMetadata?['full_name'] as String?;
    if (metaName != null && metaName.trim().isNotEmpty) {
      _receivingOfficerCtrl.text = metaName.trim();
    } else {
      _receivingOfficerCtrl.text = 'Abattoir Intake Officer';
    }
  }

  Future<void> _fetchClients() async {
    try {
      final res = await widget.supabase
          .from('profiles')
          .select('id, display_name, phone_number, address, email, role');
      final list = <Map<String, dynamic>>[];
      for (final item in res) {
        final m = Map<String, dynamic>.from(item);
        final name = (m['display_name'] ?? m['email'] ?? '').toString().trim();
        if (name.isNotEmpty) {
          list.add({
            'id': m['id'],
            'name': name,
            'phone': m['phone_number'] ?? '',
            'address': m['address'] ?? '',
            'role': m['role'] ?? 'client',
            'email': m['email'] ?? '',
          });
        }
      }

      // Also merge registered dealers if available
      try {
        final dealers = await widget.supabase
            .from('regular_dealers')
            .select('id, dealer_name, contact_number, stall_address, dealer_code');
        for (final d in dealers) {
          final dm = Map<String, dynamic>.from(d);
          final dName = (dm['dealer_name'] ?? '').toString().trim();
          if (dName.isNotEmpty &&
              !list.any((c) => c['name'].toLowerCase() == dName.toLowerCase())) {
            list.add({
              'id': null,
              'name': dName,
              'phone': dm['contact_number'] ?? '',
              'address': dm['stall_address'] ?? 'Tabaco Public Market',
              'role': 'Regular Meat Dealer',
              'email': '',
            });
          }
        }
      } catch (_) {}

      list.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

      if (mounted) {
        setState(() {
          _allClients = list;
          _filteredClients = list;
          _isLoadingClients = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClients = false);
    }
  }

  void _onSearchClients(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filteredClients = _allClients;
      } else {
        _filteredClients = _allClients.where((c) {
          final name = (c['name'] as String).toLowerCase();
          final phone = (c['phone'] as String).toLowerCase();
          final addr = (c['address'] as String).toLowerCase();
          return name.contains(q) || phone.contains(q) || addr.contains(q);
        }).toList();
      }
    });
  }

  void _selectClient(Map<String, dynamic> client) {
    setState(() {
      _selectedClient = client;
      _nameCtrl.text = client['name'] ?? '';
      _phoneCtrl.text = client['phone'] ?? '';
      _addressCtrl.text = client['address'] ?? '';
      _clientSearchCtrl.clear();
      _filteredClients = _allClients;
    });
  }

  void _clearSelectedClient() {
    setState(() {
      _selectedClient = null;
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _addressCtrl.clear();
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFEF4444),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _pickEvidence() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final f = result.files.first;
        if (f.bytes != null) {
          setState(() {
            _evidenceBytes = f.bytes;
            _evidenceFileName = f.name;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File selection error: $e')),
        );
      }
    }
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isRegisteredClient && _selectedClient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a registered client/dealer or switch to Manual Walk-In Citizen.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // 1. Upload photo if present
      String? photoUrl;
      if (_evidenceBytes != null && _evidenceFileName != null) {
        final ext = _evidenceFileName!.split('.').last.toLowerCase();
        final contentType = ext == 'pdf'
            ? 'application/pdf'
            : (ext == 'png' ? 'image/png' : 'image/jpeg');
        final storagePath = 'walk_in/${DateTime.now().millisecondsSinceEpoch}_$_evidenceFileName';

        try {
          await widget.supabase.storage.from('report-evidence').uploadBinary(
                storagePath,
                _evidenceBytes!,
                fileOptions: FileOptions(upsert: true, contentType: contentType),
              );
          photoUrl = widget.supabase.storage.from('report-evidence').getPublicUrl(storagePath);
        } catch (_) {
          try {
            await widget.supabase.storage.from('request-documents').uploadBinary(
                  storagePath,
                  _evidenceBytes!,
                  fileOptions: FileOptions(upsert: true, contentType: contentType),
                );
            photoUrl = widget.supabase.storage.from('request-documents').getPublicUrl(storagePath);
          } catch (_) {}
        }
      }

      // 2. Reference Number
      final randSuffix = (math.Random().nextInt(9000) + 1000).toString();
      final refNo = 'WI-RPT-${DateTime.now().year}-$randSuffix';

      final officer = _receivingOfficerCtrl.text.trim();
      final idInfo = _idTypeCtrl.text.trim();
      final fullDesc = '[Walk-In Intake | Officer: ${officer.isNotEmpty ? officer : "Desk Staff"}] '
          '[Category: $_selectedCategory] '
          '${_descriptionCtrl.text.trim()}'
          '${idInfo.isNotEmpty ? " | Valid ID: $idInfo" : ""}'
          '${_addressCtrl.text.trim().isNotEmpty ? " | Reporter Address: ${_addressCtrl.text.trim()}" : ""}';

      // 3. Insert report
      final inserted = await widget.supabase.from('reports').insert({
        'user_id': _selectedClient != null ? _selectedClient!['id'] : null,
        'location': _locationCtrl.text.trim(),
        'incident_date': _dateCtrl.text.trim(),
        'description': fullDesc,
        'photo_url': photoUrl,
        'is_anonymous': false,
        'reporter_name': _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Walk-In Citizen',
        'contact_number': _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
        'status': _selectedStatus,
        'reference_no': refNo,
      }).select().single();

      // 4. Notifications
      try {
        await widget.supabase.from('notifications').insert({
          'user_id': null, // broadcast to all staff
          'title': '🚨 Walk-In Report Logged: $_selectedCategory ($refNo)',
          'message': 'Walk-in citizen complaint logged at the abattoir counter.\nRef: $refNo\nReporter: ${_nameCtrl.text.trim()}\nLocation: ${_locationCtrl.text.trim()}\nOfficer: $officer',
          'is_read': false,
          'type': 'admin_illegal_report',
          'reference_no': refNo,
          'data': {
            'reference_no': refNo,
            'report_id': inserted['id'],
            'report_source': 'walk_in',
            'violation_category': _selectedCategory,
            'location': _locationCtrl.text.trim(),
            'incident_date': _dateCtrl.text.trim(),
            'reporter_name': _nameCtrl.text.trim(),
            'contact_number': _phoneCtrl.text.trim(),
            'status': _selectedStatus,
            'receiving_officer': officer,
          },
        });

        if (_selectedClient != null && _selectedClient!['id'] != null) {
          await widget.supabase.from('notifications').insert({
            'user_id': _selectedClient!['id'],
            'title': '✅ Walk-In Report Recorded ($refNo)',
            'message': 'Your in-person report regarding "$_selectedCategory" filed at Tabaco City Slaughterhouse has been recorded.\nRef: $refNo\nStatus: $_selectedStatus',
            'is_read': false,
            'type': 'report_filed',
            'reference_no': refNo,
            'data': {
              'reference_no': refNo,
              'report_id': inserted['id'],
              'report_source': 'walk_in',
              'status': _selectedStatus,
            },
          });
        }
      } catch (e) {
        debugPrint('Notification insert error: $e');
      }

      if (mounted) {
        Navigator.of(context).pop();
        widget.onReportSubmitted();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Walk-In Report $refNo logged successfully!'),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit report: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  InputDecoration _fieldDeco(String hint, {IconData? prefixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 17, color: AppColors.inkMuted) : null,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      filled: true,
      fillColor: AppColors.surfaceAlt,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.surfaceBorderInput),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.surfaceBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.6),
      ),
    );
  }

  Widget _sectionTitle(String text, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFFEF4444)),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: AppColors.inkPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth < 740 ? screenWidth * 0.95 : 680.0;

    return Material(
      color: Colors.transparent,
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              color: const Color(0xFFFFF1F2),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.person_add_alt_1_rounded, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Log Walk-In Illegal Slaughter Report',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Document an in-person citizen complaint or hot meat tip filed directly at the abattoir counter.',
                          style: TextStyle(fontSize: 11.5, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 20, color: AppColors.inkMuted),
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFFECDD3)),

            // ── Scrollable Body ──
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // SECTION 1: REPORTER IDENTITY
                      _sectionTitle('1. REPORTER CREDENTIALS & IDENTITY', Icons.badge_outlined),
                      const SizedBox(height: 10),

                      // Mode Switcher Tabs
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _isSubmitting
                                    ? null
                                    : () {
                                        setState(() {
                                          _isRegisteredClient = true;
                                        });
                                      },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: _isRegisteredClient ? Colors.white : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: _isRegisteredClient
                                        ? [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.05),
                                              blurRadius: 4,
                                              offset: const Offset(0, 1),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.person_search_rounded,
                                        size: 16,
                                        color: _isRegisteredClient ? const Color(0xFFEF4444) : AppColors.inkMuted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Registered Client / Dealer',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: _isRegisteredClient ? FontWeight.w700 : FontWeight.w500,
                                          color: _isRegisteredClient ? AppColors.inkPrimary : AppColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: InkWell(
                                onTap: _isSubmitting
                                    ? null
                                    : () {
                                        setState(() {
                                          _isRegisteredClient = false;
                                          _clearSelectedClient();
                                        });
                                      },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: !_isRegisteredClient ? Colors.white : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: !_isRegisteredClient
                                        ? [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.05),
                                              blurRadius: 4,
                                              offset: const Offset(0, 1),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.edit_note_rounded,
                                        size: 16,
                                        color: !_isRegisteredClient ? const Color(0xFFEF4444) : AppColors.inkMuted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Manual Walk-In Citizen',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: !_isRegisteredClient ? FontWeight.w700 : FontWeight.w500,
                                          color: !_isRegisteredClient ? AppColors.inkPrimary : AppColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tab 1: Registered Client Selector
                      if (_isRegisteredClient) ...[
                        if (_selectedClient == null) ...[
                          TextField(
                            controller: _clientSearchCtrl,
                            onChanged: _onSearchClients,
                            decoration: _fieldDeco('Search registered client by name, phone, or barangay...', prefixIcon: Icons.search),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 140,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceAlt,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.surfaceBorder),
                            ),
                            child: _isLoadingClients
                                ? const Center(child: CircularProgressIndicator(color: Color(0xFFEF4444), strokeWidth: 2))
                                : _filteredClients.isEmpty
                                    ? const Center(
                                        child: Text(
                                          'No matching registered clients found.\nTry manual walk-in entry instead.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                                        ),
                                      )
                                    : ListView.separated(
                                        itemCount: _filteredClients.length,
                                        separatorBuilder: (context, index) => Divider(height: 1, thickness: 1, color: AppColors.surfaceAlt),
                                        itemBuilder: (ctx, i) {
                                          final c = _filteredClients[i];
                                          return ListTile(
                                            dense: true,
                                            visualDensity: VisualDensity.compact,
                                            leading: CircleAvatar(
                                              radius: 14,
                                              backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                              child: Text(
                                                (c['name'] as String).substring(0, 1).toUpperCase(),
                                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFEF4444)),
                                              ),
                                            ),
                                            title: Text(
                                              c['name'],
                                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
                                            ),
                                            subtitle: Text(
                                              '${c['phone']} • ${c['address']}',
                                              style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            trailing: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.surfaceBorder,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                c['role'].toString().toUpperCase(),
                                                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppColors.inkSecondary),
                                              ),
                                            ),
                                            onTap: () => _selectClient(c),
                                          );
                                        },
                                      ),
                          ),
                        ] else ...[
                          // Card showing selected client credentials
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.badgeBg(const Color(0xFFF0FDF4), const Color(0xFF10B981)),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF86EFAC)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF22C55E),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.check, size: 16, color: Colors.white),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            _selectedClient!['name'],
                                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.badgeBg(const Color(0xFFDCFCE7), const Color(0xFF10B981)),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              _selectedClient!['role'].toString().toUpperCase(),
                                              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '📞 ${_selectedClient!['phone']}   📍 ${_selectedClient!['address']}',
                                        style: TextStyle(fontSize: 11.5, color: AppColors.inkSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _clearSelectedClient,
                                  icon: const Icon(Icons.edit, size: 14, color: Color(0xFF15803D)),
                                  label: const Text('Change', style: TextStyle(fontSize: 11.5, color: Color(0xFF15803D), fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ] else ...[
                        // Tab 2: Manual Walk-In Citizen Form Fields
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: _nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: const [WordsCapitalizationFormatter()],
                                decoration: _fieldDeco('Full Legal Name *', prefixIcon: Icons.person_outline),
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                inputFormatters: [PhoneNumberFormatter()],
                                decoration: _fieldDeco('Contact Number (e.g. 0917-123-4567)', prefixIcon: Icons.phone_outlined),
                                validator: (v) {
                                  final val = (v ?? '').trim();
                                  if (val.isEmpty) return null;
                                  return PhoneNumberFormatter.isValidExact11(val)
                                      ? null
                                      : 'Must be exactly 11 digits';
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: _addressCtrl,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: const [WordsCapitalizationFormatter()],
                                decoration: _fieldDeco('Barangay / Address in Tabaco City', prefixIcon: Icons.home_outlined),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: _idTypeCtrl,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: const [WordsCapitalizationFormatter()],
                                decoration: _fieldDeco('Valid ID Presented (Optional)', prefixIcon: Icons.badge_outlined),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),

                      // SECTION 2: INCIDENT & VIOLATION DETAILS
                      _sectionTitle('2. INCIDENT & VIOLATION SPECIFICATIONS', Icons.warning_amber_rounded),
                      const SizedBox(height: 10),

                      // Violation Category Dropdown
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedCategory,
                            isExpanded: true,
                            icon: const Icon(Icons.arrow_drop_down, color: Color(0xFFEF4444)),
                            style: TextStyle(fontSize: 13, color: AppColors.inkPrimary, fontWeight: FontWeight.w600),
                            items: _violationCategories.map((c) {
                              return DropdownMenuItem(
                                value: c,
                                child: Text(c, overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: _isSubmitting ? null : (v) {
                              if (v != null) setState(() => _selectedCategory = v);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Incident Location & Date
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _locationCtrl,
                              textCapitalization: TextCapitalization.words,
                              inputFormatters: const [WordsCapitalizationFormatter()],
                              decoration: _fieldDeco('Incident Location (Barangay / Street / Landmark) *', prefixIcon: Icons.location_on_outlined),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Location is required' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: InkWell(
                              onTap: _isSubmitting ? null : _pickDate,
                              child: IgnorePointer(
                                child: TextFormField(
                                  controller: _dateCtrl,
                                  decoration: _fieldDeco('Date of Incident *', prefixIcon: Icons.calendar_today_outlined),
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Detailed Description / Observations
                      TextFormField(
                        controller: _descriptionCtrl,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: const [SentencesCapitalizationFormatter()],
                        decoration: _fieldDeco('Describe observed illegal slaughter activity, head count, vehicles, or suspects *'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Description is required' : null,
                      ),
                      const SizedBox(height: 20),

                      // SECTION 3: ADMINISTRATIVE PROCESSING
                      _sectionTitle('3. ADMINISTRATIVE PROCESSING & EVIDENCE', Icons.admin_panel_settings_outlined),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _receivingOfficerCtrl,
                              textCapitalization: TextCapitalization.words,
                              inputFormatters: const [WordsCapitalizationFormatter()],
                              decoration: _fieldDeco('Receiving Abattoir Officer *', prefixIcon: Icons.shield_outlined),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Officer name is required' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceAlt,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.surfaceBorder),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedStatus,
                                  isExpanded: true,
                                  icon: const Icon(Icons.arrow_drop_down, color: Color(0xFFEF4444)),
                                  style: TextStyle(fontSize: 12.5, color: AppColors.inkPrimary, fontWeight: FontWeight.w600),
                                  items: _initialStatuses.map((s) {
                                    return DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    );
                                  }).toList(),
                                  onChanged: _isSubmitting ? null : (v) {
                                    if (v != null) setState(() => _selectedStatus = v);
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Evidence Attachment Button
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.attach_file, size: 18, color: AppColors.inkMuted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _evidenceFileName != null ? 'Attached: $_evidenceFileName' : 'Attach Photo or Supporting Document (Optional)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: _evidenceFileName != null ? FontWeight.bold : FontWeight.normal,
                                  color: _evidenceFileName != null ? AppColors.inkPrimary : const Color(0xFF94A3B8),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_evidenceFileName != null)
                              IconButton(
                                icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                                onPressed: () {
                                  setState(() {
                                    _evidenceBytes = null;
                                    _evidenceFileName = null;
                                  });
                                },
                              )
                            else
                              OutlinedButton.icon(
                                onPressed: _isSubmitting ? null : _pickEvidence,
                                icon: const Icon(Icons.upload_file, size: 14),
                                label: const Text('Browse File', style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  side: BorderSide(color: AppColors.surfaceBorderInput),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, thickness: 1, color: AppColors.surfaceBorder),

            // ── Modal Actions Footer ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF475569),
                      side: BorderSide(color: AppColors.surfaceBorderInput),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _submitReport,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded, size: 16),
                    label: Text(
                      _isSubmitting ? 'Submitting...' : 'Log Walk-In Report',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
