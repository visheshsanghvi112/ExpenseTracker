// test/sms_parser_service_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/core/services/sms_parser_service.dart';
import 'package:expense_tracker/core/models/category_model.dart';
import 'package:expense_tracker/core/models/merchant_rule_model.dart';

void main() {
  late SmsParserService parser;

  setUp(() {
    parser = SmsParserService();
  });

  group('User Learning & Custom Merchant Rules Override Tests', () {
    test('User rule overrides cryptic VPA with custom merchant name and category', () {
      final userRules = [
        MerchantRuleModel(
          pattern: 'paytmqr5f904k',
          merchantName: 'Raju Tea Stall',
          categoryId: 2, // Food & Dining
        ),
      ];

      const sms = 'Rs.30.00 Dr. from A/C XXXXXX7059 and Cr. to paytmqr5f904k@ptys. Ref:655428764551. AvlBal:Rs58843.08(2026:07:07 09:25:07). -BOB';
      final result = parser.parse(sms, sender: 'JK-BOBSMS-S', userRules: userRules);

      expect(result.isFinancial, isTrue);
      expect(result.merchant, 'Raju Tea Stall');

      final catId = parser.matchCategory(sms, result.merchant, defaultCategories, userRules: userRules);
      expect(catId, 2);
    });

    test('User rule for mobile number UPI transfer overrides person name', () {
      final userRules = [
        MerchantRuleModel(
          pattern: '7016914293@ptaxis',
          merchantName: 'Aman (House Rent)',
          categoryId: 5,
        ),
      ];

      const sms = 'Rs.15000.00 Dr. from A/C XXXXXX7059 and Cr. to 7016914293@ptaxis. Ref:659554019768. AvlBal:Rs191327.32. -BOB';
      final result = parser.parse(sms, sender: 'JK-BOBSMS-S', userRules: userRules);

      expect(result.isFinancial, isTrue);
      expect(result.merchant, 'Aman (House Rent)');
      expect(result.amount, 15000.0);
    });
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

    test('Bank of Baroda ATM Cash Withdrawal', () {
      const sms = 'Rs.13000.00 withdrawn from A/c ...7059 at ATM TID 6BCPTANK02 Ref.7765 Avlbal Amt:Rs.125935.59(29-07-2026 17:54:51).In case your a/c is debited but cash is not dispensed from the ATM, the transaction will be automatically reversed within 48 hours. TC apply. If not used by you, call 18005700-BOB';
      final result = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(result.isFinancial, isTrue);
      expect(result.amount, 13000.0);
      expect(result.type, 'debit');
      expect(result.accountLast4, '7059');
      expect(result.availableBalance, 125935.59);
      expect(result.merchant, contains('ATM'));

      final catId = parser.matchCategory(sms, result.merchant, defaultCategories);
      final atmCat = defaultCategories.firstWhere((c) => c.name == 'ATM & Cash');
      expect(catId, atmCat.id);
    });

    test('Two rapid consecutive payments of same amount have DIFFERENT hashes (No false deduplication)', () {
      const sms1 = 'Rs.30.00 Dr. from A/C XXXXXX7059 and Cr. to paytmqr5f904k@ptys. Ref:655428764551. AvlBal:Rs58843.08(2026:07:07 09:25:07). Not you? Call 18005700/5000-BOB';
      const sms2 = 'Rs.30.00 Dr. from A/C XXXXXX7059 and Cr. to paytmqr5f904k@ptys. Ref:655428768772. AvlBal:Rs58813.08(2026:07:07 09:25:26). Not you? Call 18005700/5000-BOB';

      final res1 = parser.parse(sms1, sender: 'JK-BOBSMS-S');
      final res2 = parser.parse(sms2, sender: 'JK-BOBSMS-S');

      expect(res1.isFinancial, isTrue);
      expect(res2.isFinancial, isTrue);
      expect(res1.amount, 30.0);
      expect(res2.amount, 30.0);
      expect(res1.hash, isNot(equals(res2.hash)), reason: 'Two transactions with different bank references must have distinct hashes');
    });

    test('Identical duplicate SMS has identical hash (Safe deduplication)', () {
      const sms = 'Rs.500.00 Dr. from A/C XXXXXX7059 and Cr. to zeptoonline@ybl. Ref:184816517695. AvlBal:Rs121444.59(2026:07:31 06:48:17). Not you? Call 18005700/5000-BOB';
      final res1 = parser.parse(sms, sender: 'JK-BOBSMS-S');
      final res2 = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(res1.hash, equals(res2.hash));
    });
  });

  group('False-Positive Defense - Promotional Credits & Mandates Rejection', () {
    test('Loyalty points / promo credit validity SMS rejected (Vishal Mega Mart)', () {
      const sms1 = 'Weekend Special @Vishal Mega Mart\n\n300 Points= Rs150 credited to your loyalty account\n\nValidity: 25-26 July\nRedeem on Rs1500 shopping\n+\nJeans 30%OFF on 2nd\n\nT&C';
      expect(parser.isFinancialSms(sms1, sender: 'JD-VISHMM-P'), isFalse);

      const sms2 = 'Sunday Special @Vishal Mega Mart\n\nLAST CHANCE\nYour 400 Points=Rs200 in your account Expires TODAY!\n\nRedeem on Rs2000 shopping\n+\nTshirts199+ UPTO 20%off on2\n\nT&C';
      expect(parser.isFinancialSms(sms2, sender: 'JD-VISHMM-P'), isFalse);
    });

    test('Wallet promo cash expiring SMS rejected (Oven Story & Tata CLiQ)', () {
      const sms1 = '50 has been credited to your Oven Story Wallet. Bal: 50\nOrder now before it expires.';
      expect(parser.isFinancialSms(sms1, sender: 'VM-OVNSTR-S'), isFalse);

      const sms2 = 'Dear Customer,\n?100 CLiQ Cash* has been successfully credited \nYour birthday privileges are here\nUse http://u3.mnge.co/MYCLIQ/EGq9PNY\nTeam Tata CLiQ Fashion';
      expect(parser.isFinancialSms(sms2, sender: 'BT-MYCLIQ-S'), isFalse);
    });

    test('Pre-approved EMI loan offers rejected (Bajaj Finance)', () {
      const sms = 'Your Bajaj Finance Easy EMI offer can unlock up to Rs.5L. Check free and visit store today.';
      expect(parser.isFinancialSms(sms, sender: 'JD-BFINSV-P'), isFalse);
    });

    test('Autopay / Mandate creation and revocation notifications rejected', () {
      const sms1 = 'You have successfully created a mandate on Amazon India for a frequency of ASPRESENTED starting from 2026-07-04 12:00:00 AM for amount 399.00 -BOB';
      expect(parser.isFinancialSms(sms1, sender: 'JK-BOBSMS-S'), isFalse);

      const sms2 = 'You have successfully revoked a mandate on Jiohotstar for a frequency of ASPRESENTED starting from 2025-03-01 12:00:00 AM for amount 1099.00 -BOB';
      expect(parser.isFinancialSms(sms2, sender: 'JK-BOBSMS-S'), isFalse);
    });

    test('Filter Out Non-Financial Spam & OTP SMS from Real Dataset', () {
      const otp1 = '<#> 1364 is your JioHotstar verification code. Enjoy watching! /wAX/OsgZgE';
      expect(parser.parse(otp1, sender: 'JD-JIOHTR-S').isFinancial, isFalse);

      const promo1 = 'Your Angel One Portfolio Update:\nCurrent value: Rs.44219\nTotal Returns: Rs.-14228 | -24%\nCheck Live Portfolio. ct3.io/1gHb5j';
      expect(parser.parse(promo1, sender: 'JM-ANGONE-S').isFinancial, isFalse);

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

    test('Groww investment credit recognized', () {
      const sms = 'Rs.1.22 credited from Gr0ww Invest Tech Pvt Ltd - Dscnba on 08-08-2026. -AXIS';
      final result = parser.parse(sms, sender: 'JA-AXISBK-S');
      expect(result.isFinancial, isTrue);
      expect(result.amount, 1.22);
      expect(result.type, 'credit');
    });
  });

  group('NLP Context Scorer – Promo Rejection Tests', () {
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

    test('Credit card bill due alert (informational, future tense) rejected', () {
      const sms = 'Rs.14,234 will be due on 20-Aug-2026 for your HDFC Credit Card XX8663. Pay now to avoid interest.';
      expect(parser.isFinancialSms(sms, sender: 'JD-HDFCBK-S'), isFalse);
    });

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

    test('Real ATM cash withdrawal accepted', () {
      const sms = 'Rs.10,000 cash withdrawal from ATM on 11-Aug-2026 16:27. A/c XX5532. Avl Bal Rs.22,000. -AXIS';
      expect(parser.isFinancialSms(sms, sender: 'JA-AXISBK-S'), isTrue);
    });
  });

  group('Grammar Positional Slot Tokenizer Deep Tests', () {
    test('Phone Number VPA extracted cleanly as UPI (••4293)', () {
      const sms = 'Rs.300.00 Dr. from A/C XXXXXX7059 and Cr. to 7016914293@ptaxis. Ref:659554019768. AvlBal:Rs191327.32(2026:08:17 06:40:02). Call 18005700 - BOB';
      final res = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(res.isFinancial, isTrue);
      expect(res.amount, 300.0);
      expect(res.type, 'debit');
      expect(res.merchant, 'UPI (••4293)');
      expect(res.accountLast4, '7059');
      expect(res.availableBalance, 191327.32);
    });

    test('Rapido Handle extracted with driver suffix', () {
      const sms = 'Rs.300.00 Dr. from A/C XXXXXX7059 and Cr. to 9082435295@rapl. Ref:110398954640. AvlBal:Rs133129.02. - BOB';
      final res = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(res.isFinancial, isTrue);
      expect(res.amount, 300.0);
      expect(res.type, 'debit');
      expect(res.merchant, 'Rapido (••5295)');
    });

    test('Indian Railway RWallet UTS Debit SMS', () {
      const sms = 'Rs.20.00 debited from your RWallet Account on Aug 15 2026  7:52PM . Available Balance Rs.94.80. Indian Railway';
      final res = parser.parse(sms, sender: 'JK-IRSMSa-S');

      expect(res.isFinancial, isTrue);
      expect(res.amount, 20.0);
      expect(res.type, 'debit');
      expect(res.merchant, 'Indian Railway (UTS)');
      expect(res.availableBalance, 94.80);
    });

    test('BOB Inward UPI Credit with RRN', () {
      const sms = 'Dear BOB UPI User: Your account is credited with INR 1200.00 on 2026-08-13 03:07:16 PM by UPI Ref No 450498272256; AvlBal: Rs192594.32 - BOB';
      final res = parser.parse(sms, sender: 'JK-BOBSMS-S');

      expect(res.isFinancial, isTrue);
      expect(res.amount, 1200.0);
      expect(res.type, 'credit');
      expect(res.merchant, 'UPI Inward Credit');
      expect(res.availableBalance, 192594.32);
    });
  });
}

