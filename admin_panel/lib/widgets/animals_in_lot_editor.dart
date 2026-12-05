import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'animated_select_dropdown.dart';
import '../utils/text_capitalization_formatters.dart';
import '../theme.dart';

/// Represents one animal head inside a slaughter request's `animals_in_lot` JSONB list.
class AnimalLotItem {
  int headNo;
  String earTag;
  String color;
  String origin;
  String sex; // '', 'Male', 'Female'
  double? liveWeight;
  /// In-memory flag indicating the user manually edited this head's origin
  /// so dropdown auto-sync will not overwrite it.
  bool isOriginCustom;

  AnimalLotItem({
    required this.headNo,
    this.earTag = '',
    this.color = '',
    this.origin = '',
    this.sex = '',
    this.liveWeight,
    this.isOriginCustom = false,
  });

  factory AnimalLotItem.fromJson(Map<String, dynamic> json, int fallbackIndex) {
    final wtRaw = json['live_weight'];
    double? wt;
    if (wtRaw is num) {
      wt = wtRaw.toDouble();
    } else if (wtRaw != null && wtRaw.toString().trim().isNotEmpty) {
      wt = double.tryParse(wtRaw.toString().trim());
    }
    return AnimalLotItem(
      headNo: (json['head_no'] as num?)?.toInt() ?? fallbackIndex,
      earTag: (json['ear_tag'] ?? '').toString().trim(),
      color: (json['color'] ?? '').toString().trim(),
      origin: (json['origin'] ?? '').toString().trim(),
      sex: (json['sex'] ?? '').toString().trim(),
      liveWeight: (wt != null && wt > 0) ? wt : null,
    );
  }

  Map<String, dynamic> toJson(int index) {
    final cleanTag = earTag.trim().toUpperCase();
    return {
      'head_no': index + 1,
      'ear_tag': cleanTag.isNotEmpty ? cleanTag : 'Auto #${index + 1}',
      'color': color.trim(),
      'origin': origin.trim(),
      'sex': sex.trim(),
      'live_weight': liveWeight ?? 0.0,
    };
  }

  /// Parses `animals_in_lot` from a request row, gracefully generating placeholder rows
  /// for legacy requests that only have `animal_count`.
  static List<AnimalLotItem> parseList(
    dynamic raw, {
    int fallbackCount = 1,
    String fallbackOrigin = 'Tabaco City',
  }) {
    List<dynamic> decoded = [];
    if (raw is List) {
      decoded = raw;
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is List) decoded = d;
      } catch (_) {}
    }

    if (decoded.isNotEmpty) {
      final list = <AnimalLotItem>[];
      for (int i = 0; i < decoded.length; i++) {
        final item = decoded[i];
        if (item is Map) {
          list.add(AnimalLotItem.fromJson(Map<String, dynamic>.from(item), i + 1));
        }
      }
      if (list.isNotEmpty) return list;
    }

    final count = fallbackCount > 0 ? fallbackCount : 1;
    return List.generate(
      count,
      (i) => AnimalLotItem(
        headNo: i + 1,
        earTag: '',
        color: '',
        origin: fallbackOrigin,
        sex: '',
        liveWeight: null,
      ),
    );
  }
}

/// Interactive Admin/Clerk per-head editor matching the "Animals in Lot (+ Add Head)" layout,
/// including Ear-Tag # assignment.
class AnimalsInLotEditor extends StatefulWidget {
  final List<AnimalLotItem> items;
  final String defaultOrigin;
  final ValueChanged<List<AnimalLotItem>> onChanged;
  final bool tagOnlyMode;
  /// Active ear-tags from Supabase (`NORMALIZED_TAG -> "MI-YYYY-XXX (Customer)"`).
  /// Any head matching a key here shows an immediate inline conflict warning.
  final Map<String, String> activeEarTags;
  /// When true, every head must have an explicit, non-empty Ear-Tag #.
  final bool requireEarTag;
  /// When true, blank Ear-Tag fields also show inline red validation errors.
  final bool showValidationErrors;

  const AnimalsInLotEditor({
    super.key,
    required this.items,
    required this.defaultOrigin,
    required this.onChanged,
    this.tagOnlyMode = false,
    this.activeEarTags = const {},
    this.requireEarTag = true,
    this.showValidationErrors = false,
  });

  @override
  State<AnimalsInLotEditor> createState() => _AnimalsInLotEditorState();
}

class _AnimalsInLotEditorState extends State<AnimalsInLotEditor> {
  final List<TextEditingController> _originControllers = [];

  @override
  void initState() {
    super.initState();
    _syncOriginControllers();
  }

  @override
  void didUpdateWidget(covariant AnimalsInLotEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncOriginControllers();
  }

  void _syncOriginControllers() {
    while (_originControllers.length < widget.items.length) {
      final idx = _originControllers.length;
      _originControllers.add(TextEditingController(text: widget.items[idx].origin));
    }
    while (_originControllers.length > widget.items.length) {
      _originControllers.removeLast().dispose();
    }
    for (int i = 0; i < widget.items.length; i++) {
      final desired = widget.items[i].origin;
      if (_originControllers[i].text != desired) {
        _originControllers[i].text = desired;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _originControllers) {
      c.dispose();
    }
    _originControllers.clear();
    super.dispose();
  }

  Widget _buildReadOnlyDetail(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 12, color: AppColors.inkPrimary),
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(
                color: AppColors.inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(
              text: value.isNotEmpty ? value : '—',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  void _addHead() {
    final next = List<AnimalLotItem>.from(widget.items)
      ..add(
        AnimalLotItem(
          headNo: widget.items.length + 1,
          earTag: '',
          color: '',
          origin: widget.defaultOrigin,
          sex: '',
          liveWeight: null,
        ),
      );
    widget.onChanged(next);
  }

  void _removeHead(int index) {
    if (widget.items.length <= 1) return;
    if (index >= 0 && index < _originControllers.length) {
      _originControllers.removeAt(index).dispose();
    }
    final next = List<AnimalLotItem>.from(widget.items)..removeAt(index);
    for (int i = 0; i < next.length; i++) {
      next[i].headNo = i + 1;
    }
    widget.onChanged(next);
  }

  Map<int, String> _computeEarTagErrors() {
    final errors = <int, String>{};
    final seen = <String, int>{};
    for (int i = 0; i < widget.items.length; i++) {
      final norm = widget.items[i].earTag.trim().toUpperCase();
      if (norm.isEmpty) {
        if (widget.requireEarTag && widget.showValidationErrors) {
          errors[i] = 'Ear-Tag # is required';
        }
        continue;
      }
      if (seen.containsKey(norm)) {
        final first = seen[norm]!;
        errors[i] = 'Duplicate Ear-Tag (already used on Head #${first + 1})';
        errors.putIfAbsent(first, () => 'Duplicate Ear-Tag (also used on Head #${i + 1})');
        continue;
      }
      seen[norm] = i;
      if (widget.activeEarTags.containsKey(norm)) {
        errors[i] = 'In use by ${widget.activeEarTags[norm]} — reusable after release/dispatch';
      }
    }
    return errors;
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    final earTagErrors = _computeEarTagErrors();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Animals in Lot ($count ${count == 1 ? 'head' : 'heads'})',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: AppColors.inkPrimary,
              ),
            ),
            if (!widget.tagOnlyMode)
              OutlinedButton.icon(
                onPressed: _addHead,
                icon: Icon(Icons.add, size: 16, color: AppColors.inkPrimary),
                label: Text(
                  'Add Head',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.inkPrimary),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.surfaceAlt,
                  side: BorderSide(color: AppColors.surfaceBorderInput),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(widget.items.length, (i) {
          final item = widget.items[i];
          final tagError = earTagErrors[i];
          if (widget.tagOnlyMode) {
            final wtLabel = (item.liveWeight != null && item.liveWeight! > 0)
                ? '${item.liveWeight!.toStringAsFixed(1)} kg'
                : '—';
            return Container(
              key: ValueKey('admin_tag_only_${i}_${widget.items.length}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: tagError != null ? Colors.red.shade400 : AppColors.surfaceBorder,
                  width: tagError != null ? 1.4 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg(const Color(0xFFD1FAE5), const Color(0xFF10B981)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Head #${i + 1}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.badgeFg(const Color(0xFF047857), const Color(0xFF6EE7B7)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: item.earTag.toUpperCase(),
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: const [UpperCaseTextFormatter()],
                          onChanged: (v) {
                            item.earTag = v.toUpperCase();
                            setState(() {});
                            widget.onChanged(widget.items);
                          },
                          decoration: InputDecoration(
                            labelText: widget.requireEarTag ? 'Ear-Tag # *' : 'Ear-Tag #',
                            hintText: widget.requireEarTag ? 'Required (e.g. ET-001)' : 'Auto #${i + 1}',
                            errorText: tagError,
                            errorMaxLines: 2,
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.surfaceAlt,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Color(0xFF0F5132), width: 1.8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildReadOnlyDetail('Color', item.color),
                      _buildReadOnlyDetail('Origin', item.origin),
                      _buildReadOnlyDetail('Sex', item.sex),
                      _buildReadOnlyDetail('Live Wt', wtLabel),
                    ],
                  ),
                ],
              ),
            );
          }
          return Container(
            key: ValueKey('admin_lot_${i}_${widget.items.length}'),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFD),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: tagError != null ? Colors.red.shade400 : AppColors.surfaceBorderInput,
                width: tagError != null ? 1.4 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: item.earTag.toUpperCase(),
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: const [UpperCaseTextFormatter()],
                        onChanged: (v) {
                          item.earTag = v.toUpperCase();
                          setState(() {});
                          widget.onChanged(widget.items);
                        },
                        decoration: InputDecoration(
                          labelText: widget.requireEarTag ? 'Ear-Tag # *' : 'Ear-Tag #',
                          hintText: widget.requireEarTag ? 'Required (e.g. ET-001)' : 'Auto #${i + 1}',
                          errorText: tagError,
                          errorMaxLines: 2,
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.surfaceAlt,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        initialValue: item.color,
                        onChanged: (v) => item.color = v,
                        decoration: InputDecoration(
                          labelText: 'Color',
                          hintText: 'e.g. White',
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.surfaceAlt,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _originControllers[i],
                        onChanged: (v) {
                          item.origin = v;
                          final trimmed = v.trim();
                          item.isOriginCustom =
                              trimmed.isNotEmpty && trimmed != widget.defaultOrigin.trim();
                        },
                        decoration: InputDecoration(
                          labelText: 'Origin (Brgy/Mun)',
                          hintText: widget.defaultOrigin.isNotEmpty ? widget.defaultOrigin : 'Tabaco City',
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.surfaceAlt,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnimatedSelectDropdown<String>(
                        value: const ['', 'Male', 'Female'].contains(item.sex) ? item.sex : '',
                        items: const ['', 'Male', 'Female'],
                        labelBuilder: (s) => s.isEmpty ? 'Sex (opt.)' : s,
                        isExpanded: true,
                        backgroundColor: AppColors.surfaceCard,
                        borderColor: AppColors.surfaceBorderInput,
                        textColor: AppColors.inkPrimary,
                        iconColor: AppColors.inkMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        onChanged: (v) {
                          setState(() => item.sex = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: (item.liveWeight != null && item.liveWeight! > 0)
                            ? item.liveWeight!.toStringAsFixed(1)
                            : '',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                        onChanged: (v) => item.liveWeight = double.tryParse(v.trim()),
                        decoration: InputDecoration(
                          labelText: 'Live Wt (kg, opt.)',
                          hintText: '0.0',
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.surfaceAlt,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: widget.items.length > 1 ? () => _removeHead(i) : null,
                      tooltip: widget.items.length > 1 ? 'Remove head' : 'At least 1 head required',
                      icon: Icon(
                        Icons.delete_outline,
                        color: widget.items.length > 1 ? const Color(0xFFDC2626) : Colors.grey.shade400,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: widget.items.length > 1
                            ? const Color(0xFFFEF2F2)
                            : AppColors.surfaceAlt,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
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

/// Read-only per-head summary table used in Receiving details and Slaughter & Inspection.
class AnimalsInLotReadOnlyList extends StatelessWidget {
  final dynamic rawAnimalsInLot;
  final int fallbackCount;
  final String fallbackOrigin;

  const AnimalsInLotReadOnlyList({
    super.key,
    required this.rawAnimalsInLot,
    this.fallbackCount = 1,
    this.fallbackOrigin = 'Tabaco City',
  });

  @override
  Widget build(BuildContext context) {
    final list = AnimalLotItem.parseList(
      rawAnimalsInLot,
      fallbackCount: fallbackCount,
      fallbackOrigin: fallbackOrigin,
    );

    final hasDetailedData = rawAnimalsInLot is List && rawAnimalsInLot.isNotEmpty;
    if (!hasDetailedData) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Animals in Lot (${list.length} ${list.length == 1 ? 'head' : 'heads'})',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.surfaceBorder),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: TableBorder(
                  horizontalInside: BorderSide(color: AppColors.surfaceBorder, width: 1),
                ),
                columnWidths: const {
                  0: FixedColumnWidth(32),
                  1: FlexColumnWidth(1.3),
                  2: FlexColumnWidth(1.1),
                  3: FlexColumnWidth(1.8),
                  4: FlexColumnWidth(0.9),
                  5: FlexColumnWidth(1.2),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: AppColors.surfaceAlt),
                    children: [
                      _LotHeaderCell('#'),
                      _LotHeaderCell('Ear-Tag #'),
                      _LotHeaderCell('Color'),
                      _LotHeaderCell('Origin'),
                      _LotHeaderCell('Sex'),
                      _LotHeaderCell('Live Wt'),
                    ],
                  ),
                  ...List.generate(list.length, (i) {
                    final item = list[i];
                    final tag = item.earTag.isNotEmpty ? item.earTag : 'Pending';
                    return TableRow(
                      decoration: BoxDecoration(color: AppColors.surfaceCard),
                      children: [
                        _LotDataCell('${i + 1}'),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: item.earTag.isNotEmpty
                                    ? AppColors.badgeBg(const Color(0xFFD1FAE5), const Color(0xFF10B981))
                                    : AppColors.badgeBg(const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                tag,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: item.earTag.isNotEmpty
                                      ? AppColors.badgeFg(const Color(0xFF047857), const Color(0xFF6EE7B7))
                                      : AppColors.badgeFg(const Color(0xFFB45309), const Color(0xFFFCD34D)),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _LotDataCell(item.color.isNotEmpty ? item.color : '—'),
                        _LotDataCell(item.origin.isNotEmpty ? item.origin : '—'),
                        _LotDataCell(item.sex.isNotEmpty ? item.sex : '—'),
                        _LotDataCell(
                          (item.liveWeight != null && item.liveWeight! > 0)
                              ? '${item.liveWeight!.toStringAsFixed(1)} kg'
                              : '—',
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LotHeaderCell extends StatelessWidget {
  final String text;
  const _LotHeaderCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: AppColors.inkSecondary,
        ),
      ),
    );
  }
}

class _LotDataCell extends StatelessWidget {
  final String text;
  const _LotDataCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.inkPrimary,
        ),
      ),
    );
  }
}
