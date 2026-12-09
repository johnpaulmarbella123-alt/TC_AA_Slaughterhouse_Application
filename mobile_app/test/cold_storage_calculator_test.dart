import 'package:flutter_test/flutter_test.dart';
import 'package:tc_aa_slaughterhouse/utils/cold_storage_calculator.dart';

void main() {
  group('ColdStorageCalculator', () {
    final deadline = DateTime(2026, 12, 3, 17, 0);
    final baseReq = <String, dynamic>{
      'id': 41,
      'request_type': 'barangay',
      'status': 'paid',
      'release_notes': '',
    };
    final baseTracking = <String, dynamic>{
      'pickup_deadline': deadline.toIso8601String(),
      'pickup_notified_at': DateTime(2026, 12, 3, 10, 0).toIso8601String(),
    };

    test('returns 0 nights before the 5:00 PM deadline', () {
      final res = ColdStorageCalculator.compute(
        baseReq,
        baseTracking,
        now: DateTime(2026, 12, 3, 16, 59),
      );
      expect(res.nightsTotal, 0);
      expect(res.totalFee, 0.0);
      expect(res.balanceFee, 0.0);
    });

    test('returns 1 night (₱150) 1 minute after the deadline', () {
      final res = ColdStorageCalculator.compute(
        baseReq,
        baseTracking,
        now: DateTime(2026, 12, 3, 17, 1),
      );
      expect(res.nightsTotal, 1);
      expect(res.totalFee, 150.0);
      expect(res.balanceNights, 1);
      expect(res.balanceFee, 150.0);
      expect(res.lineLabel, 'Cold Storage Fee (1 night × \u20b1150)');
    });

    test('returns 2 nights (₱300) 24h + 1 minute after the deadline', () {
      final res = ColdStorageCalculator.compute(
        baseReq,
        baseTracking,
        now: DateTime(2026, 12, 4, 17, 1),
      );
      expect(res.nightsTotal, 2);
      expect(res.totalFee, 300.0);
      expect(res.balanceFee, 300.0);
      expect(res.lineLabel, 'Cold Storage Fee (2 nights × \u20b1150)');
    });

    test('stops counting at released_at once meat is released', () {
      final releasedReq = <String, dynamic>{
        ...baseReq,
        'status': 'released',
        'released_at': DateTime(2026, 12, 5, 9, 0).toIso8601String(),
      };
      final tracking = <String, dynamic>{
        ...baseTracking,
        'cold_storage_collected_at_release': true,
        'cold_storage_nights_collected_at_release': 2,
      };
      // Even 10 days later, nights stay frozen at 2 (Dec 3 night + Dec 4 night)
      final res = ColdStorageCalculator.compute(
        releasedReq,
        tracking,
        now: DateTime(2026, 12, 15, 20, 0),
      );
      expect(res.nightsTotal, 2);
      expect(res.totalFee, 300.0);
      expect(res.balanceFee, 0.0);
    });

    test('paid with 1 night billed, now 3 nights -> balance of 2 nights (₱300)', () {
      final tracking = <String, dynamic>{
        ...baseTracking,
        'cold_storage_billed_on_receipt': true,
        'cold_storage_nights_billed_on_receipt': 1,
      };
      final res = ColdStorageCalculator.compute(
        baseReq,
        tracking,
        now: DateTime(2026, 12, 5, 17, 5),
      );
      expect(res.nightsTotal, 3);
      expect(res.nightsBilled, 1);
      expect(res.balanceNights, 2);
      expect(res.totalFee, 450.0);
      expect(res.balanceFee, 300.0);
    });

    test('legacy cold_storage_billed_on_receipt: true counts as 1 night billed', () {
      final tracking = <String, dynamic>{
        ...baseTracking,
        'cold_storage_billed_on_receipt': true,
      };
      final res = ColdStorageCalculator.compute(
        baseReq,
        tracking,
        now: DateTime(2026, 12, 4, 17, 5),
      );
      expect(res.nightsTotal, 2);
      expect(res.nightsBilled, 1);
      expect(res.balanceNights, 1);
      expect(res.balanceFee, 150.0);
    });

    test('legacy cold_storage_collected_at_release: true has ₱0 balance', () {
      final tracking = <String, dynamic>{
        ...baseTracking,
        'cold_storage_collected_at_release': true,
      };
      final res = ColdStorageCalculator.compute(
        baseReq,
        tracking,
        now: DateTime(2026, 12, 4, 18, 0),
      );
      expect(res.nightsTotal, 2);
      expect(res.balanceNights, 0);
      expect(res.balanceFee, 0.0);
    });
  });
}
