// test/person_ledger_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/core/models/udhaari_model.dart';
import 'package:expense_tracker/core/providers/expense_providers.dart';

void main() {
  group('Khatabook Person Ledger Business Logic Tests', () {
    test('Calculates You Will Get and You Will Give correctly for a person', () {
      final entries = [
        UdhaariModel(
          id: 1,
          personName: 'Vishesh',
          amount: 500.0,
          type: UdhaariType.given, // You gave 500 (He owes you)
          date: DateTime(2026, 8, 10),
          createdAt: DateTime.now(),
        ),
        UdhaariModel(
          id: 2,
          personName: 'Vishesh',
          amount: 200.0,
          type: UdhaariType.taken, // He gave you 200 (He returned 200)
          date: DateTime(2026, 8, 12),
          createdAt: DateTime.now(),
        ),
        UdhaariModel(
          id: 3,
          personName: 'Vishesh',
          amount: 350.0,
          type: UdhaariType.given, // You gave 350
          date: DateTime(2026, 8, 15),
          createdAt: DateTime.now(),
        ),
      ];

      double totalGiven = 0.0;
      double totalGot = 0.0;
      for (final e in entries) {
        if (e.isGiven) totalGiven += e.amount;
        else totalGot += e.amount;
      }
      final netBalance = totalGiven - totalGot;

      expect(totalGiven, 850.0);
      expect(totalGot, 200.0);
      expect(netBalance, 650.0); // You will get 650
      expect(netBalance > 0, true);
    });

    test('Full settlement brings balance to exactly 0', () {
      final entries = [
        UdhaariModel(
          id: 1,
          personName: 'Rahul',
          amount: 1000.0,
          type: UdhaariType.given, // You gave 1000
          date: DateTime(2026, 8, 1),
          createdAt: DateTime.now(),
        ),
        UdhaariModel(
          id: 2,
          personName: 'Rahul',
          amount: 1000.0,
          type: UdhaariType.taken, // Settlement payment of 1000
          date: DateTime(2026, 8, 16),
          note: 'Settlement Payment',
          createdAt: DateTime.now(),
        ),
      ];

      double totalGiven = 0.0;
      double totalGot = 0.0;
      for (final e in entries) {
        if (e.isGiven) totalGiven += e.amount;
        else totalGot += e.amount;
      }
      final netBalance = totalGiven - totalGot;
      final isSettled = netBalance.abs() < 0.01;

      expect(netBalance, 0.0);
      expect(isSettled, true);
    });
  });
}
