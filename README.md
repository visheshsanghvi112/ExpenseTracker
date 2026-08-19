<div align="center">

# 💳 SpendTrace
### *Intelligent On-Device Expense & Debt Tracker*

<p align="center">
  <img src="docs/images/hero_banner.jpg" alt="SpendTrace Hero Banner" width="100%" style="border-radius: 12px; box-shadow: 0 8px 24px rgba(0,0,0,0.5);" />
</p>

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com)
[![Tests](https://img.shields.io/badge/Tests-60%2F60%20Passed-success?style=for-the-badge&logo=githubactions&logoColor=white)](#-running-tests)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline-blueviolet?style=for-the-badge&logo=shield&logoColor=white)](#-privacy--security-first)
[![LinkedIn](https://img.shields.io/badge/Connect-Vishesh%20Sanghvi-0077B5?style=for-the-badge&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/vishesh-sanghvi/)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](#-license)

<br/>

**SpendTrace** is an ultra-fast, privacy-first, offline personal finance and peer-to-peer debt ledger for Android. It transforms noisy, unstructured SMS notifications into categorized financial intelligence with **zero cloud dependencies** and **zero data leaving your device**.

<br/>

| ⚡ Latency | 🛡️ Privacy | 🧠 Architecture | 🎯 Test Suite |
| :---: | :---: | :---: | :---: |
| **< 1ms / SMS** | **100% On-Device** | **Generalized Slot Extraction** | **60/60 Passing** |

</div>

---

> [!TIP]
> ### 📲 Download APK, Test & Send Feedback!
> Want to test SpendTrace with your real-world messages? Download or compile the APK for your Android device!  
> If you have suggestions, feature ideas, or spot unique SMS formats:  
> 👉 **[DM Vishesh Sanghvi on LinkedIn](https://www.linkedin.com/in/vishesh-sanghvi/)**

---

<p align="center">
  <img src="docs/images/features_preview.jpg" alt="SpendTrace Features Showcase" width="100%" style="border-radius: 12px; box-shadow: 0 8px 24px rgba(0,0,0,0.5);" />
</p>

---

## 📑 Table of Contents

- [✨ Feature Highlights](#-feature-highlights)
- [🌐 The 360° Financial Ecosystem](#-the-360-financial-ecosystem)
- [🧠 Generalized Parsing Engine Deep Dive](#-generalized-parsing-engine-deep-dive)
  - [Why Rigid Templates Fail & How We Cope with Variations](#why-rigid-templates-fail--how-we-cope-with-variations)
  - [The Multi-Pass Semantic Extraction Pipeline](#the-multi-pass-semantic-extraction-pipeline)
  - [1. Independent Entity Slot Extraction](#1-independent-entity-slot-extraction)
  - [2. Semantic Noise Masking & Counterparty Slicing](#2-semantic-noise-masking--counterparty-slicing)
  - [3. Subject-Object Money Flow Resolution (Debit vs Credit)](#3-subject-object-money-flow-resolution-debit-vs-credit)
  - [4. Cross-Channel Dual-SMS Deduplication](#4-cross-channel-dual-sms-deduplication)
  - [5. Promotional Footer Tolerance](#5-promotional-footer-tolerance)
  - [6. Adaptive On-Device Continuous Learning](#6-adaptive-on-device-continuous-learning)
- [📖 Khatabook (Udhaari) Person Ledger](#-khatabook-udhaari-person-ledger)
- [📊 Analytics & Cashflow Visualization](#-analytics--cashflow-visualization)
- [🏦 Tested Banks, Wallets & Platforms](#-tested-banks-wallets--platforms)
- [🏗️ Technical Architecture & Stack](#️-technical-architecture--stack)
- [📂 Project Directory Layout](#-project-directory-layout)
- [🚀 Getting Started & Installation](#-getting-started--installation)
- [🧪 Running Tests](#-running-tests)
- [🔒 Privacy & Security First](#-privacy--security-first)
- [🤝 Feedback & Connect](#-feedback--connect)

---

## ✨ Feature Highlights

```
┌───────────────────────────┬───────────────────────────┬───────────────────────────┐
│ ⚡ Auto SMS Ingestion     │ 👥 Khatabook Ledger       │ 📈 Interactive Analytics  │
│ Scans 50,000+ SMS in      │ Track loans given/taken,  │ Monthly trends, donut     │
│ seconds via native Kotlin │ split group dining bills, │ expense breakdown, and    │
│ ContentResolver channel.  │ 1-tap full settlements.   │ live cashflow curves.     │
├───────────────────────────┼───────────────────────────┼───────────────────────────┤
│ 🏷️ Adaptive Rule Engine   │ 💳 Multi-Card Carousel    │ ⏰ Smart Bill Forecaster  │
│ Learns custom merchant    │ Live verified balance     │ Detects credit card dues, │
│ names & categories right  │ timeline across HDFC,     │ utility deadlines & SIP   │
│ from user edits.          │ SBI, ICICI, Axis & more.  │ mandates 30 days ahead.   │
└───────────────────────────┴───────────────────────────┴───────────────────────────┘
```

---

## 🌐 The 360° Financial Ecosystem

Real-world spending extends far beyond bank account alerts. SpendTrace unifies the entire spectrum of mobile and offline personal finance:

```mermaid
graph TD
    A[Raw Unstructured Spend Signals] --> B[Direct Bank / UPI / Cards]
    A --> C[Merchant Order Confirmations]
    A --> D[BNPL & Digital Wallets]
    A --> E[Khatabook & Group Splits]
    A --> F[Cash & Offline Transactions]

    B --> G[SpendTrace Semantic Engine]
    C --> G
    D --> G
    E --> G
    F --> G

    G --> H[(Encrypted Local SQLite)]
    H --> I[Live Dashboard & Trends]
    H --> J[Khatabook Balance Ledger]
    H --> K[Multi-Account Balances]
```

1. **Direct Bank, Card & UPI SMS**: High-speed extraction of debits, credits, account numbers, UTR/RRN trace numbers, and live account balances.
2. **Merchant Order Confirmations**: Food delivery (Swiggy, Zomato), Quick Commerce (Blinkit, Zepto, BigBasket), Shopping (Amazon, Flipkart, Myntra), and Rides (Uber, Ola, Rapido).
3. **BNPL & Digital Wallets**: Line-of-credit and wallet spends (Simpl, LazyPay, Amazon Pay Later, Slice, Paytm Wallet) tracked at the moment of purchase.
4. **Khatabook & Group Splits**: Split shared bills with friends/colleagues and track receivables (*You Will Get*) vs payables (*You Will Give*).
5. **Cash & Manual Spends**: Rapid manual entry modal with smart category chips for street food, local vendors, and untracked cash transactions.

---

## 🧠 Generalized Parsing Engine Deep Dive

### Why Rigid Templates Fail & How We Cope with Variations

Financial SMS in India follow loosely structured, non-standardized formats with hundreds of variations in word order, punctuation, and terminology across 200+ banks, payment gateways, and UPI apps.

| Criteria | Rigid Regex Templates | Cloud LLMs | SpendTrace Semantic Slot Engine |
| :--- | :--- | :--- | :--- |
| **Variations Handling** | ❌ Breaks on word swaps/typos | ⚠️ Inconsistent formatting | **✅ Position-agnostic slot extraction** |
| **Privacy & Security** | ✅ On-device | ❌ Severe privacy risk | **🛡️ 100% Offline & Private** |
| **Execution Latency** | ⚡ < 1ms | ⏳ 1,000ms – 3,000ms | **⚡ < 1ms per SMS** |
| **Operational Cost** | 💰 $0.00 | 💸 Monthly API/Token Fees | **💰 $0.00 Free & Open Source** |
| **Offline Capability** | ✅ Yes | ❌ Requires Internet | **✈️ Works in Airplane Mode** |

---

### The Multi-Pass Semantic Extraction Pipeline

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          RAW UNSTRUCTURED SMS                               │
│  "Alert: A/C ending 4321 debited INR 450.00 on 18Aug26 at CHAI POINT        │
│   via UPI Ref 123456789. Avl Bal INR 8,500. Call 18005700 if not you."     │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
                                       ▼
 1. INDEPENDENT ENTITY EXTRACTION (Position-Agnostic)
 ──────────────────────────────────────────────────────────────────────────────
  • Amount Token:    [ INR 450.00 ]          (Any currency prefix/suffix)
  • Account Token:   [ ending 4321 ]         (Any card/account masking style)
  • Balance Token:   [ Avl Bal INR 8,500 ]   (Any balance indicator)
  • Reference Token: [ UPI Ref 123456789 ]   (Any UTR/RRN/Txn#)
  • Timestamp Token: [ 18Aug26 ]             (Any date/time format)
                                       │
                                       ▼
 2. SEMANTIC NOISE MASKING & STRIPPING
 ──────────────────────────────────────────────────────────────────────────────
  Remove all isolated entities + boilerplate ("Call 1800...", "if not you", "Not you?")
  
  Remaining Payload Span:  "... debited ... at CHAI POINT via UPI ..."
                                       │
                                       ▼
 3. RELATIONAL CONNECTIVE SLICING
 ──────────────────────────────────────────────────────────────────────────────
  Anchor on directional prepositions [ at | to | towards | from | by | VPA ]
  
  Extracted Counterparty Entity: "CHAI POINT" ──► Cleansed: "Chai Point"
                                       │
                                       ▼
 4. SUBJECT-OBJECT FLOW RESOLUTION
 ──────────────────────────────────────────────────────────────────────────────
  User Account was DEBITED ──► Counterparty was PAID
  Result: Type = "debit", Amount = 450.0, Merchant = "Chai Point", Account = "4321"
```

---

### 1. Independent Entity Slot Extraction
Entities are discovered anywhere in the sentence, independent of sentence structure:
- **Amount**: `Rs 500`, `INR 1,200.00`, `₹500/-`, `USD 10.00`, `debited for 350.00`, `loaded with 500`.
- **Account / Instrument**: `A/c XX1234`, `A/C **1234`, `A/C *1780`, `A/c ...7059`, `HDFC Bank A/C ending 1234`, `Account ending in 1234`, `Credit Card ending 5678`, `Card 5678`, `A/c 5532`.
- **Available Balance**: `Avl Bal: Rs 10,250`, `Total Bal: Rs 18,000`, `Avlbl Amt`, `Net Bal`, `Closing Bal`, `Avail Bal`.
- **Reference / Trace IDs**: `UPI Ref No: 123456789012`, `UTR: ...`, `Txn ID: ...`, `RRN: ...`, `Auth Code: ...`.
- **Dates & Times**: `18-Aug-26`, `18/08/2026`, `18Aug26`, `Aug 15 2026 7:52PM`, `18-08-2026 14:30:15`.

---

### 2. Semantic Noise Masking & Counterparty Slicing
To identify the counterparty, the engine masks known semantic spans (Amount, Account, Balance, Reference IDs, and support disclaimers like *"Call 1800..."*, *"If not you report"*). 

The remaining text is evaluated against **Directional Relational Connectives**:
- `at <MERCHANT>` $\longrightarrow$ *at ZARA MUMBAI*, *at RELIANCE RETAIL*, *at CHAI POINT*
- `to <MERCHANT>` $\longrightarrow$ *to SWIGGY*, *to Rahul*, *to Tea Stall*
- `towards <MERCHANT>` $\longrightarrow$ *towards SWIGGY*, *towards VPA swiggy@icici*
- `transfer to <VPA>` $\longrightarrow$ *transfer to blinkit@ybl*
- `from <SENDER>` $\longrightarrow$ *from Google Pay*, *from Infosys Ltd*
- `by <SENDER>` $\longrightarrow$ *by NEFT / SECURITIES AND*
- `Info: UPI/.../<MERCHANT>` $\longrightarrow$ *Info: UPI/P2M/123456/SWIGGY* $\rightarrow$ **Swiggy**

---

### 3. Subject-Object Money Flow Resolution (Debit vs Credit)
Bank SMS messages often combine debit and credit phrasing in the same alert:
> *"Your A/C XX1234 is debited by Rs 350.00 on 18-08-26 and credited to VPA quickmart@ptyes."*

Naive parsers see `"credited to"` and classify this as income (Credit). SpendTrace resolves the **subject-object relationship**:
- The user's account (`XX1234`) was **Debited**.
- The beneficiary (`quickmart@ptyes`) was **Credited**.
- **Outcome**: Correctly classified as **Debit** of Rs 350 to *Quickmart*.

---

### 4. Cross-Channel Dual-SMS Deduplication
When placing an order on Swiggy, Zomato, or Uber via UPI, two SMS notifications are often received:
1. **Bank SMS**: *"Rs 385 debited from HDFC A/C XX1234 to Swiggy on 18-Aug-26"*
2. **Swiggy SMS**: *"Swiggy: Order #12345 confirmed for Rs 385"*

SpendTrace applies **Cross-Channel Time-Window Reconciliation** ($\pm 120$s window, exact amount matching, and entity resolution) to merge mirror alerts into a single unified record without double-counting.

---

### 5. Promotional Footer Tolerance
Indian banks frequently append marketing footers to genuine transaction alerts:
> *"Your A/c XX1234 is debited by Rs 450 at Zomato. Avl Bal Rs 5000. **Get up to 20% cashback on your next order with code FOOD20**."*
> *"Dear Customer, Rs 1200 spent on ICICI Card XX1234 at AMAZON. **Congratulations! You earned 100 reward points**."*

The parser evaluates whether verified transaction proof exists (completed past debit/credit action on an account or reference number). If proven, promotional footers are tolerated rather than causing false rejections.

---

### 6. Adaptive On-Device Continuous Learning
When an unfamiliar local merchant or QR handle (e.g. `xy_198273@paytm`) is encountered:
1. The app extracts the raw entity and flags `needsReview = true`.
2. When the user categorizes or renames it (e.g., *"Raju Tea Stall"* $\rightarrow$ *Food & Dining*), the pattern is saved to the SQLite `merchant_rules` table.
3. On all future syncs, **user-defined rules take highest precedence**. The app continuously adapts to each user's unique local spending habits.

---

## 📖 Khatabook (Udhaari) Person Ledger

SpendTrace includes an integrated **Peer-to-Peer Debt & Credit Manager**:

```
 ┌──────────────────────────────────────────────────────────┐
 │  🟢 YOU WILL GET: ₹14,500       🔴 YOU WILL GIVE: ₹3,200 │
 │  ⚖️ NET BALANCE:  +₹11,300                               │
 └──────────────────────────────────────────────────────────┘
```

- **Person Ledger View**: Complete transaction timeline per individual.
- **1-Tap Full Settlement**: Instantly zeroes out balances with an automatic balancing journal entry.
- **Partial Settlements**: Log repayments with timestamps, payment modes, and notes.

---

## 📊 Analytics & Cashflow Visualization

- **Interactive Line & Bar Charts**: Daily, weekly, monthly, and yearly cashflow trends powered by `fl_chart`.
- **Category Donut Charts**: Spending distribution ratios across Food, Travel, Groceries, Shopping, Investments, and Utilities.
- **Verified Bank Balance Timeline**: Real-time balance carousel across all detected bank accounts and cards.

---

## 🏦 Tested Banks, Wallets & Platforms

Validated against real-world SMS alerts in our benchmark test suite ([`test/broad_sms_benchmark_test.dart`](file:///Users/vishesh/Downloads/ExpenseTracker/test/broad_sms_benchmark_test.dart)):

| Category | Supported & Tested Entities |
| :--- | :--- |
| **Major Banks** | HDFC Bank, State Bank of India (SBI), ICICI Bank, Axis Bank, Kotak Mahindra Bank, Bank of Baroda (BOB), Punjab National Bank (PNB), Union Bank, Canara Bank, IDFC FIRST Bank, IndusInd Bank, Federal Bank, Yes Bank, RBL Bank |
| **Payment Apps & UPI** | Google Pay, PhonePe, Paytm, CRED UPI, BHIM, Amazon Pay |
| **Credit Cards & BNPL** | SBI Card, HDFC Card, ICICI Card, Axis Card, OneCard, Slice, Simpl, LazyPay |
| **Quick Commerce & Food** | Blinkit, Zepto, Swiggy, Zomato, BigBasket, McDonald's, Domino's, KFC, Chai Point |
| **Travel & Transit** | Uber, Ola Cabs, Rapido, Mumbai Metro (NCMC / Metro-3), IRCTC / UTS Railway, MakeMyTrip, Airbnb |
| **E-Commerce & Retail** | Amazon, Flipkart, Myntra, AJIO, Zara, Reliance Retail, Westside |
| **Investments & Government**| Groww, Zerodha, Upstox, Mutual Fund SIPs, EPFO Provident Fund |

---

## 🏗️ Technical Architecture & Stack

```
   ┌────────────────────────────────────────────────────────┐
   │                    Flutter UI Layer                    │
   │   (Dashboard, Transactions, Udhaari, Analytics, Rules) │
   └───────────────────────────┬────────────────────────────┘
                               │
                               ▼
   ┌────────────────────────────────────────────────────────┐
   │             State Management: Riverpod                 │
   │       (expenseProviders, udhaariProviders, etc.)       │
   └───────────────────────────┬────────────────────────────┘
                               │
                               ▼
   ┌────────────────────────────────────────────────────────┐
   │                  Core Service Layer                    │
   │  - SmsParserService (Semantic Slots & Noise Stripping) │
   │  - SmsService (Sync Coordinator & Deduplication)       │
   └───────────────┬────────────────────────┬───────────────┘
                   │                        │
                   ▼                        ▼
   ┌──────────────────────────────┐  ┌──────────────────────┐
   │ Android Native Bridge        │  │ SQLite Database Layer│
   │ (MainActivity.kt)            │  │ - TransactionDao     │
   │ - MethodChannel ContentQuery │  │ - UdhaariDao         │
   │ - MediaStore File Downloader │  │ - MerchantRuleDao    │
   └──────────────────────────────┘  └──────────────────────┘
```

- **UI Toolkit**: [Flutter](https://flutter.dev) (Dart 3.x)
- **Local Database**: `sqflite` (SQLite on Android with WAL mode & indexed queries)
- **State Architecture**: `flutter_riverpod`
- **Charts & Graphs**: `fl_chart`
- **Native Android Channel**: Kotlin, Coroutines, `Telephony.Sms.Inbox`, `MediaStore`, `FileProvider`
- **Permissions**: `permission_handler` (`READ_SMS`)

---

## 📂 Project Directory Layout

```
ExpenseTracker/
├── docs/
│   └── images/                          # High-resolution UI & banner graphics
│       ├── hero_banner.jpg              # 3D dark-mode hero banner
│       └── features_preview.jpg         # Features & Khatabook showcase
├── android/                             # Android native platform project
│   └── app/src/main/
│       ├── AndroidManifest.xml          # READ_SMS & FileProvider declarations
│       ├── kotlin/.../MainActivity.kt   # High-throughput ContentResolver SMS channel
│       └── res/xml/file_paths.xml       # FileProvider cache paths
├── lib/
│   ├── core/
│   │   ├── constants/                   # Color tokens, theme styles
│   │   ├── db/                          # DatabaseHelper, TransactionDao, UdhaariDao, MerchantRuleDao
│   │   ├── models/                      # TransactionModel, UdhaariModel, CategoryModel, MerchantRuleModel
│   │   ├── providers/                   # Riverpod StateNotifiers
│   │   └── services/                    # SmsParserService, SmsService
│   ├── features/
│   │   ├── analytics/                   # Financial analytics & charts
│   │   ├── dashboard/                   # Main dashboard, live balance cards, recent transactions
│   │   ├── settings/                    # Merchant rules, ignored senders, backup
│   │   ├── tools/                       # Dev SMS Extractor & dataset generator
│   │   ├── transactions/                # Transaction list, multi-filter search & details
│   │   └── udhaari/                     # Khatabook person ledger & settlement screen
│   ├── widgets/                         # Reusable UI cards & components
│   └── main.dart                        # Application entry point
├── test/
│   ├── sms_parser_service_test.dart     # Comprehensive test suite for SMS parsing
│   ├── broad_sms_benchmark_test.dart   # Multi-bank & fintech benchmark test suite
│   ├── person_ledger_test.dart          # Unit tests for Khatabook ledger calculations
│   └── widget_test.dart                 # Flutter UI smoke tests
├── pubspec.yaml                         # Dependencies and assets
└── README.md                            # Documentation
```

---

## 🚀 Getting Started & Installation

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (version 3.19.0 or later)
- Android SDK (API Level 26 or higher recommended)
- Physical Android Device (recommended for real SMS testing) or Android Emulator

### Installation & Run

1. **Clone the Repository**:
   ```bash
   git clone https://github.com/visheshsanghvi112/ExpenseTracker.git
   cd ExpenseTracker
   ```

2. **Install Dependencies**:
   ```bash
   flutter pub get
   ```

3. **Connect your Android Device**:
   ```bash
   flutter devices
   ```

4. **Build and Run**:
   ```bash
   flutter run
   ```

5. **Grant SMS Permission**:
   Accept the `READ_SMS` permission prompt on launch to allow SpendTrace to analyze your transactional messages locally.

---

## 🧪 Running Tests

SpendTrace features a comprehensive test suite of **60 automated tests** covering parser edge cases, multi-bank benchmarks, anti-spam filters, and Khatabook ledger settlements:

```bash
# Run all unit, widget, and parser tests
flutter test

# Run the broad Indian bank & fintech benchmark test suite
flutter test test/broad_sms_benchmark_test.dart

# Run the core SMS parser test suite
flutter test test/sms_parser_service_test.dart

# Run the Khatabook ledger calculation tests
flutter test test/person_ledger_test.dart
```

---

## 🔒 Privacy & Security First

SpendTrace is designed around the fundamental principle that **your personal financial data belongs solely to you**:

1. **Zero External Network Calls**: SpendTrace makes no network calls. No transaction amounts, merchant names, or SMS bodies ever leave your device.
2. **Local Storage**: All data is stored in a private, encrypted sandboxed SQLite database on your device.
3. **No Credential Access**: Passwords, OTPs, and bank credentials are never accessed. All OTPs and security alerts are immediately rejected and never stored.
4. **Anonymized Export**: In-app developer export tools automatically mask sensitive account details and phone numbers.

---

## 🤝 Feedback & Connect

Have ideas for new features, found an unhandled SMS format, or want to contribute?

- 💬 **Direct Message on LinkedIn**: [Vishesh Sanghvi](https://www.linkedin.com/in/vishesh-sanghvi/)
- 🐞 **Report Issues**: Open an issue on GitHub describing the SMS structure (with account numbers masked).
- ⭐ If you find this project useful, please consider giving it a star on GitHub!

---

<div align="center">

Made with ❤️ and Flutter • Licensed under the [MIT License](LICENSE)

</div>
