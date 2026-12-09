import 'package:flutter/material.dart';
import '../services/staff_notification_service.dart';
import '../services/notification_sound_service.dart';
import '../theme.dart';

/// Header bell for Admin / Clerk / Inspector dashboards.
/// Shows unread count and a dropdown list of staff notifications.
class StaffNotificationBell extends StatefulWidget {
  final void Function(int moduleIndex, [String? tab]) onNavigate;

  const StaffNotificationBell({super.key, required this.onNavigate});

  @override
  State<StaffNotificationBell> createState() => _StaffNotificationBellState();
}

class _StaffNotificationBellState extends State<StaffNotificationBell> {
  final MenuController _menuController = MenuController();
  final _service = StaffNotificationService.instance;

  @override
  void initState() {
    super.initState();
    _service.start(); // idempotent
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours} hr ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes} min ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        final unread = _service.unreadCount;
        final isDark = AppColors.isDark(context);
        return MenuAnchor(
          controller: _menuController,
          alignmentOffset: const Offset(-310, 6),
          style: MenuStyle(
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            backgroundColor: WidgetStatePropertyAll(
              isDark ? AppColors.darkCard : Colors.white,
            ),
            elevation: const WidgetStatePropertyAll(8),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                ),
              ),
            ),
          ),
          menuChildren: [_buildPanel()],
          builder: (context, controller, _) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurfaceAlt : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                ),
              ),
              child: IconButton(
                tooltip: 'Notifications',
                onPressed: () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    _service.refresh();
                    controller.open();
                  }
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      unread > 0 ? Icons.notifications_active_outlined : Icons.notifications_outlined,
                      size: 20,
                      color: unread > 0
                          ? (isDark ? AppColors.darkAccent : const Color(0xFF2D6A4F))
                          : (isDark ? AppColors.darkSubtext : const Color(0xFF64748B)),
                    ),
                    if (unread > 0)
                      Positioned(
                        right: -8,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white, width: 1.2),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPanel() {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        final items = _service.items;
        final unread = _service.unreadCount;
        final isDark = AppColors.isDark(context);
        return SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
                child: Row(
                  children: [
                    Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.darkText : const Color(0xFF0F172A),
                      ),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.45) : const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$unread new',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    ListenableBuilder(
                      listenable: NotificationSoundService.instance,
                      builder: (context, _) {
                        final isMuted = NotificationSoundService.instance.isMuted;
                        return IconButton(
                          tooltip: isMuted ? 'Unmute notification sound' : 'Mute notification sound',
                          onPressed: () => NotificationSoundService.instance.toggleMute(),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          icon: Icon(
                            isMuted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
                            size: 18,
                            color: isMuted
                                ? const Color(0xFF94A3B8)
                                : (isDark ? AppColors.darkAccent : const Color(0xFF2D6A4F)),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: unread > 0 ? () => _service.markAllRead() : null,
                      child: const Text('Mark all as read', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
              ),
              // Body
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: items.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          children: [
                            Icon(
                              Icons.notifications_none,
                              size: 36,
                              color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "You're all caught up",
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? AppColors.darkSubtext : const Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: isDark ? AppColors.darkBorder : const Color(0xFFF1F5F9),
                        ),
                        itemBuilder: (context, i) => _buildItem(items[i]),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem(StaffNotification n) {
    final isUnread = _service.isUnread(n);

    final IconData iconData;
    final Color accent;
    final Color bg;
    final String moduleLabel;

    switch (n.type) {
      case 'doc_verified':
      case 'separate_facility':
        iconData = Icons.fact_check_outlined;
        accent = const Color(0xFF059669);
        bg = const Color(0xFFD1FAE5);
        moduleLabel = 'Slaughter & Inspection';
        break;
      case 'ready_for_payment':
        iconData = Icons.payments_outlined;
        accent = const Color(0xFF7C3AED);
        bg = const Color(0xFFEDE9FE);
        moduleLabel = 'Payment & Cashiering';
        break;
      case 'new_customer':
        iconData = Icons.person_add_alt_1_outlined;
        accent = const Color(0xFF0284C7);
        bg = const Color(0xFFE0F2FE);
        moduleLabel = 'Customer Accounts';
        break;
      case 'ready_for_release':
        iconData = Icons.inventory_2_outlined;
        accent = const Color(0xFF0D9488);
        bg = const Color(0xFFCCFBF1);
        moduleLabel = 'Meat Releasing';
        break;
      case 'inspection_flagged':
        iconData = Icons.warning_amber_rounded;
        accent = const Color(0xFFDC2626);
        bg = const Color(0xFFFEE2E2);
        moduleLabel = 'Slaughter & Inspection';
        break;
      default:
        iconData = Icons.assignment_outlined;
        accent = const Color(0xFF2563EB);
        bg = const Color(0xFFDBEAFE);
        moduleLabel = 'Receiving';
    }

    final isDark = AppColors.isDark(context);

    return InkWell(
      onTap: () {
        _service.markRead([n.id]);
        _menuController.close();
        widget.onNavigate(n.targetModule, n.targetTab);
      },
      child: Container(
        color: isUnread
            ? (isDark ? AppColors.darkAccent.withValues(alpha: 0.10) : const Color(0xFFF0FDF4))
            : (isDark ? AppColors.darkCard : Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isDark ? accent.withValues(alpha: 0.18) : bg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(iconData, size: 18, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isUnread ? FontWeight.w800 : FontWeight.w600,
                      color: isDark ? AppColors.darkText : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    n.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.darkSubtext : const Color(0xFF475569),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${_timeAgo(n.createdAt)} · $moduleLabel',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark ? AppColors.darkSubtext.withValues(alpha: 0.75) : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
            if (isUnread) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: 'Acknowledge',
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _service.markRead([n.id]),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.check_circle_outline, size: 17, color: accent),
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(top: 8, left: 2),
                width: 7,
                height: 7,
                decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

