# 💳 SpendTrace — Intelligent On-Device Expense & Debt Tracker

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline-blueviolet?style=for-the-badge&logo=shield&logoColor=white)](#-privacy--security-first)
[![LinkedIn](https://img.shields.io/badge/Connect-LinkedIn-0077B5?style=for-the-badge&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/vishesh-sanghvi/)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](#-license)

**SpendTrace** is a modern, privacy-first, offline-first personal finance and debt tracker for Android built with Flutter. It automatically tracks your expenses and income by analyzing transactional SMS notifications directly on your device using a multi-stage **Rule-Based NLP & Positional Grammar Parsing Engine** — with **zero cloud dependencies** and **zero data leaving your phone**.

> [!TIP]
> ### 📲 Want to Test the App?
> You can build/download the APK to test SpendTrace on your Android device! If you test the app and have feedback, spot parsing edge cases, or want specific features/changes added, **please DM me directly on LinkedIn**:  
> 👉 **[linkedin.com/in/vishesh-sanghvi](https://www.linkedin.com/in/vishesh-sanghvi/)**

---

## 📑 Table of Contents

- [📲 Download & Test Feedback](#-download--test-feedback)
- [✨ Key Features](#-key-features)
- [🧠 Deep Dive: SMS Parsing Architecture & Techniques](#-deep-dive-sms-parsing-architecture--techniques)
  - [Why On-Device Deterministic Grammar over Cloud LLMs?](#why-on-device-deterministic-grammar-over-cloud-llms)
  - [Multi-Stage Parsing Pipeline](#multi-stage-parsing-pipeline)
  - [1. DLT Telecom Header Identification](#1-dlt-telecom-header-identification)
  - [2. Multi-Tier Anti-Spam & Hard Rejection Filters](#2-multi-tier-anti-spam--hard-rejection-filters)
  - [3. Heuristic Context Scoring Engine](#3-heuristic-context-scoring-engine)
  - [4. Positional Grammar & Bounded Slot Extraction](#4-positional-grammar--bounded-slot-extraction)
  - [5. Entity Normalization & VPA Cleaning](#5-entity-normalization--vpa-cleaning)
  - [6. Cryptographic Deduplication (SHA-256)](#6-cryptographic-deduplication-sha-256)
  - [7. On-Device Category Prediction & Adaptive Rule Learning](#7-on-device-category-prediction--adaptive-rule-learning)
  - [8. Bill Due & SIP Investment Detector](#8-bill-due--sip-investment-detector)
- [📖 Khatabook & Udhaari Debt Ledger](#-khatabook--udhaari-debt-ledger)
- [📊 Analytics & Cashflow Visualization](#-analytics--cashflow-visualization)
- [🛠️ Developer Tools & SMS Dataset Extractor](#️-developer-tools--sms-dataset-extractor)
- [🏗️ Technical Architecture & Stack](#️-technical-architecture--stack)
- [📂 Project Directory Layout](#-project-directory-layout)
- [🚀 Getting Started](#-getting-started)
- [🧪 Running Tests](#-running-tests)
- [🔒 Privacy & Security First](#-privacy--security-first)
- [🤝 Feedback & Connect](#-feedback--connect)

---

## 📲 Download & Test Feedback

We encourage anyone interested to test the application with their real-world SMS notifications!

1. Build or download the APK for your Android device (`flutter build apk --release`).
2. Run SpendTrace and grant the `READ_SMS` permission.
3. Check out the automated transaction extraction, Khatabook ledger, and spending insights.
4. **Found a bug, want to suggest improvements, or have unique bank SMS formats you'd like supported?**  
   Reach out directly and send your suggestions or feedback via LinkedIn:  
   📫 **[Vishesh Sanghvi on LinkedIn](https://www.linkedin.com/in/vishesh-sanghvi/)**

---

## ✨ Key Features

- **⚡ Automated SMS Expense Extraction**: Seamlessly scans and synchronizes incoming bank and UPI SMS alerts into structured financial transactions.
- **🛡️ 100% Offline & Private**: No analytics trackers, no cloud sync, and no third-party servers. All data stays in your local SQLite database.
- **👥 Khatabook (Udhaari) Person Ledger**: Dual-entry balance ledger to track loans given (*You Will Get*) vs borrowed (*You Will Give*), with one-tap full and partial settlements.
- **🏷️ Smart Merchant & Category Rules**: Automatically assigns categories (Food, Travel, Groceries, Investments, Shopping, etc.) and allows users to define custom on-device learning rules.
- **📈 Interactive Financial Analytics**: Visual cashflow breakdowns, monthly trends, spending distribution charts powered by `fl_chart`.
- **💳 Multi-Account & Balance Tracking**: Automatically tracks the latest available balances across multiple bank accounts and cards.
- **⏰ Upcoming Bill & SIP Reminders**: Surfaces impending credit card dues, utility bills, and mutual fund SIP payments.
- **🚫 Ignored Senders Management**: Custom control over which SMS senders should be excluded from financial calculations.

---

## 🧠 Deep Dive: SMS Parsing Architecture & Techniques

Financial transactional SMS in India follow loosely structured, semi-standardized formats defined across dozens of banks, payment gateways (Razorpay, Paytm, PhonePe, Google Pay), and NPCI UPI rails. 

### Why On-Device Deterministic Grammar over Cloud LLMs?

| Criteria | Cloud LLM / API Approach | SpendTrace On-Device Grammar Engine |
| :--- | :--- | :--- |
| **Privacy & Security** | High risk — raw financial records leave the device | **100% Safe** — zero bytes transmitted over network |
| **Execution Latency** | 500ms – 2500ms per SMS (Slow) | **< 1ms per SMS** (Parses 5,000+ messages in seconds) |
| **Reliability** | Prone to LLM hallucinations and format drifts | **Deterministic** — strict regex bounds and exact math |
| **Operational Cost** | Token pricing / Server subscription fees | **$0.00** — entirely free and client-side |
| **Offline Capability**| Requires active internet connection | **Works offline** in Airplane Mode |

---

### Multi-Stage Parsing Pipeline

```
                              [ Raw SMS Body + Sender Header ]
                                             │
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │ 1. Sender DLT Header Check                   │
                      │    - Match Indian Bank/Fintech DLT prefixes  │
                      │    - Reject Personal Mobile Numbers (+91..)  │
                      └──────────────────────┬───────────────────────┘
                                             │
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │ 2. Hard Rejection & Anti-Spam Defense        │
                      │    - Reject Declined / Failed Txns           │
                      │    - Reject Marketing, Cashbacks & Points    │
                      │    - Reject Pre-approved Loans & Gaming Ads  │
                      │    - Reject 2FA / OTPs & Broker Reports      │
                      └──────────────────────┬───────────────────────┘
                                             │
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │ 3. Heuristic Context Scoring (0 - 100)       │
                      │    - Completed debit/credit tokens (+50)     │
                      │    - Reference numbers: UTR/RRN/Txn (+30)    │
                      │    - Available balance statements (+25)      │
                      │    - Masked account/card tokens (+20)        │
                      │    - Gating: Rejects score < threshold       │
                      └──────────────────────┬───────────────────────┘
                                             │
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │ 4. Slot Filling & Value Extraction           │
                      │    - Amount & Currency Regex                 │
                      │    - Transaction Type (Debit vs Credit)      │
                      │    - Masked Account (e.g. XX1234, ••5678)    │
                      │    - Date & Timestamp Extraction             │
                      │    - Available Balance Extraction            │
                      └──────────────────────┬───────────────────────┘
                                             │
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │ 5. Positional Grammar Merchant Extractor     │
                      │    - Step 1: User-Defined Learned Rules      │
                      │    - Step 2: Preposition ──► Terminator Span │
                      │    - Step 3: VPA & Merchant Name Cleaning    │
                      └──────────────────────┬───────────────────────┘
                                             │
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │ 6. Category Matcher & Deduplication Hash     │
                      │    - Keyword & Rule-based Category Match     │
                      │    - SHA-256 (RRN / Composite Timestamp)    │
                      └──────────────────────┬───────────────────────┘
                                             │
                                             ▼
                               [ Validated TransactionModel ]
```

---

### 1. DLT Telecom Header Identification
The engine matches sender IDs against official Indian Distributed Ledger Technology (DLT) banking sender header patterns:
- **National Banks**: `BOBTXN`, `BOBSMS`, `HDFCBK`, `SBIINB`, `SBIBNK`, `SBIUPI`, `ICICIB`, `ICICIT`, `AXISBK`, `KOTAKB`, `YESBK`, `IDFCFB`, `PNBSMS`, `CANBNK`, `UNIONB`, etc.
- **Cards & Fintech**: `SBICRD`, `HDFCCRD`, `ICICRD`, `AXISCRD`, `PAYTM`, `PHONEPE`, `GPAY`, `CRED`, `ONECRD`, `SLICEC`, `JUPITR`, `FIACNT`, etc.
- **Sender Defense**: Any message originating from standard 10-digit mobile phone numbers (`r'^(?:\+?91)?[6-9]\d{9}$'`) is instantly dropped to eliminate fraud attempts and peer spam.

---

### 2. Multi-Tier Anti-Spam & Hard Rejection Filters

Transactional parsing engines often fail due to false positives from credit card marketing, bill statements, and promotional rewards. SpendTrace employs strict regex elimination guards:

- **Declined & Failed Transactions**:
  `insufficient funds`, `transaction declined`, `payment failed`, `unsuccessful`, `reversal initiated`.
- **Promotional Credits & Loyalty Traps**:
  `loyalty account`, `bonus points`, `points = rs`, `cliq cash`, `hcash`, `redeem for rs`, `unlocked up to`.
- **Conditional & Marketing Spends**:
  `on spends of min`, `spend rs 500 or more to get`, `flat 50% off`, `congratulations you won`, `rummy`, `dream11`.
- **Future Promises & Due Statements**:
  `will be credited`, `shall be added`, `total amount due`, `statement generated`, `to avoid late fee`.
- **Security & Administrative Messages**:
  `login otp`, `one time password`, `mandate successfully created`, `broker-bse funds balance`.

---

### 3. Heuristic Context Scoring Engine

Before allocating memory to extract transaction details, messages pass through a weighted heuristic context scoring model (`_contextScore`):

```dart
int score = 0;
if (completedDebitMatch)  score += 50;
if (completedCreditMatch) score += 50;
if (transactionRefMatch)  score += 30; // UTR, UPI Ref, RRN, Auth Code
if (availableBalMatch)    score += 25; // Avl Bal, Closing Bal
if (accountMaskMatch)     score += 20; // A/c ending XX1234
if (isOfficialSender)     score += 15; // DLT registered header
if (actionVerbsMatch)     score += 10;
```

A message from an official bank sender requires a minimum confidence score to proceed, while non-standard sender headers require `score >= 20` with strict amount verification.

---

### 4. Positional Grammar & Bounded Slot Extraction

Rather than relying on brittle full-string regexes, the parser models the sentence as a grammar of **Preposition Anchors** and **Structural Terminators**.

#### A. Preposition Delimiters (Ordered by Priority):
- `paid to`, `spent on`, `spent at`, `transferred to`, `debited to`, `Cr. to`, `Dr. to`, `by`, `VPA`, `to:UPI/`, `thru UPI/`, `info:`, `at`, `to`, `from`.

#### B. Structural Terminators:
- `Ref No:`, `UPI Ref`, `UTR`, `RRN`, `AvlBal`, `Total Bal`, `Txn ID`, `on dd/mm`, `Not you?`, `using`, `via`, `a/c`.

The engine dynamically extracts the candidate string in the bounded span:
$$\text{Candidate} = \text{Substring}(\text{Preposition.end} \longrightarrow \min(\text{Terminators.start}))$$

---

### 5. Entity Normalization & VPA Cleaning

Raw extracted merchant strings frequently contain cryptic payment gateway noise. The normalization subsystem cleanses and standardizes entities:

1. **VPA Parsing & Stripping**:
   - `7016914293@ptaxis` $\longrightarrow$ `UPI (••4293)`
   - `nishanshaw14-2@okaxis` $\longrightarrow$ `Nishan Shaw`
   - `paytm-12345@paytm` $\longrightarrow$ `Paytm Merchant (QR)`
   - `q12345678@ybl` $\longrightarrow$ `PhonePe Merchant (QR)`
   - `bharatpe.9012@icici` $\longrightarrow$ `BharatPe Merchant (QR)`
2. **Transit & Platform Mapping**:
   - `UTS / IRCTC` $\longrightarrow$ `Indian Railway (UTS)`
   - `NCMC / Metro-3` $\longrightarrow$ `Mumbai Metro Card`
   - `WDL-ATM 23412` $\longrightarrow$ `ATM Cash Withdrawal`
   - `Blinkit, Swiggy, Zomato, Zepto, Uber, Ola, BigBasket, Rapido, Amazon, Flipkart, Myntra, Groww, Zerodha, CRED` are automatically resolved and capitalized.

---

### 6. Cryptographic Deduplication (SHA-256)

When SMS syncing occurs across multiple sessions or when both a Bank and a UPI app (e.g., GPay + HDFC) send notifications for the same payment, duplicate entries are prevented using cryptographic hashing:

$$\text{Primary Hash} = \text{SHA256}(\text{"RRN\_"} + \text{ReferenceId.upper()})$$
$$\text{Fallback Hash} = \text{SHA256}(\text{"TXN\_"} + \text{Amount} + \text{"\_"} + \text{Type} + \text{"\_"} + \text{Account} + \text{"\_"} + \text{TimestampSecondPrecision})$$

The hash is indexed with a `UNIQUE` constraint in SQLite (`transactions.sms_hash`).

---

### 7. On-Device Category Prediction & Adaptive Rule Learning

1. **Keyword Categorization**: Categorizes transactions into distinct financial buckets:
   - 🍔 **Food & Dining**: Zomato, Swiggy, McDonald's, KFC, Dominos, restaurants.
   - 🛒 **Quick Commerce & Groceries**: Blinkit, Zepto, BigBasket, supermarkets.
   - 🚕 **Travel, Cabs & Stays**: Uber, Ola, Rapido, Metro, IRCTC, MakeMyTrip, Airbnb.
   - 🛍️ **Shopping & E-Commerce**: Amazon, Flipkart, Myntra, AJIO, Zara.
   - 📈 **Investments & SIP**: Groww, Zerodha, Upstox, Mutual Funds, Smallcase.
   - 💵 **Salary & Income**: Payroll, Dividend, Stipend, NEFT credits.
   - 🏧 **ATM & Cash**: Cash withdrawals, ATM cashouts.
2. **Adaptive Rule Learning**: When a user changes the category or name of a merchant, a custom rule is saved to the SQLite `merchant_rules` table. During subsequent SMS parses, **user-defined rules take highest priority**.

---

### 8. Bill Due & SIP Investment Detector

The parser independently extracts upcoming credit commitments and recurring investments within a 30-day forecast window:
- Detects credit card due dates, total amount payable, and statement deadlines.
- Detects SIP installment schedules and auto-debit mandates.
- Surfaces actionable reminder cards on the Dashboard.

---

## 📖 Khatabook & Udhaari Debt Ledger

SpendTrace includes an integrated **Peer-to-Peer Debt & Credit Manager** inspired by Khatabook:

- **Net Balance Overview**:
  - 🟢 **You Will Get** (Lent to friends / family)
  - 🔴 **You Will Give** (Borrowed funds)
  - ⚖️ **Net Balance** (Total receivable minus payable)
- **Person-Wise Ledger View**:
  - Filter and inspect historical lending and borrowing logs per individual.
  - Quick action buttons: **Lend (+)**, **Borrow (-)**.
  - **1-Tap Full Settlement**: Instantly resolves all outstanding obligations for a person with an automatic balancing entry.
  - **Partial Settlement**: Log repayments with notes and timestamps.

---

## 📊 Analytics & Cashflow Visualization

- **Interactive FL Chart Visualizations**: Smooth animated line graphs and bar charts tracking income vs expenditure trends over weekly, monthly, and yearly ranges.
- **Category Breakdown Pie Chart**: Interactive donut charts illustrating spending ratios.
- **Multi-Account Card Carousel**: Real-time view of verified bank balances extracted from the latest SMS records.
- **Transaction Filters**: Filter by Type (Debit/Credit), Date Range, Category, or Bank Account.

---

## 🛠️ Developer Tools & SMS Dataset Extractor

For developers and researchers looking to evaluate or benchmark the parser:
- **In-App Dev SMS Extractor**: Accessible under developer settings.
- **Privacy-Preserving Export**: Strips PII and exports the local SMS dataset to `spendtrace_sms_dataset.json` directly into Android's public `Download/` directory or via the Android system Share Sheet.
- **High-Throughput Native ContentResolver**: Uses Android's native `Telephony.Sms.Inbox` ContentResolver via Kotlin coroutines to ingest 50,000+ messages without UI jank.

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
   │  - SmsParserService (Positional Grammar & NLP Scorer)   │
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

- **Framework**: [Flutter](https://flutter.dev) (Dart 3.x)
- **Architecture**: Clean Layered Architecture (UI $\rightarrow$ Providers $\rightarrow$ Services $\rightarrow$ DAOs $\rightarrow$ SQLite)
- **Database Engine**: `sqflite` (SQLite on Android with WAL mode & indices)
- **State Management**: `flutter_riverpod`
- **Charting Engine**: `fl_chart`
- **Native Android Bridge**: Kotlin, Coroutines, `Telephony.Sms.Inbox`, `MediaStore`, `FileProvider`
- **Permissions**: `permission_handler` (`READ_SMS`)

---

## 📂 Project Directory Layout

```
ExpenseTracker/
├── android/                             # Android native platform project
│   └── app/src/main/
│       ├── AndroidManifest.xml          # READ_SMS & FileProvider declarations
│       ├── kotlin/.../MainActivity.kt   # High-throughput ContentResolver SMS channel
│       └── res/xml/file_paths.xml       # FileProvider cache paths
├── lib/
│   ├── core/
│   │   ├── constants/                   # Color palettes, theme tokens, styling
│   │   ├── db/                          # DatabaseHelper, TransactionDao, UdhaariDao, MerchantRuleDao
│   │   ├── models/                      # TransactionModel, UdhaariModel, CategoryModel, MerchantRuleModel
│   │   ├── providers/                   # Riverpod StateNotifiers and providers
│   │   └── services/                    # SmsParserService, SmsService
│   ├── features/
│   │   ├── analytics/                   # Analytics dashboard & spending charts
│   │   ├── dashboard/                   # Main dashboard, balance cards, recent transactions
│   │   ├── settings/                    # Merchant rules, ignored senders, backup settings
│   │   ├── tools/                       # Dev SMS Extractor & dataset generator
│   │   ├── transactions/                # Transaction list, search, filters & details
│   │   └── udhaari/                     # Khatabook person ledger & settlement screen
│   ├── widgets/                         # Reusable UI components & custom cards
│   └── main.dart                        # Application entry point
├── test/
│   ├── sms_parser_service_test.dart     # Comprehensive test suite for SMS parsing
│   ├── person_ledger_test.dart          # Unit tests for Khatabook ledger calculations
│   └── widget_test.dart                 # Flutter UI smoke tests
├── pubspec.yaml                         # Dependencies and assets
└── README.md                            # Comprehensive documentation
```

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (version 3.19.0 or later)
- Android Studio / VS Code with Flutter extensions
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
   Ensure USB Debugging is enabled on your device:
   ```bash
   flutter devices
   ```

4. **Build and Run**:
   ```bash
   flutter run
   ```

5. **Grant SMS Permissions**:
   Upon launching, accept the `READ_SMS` permission prompt to allow SpendTrace to analyze your transactional messages locally.

---

## 🧪 Running Tests

SpendTrace includes an extensive test suite covering unit calculations, edge cases, anti-spam filters, and Khatabook ledger settlements:

```bash
# Run all unit and widget tests
flutter test

# Run the SMS parser test suite specifically
flutter test test/sms_parser_service_test.dart

# Run the Khatabook ledger business logic test suite
flutter test test/person_ledger_test.dart
```

---

## 🔒 Privacy & Security First

SpendTrace is designed around the core principle that **your personal financial data belongs solely to you**:

1. **No External Network Calls**: SpendTrace does not send transaction payloads, SMS bodies, amounts, or merchant details to any remote server or cloud service.
2. **Local Storage**: All records are stored in a private, encrypted sandboxed SQLite database on your Android device.
3. **No Credential Access**: SpendTrace never accesses passwords, OTPs, or bank account credentials. All OTPs and security alerts are immediately rejected and never stored.
4. **Anonymized Debugging**: Any export tools included in the app automatically mask sensitive account details and phone numbers.

---

## 🤝 Feedback & Connect

Have ideas for new features, found an unhandled bank SMS format, or want to contribute?

- 💬 **Direct Message on LinkedIn**: [Vishesh Sanghvi](https://www.linkedin.com/in/vishesh-sanghvi/)
- 🐞 **Report Issues**: Open an issue on GitHub describing the format of the SMS (with personal details masked).
- ⭐ If you find this project useful, don't forget to give it a star!

---

## 📄 License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for details.

