<div align="center">

# ⚡ SPENDTRACE ⚡
### *Minimal, Blazing-Fast On-Device Expense Tracker & Khatabook for Android*

<br/>

> ### 👑 **ARCHITECTED & ENGINEERED WHOLE AND SOLE BY**
> # 🌟 [VISHESH SANGHVI](https://www.linkedin.com/in/vishesh-sanghvi/) 🌟
> **Founder • Lead Architect • Core Systems Engineer**

<br/>

<p align="center">
  <img src="docs/images/creator_badge.jpg" alt="SpendTrace Architected & Built Solely by Vishesh Sanghvi" width="85%" style="border-radius: 16px; box-shadow: 0 12px 36px rgba(0,255,170,0.25);" />
</p>

<br/>

<p align="center">
  <img src="docs/images/hero_banner.jpg" alt="SpendTrace Hero Banner" width="100%" style="border-radius: 16px; box-shadow: 0 12px 40px rgba(112,0,255,0.35);" />
</p>

<br/>

[![Architect](https://img.shields.io/badge/Architected%20Solely%20By-Vishesh%20Sanghvi-00E5FF?style=for-the-badge&logo=codeforces&logoColor=black)](https://www.linkedin.com/in/vishesh-sanghvi/)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-Vishesh%20Sanghvi-0077B5?style=for-the-badge&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/vishesh-sanghvi/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x%20(Dart%203.9+)-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20Native-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com)
[![Tests](https://img.shields.io/badge/Tests-80%2F80%20PASSED-00E676?style=for-the-badge&logo=checkmarx&logoColor=white)](#-running-the-benchmark--test-suite)
[![APK Size](https://img.shields.io/badge/arm64%20APK-18.4%20MB-7C4DFF?style=for-the-badge&logo=android&logoColor=white)](#-building-lean-release-apks)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline-00BFA5?style=for-the-badge&logo=shield&logoColor=white)](#-absolute-privacy--security-guarantee)

<br/>

**SpendTrace** is a lean, privacy-first, offline-first personal expense tracker, split-bill manager, and **Khatabook** debt ledger built for Android. Zero cloud calls, zero bloated analytics dependencies (**18.4 MB** `arm64-v8a` release APK), and engineered to stream **10,000–100,000+ SMS** smoothly using background native queries, Dart isolates, and a custom **Pure-Dart Micro-NLP + Generalized Slot Parsing Engine**.

<br/>

```
╔════════════════════════════════════════════════════════════════════════════════════════╗
║  ⚡ STREAMING INBOX: 10k–100k+ SMS  •  🛡️ CLOUD CALLS: 0%  •  📦 arm64 APK: 18.4 MB    ║
║  👑 CREATOR: Vishesh Sanghvi        •  🧪 TESTS: 80/80 PASSED  •  🗄️ SQLITE v6 (WAL)  ║
╚════════════════════════════════════════════════════════════════════════════════════════╝
```

</div>

---

> [!TIP]
> ### 📲 Test SpendTrace on Your Android Device!
> Experience ultra-fast, offline SMS expense tracking, 1-tap expense splits, and Khatabook without ads or telemetry.  
> Have feedback, edge-case SMS templates, or feature ideas?  
> 💬 **[DM Vishesh Sanghvi directly on LinkedIn](https://www.linkedin.com/in/vishesh-sanghvi/)**

---

<p align="center">
  <img src="docs/images/features_preview.jpg" alt="SpendTrace Features Showcase" width="100%" style="border-radius: 16px; box-shadow: 0 12px 36px rgba(0,229,255,0.25);" />
</p>

---

## 📑 Table of Contents

- [👑 Sole Creator Spotlight](#-sole-creator-spotlight)
- [⚡ Core Capabilities](#-core-capabilities)
- [🌐 Architecture & Data Flow](#-architecture--data-flow)
- [🧠 Deep Dive: Pure-Dart Micro-NLP & Generalized SMS Engine](#-deep-dive-pure-dart-micro-nlp--generalized-sms-engine)
  - [1. DLT Header & URL Anti-Spam Defense + Log-Odds Scoring](#1-dlt-header--url-anti-spam-defense--log-odds-scoring)
  - [2. Position-Agnostic Semantic Slot Extraction](#2-position-agnostic-semantic-slot-extraction)
  - [3. Cross-Channel Deduplication & Broker Filtering](#3-cross-channel-deduplication--broker-filtering)
  - [4. 1-Tap "Not an Expense / Mark as Spam" Feedback Loop](#4-1-tap-not-an-expense--mark-as-spam-feedback-loop)
  - [5. Streaming O(batch) Native Bridge & Full Rescan Reconciliation](#5-streaming-obatch-native-bridge--full-rescan-reconciliation)
- [📖 Khatabook & 1-Tap Expense Splitting](#-khatabook--1-tap-expense-splitting)
- [🏦 Tested Banks, Wallets & Platforms](#-tested-banks-wallets--platforms)
- [📂 Project Directory Layout](#-project-directory-layout)
- [🚀 Getting Started & Building Lean Release APKs](#-getting-started--building-lean-release-apks)
- [🧪 Running the Benchmark & Test Suite](#-running-the-benchmark--test-suite)
- [🔒 Absolute Privacy & Security Guarantee](#-absolute-privacy--security-guarantee)
- [🤝 Connect with the Architect](#-connect-with-the-architect)

---

## 👑 Sole Creator Spotlight

SpendTrace was conceptualized, architected, and engineered **whole and sole by [Vishesh Sanghvi](https://www.linkedin.com/in/vishesh-sanghvi/)**.

```
  ┌────────────────────────────────────────────────────────────────────────┐
  │                           VISHESH SANGHVI                              │
  │           Sole Architect, Core Systems Developer & UI Designer         │
  │                                                                        │
  │  🔗 LinkedIn : https://www.linkedin.com/in/vishesh-sanghvi/            │
  │  🐙 GitHub   : https://github.com/visheshsanghvi112                    │
  │  💼 Focus    : High-Performance Mobile Systems & Edge Intelligence     │
  └────────────────────────────────────────────────────────────────────────┘
```

Every subsystem — from the **Kotlin `ContentResolver` paginated SMS bridge** (`Executors` + `Handler`), to the **Pure-Dart Micro-NLP & Semantic Slot Parser**, the **SQLite v6 integer-paise schema**, the **1-Tap Split & Khatabook Ledger**, and the **on-device JSON inbox capture tool** — was designed to stay minimal, responsive, and dependency-light.

---

## ⚡ Core Capabilities

```
┌───────────────────────────────────┬───────────────────────────────────┬───────────────────────────────────┐
│ 🚀 Streaming O(batch) SMS Sync    │ ✂️ 1-Tap Split -> Net Share       │ 🛡️ Micro-NLP + Spam Learning      │
│ Streams batches of 1,500 SMS via  │ Split any debit equally or by     │ TRAI DLT (-P) & shortlink checks, │
│ Android ContentResolver & Dart    │ custom amounts; updates Khatabook │ log-odds scoring, and 1-tap "Not  │
│ isolates without UI freezes/OOM.  │ & counts only your share in spend.│ an Expense" signature blocking.   │
├───────────────────────────────────┼───────────────────────────────────┼───────────────────────────────────┤
│ 👥 Pinned Brothers Khatabook      │ 💳 Persistent Account Balances    │ 📤 Capture All SMS Data (.json)   │
│ Normalized contacts with a top    │ Auto-detects bank/card/wallet     │ Stream entire raw inbox + parser  │
│ quick-bar, 1-tap Gave/Got entry,  │ balances and instrument types,    │ labels to Downloads (.json) &     │
│ and atomic ledger settlements.    │ persisted across app restarts.    │ share via native FileProvider.    │
└───────────────────────────────────┴───────────────────────────────────┴───────────────────────────────────┘
```

- **Minimal UI, Zero Bloat:** Fast tab switching (`IndexedStack` + subtle reveal), `CustomScrollView` + `SliverList.builder` smooth scrolling, clean monthly analytics (debit/credit totals + category breakdown), and zero heavy chart or font asset overhead.
- **Exact Integer-Paise Math:** All monetary values (`amount_paise`, `my_share_paise`, `available_balance_paise`) and `udhaari` entries are stored in integer paise in SQLite to prevent floating-point drift across splits and settlements.
- **On-Device Merchant & Review Workflow:** Unfamiliar merchants or borderline unseen SMS templates are flagged with `needs_review = 1` in a quick Home review strip where you can rename/categorize (optionally saving a reusable rule) or dismiss false positives permanently in one tap.

---

## 🌐 Architecture & Data Flow

```mermaid
flowchart TD
    SMS["Android Telephony.Sms.Inbox"] -->|"Kotlin ContentResolver (1,500/batch)"| Isolate["Dart Background Isolate (_parseSmsBatch)"]
    Isolate -->|"Ignored Hashes / Senders / Patterns Check"| Parser["SmsParserService (Parser v3)"]
    Parser -->|"Stage 1: Hard Reject + TRAI -P DLT + URL Penalty"| MicroNLP["Pure-Dart Micro-NLP Log-Odds Classifier"]
    MicroNLP -->|"Stage 2: Semantic Slots + Deduplication"| SQLite["Sandboxed SQLite v6 (WAL Mode, FK On)"]

    SQLite -->|"Lazy raw_sms + SQL Monthly Aggregation"| UI["Riverpod Providers & Sliver UI"]
    UI -->|"1-Tap Split Expense"| AtomicTx["Atomic Split Transaction"]
    AtomicTx --> SQLite
    UI -->|"Not an Expense / Mark Spam"| IgnoreStore["app_settings: ignored_sms_rules"]
    IgnoreStore --> Isolate
```

- **UI & Navigation:** Flutter (Dart 3.9+), `IndexedStack`, `CustomScrollView` + `SliverList.builder`
- **State Management:** `flutter_riverpod` with `appBootstrapProvider` coordinating SQLite hydration before SMS sync
- **Database:** `sqflite` (`v6` schema with `WAL` journal mode, `PRAGMA foreign_keys = ON`, indexed lookups, lazy `raw_sms` fetching, `is_user_locked` protection during full rescans)
- **Native Android Bridge (`MainActivity.kt`):** Kotlin `Executors.newSingleThreadExecutor()` + `Handler(Looper.getMainLooper())`, cursor pagination (`afterId`, `batchSize`, `sinceTimestamp`), `MediaStore` / `FileProvider` `.json` export & sharing
- **Android Build Toolchain:** Gradle `9.5.0`, AGP `9.3.1`, Kotlin `2.4.20`, Java `17`

---

## 🧠 Deep Dive: Pure-Dart Micro-NLP & Generalized SMS Engine

### 1. DLT Header & URL Anti-Spam Defense + Log-Odds Scoring
Indian SMS alerts vary daily across 200+ senders. `SmsParserService` (`currentParserVersion = 3`) combines deterministic structural rules with a lightweight **Pure-Dart Micro-NLP Intent Classifier** (`_evaluateIntentConfidence` & `_microNlpScore`, zero external ML packages):
- **TRAI DLT `-P` Gating:** Promotional headers (`XX-XXXXXX-P`) are rejected automatically unless unambiguous bank ledger proof exists alongside zero promo triggers.
- **Shortlink & CTA Filtering:** Messages with URLs/shorteners (`bit.ly`, `wa.me`, `1kx.in`, `pu1.in`, `rzp.io`, `ct3.io`, etc.) are rejected when they lack completed bank account/reference confirmation.
- **Pure-Dart Log-Odds Scoring:** Evaluates weighted unigram & bigram signals (`debited`, `credited`, `avlbal`, `vpa`, `utr`, `rrn`, `a/c` vs `otp`, `claim`, `withdraw`, `loan`, `voucher`, `spare time`, `click here`) and separates high-confidence bank alerts from **borderline unseen templates** (automatically tagged `needsReview = true`).
- **Pre-Rejection Filters:** Drops OTPs, failed/declined transactions, CIBIL/KYC notices, upcoming auto-debit reminders, statement dues, initiated/pending refunds, broker fund-balance notices, and personal mobile numbers (`+91...`).

---

### 2. Position-Agnostic Semantic Slot Extraction
Entities are extracted independently of sentence order:
- **Amount & Currency:** `Rs.`, `INR`, `₹`, `USD`/`EUR`/`GBP`, `loaded with ...`, `debited by ...`, `credited with ...`
- **Account / Card Last-4:** `A/c XX1234`, `A/C *1234`, `A/c ...7059`, `Card XX5678`, `ending 4321`
- **Available Balance:** `AvlBal`, `Avlbl Amt`, `Total Bal`, `Net Bal`, `Closing Bal` (updating persistent account balance cards even from informational alerts)
- **Trace IDs & Deduplication Keys:** Extracts `UTR`, `RRN`, `UPI Ref`, `Txn ID` into a normalized SHA-256 `sms_hash` (falling back cleanly to paise + type + account + timestamp buckets)
- **Merchant / Counterparty Slicing:** Masks noise and security disclaimers (`"Not you? Call 1800..."`), then slices directional connectives (`at`, `to`, `towards`, `from`, `by`, `UPI/.../<MERCHANT>`) and checks user custom rules first.

---

### 3. Cross-Channel Deduplication & Broker Filtering
When a purchase triggers both a **Bank Debit** and a **Merchant Confirmation** (e.g., Swiggy, PayU, Easebuzz) or a **Metro/Wallet Top-up**, `SmsService` cross-matches exact paise within time windows (`±120s`–`300s`) so only one clean ledger entry is recorded. Broker payout notices (`ANGONE`) are similarly deduplicated within a `±24h` window against actual bank credits.

---

### 4. 1-Tap "Not an Expense / Mark as Spam" Feedback Loop
If a brand-new spam template ever slips through:
1. Open the transaction tile or the Home **Review Sheet** and tap **Not an Expense (Ignore / Mark Spam)** (or **Not Expense**).
2. If a safe non-bank signature (such as a shortlink host or footer brand tag, while protecting bank/merchant keywords like `bob`, `hdfc`, `sbi`, `icici`, `axis`, `swiggy`, `zomato`, `upi`, etc.) is detected, choose:
   - **This SMS only** — deletes this row and saves its `sms_hash` in SQLite `app_settings` (`ignored_sms_rules`).
   - **Block similar** — also blocks that recurring signature, immediately purges unlocked/unsplit matching sibling SMS rows in SQLite, and skips future matches in `_parseSmsBatch`.
3. Inspect counts/blocked signatures or reset anytime in **Settings → Ignored Spam Rules**.

---

### 5. Streaming O(batch) Native Bridge & Full Rescan Reconciliation
- **Memory-Bounded Ingestion:** `MainActivity.kt` streams SMS in batches of `1,500` by `_id`, normalizing and parsing each batch in a background Dart `compute` isolate before discarding raw SMS bodies not kept for transactions.
- **Lazy `raw_sms` Loading:** List views load lightweight metadata columns (`_lightColumns`); `raw_sms` is queried lazily only when opening an individual transaction's detail sheet.
- **Safe Full Rescan (`reconcileFullSmsRescan`):** Running **Settings → Full SMS Rescan** re-evaluates all inbox SMS under the latest parser, updates unlocked auto-parsed rows, prunes unlocked spam rows that the new parser now rejects, and strictly preserves manual transactions, split-linked transactions, and `is_user_locked` user edits.

---

## 📖 Khatabook & 1-Tap Expense Splitting

- **Contacts & Pinned Brothers Quick-Bar:** Contacts live in a normalized `contacts` table (`COLLATE NOCASE UNIQUE`). Pin frequent people/family members to appear in a horizontal quick-bar at the top of Khatabook with live net balances.
- **1-Tap "Split This Expense":** Tap **Split** on any debit transaction to open the split sheet:
  - Toggle **Me** on/off, select one or more contacts (or `+ Add person` inline).
  - **Equal split by default** with deterministic remainder-paise distribution so shares always sum cleanly to `amount_paise`.
  - **1-Tap toggle to Custom amounts** per person with live validation (`splits <= total`).
- **Atomic Personal Share Sync:** Saving a split atomically sets `transactions.my_share_paise`, locks the transaction against rescan overwrite, and writes linked `udhaari` rows (`source_transaction_id`). Dashboard **Total Spent** and **Category Totals** count `COALESCE(my_share_paise, amount_paise)` (your net share), while the transaction tile keeps the full cash outflow visible for bank reconciliation. Editing or deleting linked `udhaari` rows automatically recalculates the parent transaction's `my_share_paise`.

---

## 🏦 Tested Banks, Wallets & Platforms

Validated across unit and multi-bank benchmark suites ([test/broad_sms_benchmark_test.dart](test/broad_sms_benchmark_test.dart), [test/sms_parser_service_test.dart](test/sms_parser_service_test.dart)):

| Category | Supported & Tested Entities |
| :--- | :--- |
| **Major Banks** | HDFC Bank, State Bank of India (SBI), ICICI Bank, Axis Bank, Kotak Mahindra Bank, Bank of Baroda (BOB / `BOBTXN`), Punjab National Bank (PNB), Union Bank, Canara Bank, IDFC FIRST Bank, IndusInd Bank, Federal Bank, Yes Bank, RBL Bank |
| **Payment Apps & Gateways** | Google Pay, PhonePe, Paytm, CRED UPI, BHIM, Amazon Pay, PayU, Easebuzz |
| **Cards, Transit & Metro** | SBI Card, HDFC Card, ICICI Card, Axis Card, OneCard, Mumbai Metro-3 Card (SBI NCMC), IRCTC / RWallet (UTS) |
| **Quick Commerce & Food** | Blinkit, Zepto, Swiggy, Zomato, BigBasket, McDonald's (Hardcastle), Domino's, Chai Point |
| **Travel & Stays** | Uber, Ola Cabs, Rapido, MakeMyTrip, Airbnb |
| **E-Commerce & Finance** | Amazon, Flipkart, Myntra, AJIO, Nykaa, Zara, Reliance Retail, Mutual Fund SIPs, EPFO |

---

## 📂 Project Directory Layout

```text
ExpenseTracker/
├── android/
│   ├── app/
│   │   ├── build.gradle.kts             # JVM 17 target, minSdk/targetSdk config
│   │   └── src/main/
│   │       ├── AndroidManifest.xml      # READ_SMS & FileProvider declarations
│   │       ├── kotlin/.../MainActivity.kt # Streaming ContentResolver + JSON export/share
│   │       └── res/xml/file_paths.xml   # FileProvider paths for Downloads/cache sharing
│   ├── gradle.properties
│   ├── gradle/wrapper/gradle-wrapper.properties # Gradle 9.5.0
│   └── settings.gradle.kts              # AGP 9.3.1, Kotlin 2.4.20
├── docs/images/                         # README showcase banners
├── lib/
│   ├── app.dart                         # IndexedStack shell, bottom navigation, onboarding gate
│   ├── main.dart                        # Entry point
│   ├── core/
│   │   ├── db/                          # DatabaseHelper (v6), TransactionDao, ContactDao,
│   │   │                                # UdhaariDao, CategoryDao, MerchantRuleDao
│   │   ├── models/                      # TransactionModel, ContactModel, UdhaariModel,
│   │   │                                # CategoryModel, MerchantRuleModel
│   │   ├── providers/                   # Riverpod state & SQL-backed summary/ignore providers
│   │   └── services/                    # SmsParserService (v3 + Micro-NLP), SmsService
│   ├── features/
│   │   ├── analytics/                   # Monthly spend totals & category breakdown
│   │   ├── categories/                  # Category keyword management
│   │   ├── dashboard/                   # Home balances, budget progress, review strip, recent tx
│   │   ├── manual_entry/                # Add/Edit transaction bottom sheet (split safeguards)
│   │   ├── onboarding/                  # READ_SMS & Manual mode onboarding
│   │   ├── settings/                    # Capture All SMS (.json), Ignored Spam Rules, Rescan, Start Date
│   │   ├── transactions/                # Transaction feed/filters, SplitExpenseSheet, TransactionReviewSheet
│   │   └── udhaari/                     # Khatabook contacts, Pinned Brothers bar, PersonLedgerScreen
│   └── widgets/                         # TransactionItemTile & detail/spam/split sheets
└── test/
    ├── sms_parser_service_test.dart     # Core SMS slot parsing & noise/spam unit tests
    ├── broad_sms_benchmark_test.dart    # Multi-bank & fintech format benchmarks
    ├── person_ledger_test.dart          # Khatabook settlement calculations
    ├── phase1_migration_and_split_test.dart # v4->v5 migration, split math, v6 rescan, Micro-NLP, spam ignore
    └── widget_test.dart                 # UI smoke tests, nav stability, 15k SMS stream & JSON dump tests
```

---

## 🚀 Getting Started & Building Lean Release APKs

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.9.2` in `pubspec.yaml`)
- Java 17 & Android SDK / Command-line Tools (no emulator required if installing on a physical Android phone)

### Local Run & Analysis
```bash
git clone https://github.com/visheshsanghvi112/ExpenseTracker.git
cd ExpenseTracker
flutter pub get
flutter analyze --no-fatal-infos
flutter run
```

### Building Lean Release APKs
Build the universal APK first, then split by ABI (keeps `arm64-v8a` at **18.4 MB**):
```bash
flutter build apk --release
flutter build apk --release --split-per-abi
```
Generated outputs under `build/app/outputs/flutter-apk/`:
- `app-arm64-v8a-release.apk` (**18.4 MB** — recommended for modern Android devices)
- `app-armeabi-v7a-release.apk` (**16.2 MB**)
- `app-x86_64-release.apk` (**19.7 MB**)
- `app-release.apk` (**53.1 MB** — universal APK)

---

## 🧪 Running the Benchmark & Test Suite

SpendTrace has **80 automated unit, database, parser, and widget tests** across 5 test suites:

```bash
# Run all 80 tests
flutter test

# Run specific suites
flutter test test/sms_parser_service_test.dart
flutter test test/broad_sms_benchmark_test.dart
flutter test test/phase1_migration_and_split_test.dart
flutter test test/person_ledger_test.dart
flutter test test/widget_test.dart
```

---

## 🔒 Absolute Privacy & Security Guarantee

1. **Zero Cloud Calls & Zero Telemetry:** Everything runs locally on your Android device — SMS parsing, balance detection, categorization, splitting, and Khatabook ledgers never contact an external server.
2. **Private Local Storage:** Data stays inside your app's sandboxed SQLite database (`WAL` mode, foreign keys enforced).
3. **Strict OTP & Promo Filtering:** Login OTPs, promotional DLT (`-P`) messages, and phishing shortlinks are rejected on-device before persistence.
4. **Explicit User-Controlled Exports:** **Settings → Capture All SMS Data** writes an unmasked `.json` dump locally to `Downloads/SpendTrace` strictly when you tap **Capture**, for personal debugging only (`spendtrace_sms_dump*.json` is gitignored so exports are never pushed to GitHub).

---

## 🤝 Connect with the Architect

SpendTrace is built and maintained by **Vishesh Sanghvi**.

- 💬 **LinkedIn:** [Vishesh Sanghvi](https://www.linkedin.com/in/vishesh-sanghvi/)
- 🐙 **GitHub:** [@visheshsanghvi112](https://github.com/visheshsanghvi112)
- 🐞 **Issues & SMS Formats:** Open a GitHub issue with masked account numbers if you spot an unseen bank/fintech template.

---

<div align="center">

**SPENDTRACE** • Architected & Built by **Vishesh Sanghvi**

</div>
