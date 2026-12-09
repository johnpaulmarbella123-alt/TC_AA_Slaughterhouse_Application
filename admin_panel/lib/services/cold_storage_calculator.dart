class ColdStorageResult {
  final int nightsTotal;
  final int nightsBilled;
  final int nightsCollected;
  final DateTime? deadline;

  const ColdStorageResult({
    required this.nightsTotal,
    required this.nightsBilled,
    required this.nightsCollected,
    this.deadline,
  });

  int get balanceNights => (nightsTotal - nightsBilled - nightsCollected).clamp(0, 1 << 30);
  double get totalFee => nightsTotal * ColdStorageCalculator.ratePerNight;
  double get balanceFee => balanceNights * ColdStorageCalculator.ratePerNight;
  double get settledFee => (totalFee - balanceFee).clamp(0.0, double.infinity);
  bool get isOverdue => nightsTotal > 0;
  bool get hasUnpaidBalance => balanceNights > 0;

  String get lineLabel => ColdStorageCalculator.formatLineLabel(nightsTotal);
}

class ColdStorageCalculator {
  static const double ratePerNight = 150.0;

  static String formatLineLabel(int nights) {
    final n = nights <= 0 ? 1 : nights;
    final unit = n == 1 ? 'night' : 'nights';
    return 'Cold Storage Fee ($n $unit × \u20b1${ratePerNight.toStringAsFixed(0)})';
  }

  static bool hasPickupNotice(Map<String, dynamic> req, Map<String, dynamic>? tracking) {
    final notes = (req['release_notes'] ?? '').toString();
    return (tracking != null && tracking['pickup_notified_at'] != null) ||
        notes.contains('Notified ready for collection') ||
        (req['pickup_deadline'] != null && req['pickup_deadline'].toString().isNotEmpty) ||
        (tracking?['pickup_deadline'] != null && tracking!['pickup_deadline'].toString().isNotEmpty);
  }

  static DateTime? deadline(Map<String, dynamic> req, Map<String, dynamic>? tracking) {
    if (!hasPickupNotice(req, tracking)) return null;

    final explicitStr = tracking?['pickup_deadline'] ?? req['pickup_deadline'];
    if (explicitStr != null && explicitStr.toString().trim().isNotEmpty) {
      final parsed = DateTime.tryParse(explicitStr.toString());
      if (parsed != null) return parsed.toLocal();
    }

    DateTime? baseDate;
    final notifiedAtStr = tracking?['pickup_notified_at'];
    if (notifiedAtStr != null && notifiedAtStr.toString().trim().isNotEmpty) {
      baseDate = DateTime.tryParse(notifiedAtStr.toString())?.toLocal();
    }
    if (baseDate == null) {
      final notes = (req['release_notes'] ?? '').toString();
      final match = RegExp(r'Notified ready for collection at ([0-9T:\.\-\+Z]+)').firstMatch(notes);
      if (match != null) {
        baseDate = DateTime.tryParse(match.group(1)!)?.toLocal();
      }
    }
    if (baseDate == null) return null;

    var pickupDeadline = DateTime(baseDate.year, baseDate.month, baseDate.day, 17, 0, 0);
    if (!baseDate.isBefore(pickupDeadline)) {
      pickupDeadline = pickupDeadline.add(const Duration(days: 1));
    }
    return pickupDeadline;
  }

  static int _parseInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val == null) return 0;
    return int.tryParse(val.toString()) ?? 0;
  }

  static ColdStorageResult compute(
    Map<String, dynamic> req,
    Map<String, dynamic>? tracking, {
    DateTime? now,
  }) {
    if (req['request_type'] != 'barangay') {
      return const ColdStorageResult(
        nightsTotal: 0,
        nightsBilled: 0,
        nightsCollected: 0,
      );
    }

    final notes = (req['release_notes'] ?? '').toString();
    final isReleased = req['status']?.toString().trim().toLowerCase() == 'released';

    final legacyBilled = tracking?['cold_storage_billed_on_receipt'] == true;
    final legacyCollected = tracking?['cold_storage_collected_at_release'] == true ||
        notes.contains('Cold storage fee of \u20b1150.00 collected') ||
        RegExp(r'Cold storage fee of \u20b1[0-9,.]+ .*collected', caseSensitive: false).hasMatch(notes);

    int nightsBilled = _parseInt(tracking?['cold_storage_nights_billed_on_receipt']);
    if (nightsBilled == 0 && legacyBilled) nightsBilled = 1;

    int explicitCollected = _parseInt(tracking?['cold_storage_nights_collected_at_release']);

    // If already released without any cold storage fee ever billed or collected, do not charge retroactively.
    if (isReleased && nightsBilled == 0 && explicitCollected == 0 && !legacyCollected) {
      return const ColdStorageResult(
        nightsTotal: 0,
        nightsBilled: 0,
        nightsCollected: 0,
      );
    }

    final dl = deadline(req, tracking);
    DateTime endTime = (now ?? DateTime.now()).toLocal();
    if (isReleased) {
      final releasedAtStr = req['released_at'] ?? tracking?['cold_storage_collected_at'];
      if (releasedAtStr != null && releasedAtStr.toString().trim().isNotEmpty) {
        final parsedRel = DateTime.tryParse(releasedAtStr.toString());
        if (parsedRel != null) endTime = parsedRel.toLocal();
      }
    }

    int nightsTotal = 0;
    if (dl != null && endTime.isAfter(dl)) {
      nightsTotal = 1 + endTime.difference(dl).inDays;
    }

    // Ensure legacy records that explicitly billed/collected at least 1 night keep their night count
    if (nightsTotal < nightsBilled + explicitCollected) {
      nightsTotal = nightsBilled + explicitCollected;
    }
    if (nightsTotal == 0 && (legacyBilled || legacyCollected)) {
      nightsTotal = 1;
    }

    int nightsCollected = explicitCollected;
    if (nightsCollected == 0 && (legacyCollected || isReleased)) {
      nightsCollected = (nightsTotal - nightsBilled).clamp(0, 1 << 30);
    }

    return ColdStorageResult(
      nightsTotal: nightsTotal,
      nightsBilled: nightsBilled,
      nightsCollected: nightsCollected,
      deadline: dl,
    );
  }
}
