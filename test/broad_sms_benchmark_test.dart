// test/broad_sms_benchmark_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/core/services/sms_parser_service.dart';
import 'package:expense_tracker/core/models/category_model.dart';

void main() {
  late SmsParserService parser;

  setUp(() {
    parser = SmsParserService();
  });

  group('Broad Indian Bank & Fintech SMS Formats Benchmark', () {
    final testCases = <String, Map<String, dynamic>>{
      'HDFC UPI Sent to Merchant': {
        'sms': 'Sent Rs.500.00 from HDFC Bank A/C **1234 to SWIGGY on 18-AUG-26 via UPI Ref 123456789012. Avl bal: Rs.10,250.00.',
        'sender': 'JD-HDFCBK-S',
        'isFinancial': true,
        'amount': 500.0,
        'type': 'debit',
        'merchant': 'Swiggy',
        'account': '1234',
        'avlBal': 10250.0,
      },
      'HDFC Debit Card Spent at Store': {
        'sms': 'Dear Customer, Rs.250.00 was spent on your HDFC Bank Debit Card ending 4321 at RELIANCE RETAIL on 18-AUG-26. Avl bal: Rs.5,000.00.',
        'sender': 'JD-HDFCBK-S',
        'isFinancial': true,
        'amount': 250.0,
        'type': 'debit',
        'merchant': 'Reliance Retail',
        'account': '4321',
        'avlBal': 5000.0,
      },
      'HDFC Money Transfer to VPA': {
        'sms': 'Money Transfer: Rs 1,000.00 debited from HDFC Bank A/C ending 1234 on 18-AUG-26 to VPA mohan@okicici (UPI Ref No 123456789012).',
        'sender': 'JD-HDFCBK-S',
        'isFinancial': true,
        'amount': 1000.0,
        'type': 'debit',
        'account': '1234',
      },
      'SBI UPI Debit with transfer to': {
        'sms': 'Dear UPI user A/C 1234 debited by 250.0 on 18Aug26 transfer to SWIGGY Ref No 123456789012. Avail Bal: 5000.0 -SBI',
        'sender': 'JM-SBIBNK-S',
        'isFinancial': true,
        'amount': 250.0,
        'type': 'debit',
        'merchant': 'Swiggy',
        'account': '1234',
        'avlBal': 5000.0,
      },
      'SBI Debit with credited to VPA (Classic Debit false credit bug)': {
        'sms': 'Your a/c no. XXXXXXXX1234 is debited for Rs.350.00 on 18-08-26 and credited to VPA quickmart@ptyes (UPI Ref No 123456789012). Avl Bal: Rs. 4,500.00.',
        'sender': 'JM-SBIBNK-S',
        'isFinancial': true,
        'amount': 350.0,
        'type': 'debit',
        'account': '1234',
        'avlBal': 4500.0,
      },
      'SBI Credit Card Spent at POS': {
        'sms': 'Rs.1,599.00 spent on your SBI Credit Card ending 8899 on 18-Aug-26 at ZARA MUMBAI. Available limit: Rs.75,000.00.',
        'sender': 'JM-SBICRD-S',
        'isFinancial': true,
        'amount': 1599.0,
        'type': 'debit',
        'merchant': 'Zara Mumbai',
        'account': '8899',
      },
      'ICICI Account UPI Debit with Info P2M': {
        'sms': 'Dear Customer, your Account ending in 1234 has been debited with INR 450.00 on 18-Aug-26. Info: UPI/P2M/123456789012/SWIGGY. Avl Bal is INR 12,000.00.',
        'sender': 'JD-ICICIB-S',
        'isFinancial': true,
        'amount': 450.0,
        'type': 'debit',
        'merchant': 'Swiggy',
        'account': '1234',
        'avlBal': 12000.0,
      },
      'ICICI Credit Card Spent at Merchant': {
        'sms': 'Dear Customer, your Credit Card ending 5678 has been used for a transaction of INR 799.00 on 18-Aug-26 at ZEPTO. Avl Lmt: INR 50,000.00.',
        'sender': 'JD-ICICRD-S',
        'isFinancial': true,
        'amount': 799.0,
        'type': 'debit',
        'merchant': 'Zepto',
        'account': '5678',
      },
      'ICICI UPI Info with Merchant': {
        'sms': 'Dear Customer, your Account ending in 1234 has been debited with INR 350.00 on 18-Aug-26. Info: UPI/321456/Chai Point. Avl Bal is INR 10,000.00.',
        'sender': 'JD-ICICIB-S',
        'isFinancial': true,
        'amount': 350.0,
        'type': 'debit',
        'merchant': 'Chai Point',
        'account': '1234',
        'avlBal': 10000.0,
      },
      'Axis Bank UPI at Merchant': {
        'sms': 'INR 350.00 debited from Axis Bank A/C XX1234 on 18-08-26 at CHAI POINT via UPI. Avl Bal INR 8500.00. Txn# 12345678.',
        'sender': 'JA-AXISBK-S',
        'isFinancial': true,
        'amount': 350.0,
        'type': 'debit',
        'merchant': 'Chai Point',
        'account': '1234',
        'avlBal': 8500.0,
      },
      'Kotak Bank Transfer to Merchant': {
        'sms': 'Kotak Bank: Rs 200.00 debited from A/C XX1234 on 18-Aug-26. Transfer to blinkit@ybl. Ref: 123456789. Avl Bal: Rs 3,450.00.',
        'sender': 'JA-KOTAKB-S',
        'isFinancial': true,
        'amount': 200.0,
        'type': 'debit',
        'merchant': 'Blinkit',
        'account': '1234',
        'avlBal': 3450.0,
      },
      'PhonePe App Payment': {
        'sms': 'Paid Rs.120 to Tea Stall using PhonePe from HDFC Bank A/C XX1234. UTR: 123456789012.',
        'sender': 'JM-PHONEPE-S',
        'isFinancial': true,
        'amount': 120.0,
        'type': 'debit',
        'merchant': 'Tea Stall',
        'account': '1234',
      },
      'Google Pay App Payment': {
        'sms': 'You paid Rs.450 to Zomato using Google Pay. UPI Ref: 123456789012.',
        'sender': 'JM-GPAY-S',
        'isFinancial': true,
        'amount': 450.0,
        'type': 'debit',
        'merchant': 'Zomato',
      },
      'Paytm App Payment': {
        'sms': 'Paid Rs 85 to Ramesh Kirana on Paytm. Ref: 123456789012.',
        'sender': 'JM-PAYTM-S',
        'isFinancial': true,
        'amount': 85.0,
        'type': 'debit',
        'merchant': 'Ramesh Kirana',
      },
      'Google Pay Received Money (Credit)': {
        'sms': 'Received Rs. 500 from Rahul on Google Pay. UPI Ref: 123456789012.',
        'sender': 'JM-GPAY-S',
        'isFinancial': true,
        'amount': 500.0,
        'type': 'credit',
        'merchant': 'Rahul',
      },
      'CRED UPI Payment': {
        'sms': 'Payment of Rs. 299 to Netflix successful using CRED UPI. Ref: 123456789012.',
        'sender': 'JM-CRED-S',
        'isFinancial': true,
        'amount': 299.0,
        'type': 'debit',
        'merchant': 'Netflix',
      },
      'IDFC FIRST Bank Debit': {
        'sms': 'IDFC FIRST Bank: Rs 1,499.00 debited from A/C ending 1234 on 18-Aug-26 at ZOMATO. Avl Bal: Rs 25,000.00.',
        'sender': 'JA-IDFCFB-S',
        'isFinancial': true,
        'amount': 1499.0,
        'type': 'debit',
        'merchant': 'Zomato',
        'account': '1234',
        'avlBal': 25000.0,
      },
      'Punjab National Bank (PNB) UPI': {
        'sms': 'Dear Customer, A/C XX1234 debited by Rs 500.00 on 18/08/2026 through UPI/123456789012/CHAI POINT. Avl Bal: Rs 15,200.00.',
        'sender': 'JD-PNBSMS-S',
        'isFinancial': true,
        'amount': 500.0,
        'type': 'debit',
        'merchant': 'Chai Point',
        'account': '1234',
        'avlBal': 15200.0,
      },
      'Airtel Payments Bank towards Merchant': {
        'sms': 'Airtel Payments Bank: Rs.150 debited from a/c ending 1234 on 18-Aug-26 towards SWIGGY. Avl Bal: Rs.850. Txn ID: 123456789.',
        'sender': 'JD-AIRTEL-S',
        'isFinancial': true,
        'amount': 150.0,
        'type': 'debit',
        'merchant': 'Swiggy',
        'account': '1234',
        'avlBal': 850.0,
      },
      'IndusInd Bank Debit': {
        'sms': 'IndusInd Bank: Rs 320.00 debited from A/c XX1234 on 18-Aug-26 at APOLLO PHARMACY. Bal: Rs 14,000.00.',
        'sender': 'JD-INDUSB-S',
        'isFinancial': true,
        'amount': 320.0,
        'type': 'debit',
        'merchant': 'Apollo Pharmacy',
        'account': '1234',
        'avlBal': 14000.0,
      },
      'Real Transaction with Cashback Footer (Must NOT be dropped)': {
        'sms': 'Your A/c XX1234 is debited by Rs 450.00 on 18-Aug-26 at Zomato. Avl Bal Rs 5000.00. Get up to 20% cashback on your next order with code FOOD20.',
        'sender': 'JD-HDFCBK-S',
        'isFinancial': true,
        'amount': 450.0,
        'type': 'debit',
        'merchant': 'Zomato',
        'account': '1234',
        'avlBal': 5000.0,
      },
      'Real Transaction with Congratulations / Reward Footer (Must NOT be dropped)': {
        'sms': 'Dear Customer, Rs 1200 spent on ICICI Card XX1234 at AMAZON on 18-Aug-26. Avail Limit Rs 45000. Congratulations! You earned 100 reward points.',
        'sender': 'JD-ICICRD-S',
        'isFinancial': true,
        'amount': 1200.0,
        'type': 'debit',
        'merchant': 'Amazon',
        'account': '1234',
      },
    };

    for (final entry in testCases.entries) {
      test(entry.key, () {
        final expected = entry.value;
        final sms = expected['sms'] as String;
        final sender = expected['sender'] as String?;
        final res = parser.parse(sms, sender: sender);

        expect(res.isFinancial, expected['isFinancial'], reason: 'isFinancial mismatch for ${entry.key}');
        if (expected.containsKey('amount')) {
          expect(res.amount, expected['amount'], reason: 'amount mismatch for ${entry.key}');
        }
        if (expected.containsKey('type')) {
          expect(res.type, expected['type'], reason: 'type mismatch for ${entry.key}');
        }
        if (expected.containsKey('merchant')) {
          expect(res.merchant?.toLowerCase(), contains((expected['merchant'] as String).toLowerCase()), reason: 'merchant mismatch for ${entry.key}: got "${res.merchant}"');
        }
        if (expected.containsKey('account')) {
          expect(res.accountLast4, expected['account'], reason: 'accountLast4 mismatch for ${entry.key}');
        }
        if (expected.containsKey('avlBal')) {
          expect(res.availableBalance, expected['avlBal'], reason: 'avlBal mismatch for ${entry.key}');
        }
      });
    }
  });
}
