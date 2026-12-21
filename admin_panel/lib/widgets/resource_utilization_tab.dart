import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/resource_utilization_service.dart';
import '../theme.dart';

/// Full SOP #4 Resource Utilization view embedded inside Reports & Records.
class ResourceUtilizationTab extends StatefulWidget {
  final List<Map<String, dynamic>> requests;
  const ResourceUtilizationTab({super.key, required this.requests});

  @override
  State<ResourceUtilizationTab> createState() => _ResourceUtilizationTabState();
}

class _ResourceUtilizationTabState extends State<ResourceUtilizationTab> {
  final _service = ResourceUtilizationService.instance;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool force = false}) async {
    setState(() => _loading = true);
    await _service.init(force: force);
    if (mounted) setState(() => _loading = false);
  }

  Color _barColor(double ratio) {
    if (ratio >= 0.90) return const Color(0xFFDC2626);
    if (ratio >= 0.70) return const Color(0xFFD97706);
    return const Color(0xFF10B981);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Under Maintenance':
        return const Color(0xFFDC2626);
      case 'In Use':
        return const Color(0xFF2563EB);
      default:
        return const Color(0xFF15803D);
    }
  }

  Future<void> _openCapacitiesDialog() async {
    final cap = _service.capacities;
    final penCtrl = TextEditingController(text: _service.effectiveHoldingPenCap.toString());
    final bayCtrl = TextEditingController(text: cap.slaughterBays.toString());
    final coldCtrl = TextEditingController(text: cap.coldStorageCarcasses.toString());
    final vanCtrl = TextEditingController(text: cap.deliveryVans.toString());
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.tune_rounded, color: Color(0xFF0F5132)),
              SizedBox(width: 8),
              Text('Configure Facility Resource Capacities', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: penCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Holding Pens / Lairage Max Heads',
                    helperText: 'Synced with Settings → Schedule & Capacity (Daily Handling Limit)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bayCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Slaughter Line Active Bays',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: coldCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Cold Storage Max Carcasses',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: vanCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Vans / Dispatch Fleet',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setModalState(() => saving = true);
                      await _service.saveCapacities(
                        FacilityCapacities(
                          holdingPenHeads: (int.tryParse(penCtrl.text.trim()) ?? 300).clamp(1, 5000),
                          slaughterBays: (int.tryParse(bayCtrl.text.trim()) ?? 10).clamp(1, 200),
                          coldStorageCarcasses: (int.tryParse(coldCtrl.text.trim()) ?? 80).clamp(1, 2000),
                          deliveryVans: (int.tryParse(vanCtrl.text.trim()) ?? 2).clamp(1, 50),
                        ),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) setState(() {});
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5132), foregroundColor: Colors.white),
              child: Text(saving ? 'Saving...' : 'Save Capacities'),
            ),
          ],
        ),
      ),
    );
    penCtrl.dispose();
    bayCtrl.dispose();
    coldCtrl.dispose();
    vanCtrl.dispose();
  }

  Future<void> _openEquipmentDialog({FacilityEquipmentItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String category = existing?.category ?? ResourceUtilizationService.equipmentCategories.first;
    if (!ResourceUtilizationService.equipmentCategories.contains(category)) {
      category = ResourceUtilizationService.equipmentCategories.first;
    }
    String status = existing?.status ?? 'Operational';
    if (!ResourceUtilizationService.equipmentStatuses.contains(status)) {
      status = 'Operational';
    }
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(
            existing == null ? 'Add Facility Equipment' : 'Update Equipment Status',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Equipment / Facility Asset Name *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                  items: ResourceUtilizationService.equipmentCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => category = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Current Status', border: OutlineInputBorder()),
                  items: ResourceUtilizationService.equipmentStatuses
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => status = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Maintenance / Operational Notes',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      setModalState(() => saving = true);
                      if (existing == null) {
                        await _service.addEquipment(
                          name: nameCtrl.text.trim(),
                          category: category,
                          status: status,
                          notes: notesCtrl.text.trim(),
                        );
                      } else {
                        await _service.updateEquipment(
                          existing.copyWith(
                            name: nameCtrl.text.trim(),
                            category: category,
                            status: status,
                            notes: notesCtrl.text.trim(),
                          ),
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) setState(() {});
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5132), foregroundColor: Colors.white),
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _openUsageLogDialog() async {
    String selectedType = ResourceUtilizationService.defaultResourceUnits.keys.first;
    final qtyCtrl = TextEditingController();
    final unitCtrl = TextEditingController(
      text: ResourceUtilizationService.defaultResourceUnits[selectedType] ?? 'units',
    );
    final costCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    DateTime logDate = DateTime.now();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: Color(0xFF0F5132)),
              SizedBox(width: 8),
              Text('Log Daily Utility / Supply Usage', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Resource Type *', border: OutlineInputBorder()),
                  items: ResourceUtilizationService.defaultResourceUnits.keys
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() {
                        selectedType = v;
                        unitCtrl.text = ResourceUtilizationService.defaultResourceUnits[v] ?? 'units';
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Quantity *', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(labelText: 'Unit', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: costCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Estimated Cost (PHP)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'e.g. Morning sanitation washdown',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final qty = double.tryParse(qtyCtrl.text.trim());
                      if (qty == null || qty <= 0) return;
                      setModalState(() => saving = true);
                      await _service.addUsageLog(
                        date: logDate,
                        resourceType: selectedType,
                        quantity: qty,
                        unit: unitCtrl.text.trim().isNotEmpty ? unitCtrl.text.trim() : 'units',
                        costPhp: double.tryParse(costCtrl.text.trim()) ?? 0,
                        notes: notesCtrl.text.trim(),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) setState(() {});
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5132), foregroundColor: Colors.white),
              child: Text(saving ? 'Saving...' : 'Save Log'),
            ),
          ],
        ),
      ),
    );
    qtyCtrl.dispose();
    unitCtrl.dispose();
    costCtrl.dispose();
    notesCtrl.dispose();
  }

  Widget _buildMetricCard({
    required String title,
    required String subtitle,
    required int used,
    required int capacity,
    required String unit,
    required double ratio,
    required IconData icon,
  }) {
    final pct = (ratio * 100).round();
    final color = _barColor(ratio);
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
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.inkPrimary)),
              ),
              Text('$pct%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.surfaceBorder,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$used / $capacity $unit in use',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.inkSecondary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator(color: Color(0xFF2D6A4F))),
      );
    }

    final live = _service.computeLiveMetrics(widget.requests);
    final equipment = _service.equipment;
    final logs = _service.usageLogs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── SECTION A: LIVE FACILITY RESOURCE UTILIZATION ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Live Facility Resource Utilization',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Real-time occupancy across Holding Pens, Slaughter Bays, Cold Storage, and Dispatch Fleet.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openCapacitiesDialog,
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Configure Capacities'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 900 ? 4 : (constraints.maxWidth >= 560 ? 2 : 1);
                  return GridView.count(
                    crossAxisCount: cols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: cols == 4 ? 1.55 : 2.1,
                    children: [
                      _buildMetricCard(
                        title: 'Holding Pens (Lairage)',
                        subtitle: 'Approved, Verified & Confined',
                        used: live.holdingPenUsed,
                        capacity: live.holdingPenCap,
                        unit: 'heads',
                        ratio: live.holdingPenRatio,
                        icon: Icons.fence_outlined,
                      ),
                      _buildMetricCard(
                        title: 'Slaughter Line Bays',
                        subtitle: 'Active Stunning–Evisceration',
                        used: live.slaughterBaysUsed,
                        capacity: live.slaughterBaysCap,
                        unit: 'bays',
                        ratio: live.slaughterBaysRatio,
                        icon: Icons.precision_manufacturing_outlined,
                      ),
                      _buildMetricCard(
                        title: 'Cold Storage Room',
                        subtitle: 'Unreleased Dressed Carcasses',
                        used: live.coldStorageUsed,
                        capacity: live.coldStorageCap,
                        unit: 'carcasses',
                        ratio: live.coldStorageRatio,
                        icon: Icons.ac_unit_rounded,
                      ),
                      _buildMetricCard(
                        title: 'Delivery Van Fleet',
                        subtitle: 'Active Market Dispatches',
                        used: live.deliveryVansUsed,
                        capacity: live.deliveryVansCap,
                        unit: 'vans',
                        ratio: live.deliveryVansRatio,
                        icon: Icons.local_shipping_outlined,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── SECTION B: EQUIPMENT & FACILITY ASSETS STATUS ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Abattoir Equipment & Assets (${_service.operationalEquipmentCount}/${equipment.length} Operational)',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Track stunner units, scalding vat, calibrated carcass scale, chiller, and delivery vehicles.',
                          style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openEquipmentDialog(),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add Equipment'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5132), foregroundColor: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...equipment.map((eq) {
                final c = _statusColor(eq.status);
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
                                Text(eq.name, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.inkPrimary)),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: c.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(eq.status, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: c)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${eq.category}  •  Last checked: ${eq.lastChecked.isNotEmpty ? eq.lastChecked : 'Today'}${eq.notes.isNotEmpty ? '  •  ${eq.notes}' : ''}',
                              style: TextStyle(fontSize: 11.5, color: AppColors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit / Update Status',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _openEquipmentDialog(existing: eq),
                      ),
                      IconButton(
                        tooltip: 'Delete Equipment',
                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                        onPressed: () async {
                          await _service.deleteEquipment(eq.id);
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── SECTION C: DAILY UTILITIES & CONSUMABLES USAGE LOG ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Daily Utilities & Consumables Usage Log (${logs.length})',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Record water, electricity, sanitizer/disinfectant, ear-tags, and fuel consumption.',
                          style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _openUsageLogDialog,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Log Usage'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5132), foregroundColor: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (logs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    'No utility or consumable logs recorded yet. Click "+ Log Usage" to record daily resource consumption.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                  ),
                )
              else
                ...logs.map((l) => Container(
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
                                Text(
                                  '${l.resourceType} — ${l.quantity} ${l.unit}${l.costPhp > 0 ? ' (₱${NumberFormat('#,##0.00').format(l.costPhp)})' : ''}',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Date: ${l.date}  •  Logged by: ${l.loggedBy}${l.notes.isNotEmpty ? '  •  ${l.notes}' : ''}',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.inkSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete Log',
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                            onPressed: () async {
                              await _service.deleteUsageLog(l.id);
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
                      ),
                    )),
            ],
          ),
        ),
      ],
    );
  }
}
