import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';

/// Smooth downward-gliding select dropdown anchored cleanly beneath its trigger.
/// Replaces Material's abrupt floating `DropdownButton` overlay.
class AnimatedSelectDropdown<T> extends StatefulWidget {
  final T value;
  final List<T> items;
  final String Function(T item) labelBuilder;
  final IconData? Function(T item)? iconBuilder;
  final ValueChanged<T> onChanged;
  final Color? backgroundColor;
  final Color borderColor;
  final Color? textColor;
  final Color? iconColor;
  final double? minMenuWidth;
  final EdgeInsetsGeometry padding;
  final bool isExpanded;
  final bool openUpward;
  final String? placeholder;
  final bool enabled;

  const AnimatedSelectDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.labelBuilder,
    required this.onChanged,
    this.iconBuilder,
    this.backgroundColor,
    this.borderColor = Colors.transparent,
    this.textColor,
    this.iconColor,
    this.minMenuWidth,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.isExpanded = false,
    this.openUpward = false,
    this.placeholder,
    this.enabled = true,
  });

  @override
  State<AnimatedSelectDropdown<T>> createState() => _AnimatedSelectDropdownState<T>();
}

class _AnimatedSelectDropdownState<T> extends State<AnimatedSelectDropdown<T>>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<Offset> _slideAnim;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 150),
    );
    final curved = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _fadeAnim = curved;
    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(curved);
    _slideAnim = Tween<Offset>(
      begin: widget.openUpward ? const Offset(0, 0.04) : const Offset(0, -0.04),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void dispose() {
    _closeDropdown(immediate: true);
    _animCtrl.dispose();
    super.dispose();
  }

  void _toggleDropdown() {
    if (!widget.enabled) return;
    if (_isOpen) {
      _closeDropdown();
    } else {
      _openDropdown();
    }
  }

  void _openDropdown() {
    if (_isOpen) return;
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final triggerSize = renderBox.size;
    final triggerOffset = renderBox.localToGlobal(Offset.zero);
    final screenWidth = MediaQuery.of(context).size.width;
    final double menuWidth = math.max(
      triggerSize.width,
      widget.minMenuWidth ?? 210.0,
    );

    double dx = 0;
    if (triggerOffset.dx + menuWidth > screenWidth - 12) {
      dx = (screenWidth - 12 - menuWidth) - triggerOffset.dx;
    }
    if (triggerOffset.dx + dx < 12) {
      dx = 12 - triggerOffset.dx;
    }

    _overlayEntry = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _closeDropdown,
              child: const SizedBox.expand(),
            ),
          ),
          CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: widget.openUpward ? Alignment.topLeft : Alignment.bottomLeft,
            followerAnchor: widget.openUpward ? Alignment.bottomLeft : Alignment.topLeft,
            offset: Offset(dx, widget.openUpward ? -6 : 6),
            child: Material(
              color: Colors.transparent,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: ScaleTransition(
                    scale: _scaleAnim,
                    alignment: widget.openUpward ? Alignment.bottomLeft : Alignment.topLeft,
                    child: Container(
                      width: menuWidth,
                      constraints: const BoxConstraints(maxHeight: 360),
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.surfaceBorder),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F172A).withValues(alpha: 0.13),
                            blurRadius: 22,
                            offset: const Offset(0, 10),
                          ),
                          BoxShadow(
                            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: widget.items.map((item) {
                            final isSelected = item == widget.value;
                            final icon = widget.iconBuilder?.call(item);
                            return InkWell(
                              onTap: () async {
                                await _closeDropdown();
                                if (item != widget.value) {
                                  widget.onChanged(item);
                                } else if (widget.labelBuilder(item) == 'Custom Range') {
                                  widget.onChanged(item);
                                }
                              },
                              borderRadius: BorderRadius.circular(8),
                              hoverColor: AppColors.surfaceAlt,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 120),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF2D6A4F).withValues(alpha: 0.10)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    if (icon != null) ...[
                                      Icon(
                                        icon,
                                        size: 16,
                                        color: isSelected
                                            ? const Color(0xFF2D6A4F)
                                            : AppColors.inkMuted,
                                      ),
                                      const SizedBox(width: 9),
                                    ],
                                    Expanded(
                                      child: Text(
                                        widget.labelBuilder(item),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                          color: isSelected
                                              ? const Color(0xFF1B4332)
                                              : AppColors.inkSecondary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: AppColors.accentEmeraldSoft,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    overlay.insert(_overlayEntry!);
    setState(() => _isOpen = true);
    _animCtrl.forward(from: 0);
  }

  Future<void> _closeDropdown({bool immediate = false}) async {
    if (!_isOpen && _overlayEntry == null) return;
    if (mounted && !immediate) {
      setState(() => _isOpen = false);
      await _animCtrl.reverse();
    } else {
      _isOpen = false;
    }
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    final activeIcon = widget.iconBuilder?.call(widget.value);
    final bgColor = widget.backgroundColor ?? AppColors.surfaceAlt;
    final txtColor = widget.textColor ?? AppColors.inkPrimary;
    final icnColor = widget.iconColor ?? AppColors.inkMuted;
    return CompositedTransformTarget(
      link: _layerLink,
      child: Opacity(
        opacity: widget.enabled ? 1.0 : 0.6,
        child: Material(
          color: bgColor,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            onTap: widget.enabled ? _toggleDropdown : null,
            borderRadius: BorderRadius.circular(9),
          child: Container(
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: _isOpen
                    ? const Color(0xFF2D6A4F).withValues(alpha: 0.65)
                    : widget.borderColor,
              ),
            ),
            child: Row(
              mainAxisSize: widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (activeIcon != null) ...[
                  Icon(activeIcon, size: 16, color: icnColor),
                  const SizedBox(width: 8),
                ],
                if (widget.isExpanded)
                  Expanded(
                    child: Text(
                      widget.value == null && widget.placeholder != null
                          ? widget.placeholder!
                          : widget.labelBuilder(widget.value),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: widget.value == null ? FontWeight.w500 : FontWeight.w600,
                        color: widget.value == null ? Colors.grey.shade500 : txtColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                else
                  Text(
                    widget.value == null && widget.placeholder != null
                        ? widget.placeholder!
                        : widget.labelBuilder(widget.value),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: txtColor,
                    ),
                  ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    widget.openUpward
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 19,
                    color: icnColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
