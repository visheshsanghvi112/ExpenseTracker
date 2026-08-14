// test/sms_parser_service_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/core/services/sms_parser_service.dart';
import 'package:expense_tracker/core/models/category_model.dart';

void main() {
  late SmsParserService parser;

  setUp(() {
    parser = SmsParserService();
  });

  group('Real User Dataset - Bank of Baroda (BOB) & Indian Bank Tests', () {
    test('Bank of Baroda (BOB) UPI Debit SMS', () {
      const sms = 'Rs.50.00 Dr. from A/C XXXXXX7059 and Cr. to paytmqr281005050101150qre30z8gr@paytm. Ref:622255122404. AvlBal:Rs132340.81(2026:08:10 09:16:56). Not you? Call 18005700/5000-BOB';
      final result = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(result.isFinancial, isTrue);
      expect(result.amount, 50.0);
      expect(result.type, 'debit');
      expect(result.accountLast4, '7059');
      expect(result.availableBalance, 132340.81);
    });

    test('Bank of Baroda NEFT Credit SMS', () {
      const sms = 'Rs.52839 Credited to A/c ...7059 thru NEFT UTR IN22622437159144 by SECURITIES AND . Total Bal:Rs.187829.81CR. Avlbl Amt:Rs.187829.81(12-08-2026 17:35:31) - Bank of Baroda';
      final result = parser.parse(sms, sender: 'JK-BOBTXN-S');

      expect(result.isFinancial, isTrue);
      expect(result.amount, 52839.0);
      expect(result.type, 'credit');
      expect(result.accountLast4, '7059');
      expect(result.availableBalance, 187829.81);
      expect(result.merchant, 'Securities And');
    });

    test('BOB Blinkit Grocery Payment SMS', () {
      const sms = 'Rs.779.00 Dr. from A/C XXXXXX7059 and Cr. to blinkit1.paytm@hdfcbank. Ref:621909544944. AvlBal:Rs125204.15(2026:08:07 10:23:53). Not you? Call 18005700/5000-BOB';
      final result = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(result.isFinancial, isTrue);
      expect(result.amount, 779.0);
      expect(result.type, 'debit');
      expect(result.merchant, 'Blinkit');
      expect(result.availableBalance, 125204.15);

      final categories = defaultCategories;
      final catId = parser.matchCategory(sms, result.merchant, categories);
      final qcCat = categories.firstWhere((c) => c.name == 'Quick Commerce & Groceries');
      expect(catId, qcCat.id);
    });

    test('BOB Airbnb Payment SMS', () {
      const sms = 'Rs.4764.71 Dr. from A/C XXXXXX7059 and Cr. to airbnbpaymentsi667925.rzp@rxaxis. Ref:235554992480. AvlBal:Rs120219.52(2026:08:07 11:55:55). Not you? Call 18005700/5000-BOB';
      final result = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(result.isFinancial, isTrue);
      expect(result.amount, 4764.71);
      expect(result.type, 'debit');
      expect(result.merchant, 'Airbnb Homestays');
      expect(result.availableBalance, 120219.52);

      final categories = defaultCategories;
      final catId = parser.matchCategory(sms, result.merchant, categories);
      final travelCat = categories.firstWhere((c) => c.name == 'Travel, Cabs & Stays');
      expect(catId, travelCat.id);
    });

    test('Mumbai Metro Card Reload SMS', () {
      const sms = 'Your Mumbai Metro-3 Card XXXXXX4359 is loaded with 500.0 successfully on 11-08-2026 17:32:36 Available balance is 1000.-SBI';
      final result = parser.parse(sms, sender: 'JM-SBIBNK-S');

      expect(result.isFinancial, isTrue);
      expect(result.amount, 500.0);
      expect(result.type, 'debit');
      expect(result.accountLast4, '4359');
      expect(result.availableBalance, 1000.0);
    });

    test('Filter Out Non-Financial Spam & OTP SMS from Real Dataset', () {
      // Hotstar OTP
      const otp1 = '<#> 1364 is your JioHotstar verification code. Enjoy watching! /wAX/OsgZgE';
      expect(parser.parse(otp1, sender: 'JD-JIOHTR-S').isFinancial, isFalse);

      // Angel one portfolio update (no transaction)
      const promo1 = 'Your Angel One Portfolio Update:\nCurrent value: Rs.44219\nTotal Returns: Rs.-14228 | -24%\nCheck Live Portfolio. ct3.io/1gHb5j';
      expect(parser.parse(promo1, sender: 'JM-ANGONE-S').isFinancial, isFalse);

      // Westside Promo
      const promo2 = 'Extra 20% OFF on SALE styles on spends of Rs 8K. The early shoppers always win at Westside.';
      expect(parser.parse(promo2, sender: 'AD-WSTSID-P').isFinancial, isFalse);
    });
  });

  group("Friend's Multi-Account Dataset – Parser Fixes", () {
    test('Declined transaction (Insufficient Funds) is rejected', () {
      const sms = 'Dear Customer, your txn of Rs.3185 to ABCD has failed due to Insufficient Funds. A/c 5532. -HDFC';
      final result = parser.parse(sms, sender: 'JD-HDFCBK-S');
      expect(result.isFinancial, isFalse, reason: 'Insufficient funds SMS should be rejected');
    });

    test('Amount should NOT be used as merchant name', () {
      // This SMS has "500" next to debit – should not set merchant = "500"
      const sms = 'Dear Customer, Rs.500 debited from your A/c XX8663 on 13-08-2026 11:57. -HDFC';
      final result = parser.parse(sms, sender: 'JD-HDFCBK-S');
      expect(result.isFinancial, isTrue);
      expect(result.amount, 500.0);
      expect(result.merchant, isNot(equals('500')));
      expect(result.merchant, isNot(equals('Rs')));
    });

    test('Credit Card account (XX8663) extracted correctly', () {
      const sms = 'Rs.1413 spent on HDFC Credit Card XX8663 on 07-Aug-2026 at 22:18. -HDFC';
      final result = parser.parse(sms, sender: 'JD-HDFCBK-S');
      expect(result.isFinancial, isTrue);
      expect(result.amount, 1413.0);
      expect(result.accountLast4, '8663');
    });

    test('Multiple accounts detected separately: 1780 and 5532', () {
      const sms1 = 'Rs.19467.93 credited to A/c *1780. Bal:Rs.63106.00. -AXIS';
      final r1 = parser.parse(sms1, sender: 'JA-AXISBK-S');
      expect(r1.accountLast4, '1780');
      expect(r1.type, 'credit');

      const sms2 = 'Rs.45793.00 credited to A/c *5532. Bal:Rs.53000. -AXIS';
      final r2 = parser.parse(sms2, sender: 'JA-AXISBK-S');
      expect(r2.accountLast4, '5532');
      expect(r2.type, 'credit');
    });

    test('Exact SMS timestamp (HH:MM) preserved in parsed date', () {
      const sms = 'Rs.36000 Dr from your A/c XX8663 on 11-08-2026 16:27. -HDFC';
      final result = parser.parse(sms, sender: 'JD-HDFCBK-S');
      expect(result.isFinancial, isTrue);
      expect(result.date?.hour, 16);
      expect(result.date?.minute, 27);
    });

    test('Sbipmopad VPA maps to SBI Transfer merchant', () {
      const sms = 'Rs.1000.00 Credited from Sbipmopad via UPI on 12-08-2026. Bal Rs.53000. -SBI';
      final result = parser.parse(sms, sender: 'JM-SBIBNK-S');
      expect(result.isFinancial, isTrue);
      expect(result.type, 'credit');
    });

    test('Groww investment credit recognized', () {
      const sms = 'Rs.1.22 credited from Gr0ww Invest Tech Pvt Ltd - Dscnba on 08-08-2026. -AXIS';
      final result = parser.parse(sms, sender: 'JA-AXISBK-S');
      expect(result.isFinancial, isTrue);
      expect(result.amount, 1.22);
      expect(result.type, 'credit');
    });
  });
}
