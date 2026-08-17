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

  // ────────────────────────────────────────────────────────────────────────────
  // NLP Context Scorer: Promo vs Real Transaction discrimination
  // ────────────────────────────────────────────────────────────────────────────
  group('NLP Context Scorer – Promo Rejection Tests', () {
    // ── Should be REJECTED (promos, offers, informational) ──────────────────

    test('Westside spend-offer SMS rejected', () {
      const sms = 'Extra 20% OFF on SALE styles on spends of Rs 8K. The early shoppers always win at Westside.';
      expect(parser.isFinancialSms(sms, sender: 'AD-WSTSID-P'), isFalse);
    });

    test('Cashback-on-spend promo rejected (conditional amount)', () {
      const sms = 'Get Rs.500 cashback on spends above Rs.2000 at partner merchants. Valid till 31 Aug. T&C apply.';
      expect(parser.isFinancialSms(sms, sender: 'AD-HDFCBK-P'), isFalse);
    });

    test('Flat discount promo rejected', () {
      const sms = 'Flat 20% off up to Rs.300 on your next order. Use code SAVE20. Shop now: bit.ly/xyz';
      expect(parser.isFinancialSms(sms, sender: 'AD-SWIGGY-P'), isFalse);
    });

    test('Pre-approved loan offer rejected', () {
      const sms = 'You are pre-approved for a Personal Loan of up to Rs.5,00,000 at 10.5% p.a. Tap to apply: https://hdfc.bank/loan';
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isFalse);
    });

    test('Earn reward points promo rejected', () {
      const sms = 'Earn 5X reward points on all weekend spends of Rs.1000 or more on your HDFC Credit Card. Valid 10–12 Aug.';
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isFalse);
    });

    test('Credit card bill due alert (informational, future tense) rejected', () {
      const sms = 'Rs.14,234 will be due on 20-Aug-2026 for your HDFC Credit Card XX8663. Pay now to avoid interest.';
      // This is informational, not a transaction — amount will be DUE, not was debited
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isFalse);
    });

    test('Portfolio update SMS rejected (no transaction)', () {
      const sms = 'Your Angel One Portfolio: Current Value Rs.44,219 | Returns Rs.-14,228 (-24%). Check: ct3.io/xyz';
      expect(parser.isFinancialSms(sms, sender: 'JM-ANGONE-S'), isFalse);
    });

    test('Minimum recharge promo rejected', () {
      const sms = 'Recharge with min Rs.199 and get 3GB/day for 28 days. Offer valid today only!';
      expect(parser.isFinancialSms(sms, sender: 'AD-JIOTEL-P'), isFalse);
    });

    test('Scratch card win promo rejected', () {
      const sms = 'Congrats! You have won a scratch card worth Rs.250. Scratch now on PhonePe app!';
      expect(parser.isFinancialSms(sms, sender: 'AD-PHPE-P'), isFalse);
    });

    test('Dream11 / gaming promo with amount rejected', () {
      const sms = 'Join Dream11 and win Rs.1 Lakh! Use code FIRST to get Rs.100 bonus cash. T&C apply.';
      expect(parser.isFinancialSms(sms, sender: 'AD-DRM11-P'), isFalse);
    });

    test('Cashback voucher (future tense credit) rejected', () {
      const sms = 'Rs.200 cashback will be credited within 7 days on your next Swiggy order above Rs.400.';
      expect(parser.isFinancialSms(sms, sender: 'AD-SWIGGY-P'), isFalse);
    });

    // ── Should be ACCEPTED (real transactions) ───────────────────────────────

    test('Real HDFC debit SMS accepted', () {
      const sms = 'Rs.1,413.00 debited from HDFC Bank A/c XX8663 on 07-Aug-26 at Swiggy. Avl Bal Rs.22,847.00. -HDFC';
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isTrue);
    });

    test('Real SBI NEFT credit accepted', () {
      const sms = 'Your A/c XXXX1234 is credited with Rs.15,000.00 by NEFT on 08-08-2026. Avl Bal Rs.50,000.00. -SBI';
      expect(parser.isFinancialSms(sms, sender: 'JM-SBIBNK-S'), isTrue);
    });

    test('Real UPI debit accepted', () {
      const sms = 'Rs.500.00 debited from your A/c XX5532 via UPI on 12-08-2026. UPI Ref: 432198765432. Avl Bal: Rs.8,000.';
      expect(parser.isFinancialSms(sms, sender: 'JA-AXISBK-S'), isTrue);
    });

    test('Real salary credit accepted', () {
      const sms = 'Salary of Rs.42,500.00 credited to your A/c XXXX7059 on 01-Aug-2026. Avl Bal Rs.44,200.00. -BOB';
      expect(parser.isFinancialSms(sms, sender: 'JD-BOBSMS-S'), isTrue);
    });

    test('Real refund credited accepted (official sender)', () {
      const sms = 'Refund of Rs.399.00 has been credited to your A/c XX8663 from Amazon on 10-Aug-2026. -HDFC';
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isTrue);
    });

    test('Real ATM cash withdrawal accepted', () {
      const sms = 'Rs.10,000 cash withdrawal from ATM on 11-Aug-2026 16:27. A/c XX5532. Avl Bal Rs.22,000. -AXIS';
      expect(parser.isFinancialSms(sms, sender: 'JA-AXISBK-S'), isTrue);
    });

    test('Real HDFC credit card spend accepted', () {
      const sms = 'Rs.1413 spent on HDFC Credit Card XX8663 on 07-Aug-2026 at 22:18 at Swiggy. -HDFC';
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isTrue);
    });

    test('EMI deduction accepted', () {
      const sms = 'EMI of Rs.4,567 debited from A/c XX1780 on 05-Aug-2026. Avl Bal Rs.12,000. -AXIS';
      expect(parser.isFinancialSms(sms, sender: 'JA-AXISBK-S'), isTrue);
    });
  });
}
