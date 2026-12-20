import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Embeddable real-time Complaint Status Tracker shown inside
/// Report Illegal Slaughter -> "My Reports (Track)" tab.
class ComplaintTrackerListView extends StatefulWidget {
  const ComplaintTrackerListView({super.key});

  @override
  State<ComplaintTrackerListView> createState() => _ComplaintTrackerListViewState();
}

class _ComplaintTrackerListViewState extends State<ComplaintTrackerListView> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _reports = [];
  bool _isLoading = true;
  String? _error;
  String _filter = 'All'; // 'All' | 'Active' | 'Compiled'
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadReports();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    if (_channel != null) {
      _supabase.removeChannel(_channel!);
      _channel = null;
    }
    super.dispose();
  }

  void _subscribeRealtime() {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return;
    _channel = _supabase
        .channel('public:complaint_tracker:$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reports',
          callback: (_) {
            if (mounted) _loadReports(silent: true);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          callback: (_) {
            if (mounted) _loadReports(silent: true);
          },
        )
        .subscribe();
  }

  static String _buildShortRef(Map<String, dynamic> row) {
    final existingRef = (row['reference_no'] ?? row['reference_number'] ?? row['tracking_code'] ?? '')
        .toString()
        .trim();
    if (existingRef.isNotEmpty && existingRef.length <= 24) {
      return existingRef;
    }
    final idStr = (row['id'] ?? '').toString().trim();
    final shortId = idStr.length >= 8
        ? idStr.substring(0, 8).toUpperCase()
        : (idStr.isEmpty ? '00000000' : idStr.toUpperCase());
    final rawDate = (row['incident_date'] ?? row['created_at'] ?? '2026').toString();
    final yearMatch = RegExp(r'(20\d{2})').firstMatch(rawDate);
    final year = yearMatch?.group(1) ?? DateTime.now().year.toString();
    return 'RPT-$year-$shortId';
  }

  /// Maps raw status strings to 0..3:
  /// 0 = Submitted, 1 = Acknowledged, 2 = Investigating, 3 = Report Compiled
  static int _statusStepIndex(String rawStatus) {
    final s = rawStatus.trim().toLowerCase();
    if (s.contains('compiled') ||
        s.contains('resolved') ||
        s.contains('closed') ||
        s.contains('completed') ||
        s.contains('action taken') ||
        s.contains('action_taken') ||
        s.contains('endorsed')) {
      return 3;
    }
    if (s.contains('investigat') ||
        s.contains('dispatch') ||
        s.contains('inspection') ||
        s.contains('progress')) {
      return 2;
    }
    if (s.contains('acknowledg') || s.contains('verified') || s.contains('validated')) {
      return 1;
    }
    return 0;
  }

  static String _statusLabel(int step) {
    switch (step) {
      case 1:
        return 'Acknowledged';
      case 2:
        return 'Investigating';
      case 3:
        return 'Report Compiled';
      default:
        return 'Submitted';
    }
  }

  static Color _statusColor(int step) {
    switch (step) {
      case 1:
        return const Color(0xFF1D4ED8);
      case 2:
        return const Color(0xFFB45309);
      case 3:
        return const Color(0xFF15803D);
      default:
        return const Color(0xFF475569);
    }
  }

  static Color _statusBg(int step) {
    switch (step) {
      case 1:
        return const Color(0xFFDBEAFE);
      case 2:
        return const Color(0xFFFEF3C7);
      case 3:
        return const Color(0xFFDCFCE7);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  Future<void> _loadReports({bool silent = false}) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _reports = [];
          _isLoading = false;
        });
      }
      return;
    }

    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      // 1. Load user's reports from public.reports
      final rows = await _supabase
          .from('reports')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final List<Map<String, dynamic>> merged = [];
      for (final raw in (rows as List)) {
        final m = Map<String, dynamic>.from(raw as Map);
        m['_short_ref'] = _buildShortRef(m);
        m['_submitted_at'] = m['created_at'] ?? m['incident_date'];
        merged.add(m);
      }

      // 2. Overlay latest workflow status, findings, endorsed agency & stage timestamps
      //    from public.notifications (mirrors Admin Panel's IllegalSlaughterReportsView)
      try {
        final notifRows = await _supabase
            .from('notifications')
            .select()
            .eq('user_id', user.id)
            .inFilter('type', [
              'report_filed',
              'report_status_update',
              'report_investigating',
              'report_resolved',
              'admin_illegal_report',
            ])
            .order('created_at', ascending: true);

        for (final rawN in (notifRows as List)) {
          final n = Map<String, dynamic>.from(rawN as Map);
          final data = n['data'] is Map
              ? Map<String, dynamic>.from(n['data'] as Map)
              : <String, dynamic>{};
          final nRef = (n['reference_no'] ?? data['reference_no'] ?? '').toString().trim();
          final nReportId = (data['report_id'] ?? '').toString().trim();
          final nCreatedAt = n['created_at']?.toString();

          final idx = merged.indexWhere((item) {
            final itemId = (item['id'] ?? '').toString().trim();
            final itemRef = (item['_short_ref'] ?? '').toString().trim();
            final rawItemRef = (item['reference_no'] ?? '').toString().trim();
            if (nReportId.isNotEmpty && itemId == nReportId) return true;
            if (nRef.isNotEmpty && (itemRef == nRef || rawItemRef == nRef)) return true;
            if (itemId.length >= 8 && nRef.toUpperCase().contains(itemId.substring(0, 8).toUpperCase())) {
              return true;
            }
            if (nReportId.length >= 8 &&
                itemRef.toUpperCase().contains(nReportId.substring(0, 8).toUpperCase())) {
              return true;
            }
            return false;
          });

          if (idx >= 0) {
            final current = merged[idx];
            final notifStatus = data['status']?.toString().trim();
            if (notifStatus != null && notifStatus.isNotEmpty) {
              final nextStep = _statusStepIndex(notifStatus);
              final curStep = _statusStepIndex((current['status'] ?? '').toString());
              if (nextStep >= curStep) {
                current['status'] = notifStatus;
              }
              if (nextStep == 1) current['_acknowledged_at'] = data['updated_at'] ?? nCreatedAt;
              if (nextStep == 2) current['_investigating_at'] = data['updated_at'] ?? nCreatedAt;
              if (nextStep == 3) {
                current['_compiled_at'] = data['resolved_at'] ?? data['updated_at'] ?? nCreatedAt;
              }
            }
            if (data['findings'] != null && data['findings'].toString().trim().isNotEmpty) {
              current['findings'] = data['findings'].toString().trim();
            }
            if (data['endorsed_to'] != null && data['endorsed_to'].toString().trim().isNotEmpty) {
              current['endorsed_to'] = data['endorsed_to'].toString().trim();
            }
            if (data['severity_level'] != null && data['severity_level'].toString().trim().isNotEmpty) {
              current['severity_level'] = data['severity_level'].toString().trim();
            }
            if (data['assigned_to'] != null && data['assigned_to'].toString().trim().isNotEmpty) {
              current['assigned_to'] = data['assigned_to'].toString().trim();
            }
            if (nRef.isNotEmpty && nRef.length <= 24) {
              current['_short_ref'] = nRef;
            }
          }
        }
      } catch (e) {
        debugPrint('Complaint tracker notification overlay note: $e');
      }

      if (mounted) {
        setState(() {
          _reports = merged;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Unable to load your reports right now.';
          _isLoading = false;
        });
      }
    }
  }

  static ({String category, String body}) _parseDescription(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(r'^\[Category:\s*([^\]]+)\]\s*(.*)$', dotAll: true).firstMatch(trimmed);
    if (match != null) {
      return (
        category: (match.group(1) ?? 'Illegal Slaughter Report').trim(),
        body: (match.group(2) ?? '').trim(),
      );
    }
    return (category: 'Illegal Slaughter Report', body: trimmed);
  }

  static String _formatDate(dynamic raw) {
    if (raw == null) return '';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }

  void _openPhotoLightbox(BuildContext context, String url, String refNo) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(url, fit: BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Evidence • $refNo',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white, size: 26),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF1E855A)),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 42, color: Colors.redAccent),
              const SizedBox(height: 10),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadReports,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E855A)),
                child: const Text('Retry', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    if (_reports.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadReports,
        color: const Color(0xFF1E855A),
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            const SizedBox(height: 48),
            Icon(Icons.fact_check_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 14),
            const Text(
              'No Submitted Complaints Yet',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 6),
            Text(
              'Any illegal slaughter reports you file will appear here with live enforcement progress.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600, height: 1.4),
            ),
          ],
        ),
      );
    }

    final filtered = _reports.where((r) {
      final step = _statusStepIndex((r['status'] ?? '').toString());
      if (_filter == 'Active') return step < 3;
      if (_filter == 'Compiled') return step == 3;
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadReports,
      color: const Color(0xFF1E855A),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // ── FILTER CHIPS ──────────────────────────────────────
          Row(
            children: ['All', 'Active', 'Compiled'].map((tab) {
              final selected = _filter == tab;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(tab),
                  selected: selected,
                  onSelected: (_) => setState(() => _filter = tab),
                  selectedColor: const Color(0xFF1E855A),
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : const Color(0xFF334155),
                  ),
                  side: BorderSide(
                    color: selected ? const Color(0xFF1E855A) : const Color(0xFFCBD5E1),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                'No ${_filter.toLowerCase()} reports found.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            )
          else
            ...filtered.map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildCaseCard(r),
                )),
        ],
      ),
    );
  }

  Widget _buildCaseCard(Map<String, dynamic> report) {
    final step = _statusStepIndex((report['status'] ?? 'Submitted').toString());
    final statusText = _statusLabel(step);
    final statusColor = _statusColor(step);
    final statusBg = _statusBg(step);
    final refNo = (report['_short_ref'] ?? _buildShortRef(report)).toString();
    final location = (report['location_address'] ?? report['location'] ?? 'Tabaco City').toString();
    final parsed = _parseDescription((report['description'] ?? report['details'] ?? '').toString());
    final category = (report['incident_type'] ?? report['category'] ?? parsed.category).toString();
    final body = parsed.body;
    final severity = (report['severity_level'] ?? '').toString().trim();
    final endorsedTo = (report['endorsed_to'] ?? '').toString().trim();
    final findings = (report['findings'] ??
            report['investigator_notes'] ??
            report['admin_notes'] ??
            report['resolution_notes'] ??
            '')
        .toString()
        .trim();
    final isAnon = report['is_anonymous'] == true ||
        (report['reporter_name'] ?? '').toString().trim().toLowerCase() == 'anonymous';
    final photoUrl = (report['evidence_photo_url'] ?? report['photo_url'] ?? '').toString().trim();

    final timelineSteps = [
      (
        title: 'Report Submitted',
        subtitle: _formatDate(report['_submitted_at']),
      ),
      (
        title: 'Acknowledged by Admin',
        subtitle: report['_acknowledged_at'] != null
            ? _formatDate(report['_acknowledged_at'])
            : (step >= 1 ? 'Reviewed and triaged by Abattoir Admin' : 'Pending administrative review'),
      ),
      (
        title: 'On-Site Investigation',
        subtitle: report['_investigating_at'] != null
            ? _formatDate(report['_investigating_at'])
            : (step >= 2
                ? (endorsedTo.isNotEmpty
                    ? 'Dispatched with $endorsedTo'
                    : 'Inspection team dispatched')
                : 'Awaiting field dispatch'),
      ),
      (
        title: 'Report Compiled & Action Taken',
        subtitle: report['_compiled_at'] != null
            ? _formatDate(report['_compiled_at'])
            : (step >= 3 ? 'Official findings logged and case compiled' : 'Awaiting final report'),
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── HEADER STRIP (ZERO OVERLAP) ───────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              border: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        refNo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDate(report['created_at']),
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── META CHIPS (CATEGORY / SEVERITY / ANON) ─────
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildMetaChip(
                      icon: Icons.report_problem_outlined,
                      label: category,
                      bg: const Color(0xFFFEF2F2),
                      fg: const Color(0xFFB91C1C),
                      border: const Color(0xFFFECACA),
                    ),
                    if (severity.isNotEmpty)
                      _buildMetaChip(
                        icon: Icons.priority_high_rounded,
                        label: '$severity Priority',
                        bg: severity == 'Severe'
                            ? const Color(0xFFFEE2E2)
                            : const Color(0xFFFEF3C7),
                        fg: severity == 'Severe'
                            ? const Color(0xFFDC2626)
                            : const Color(0xFFB45309),
                        border: severity == 'Severe'
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFFDE68A),
                      ),
                    if (isAnon)
                      _buildMetaChip(
                        icon: Icons.shield_outlined,
                        label: 'Anonymous',
                        bg: const Color(0xFFEFF6FF),
                        fg: const Color(0xFF1D4ED8),
                        border: const Color(0xFFBFDBFE),
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                // ── LOCATION & DESCRIPTION ──────────────────────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16, color: Color(0xFF1E855A)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        location,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569), height: 1.4),
                  ),
                ],

                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 12),

                // ── VERTICAL 4-STEP CASE TIMELINE ───────────────
                const Text(
                  'Enforcement Progress',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 10),
                ...List.generate(timelineSteps.length, (i) {
                  final item = timelineSteps[i];
                  final done = i <= step;
                  final isCurrent = i == step;
                  final isLast = i == timelineSteps.length - 1;
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 24,
                          child: Column(
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: done ? const Color(0xFF1E855A) : const Color(0xFFE2E8F0),
                                  shape: BoxShape.circle,
                                  border: isCurrent
                                      ? Border.all(color: const Color(0xFF86EFAC), width: 3)
                                      : null,
                                ),
                                child: Icon(
                                  done ? Icons.check : Icons.circle,
                                  size: done ? 12 : 6,
                                  color: done ? Colors.white : const Color(0xFF94A3B8),
                                ),
                              ),
                              if (!isLast)
                                Expanded(
                                  child: Container(
                                    width: 2,
                                    margin: const EdgeInsets.symmetric(vertical: 2),
                                    color: i < step
                                        ? const Color(0xFF1E855A)
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: isLast ? 2 : 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: isCurrent || done ? FontWeight.bold : FontWeight.w500,
                                    color: done ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                                  ),
                                ),
                                if (item.subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 1),
                                  Text(
                                    item.subtitle,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: done ? const Color(0xFF64748B) : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // ── ENDORSED AGENCY & ADMIN FINDINGS BOX ────────
                if (endorsedTo.isNotEmpty || findings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.verified_outlined, size: 15, color: Color(0xFF15803D)),
                            const SizedBox(width: 6),
                            Text(
                              step == 3
                                  ? 'Official Case Outcome & Action Taken'
                                  : 'Admin / Investigator Update',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ],
                        ),
                        if (endorsedTo.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Assigned Authority: $endorsedTo',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF14532D),
                            ),
                          ),
                        ],
                        if (findings.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            findings,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF14532D),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // ── EVIDENCE PHOTO (TAP TO ZOOM) ────────────────
                if (photoUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => _openPhotoLightbox(context, photoUrl, refNo),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            photoUrl,
                            height: 130,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.zoom_in, size: 13, color: Colors.white),
                                SizedBox(width: 4),
                                Text(
                                  'Tap to view',
                                  style: TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    required Color border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
