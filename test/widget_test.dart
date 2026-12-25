import 'package:flutter_test/flutter_test.dart';
import 'package:k20_manager/models/app_models.dart';

void main() {
  group('BillingCycleInfo (225 GB, renewal day 15)', () {
    test('computes cycle starting Dec 15 when today is Dec 25', () {
      const settings = AppSettings(
        packageGb: 225,
        renewalDay: 15,
        useDecimalGb: true,
        baselineUsedGb: 50,
        baselineRouterBytes: 10000000000,
      );
      final info = BillingCycleInfo.compute(
        now: DateTime(2026, 12, 25),
        settings: settings,
        currentRouterBytes: 35000000000, // +25 GB decimal delta
        isDemo: false,
        demoUsedGb: 0,
      );

      expect(info.cycleStart, DateTime(2026, 12, 15));
      expect(info.cycleEnd, DateTime(2027, 1, 15));
      expect(info.totalDays, 31);
      expect(info.elapsedDays, 11);
      expect(info.daysRemaining, 21);
      expect(info.usedGb, closeTo(75.0, 0.001));
      expect(info.remainingGb, closeTo(150.0, 0.001));
    });

    test('computes cycle starting previous month when before the 15th', () {
      const settings = AppSettings(
        packageGb: 225,
        renewalDay: 15,
      );
      final info = BillingCycleInfo.compute(
        now: DateTime(2026, 12, 10),
        settings: settings,
        currentRouterBytes: 0,
        isDemo: false,
        demoUsedGb: 0,
      );

      expect(info.cycleStart, DateTime(2026, 11, 15));
      expect(info.cycleEnd, DateTime(2026, 12, 15));
      expect(info.daysRemaining, 5);
    });
  });

  group('ManagedDevice', () {
    test('normalizes MAC addresses consistently', () {
      expect(
        ManagedDevice.normalizeMac('a4-50-46-11-22-33'),
        'A4:50:46:11:22:33',
      );
    });

    test('flags quota warning and exceeded accurately', () {
      const d = ManagedDevice(
        mac: 'AA:BB:CC:DD:EE:FF',
        quotaGb: 50,
        usedGb: 42,
      );
      expect(d.isQuotaWarning, isTrue);
      expect(d.isQuotaExceeded, isFalse);

      final over = d.copyWith(usedGb: 50);
      expect(over.isQuotaExceeded, isTrue);
      expect(over.remainingQuotaGb, 0);
    });
  });
}
