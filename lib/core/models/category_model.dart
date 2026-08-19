// lib/core/models/category_model.dart

import 'dart:convert';

class CategoryModel {
  final int? id;
  final String name;
  final String icon; // emoji
  final String color; // hex string e.g. '#4CAF50'
  final List<String> keywords;
  final bool isDefault;

  const CategoryModel({
    this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.keywords = const [],
    this.isDefault = false,
  });

  CategoryModel copyWith({
    int? id,
    String? name,
    String? icon,
    String? color,
    List<String>? keywords,
    bool? isDefault,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      keywords: keywords ?? this.keywords,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'color': color,
      'keywords': jsonEncode(keywords),
      'is_default': isDefault ? 1 : 0,
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    List<String> kws = [];
    if (map['keywords'] != null && map['keywords'].toString().isNotEmpty) {
      try {
        kws = List<String>.from(jsonDecode(map['keywords']));
      } catch (_) {}
    }
    return CategoryModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      icon: map['icon'] as String? ?? '💳',
      color: map['color'] as String? ?? '#9E9E9E',
      keywords: kws,
      isDefault: (map['is_default'] as int? ?? 0) == 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is CategoryModel && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'CategoryModel(id: $id, name: $name)';
}

/// Default pre-seeded categories covering all major Indian spending & income patterns
List<CategoryModel> get defaultCategories => [
      const CategoryModel(
        id: 1,
        name: 'Food & Dining',
        icon: '🍔',
        color: '#FF7043',
        keywords: [
          'swiggy', 'zomato', 'dominos', 'domino', 'mcd', 'mcdonalds',
          'kfc', 'pizza', 'burger', 'restaurant', 'cafe', 'coffee',
          'starbucks', 'dunkin', 'eatclub', 'magicpin', 'dineout',
          'food', 'dining', 'eat', 'biryani', 'dine', 'bistro', 'eatery',
          'bakery', 'tea', 'chai', 'dhaba', 'kitchen', 'sweet', 'juices',
          'districtdining', 'social',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 2,
        name: 'Quick Commerce & Groceries',
        icon: '⚡',
        color: '#66BB6A',
        keywords: [
          'blinkit', 'zepto', 'bigbasket', 'instamart', 'dunzo', 'grofers',
          'dmart', 'reliance fresh', 'more supermarket', 'spencer',
          'nature basket', 'jiomart', 'grocery', 'supermarket',
          'vegetables', 'fruits', 'market', 'milk', 'dairy', 'provisions',
          'countrydelight', 'beejapuri', 'innovativeretail',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 3,
        name: 'Shopping & E-Commerce',
        icon: '🛍️',
        color: '#AB47BC',
        keywords: [
          'amazon', 'flipkart', 'myntra', 'meesho', 'snapdeal', 'ajio',
          'nykaa', 'tatacliq', 'shopsy', 'mall', 'retail', 'fashion',
          'clothing', 'apparel', 'shoes', 'electronics', 'decathlon',
          'zudio', 'westside', 'lifestyle', 'croma', 'reliance digital',
          'h&m', 'handm', 'shein', 'zara', 'uniqlo',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 4,
        name: 'Travel, Cabs & Stays',
        icon: '✈️',
        color: '#42A5F5',
        keywords: [
          'airbnb', 'oyo', 'makemytrip', 'goibibo', 'booking.com', 'agoda',
          'yatra', 'easemytrip', 'hotel', 'resort', 'homestay', 'stay',
          'uber', 'ola', 'rapido', 'indrive', 'metro', 'bus', 'auto',
          'cab', 'taxi', 'petrol', 'fuel', 'irctc', 'railway', 'flight',
          'indigo', 'spicejet', 'airindia', 'vistara', 'fastag', 'toll',
          'parking', 'shell', 'hpcl', 'bpcl', 'iocl', 'ncmc', 'iruts', 'uts',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 5,
        name: 'Salary & Income',
        icon: '💰',
        color: '#2E7D32',
        keywords: [
          'salary', 'stipend', 'dividend', 'bonus', 'payroll', 'ach cr',
          'interest credited', 'neft cr', 'imps cr', 'reversal',
          'cashback', 'refund', 'credit', 'payment received',
          'pmvbry', 'neft utr', 'ambica pharma',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 6,
        name: 'Peer / Friend Transfer',
        icon: '💸',
        color: '#26A69A',
        keywords: [
          'sent to', 'paid to', 'transferred to', 'transfer to',
          'p2p', 'friend', 'gpay to', 'phonepe to', 'paytm to',
          'upi-transfer to', 'vpa', 'upi id',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 7,
        name: 'ATM & Cash',
        icon: '🏧',
        color: '#78909C',
        keywords: [
          'atm withdrawal', 'cash withdrawal', 'atm wdl', 'atm',
          'self withdrawal', 'cash', 'cash removed',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 8,
        name: 'Utilities & Bills',
        icon: '💡',
        color: '#FFA726',
        keywords: [
          'electricity', 'water', 'gas', 'broadband', 'internet',
          'jio', 'airtel', 'vi ', 'vodafone', 'bsnl', 'tata sky',
          'dish tv', 'mobile recharge', 'recharge', 'bill payment',
          'postpaid', 'prepaid', 'bescom', 'tatapower', 'act fibernet',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 9,
        name: 'Subscriptions & OTT',
        icon: '🎬',
        color: '#EC407A',
        keywords: [
          'netflix', 'prime video', 'hotstar', 'disney', 'spotify',
          'gaana', 'jiotunes', 'pvr', 'inox', 'bookmyshow', 'cinema',
          'movie', 'theatre', 'concert', 'event', 'game', 'steam',
          'youtube premium', 'apple.com/bill', 'google play', 'playstore',
          'sonyliv', 'zee5', 'aha',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 10,
        name: 'Health & Pharmacy',
        icon: '🏥',
        color: '#26C6DA',
        keywords: [
          'pharmacy', 'medical', 'hospital', 'apollo', '1mg', 'netmeds',
          'medplus', 'clinic', 'doctor', 'diagnostic', 'lab test',
          'medicine', 'health', 'wellness', 'dental', 'pharma',
          'truemeds', 'practo',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 11,
        name: 'Investments & Finance',
        icon: '📈',
        color: '#8D6E63',
        keywords: [
          'zerodha', 'groww', 'upstox', 'angel one', 'indmoney', 'coin',
          'mutual fund', 'sip', 'investment', 'emi', 'loan', 'insurance',
          'lic', 'hdfc life', 'icici pru', 'credit card bill', 'cred',
          'interest', 'premium', 'nps', 'ppf', 'securities and',
        ],
        isDefault: true,
      ),
      const CategoryModel(
        id: 12,
        name: 'Other',
        icon: '📦',
        color: '#BDBDBD',
        keywords: [],
        isDefault: true,
      ),
    ];
