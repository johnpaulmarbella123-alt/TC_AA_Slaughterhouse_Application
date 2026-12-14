import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/audit_log_service.dart';
import '../services/walk_in_sms_service.dart';

/// Reusable Walk-In Phone / SMS Notification helper for Tabaco City "AA" Slaughterhouse.
/// Replaces printed claim stubs with a direct, zero-printer SMS / Phone feedback workflow
/// using the walk-in customer's recorded `contact_number`.
class WalkInSmsHelper {
  /// Builds a crisp, pure GSM-7 (single-part <= 160 chars) default SMS message
  /// tailored to the current operational stage for fast TextBee SIM delivery.
  static String buildDefaultMessage({
    required String stage,
    required String refNo,
    required String customerName,
    required String marking,
    String livestockType = '',
    int animalCount = 1,
    String statusSummary = '',
    String amountDue = '',
    String findings = '',
    String inspectorName = '',
    int? passedCount,
    int? condemnedCount,
    int? confinementDays,
  }) {
    final headLabel = '$animalCount ${animalCount == 1 ? 'hd' : 'hds'}';
    final animalInfo = livestockType.isNotEmpty ? '$headLabel $livestockType' : headLabel;
    final markPart = marking.trim().isNotEmpty ? ' [${marking.trim()}]' : '';
    final shortName = customerName.trim().split(RegExp(r'\s+')).first;
    final cleanFindings = WalkInSmsService.sanitizeForGsm7(
      findings.trim().isNotEmpty
          ? findings.trim()
          : (statusSummary.trim().isNotEmpty ? statusSummary.trim() : 'Health issue noted'),
    );
    String clip(String text, int maxLen) =>
        text.length <= maxLen ? text : '${text.substring(0, maxLen - 3).trimRight()}...';

    String rawMsg;
    switch (stage.toLowerCase()) {
      case 'receiving':
        rawMsg =
            '[TC Slaughterhouse] Hi $shortName, walk-in $refNo$markPart ($animalInfo) received. We will text updates for inspection, billing & pickup.';
        break;
      case 'ante_mortem_failed':
        final partial = (passedCount != null && condemnedCount != null && condemnedCount > 0 && passedCount > 0)
            ? '$condemnedCount/$animalCount confined (${confinementDays ?? 2}d), $passedCount ok.'
            : 'Placed in confinement.';
        rawMsg =
            '[TC Slaughterhouse] ANTE-MORTEM FAILED $refNo$markPart: $partial ${clip(cleanFindings, 40)}. Reply CONFINE or TAKE BACK.';
        break;
      case 'post_mortem_failed':
        final pmPartial = (passedCount != null && condemnedCount != null && condemnedCount > 0 && passedCount > 0)
            ? '$condemnedCount/$animalCount condemned, $passedCount ok.'
            : 'Carcass condemned.';
        rawMsg =
            '[TC Slaughterhouse] POST-MORTEM FAILED $refNo$markPart: $pmPartial ${clip(cleanFindings, 45)}. Visit Abattoir Office.';
        break;
      case 'inspection':
        final detail = clip(
          WalkInSmsService.sanitizeForGsm7(
            statusSummary.trim().isNotEmpty ? statusSummary : 'Inspection updated',
          ),
          75,
        );
        rawMsg = '[TC Slaughterhouse] $refNo$markPart ($animalInfo): $detail.';
        break;
      case 'bill_ready':
        final wtPart = statusSummary.trim().isNotEmpty ? ' (${clip(statusSummary.trim(), 25)})' : '';
        final amtPart = amountDue.trim().isNotEmpty ? ' Fee: ${amountDue.trim()}.' : '';
        rawMsg =
            '[TC Slaughterhouse] READY FOR PAYMENT $refNo$markPart$wtPart.$amtPart Please pay at the Cashier window before 5PM.';
        break;
      case 'payment_confirmed':
        final amtPart = amountDue.trim().isNotEmpty ? ' ${amountDue.trim()}' : '';
        rawMsg =
            '[TC Slaughterhouse] PAID$amtPart for $refNo$markPart. Payment confirmed! Proceed to Releasing Bay for meat pickup/dispatch.';
        break;
      case 'pickup_ready':
        rawMsg =
            '[TC Slaughterhouse] READY FOR PICKUP $refNo$markPart ($animalInfo). Claim at Releasing Bay before 5PM (PHP 150/night cold storage after).';
        break;
      case 'out_for_delivery':
        final driverInfo = statusSummary.trim().isNotEmpty ? ' (${clip(statusSummary.trim(), 38)})' : '';
        rawMsg =
            '[TC Slaughterhouse] OUT FOR DELIVERY $refNo$markPart ($animalInfo)$driverInfo. En route to your market stall.';
        break;
      case 'released':
        rawMsg =
            '[TC Slaughterhouse] MEAT RELEASED $refNo$markPart ($animalInfo). Handover confirmed. Thank you!';
        break;
      case 'payment':
        final amtPart = amountDue.trim().isNotEmpty ? ' Total: ${amountDue.trim()}.' : '';
        rawMsg =
            '[TC Slaughterhouse] Billing ready for $refNo$markPart.$amtPart Please settle payment at the Abattoir Cashier window.';
        break;
      case 'releasing':
        rawMsg =
            '[TC Slaughterhouse] $refNo$markPart ($animalInfo) is cleared and ready for pickup at the Releasing Bay. Present this Ref #.';
        break;
      default:
        rawMsg =
            '[TC Slaughterhouse] Update for $refNo$markPart: ${clip(WalkInSmsService.sanitizeForGsm7(statusSummary.isNotEmpty ? statusSummary : "Status updated"), 85)}.';
    }
    return WalkInSmsService.sanitizeForGsm7(rawMsg);
  }

  /// Compact icon button to drop into any operational table/card row when a request has a phone number.
  static Widget buildNotifyButton({
    required BuildContext context,
    required String contactNumber,
    required String stage,
    required String refNo,
    required String customerName,
    String marking = '',
    String livestockType = '',
    int animalCount = 1,
    String statusSummary = '',
    String amountDue = '',
    String findings = '',
    String inspectorName = '',
    String? requestId,
  }) {
    final phone = contactNumber.trim();
    if (phone.isEmpty) return const SizedBox.shrink();

    return Tooltip(
      message: 'Notify Walk-In Customer via SMS ($phone)',
      child: IconButton(
        onPressed: () => showSmsFeedbackDialog(
          context: context,
          contactNumber: phone,
          stage: stage,
          refNo: refNo,
          customerName: customerName,
          marking: marking,
          livestockType: livestockType,
          animalCount: animalCount,
          statusSummary: statusSummary,
          amountDue: amountDue,
          findings: findings,
          inspectorName: inspectorName,
          requestId: requestId,
        ),
        icon: const Icon(Icons.sms_outlined, size: 18, color: Color(0xFF0F5132)),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFFD1FAE5),
          padding: const EdgeInsets.all(6),
          minimumSize: const Size(32, 32),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  /// Opens an editable SMS notification dialog with 1-click Copy Message, Copy Phone,
  /// Open SMS App (`sms:`), and automatic Audit Trail logging.
  static Future<void> showSmsFeedbackDialog({
    required BuildContext context,
    required String contactNumber,
    required String stage,
    required String refNo,
    required String customerName,
    String marking = '',
    String livestockType = '',
    int animalCount = 1,
    String statusSummary = '',
    String amountDue = '',
    String findings = '',
    String inspectorName = '',
    String? requestId,
  }) async {
    final phone = contactNumber.trim();
    final msgCtrl = TextEditingController(
      text: buildDefaultMessage(
        stage: stage,
        refNo: refNo,
        customerName: customerName,
        marking: marking,
        livestockType: livestockType,
        animalCount: animalCount,
        statusSummary: statusSummary,
        amountDue: amountDue,
        findings: findings,
        inspectorName: inspectorName,
      ),
    );

    bool isSending = false;
    bool isSent = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Container(
          width: 520,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.sms_outlined, color: Color(0xFF0F5132), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Walk-In Customer SMS / Phone Update',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$customerName • Ref: $refNo',
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F6F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.phone_outlined, size: 18, color: Color(0xFF0F5132)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SelectableText(
                        phone.isNotEmpty ? phone : 'No phone number recorded',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    if (phone.isNotEmpty)
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: phone));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Phone number copied: $phone'),
                              backgroundColor: const Color(0xFF0F5132),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 14),
                        label: const Text('Copy No.', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'SMS Status / Feedback Message (editable)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: msgCtrl,
                maxLines: 4,
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF0F172A), height: 1.4),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: isSending
                        ? null
                        : () async {
                            await Clipboard.setData(ClipboardData(text: msgCtrl.text.trim()));
                            await AuditLogService.instance.log(
                              action: 'WALKIN_SMS_NOTIFIED',
                              module: stage.toUpperCase(),
                              targetId: requestId ?? refNo,
                              details: {
                                'method': 'copy_sms',
                                'customer_name': customerName,
                                'contact_number': phone,
                                'ref_no': refNo,
                              },
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('SMS message copied for $customerName ($phone)'),
                                  backgroundColor: const Color(0xFF0F5132),
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copy SMS'),
                  ),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: isSending
                          ? null
                          : () async {
                              final body = Uri.encodeComponent(msgCtrl.text.trim());
                              final uri = Uri.parse('sms:$phone?body=$body');
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri);
                              } else if (context.mounted) {
                                Clipboard.setData(ClipboardData(text: msgCtrl.text.trim()));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('SMS app not available on desktop — message copied to clipboard!'),
                                    backgroundColor: Color(0xFF0F5132),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.open_in_new, size: 15),
                      label: const Text('SMS App'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: (isSending || isSent)
                          ? null
                          : () async {
                              setDialogState(() => isSending = true);
                              final result = await WalkInSmsService.sendSms(
                                phone: phone,
                                message: msgCtrl.text.trim(),
                                stage: stage,
                                refNo: refNo,
                                customerName: customerName,
                                requestId: requestId,
                              );
                              if (ctx.mounted) {
                                setDialogState(() {
                                  isSending = false;
                                  if (result.success) isSent = true;
                                });
                              }
                              if (!result.success && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(result.message),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            },
                      icon: isSending
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(
                              isSent ? Icons.check_circle_outline : Icons.send_rounded,
                              size: 16,
                            ),
                      label: Text(isSending ? 'Sending...' : (isSent ? 'Sent \u2713' : 'Send SMS Now')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSent ? const Color(0xFF15803D) : const Color(0xFF0F5132),
                        disabledBackgroundColor: isSent
                            ? const Color(0xFF15803D)
                            : const Color(0xFF0F5132).withValues(alpha: 0.7),
                        disabledForegroundColor: Colors.white,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
    msgCtrl.dispose();
  }
}
