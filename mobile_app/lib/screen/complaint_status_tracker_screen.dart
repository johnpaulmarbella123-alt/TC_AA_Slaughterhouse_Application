import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Full-screen Complaint Status Tracker (mirrors ViewStatusUpdateScreen)
/// so customers can track their submitted illegal slaughter reports in real time.
class ComplaintStatusTrackerScreen extends StatelessWidget {
  const ComplaintStatusTrackerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 60, 16, 18),
            color: const Color(0xFFC8E6C9),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, size: 22),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Complaint Status Tracker',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Live updates on your submitted illegal slaughter reports.',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: ComplaintTrackerListView()),
        ],
      ),
    );
  }
}

/// Embeddable real-time list of the signed-in user's submitted complaints/reports.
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
        .channel('public:reports:user_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reports',
          callback: (_) {
            if (mounted) _loadReports(silent: true);
          },
        )
        .subscribe();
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
      final rows = await _supabase
          .from('reports')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _reports = List<Map<String, dynamic>>.from(rows);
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

  /// Maps raw `reports.status` to a 0–3 step index:
  /// 0 = Submitted, 1 = Acknowledged, 2 = Investigating, 3 = Report Compiled
  int _statusStepIndex(String rawStatus) {
    final s = rawStatus.trim().toLowerCase();
    if (s.contains('compiled') || s.contains('resolved') || s.contains('closed') || s.contains('completed')) {
      return 3;
    }
    if (s.contains('investigat') || s.contains('action') || s.contains('progress')) {
      return 2;
    }
    if (s.contains('acknowledg') || s.contains('review') || s.contains('verified')) {
      return 1;
    }
    return 0;
  }

  String _statusLabel(int step) {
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

  Color _statusColor(int step) {
    switch (step) {
      case 1:
        return const Color(0xFF0284C7);
      case 2:
        return const Color(0xFFD97706);
      case 3:
        return const Color(0xFF15803D);
      default:
        return const Color(0xFF64748B);
    }
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '—';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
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
              'Any illegal slaughter reports you file (including anonymous reports) will appear here with live status tracking.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600, height: 1.4),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReports,
      color: const Color(0xFF1E855A),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _reports.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildReportCard(_reports[index]),
      ),
    );
  }

  Widget _buildReportCard(Map<String, dynamic> report) {
    final step = _statusStepIndex((report['status'] ?? 'pending').toString());
    final statusText = _statusLabel(step);
    final color = _statusColor(step);
    final refNo = (report['reference_number'] ??
            report['tracking_code'] ??
            'RPT-${report['id'] ?? ''}')
        .toString();
    final incidentType = (report['incident_type'] ?? report['category'] ?? 'Illegal Slaughter Report').toString();
    final location = (report['location_address'] ?? report['location'] ?? 'Tabaco City').toString();
    final description = (report['description'] ?? report['details'] ?? '').toString().trim();
    final notes = (report['investigator_notes'] ?? report['admin_notes'] ?? report['resolution_notes'] ?? '').toString().trim();
    final reporterName = (report['reporter_name'] ?? '').toString().trim();
    final isAnon = reporterName.toLowerCase() == 'anonymous' || report['is_anonymous'] == true;
    final photoUrl = (report['evidence_photo_url'] ?? report['photo_url'] ?? '').toString().trim();

    const stages = ['Submitted', 'Acknowledged', 'Investigating', 'Compiled'];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Ref + Status badge
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          refNo,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        if (isAnon) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.shield_outlined, size: 11, color: Color(0xFF1D4ED8)),
                                SizedBox(width: 3),
                                Text(
                                  'Anonymous',
                                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Color(0xFF1D4ED8)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(report['created_at']),
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.4)),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 4-Stage Progress Stepper
          Row(
            children: List.generate(stages.length * 2 - 1, (i) {
              if (i.isOdd) {
                final lineIdx = i ~/ 2;
                final active = lineIdx < step;
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.only(bottom: 16),
                    color: active ? const Color(0xFF1E855A) : const Color(0xFFE2E8F0),
                  ),
                );
              }
              final idx = i ~/ 2;
              final done = idx <= step;
              final isCurrent = idx == step;
              return Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: done ? const Color(0xFF1E855A) : const Color(0xFFE2E8F0),
                      shape: BoxShape.circle,
                      border: isCurrent
                          ? Border.all(color: const Color(0xFF86EFAC), width: 3)
                          : null,
                    ),
                    child: Icon(
                      done ? Icons.check : Icons.circle,
                      size: done ? 14 : 8,
                      color: done ? Colors.white : const Color(0xFF94A3B8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stages[idx],
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                      color: done ? const Color(0xFF0F3D2E) : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              );
            }),
          ),

          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 10),

          // Incident Details
          Row(
            children: [
              const Icon(Icons.report_problem_outlined, size: 15, color: Color(0xFFB71C1C)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  incidentType,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined, size: 15, color: Color(0xFF1E855A)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  location,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF334155), height: 1.35),
            ),
          ],

          if (photoUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                photoUrl,
                height: 110,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],

          if (notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Admin / Investigator Update:',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notes,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF14532D), height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
