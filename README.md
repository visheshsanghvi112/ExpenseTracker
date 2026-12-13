<div align="center">

# ⚡ SPENDTRACE ⚡
### *Minimal, Blazing-Fast On-Device Financial Intelligence, Expense Splits & Khatabook*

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
[![APK Size](https://img.shields.io/badge/arm64%20APK-18.4%20MB-7C4DFF?style=for-the-badge&logo=android&logoColor=white)](#-getting-started--building-lean-release-apks)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline-00BFA5?style=for-the-badge&logo=shield&logoColor=white)](#-absolute-privacy--security-guarantee)

<br/>

**SpendTrace** is a minimal, zero-bloat, 100% offline personal expense tracker, shared-bill splitter, and **Khatabook** ledger built for Android. Engineered from the ground up to tame **10,000–100,000+ noisy real-world Indian SMS notifications**, SpendTrace pairs a custom **Pure-Dart Micro-NLP & Semantic Slot Parsing Engine** with paginated Kotlin native inbox streaming and an integer-paise **SQLite v6 (`WAL`)** ledger — keeping the `arm64-v8a` release APK at just **18.4 MB** with **zero cloud calls** and **zero clutter**.

<br/>

```
╔══════════════════════════════════════════════════════════════════════════════════════════╗
║  ⚡ STREAMING SCALE: 10k–100k+ SMS  •  🛡️ CLOUD CALLS: 0%  •  📦 arm64 APK: 18.4 MB     ║
║  👑 CREATOR: Vishesh Sanghvi        •  🧪 TESTS: 80/80 PASSED  •  🗄️ SQLITE v6 (WAL)    ║
╚══════════════════════════════════════════════════════════════════════════════════════════╝
```

</div>

---

> [!TIP]
> ### 📲 Install & Test SpendTrace on Your Android Device!
> Build and sideload the **18.4 MB `arm64-v8a` release APK** for instant offline SMS expense tracking, 1-tap splits, and Khatabook on your phone.  
> Spotted a new bank SMS template or want to share feedback?  
> 💬 **[DM Vishesh Sanghvi directly on LinkedIn](https://www.linkedin.com/in/vishesh-sanghvi/)**

---

<p align="center">
  <img src="docs/images/features_preview.jpg" alt="SpendTrace Features Showcase" width="100%" style="border-radius: 16px; box-shadow: 0 12px 36px rgba(0,229,255,0.25);" />
</p>

---

## 📑 Table of Contents

- [👑 Sole Creator Spotlight](#-sole-creator-spotlight)
- [⚡ Executive Feature Matrix](#-executive-feature-matrix)
- [🌐 The 360° Personal & Family Finance Flow](#-the-360-personal--family-finance-flow)
- [🧠 Deep Dive: Pure-Dart Micro-NLP & Generalized SMS Engine](#-deep-dive-pure-dart-micro-nlp--generalized-sms-engine)
  - [Why Rigid Regex, Cloud LLMs & Heavy ML Models Fall Short](#why-rigid-regex-cloud-llms--heavy-ml-models-fall-short)
  - [The Multi-Stage Parsing & Filtering Pipeline](#the-multi-stage-parsing--filtering-pipeline)
  - [1. DLT Header, Shortlink & Micro-NLP Log-Odds Gate](#1-dlt-header-shortlink--micro-nlp-log-odds-gate)
  - [2. Position-Agnostic Semantic Slot Discovery](#2-position-agnostic-semantic-slot-discovery)
  - [3. Semantic Noise Masking & Counterparty Slicing](#3-semantic-noise-masking--counterparty-slicing)
  - [4. Grammatical Valence & Dual-SMS Deduplication](#4-grammatical-valence--dual-sms-deduplication)
  - [5. Promotional Footer Tolerance & 1-Tap Spam Learning Loop](#5-promotional-footer-tolerance--1-tap-spam-learning-loop)
  - [6. Streaming O(batch) Native Bridge & Safe Full Rescan](#6-streaming-obatch-native-bridge--safe-full-rescan)
- [✂️ 1-Tap Expense Splitting & Net-Share Spend Accounting](#-1-tap-expense-splitting--net-share-spend-accounting)
- [📖 Khatabook (Udhaari) & Pinned Brothers Quick-Bar](#-khatabook-udhaari--pinned-brothers-quick-bar)
- [📊 Lightweight Analytics & Persistent Balance Cards](#-lightweight-analytics--persistent-balance-cards)
- [📤 In-App SMS Capture & Parser Diagnostics (`.json`)](#-in-app-sms-capture--parser-diagnostics-json)
- [🏦 Tested Banks, Gateways & Platforms](#-tested-banks-gateways--platforms)
- [🏗️ Technical Architecture & SQLite v6 Schema](#️-technical-architecture--sqlite-v6-schema)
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
  │  💼 Focus    : Lean Mobile Systems, On-Device NLP & Fintech Tooling    │
  └────────────────────────────────────────────────────────────────────────┘
```

Every subsystem — from the **Kotlin paginated `ContentResolver` SMS bridge** (`Executors` + `Handler`), to the **Pure-Dart Micro-NLP & Semantic Slot Engine**, the **SQLite `v6` (`WAL` + integer-paise) relational schema**, the **atomic Split ↔ Khatabook ledger sync**, and the **streaming `.json` inbox exporter** — is built cleanly without bloated runtime dependencies.

---

## ⚡ Executive Feature Matrix

```
┌───────────────────────────────────┬───────────────────────────────────┬───────────────────────────────────┐
│ 🚀 Streaming O(batch) SMS Sync    │ ✂️ 1-Tap Split -> Net Share       │ 🛡️ Pure-Dart Micro-NLP Defense    │
│ Streams batches of 1,500 SMS via  │ Split any debit equally or by     │ TRAI -P DLT gating, shortlink/URL │
│ Kotlin ContentResolver & Dart     │ custom paise; Dashboard counts    │ rejection, log-odds scoring, and  │
│ compute isolates in O(batch) RAM. │ only YOUR share in monthly spend. │ 1-tap "Not an Expense" blocking.  │
├───────────────────────────────────┼───────────────────────────────────┼───────────────────────────────────┤
│ 👥 Pinned Brothers Khatabook      │ 💳 Persistent Account Balances    │ 📤 Capture All SMS Data (.json)   │
│ Normalized contacts, top pin bar, │ Tracks latest AvlBal across bank, │ Streams raw inbox + parser tags   │
│ 2-tap Gave/Got entry, and atomic  │ card & NCMC/wallet accounts even  │ to Downloads/SpendTrace & shares  │
│ full or partial settlements.      │ across restarts and partial syncs.│ natively via Android FileProvider.│
└───────────────────────────────────┴───────────────────────────────────┴───────────────────────────────────┘
```

---

## 🌐 The 360° Personal & Family Finance Flow

Real spending spans bank UPI alerts, merchant receipts, shared household/family bills, and offline cash. SpendTrace unifies them into one coherent offline loop:

```mermaid
flowchart TD
    A["Android SMS Inbox + Manual Cash Entry"] --> B["Batch Native Stream (1,500 SMS/batch)"]
    B --> C["User Ignored Rules (Hash / Sender / Signature)"]
    C --> D["Stage 1–1.5: DLT -P Gate + URL Penalty + Micro-NLP"]
    D --> E["Stage 2–4: Slot Extraction + Flow + Dual-SMS Dedup"]
    E --> F["Private SQLite v6 (WAL Mode, Integer Paise)"]

    F --> G["Dashboard: Net-Share Spend + Account Balances + Review Strip"]
    F --> H["Transactions: Sliver Feed + 1-Tap Split Sheet + Not-Expense Action"]
    F --> I["Khatabook: Pinned Brothers + Atomic Split-Linked Udhaari"]
    F --> J["Minimal Analytics: Monthly Cashflow + Category Bars"]
```

---

## 🧠 Deep Dive: Pure-Dart Micro-NLP & Generalized SMS Engine

### Why Rigid Regex, Cloud LLMs & Heavy ML Models Fall Short

Indian banking and fintech SMS vary across **200+ banks, NBFCs, cards, and UPI handles**, and spammers constantly invent new fake salary, loan, and phishing messages. SpendTrace solves both problems **on-device with zero ML framework overhead**:

| Feature Comparison | Rigid Regex Templates | Cloud LLM APIs | Heavy On-Device TFLite/BERT | SpendTrace Micro-NLP + Slot Engine |
| :--- | :--- | :--- | :--- | :--- |
| **Handles Reworded Daily SMS** | ❌ Breaks easily | ⚠️ Variable | ✅ Good | **✅ Position-Agnostic Slots + Borderline Review** |
| **Catches Unseen URL / `-P` Spam** | ❌ Misses new spam | ⚠️ Slow | ⚠️ Retrain needed | **✅ DLT Header Gate + URL Check + Log-Odds + 1-Tap Learn** |
| **APK Size Impact** | ⚡ Tiny | ⚡ Tiny | ❌ +25 MB to +90 MB | **📦 Zero Extra Dependencies (`18.4 MB` arm64 APK)** |
| **Latency per SMS** | ⚡ < 2 ms | ⏳ 1.5s – 3s | ⚠️ 20–80 ms | **⚡ Microseconds / SMS inside Background Isolate** |
| **Privacy & Offline Support** | ✅ Offline | ❌ Sends SMS to cloud | ✅ Offline | **🛡️ 100% On-Device, Zero Network Calls** |

---

### The Multi-Stage Parsing & Filtering Pipeline

```
┌───────────────────────────────────────────────────────────────────────────────┐
│                            RAW UNSTRUCTURED SMS                               │
│  Sender: JX-BOBSMS-S                                                          │
│  "Rs.404.00 Dr. from A/C XXXXXX7059 and Cr. to swiggyinstamartecom@axb.       │
│   Ref:627633571984. AvlBal:Rs195414.00(2026:10:03 05:12:03). Call 18005700"   │
└───────────────────────────────────────┬───────────────────────────────────────┘
                                        │
                                        ▼
 0. IGNORE RULES PRE-CHECK (Hash / Normalized DLT Sender / Blocked Signature)
 ───────────────────────────────────────────────────────────────────────────────
  • Checked before candidate insertion; stops previously dismissed spam instantly.
                                        │
                                        ▼
 1. STAGE 1–1.5: INTENT & MICRO-NLP CONFIDENCE CLASSIFIER
 ───────────────────────────────────────────────────────────────────────────────
  • Hard Rejects: OTPs, failed/declined, mandates, dues, CIBIL, initiated refunds
  • TRAI DLT Gate: `-P` (Promotional) blocked unless unmistakable bank proof
  • URL Check: Shortlinks/URLs rejected without completed account/ref anchors
  • Micro-NLP Log-Odds: Weighted banking vs promo/scam tokens & bigrams
  • Borderline Detection: Unseen valid wallet phrasing -> `needsReview = true`
                                        │
                                        ▼
 2. INDEPENDENT SEMANTIC SLOTS & NOISE MASKING
 ───────────────────────────────────────────────────────────────────────────────
  • Amount:    Rs.404.00 (40400 paise)   • Account: 7059
  • Balance:   Rs195414.00               • Ref/RRN: 627633571984 -> SHA-256 hash
  • Noise Stripped: "Call 18005700", "Not you?", masked account/balance spans
                                        │
                                        ▼
 3. VALENCE FLOW & COUNTERPARTY RESOLUTION
 ───────────────────────────────────────────────────────────────────────────────
  • Account 7059 debited (`Dr. from`) + VPA credited (`Cr. to`) -> DEBIT
  • Merchant Resolved: "Swiggy" -> Category: Food & Dining
```

---

### 1. DLT Header, Shortlink & Micro-NLP Log-Odds Gate
In `SmsParserService` (`currentParserVersion = 3`), `_evaluateIntentConfidence` protects your ledger against constantly shifting daily SMS spam:
- **TRAI DLT Suffix Awareness:** Messages from `-P` Promotional headers are blocked unless verified bank ledger anchors exist alongside zero promo cues.
- **URL & Shortlink Penalty:** Messages containing clickable links (`https://`, `bit.ly`, `wa.me`, `1kx.in`, `pu1.in`, `rzp.io`, `ct3.io`, etc.) without completed bank account/RRN proof are rejected automatically.
- **Pure-Dart Micro-NLP Log-Odds (`_microNlpScore`):** Computes deterministic unigram and bigram evidence weights across transaction markers (`debited`, `credited`, `avlbal`, `vpa`, `utr`, `rrn`, `a/c`, `available balance`) versus scam/promo/OTP/loan language (`otp`, `claim`, `withdraw`, `loan`, `voucher`, `spare time`, `click here`, `order now`).
- **Smart Borderline Escalation:** When a never-seen wallet or merchant SMS legitimately looks like a real spend without standard bank anchors, SpendTrace keeps it **but sets `needsReview = true`** so you confirm or dismiss it cleanly from the Home review strip.

---

### 2. Position-Agnostic Semantic Slot Discovery
Slots are extracted wherever they appear in the SMS:
- **Amounts & Currencies:** `Rs.`, `INR`, `₹`, `USD`, `EUR`, `GBP`, `loaded with ...`, `debited by ...`, `credited with ...`
- **Account / Card Last-4:** `A/c XX1234`, `A/C *1234`, `A/c ...7059`, `Card XX5678`, `ending 4321`, `Card 4359`
- **Available Balance:** `AvlBal`, `Avlbl Amt`, `Total Bal`, `Net Bal`, `Closing Bal`, `Avail Bal` (extracted even on informational alerts so account cards stay accurate)
- **Reference / Trace IDs & Cryptographic Hash:** `UPI Ref`, `UTR`, `RRN`, `Txn ID`, `Auth Code` normalized into a deterministic SHA-256 `sms_hash` (with integer-paise + type + account + timestamp bucket fallback when RRN is absent)
- **Dates & Times:** `dd-MM-yyyy`, `dd/MM/yyyy`, `ddMMMyy`, `MMM dd yyyy hh:mmAM/PM`, `yyyy:MM:dd`

---

### 3. Semantic Noise Masking & Counterparty Slicing
Known semantic spans and bank boilerplate (*"Not you? Call 1800..."*, *"Do not share OTP..."*, card masks, RRN strings) are masked before slicing relational connectives:
- `at <MERCHANT>` → *at ZARA MUMBAI*, *at CHAI POINT*
- `to <VPA / MERCHANT>` → *to upiswiggy@icici*, *to ccbillpay@ptybl*
- `from <SENDER>` / `by <SENDER>` → *by SECURITIES AND*, *from Google Pay*
- `UPI/.../<MERCHANT>` / `Info: UPI/P2M/...` → resolves clean merchant names and checks `merchant_rules` first for user-defined overrides.

---

### 4. Grammatical Valence & Dual-SMS Deduplication
- **Valence Resolution (`extractType`):** Handles compound Indian bank alerts like *"Rs.2000.00 Dr. from A/C XXXXXX7059 and Cr. to 9076421921@fam"* — recognizing that your account was debited (`Dr. from`) even though `Cr. to` appears later in the sentence.
- **Cross-Channel Dual-SMS Deduplication (`SmsService`):**
  - Matches **merchant confirmations** (Swiggy, PayU, Easebuzz) against bank debits within a **±300s** window (`±1 paise` tolerance) so orders aren't double-counted.
  - Matches **wallet/card top-ups** (Mumbai Metro-3 `loaded with`, RWallet `UTS`) against bank debits within a **±120s** window.
  - Matches **broker payout notices** (`ANGONE`) against actual bank credits within a **±24h** window.

---

### 5. Promotional Footer Tolerance & 1-Tap Spam Learning Loop
- **Promo Footer Tolerance:** Real bank alerts with trailing promo offers (*"Get 10% cashback..."*) are preserved whenever strong account/RRN + completed verb proof is present.
- **1-Tap "Not an Expense / Mark as Spam" Loop:**
  - From any SMS transaction detail sheet ([`transaction_item_tile.dart`](lib/widgets/transaction_item_tile.dart)) or the Home **Review Sheet** ([`transaction_review_sheet.dart`](lib/features/transactions/transaction_review_sheet.dart)), tap **Not an Expense**.
  - Choose **"This SMS only"** (permanently blocks its `sms_hash`) or **"Block similar"** whenever a safe non-bank domain or footer signature is detected (`bit.ly`, etc., with major bank/fintech/UPI keywords automatically protected).
  - Blocking a signature immediately purges matching unlocked/unsplit SMS siblings in SQLite while keeping manual, split, and `is_user_locked` rows safe. Rules can be inspected or cleared under **Settings → Ignored Spam Rules**.

---

### 6. Streaming O(batch) Native Bridge & Safe Full Rescan
- **Batch Streaming:** `MainActivity.kt` queries `Telephony.Sms.Inbox` in pages of **1,500** sorted by `_id` on a single background executor thread; `SmsService` sends each batch into Dart's `compute(_parseSmsBatch, ...)` isolate and discards raw non-financial strings immediately (`O(batch)` peak memory for 10k–100k+ messages).
- **Safe Full Rescan (`reconcileFullSmsRescan`):** Re-parses your inbox under the newest parser rules, updates unlocked SMS rows, inserts newly caught transactions, deletes unlocked legacy false positives, and strictly respects `is_user_locked` edits, manual entries, and split-linked transactions.

---

## ✂️ 1-Tap Expense Splitting & Net-Share Spend Accounting

When you pay **₹1,200** for a 3-way dinner with your brothers, counting all ₹1,200 as your monthly expense distorts your personal budget. SpendTrace handles both **your budget truth** and **bank statement matching**:

1. Tap **Split** on any debit transaction in the feed or detail sheet ([`split_expense_sheet.dart`](lib/features/transactions/split_expense_sheet.dart)).
2. Pick pinned or saved contacts (or `+ Add person` inline) and choose **Equal** (with deterministic remainder-paise rounding) or toggle **Custom** amounts per person (`splits <= total` validated live).
3. Saving executes a single atomic SQLite transaction:
   - Updates `transactions.my_share_paise` (and locks the row against rescan overwrite).
   - Inserts or replaces linked `udhaari` entries (`source_transaction_id = tx.id`, `type = 'given'`).
4. **Dashboard `Total Spent` & Category Totals** compute `COALESCE(my_share_paise, amount_paise)` in SQL (**₹400**), while the transaction tile displays a crisp badge (`Your share ₹400 · Paid ₹1,200`) so it still reconciles with your bank SMS.
5. Editing or deleting a linked Khatabook entry automatically recalculates `transactions.my_share_paise`, and editing a split transaction's total warns you if the new amount falls below existing splits.

---

## 📖 Khatabook (Udhaari) & Pinned Brothers Quick-Bar

```
  ┌─────────────────────────────────────────────────────────────────────┐
  │  🟢 YOU WILL GET: ₹14,500          🔴 YOU WILL GIVE: ₹3,200         │
  │  ⚖️ NET RECOVERABLE: +₹11,300                                       │
  └─────────────────────────────────────────────────────────────────────┘
```

- **Normalized Contacts (`contacts` table):** Case-insensitive unique contact merging with pin support (`is_pinned`).
- **Pinned Brothers Quick-Bar:** Horizontal top strip in Khatabook displaying pinned contacts and their live balance badge—tap a brother to jump straight to their ledger or log Gave/Got in 2 taps.
- **Full & Partial Settlements:** Clean person-wise running ledger ([`person_ledger_screen.dart`](lib/features/udhaari/person_ledger_screen.dart)) with 1-tap full settle or partial repayment logging.

---

## 📊 Lightweight Analytics & Persistent Balance Cards

Instead of heavy charting packages or bloated typography bundles, SpendTrace keeps analytics fast, readable, and tiny:
- **Persistent Multi-Account Balances (`app_settings`):** Detected available balances (`bank`, `card`, `wallet`) are saved in SQLite so they survive app restarts and incremental SMS syncs even when newer SMS omit `AvlBal`.
- **SQL-Aggregated Monthly Overview:** Monthly debit (net share), credit, budget burn progress, and per-category spend breakdown computed directly in SQLite (`getMonthlySummarySql`).
- **Home Review Strip:** Surfaces uncategorized merchants and borderline unseen SMS templates cleanly for 1-tap rule learning or spam dismissal.

---

## 📤 In-App SMS Capture & Parser Diagnostics (`.json`)

Inside **Settings → Capture All SMS Data** ([`settings_screen.dart`](lib/features/settings/settings_screen.dart)):
- Streams every message on your phone directly into a formatted JSON dump (including sender, timestamp, body, and SpendTrace's exact parse output) saved under `Downloads/SpendTrace` via `MediaStore` / app storage.
- Lets you inspect summary counts (`Total`, `Parsed Tx`, `Review`), preview recent parsed hits, or send the file cleanly via Android's native `FileProvider` share sheet when tuning new bank/spam templates offline.

---

## 🏦 Tested Banks, Gateways & Platforms

Validated across our test suites ([test/broad_sms_benchmark_test.dart](test/broad_sms_benchmark_test.dart), [test/sms_parser_service_test.dart](test/sms_parser_service_test.dart), [test/phase1_migration_and_split_test.dart](test/phase1_migration_and_split_test.dart)):

| Category | Supported & Tested Entities |
| :--- | :--- |
| **Major Banks** | HDFC Bank, State Bank of India (SBI), ICICI Bank, Axis Bank, Kotak Mahindra Bank, Bank of Baroda (`BOBSMS`, `BOBTXN`), Punjab National Bank (PNB), Union Bank, Canara Bank, IDFC FIRST Bank, IndusInd Bank, Federal Bank, Yes Bank, RBL Bank |
| **UPI & Payment Gateways** | Google Pay, PhonePe, Paytm, CRED UPI, BHIM, Amazon Pay, PayU, Easebuzz |
| **Cards, Transit & Metro** | SBI Card, HDFC Card, ICICI Card, Axis Card, OneCard, Mumbai Metro-3 Card (SBI NCMC), Indian Railway (`UTS` RWallet) |
| **Quick Commerce & Food** | Blinkit, Zepto, Swiggy, Zomato, BigBasket, McDonald's (Hardcastle), Domino's, Chai Point |
| **Travel & Stays** | Uber, Ola Cabs, Rapido, MakeMyTrip, Airbnb |
| **E-Commerce & Finance** | Amazon, Flipkart, Myntra, AJIO, Nykaa, Zara, Reliance Retail, Mutual Fund SIPs, EPFO |

---

## 🏗️ Technical Architecture & SQLite v6 Schema

```
   ┌──────────────────────────────────────────────────────────────┐
   │                   Flutter UI & Sliver Shell                  │
   │  Dashboard · Transactions · Khatabook · Analytics · Settings │
   └──────────────────────────────┬───────────────────────────────┘
                                  │
                                  ▼
   ┌──────────────────────────────────────────────────────────────┐
   │             State Layer: Riverpod + Bootstrapper             │
   │   appBootstrapProvider · visibleTransactions · ignoredSms    │
   └──────────────────────────────┬───────────────────────────────┘
                                  │
            ┌─────────────────────┴─────────────────────┐
            ▼                                           ▼
   ┌─────────────────────────────────┐     ┌─────────────────────────────┐
   │ Core Parsing & Sync Services    │     │ SQLite v6 (WAL + FK = ON)   │
   │ • SmsParserService (v3 + uNLP)  │     │ • transactions (paise,hash) │
   │ • SmsService (Compute Isolates) │     │ • contacts (pinned,unique)  │
   │                                 │     │ • udhaari (source_tx FK)    │
   │ Android Bridge (MainActivity.kt)│     │ • categories / merchant_    │
   │ • ContentResolver Paginated     │     │   rules / app_settings      │
   │ • MediaStore + FileProvider     │     └─────────────────────────────┘
   └─────────────────────────────────┘
```

- **Database Schema (`_dbVersion = 6`):** Automatic zero-data-loss migrations (`v4 → v5` paise conversion + normalized `contacts` backfill + foreign key check, `v5 → v6` `WAL` + `parser_version` + `is_user_locked`), lazy `raw_sms` column reads, and integer-paise persistence throughout.
- **Android Build Stack:** Gradle `9.5.0`, AGP `9.3.1`, Kotlin `2.4.20`, Java `17`, zero Coroutines/TFLite/chart library bloat.

---

## 📂 Project Directory Layout

```text
ExpenseTracker/
├── android/
│   ├── app/
│   │   ├── build.gradle.kts                     # JVM 17 config, SDK targets
│   │   └── src/main/
│   │       ├── AndroidManifest.xml              # READ_SMS & FileProvider declarations
│   │       ├── kotlin/.../MainActivity.kt       # Executors ContentResolver + JSON export/share
│   │       └── res/xml/file_paths.xml           # FileProvider paths
│   ├── gradle.properties
│   ├── gradle/wrapper/gradle-wrapper.properties # Gradle 9.5.0
│   └── settings.gradle.kts                      # AGP 9.3.1 & Kotlin 2.4.20
├── docs/images/                                 # README banner & showcase artwork
├── lib/
│   ├── app.dart                                 # IndexedStack shell, bottom nav, onboarding gate
│   ├── main.dart                                # App entry point
│   ├── core/
│   │   ├── db/
│   │   │   ├── database_helper.dart             # SQLite v6 schema, WAL mode, safe migrations
│   │   │   ├── transaction_dao.dart             # Lazy raw_sms, SQL monthly summary, full-rescan reconcile
│   │   │   ├── udhaari_dao.dart                 # Atomic Khatabook CRUD + parent share sync
│   │   │   ├── contact_dao.dart                 # Contact CRUD & pin toggles
│   │   │   ├── category_dao.dart
│   │   │   └── merchant_rule_dao.dart
│   │   ├── models/                              # TransactionModel, UdhaariModel, ContactModel,
│   │   │                                        # CategoryModel, MerchantRuleModel
│   │   ├── providers/
│   │   │   └── expense_providers.dart           # appBootstrapProvider, syncSms, ignoredSmsProvider, splits
│   │   └── services/
│   │       ├── sms_parser_service.dart          # Parser v3: Micro-NLP + slot slicing + valence
│   │       └── sms_service.dart                 # Paginated inbox reader, isolate batches, JSON dump
│   ├── features/
│   │   ├── analytics/                           # Monthly summary & category progress bars
│   │   ├── categories/                          # Category keyword editor
│   │   ├── dashboard/                           # Sliver dashboard, balances, review strip
│   │   ├── manual_entry/                        # Manual add/edit modal with split validation
│   │   ├── onboarding/                          # READ_SMS & manual mode setup
│   │   ├── settings/                            # JSON SMS capture, Ignored Spam Rules, Rescan, Start Date
│   │   ├── transactions/                        # Transactions feed, SplitExpenseSheet, TransactionReviewSheet
│   │   └── udhaari/                             # Khatabook home, Pinned Brothers bar, PersonLedgerScreen
│   └── widgets/
│       └── transaction_item_tile.dart           # Transaction tile, detail sheet, split & spam actions
└── test/
    ├── sms_parser_service_test.dart             # Core SMS slot parsing & anti-spam unit tests
    ├── broad_sms_benchmark_test.dart            # Multi-bank & fintech SMS format benchmarks
    ├── person_ledger_test.dart                  # Khatabook balance & settlement math
    ├── phase1_migration_and_split_test.dart     # v4->v5 migration, splits, v6 rescan, Micro-NLP & spam loop
    └── widget_test.dart                         # UI navigation stability, 15k SMS scale & JSON export tests
```

---

## 🚀 Getting Started & Building Lean Release APKs

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.9.2`)
- Java 17 & Android SDK / Command-line Tools (no emulator needed if testing on a physical Android device)

### Clone, Analyze & Run
```bash
git clone https://github.com/visheshsanghvi112/ExpenseTracker.git
cd ExpenseTracker
flutter pub get
flutter analyze --no-fatal-infos
flutter run
```

### Building Lean Release APKs
Run the universal release build before `--split-per-abi`:
```bash
flutter build apk --release
flutter build apk --release --split-per-abi
```
Generated APKs in `build/app/outputs/flutter-apk/`:
- `app-arm64-v8a-release.apk` (**18.4 MB** — recommended for modern Android devices)
- `app-armeabi-v7a-release.apk` (**16.2 MB**)
- `app-x86_64-release.apk` (**19.7 MB**)
- `app-release.apk` (**53.1 MB** — universal APK)

---

## 🧪 Running the Benchmark & Test Suite

SpendTrace passes **80 automated tests** across 5 suites covering parser slots, DLT/URL spam rejection, `v4 → v5` dirty-data SQLite migration, `v6` full-rescan reconciliation, split math & Khatabook sync, UI tab responsiveness, and `15,000`-SMS scale streaming:

```bash
# Run all 80 tests
flutter test

# Or run individual suites
flutter test test/sms_parser_service_test.dart
flutter test test/broad_sms_benchmark_test.dart
flutter test test/phase1_migration_and_split_test.dart
flutter test test/person_ledger_test.dart
flutter test test/widget_test.dart
```

---

## 🔒 Absolute Privacy & Security Guarantee

1. **Zero Network Calls & Zero Telemetry:** No SMS body, transaction amount, balance, or contact ever leaves your device.
2. **Private Sandboxed Storage:** All records live strictly inside your app's local SQLite (`WAL`) database on Android.
3. **Strict OTP, Promo & Link Rejection:** Login OTPs, promotional DLT (`-P`) messages, CIBIL/KYC notices, and phishing links are filtered out before hitting your ledger.
4. **Explicit User-Controlled Diagnostics:** **Settings → Capture All SMS Data** exports a local `.json` snapshot to `Downloads/SpendTrace` only when you trigger it (`spendtrace_sms_dump*.json` is gitignored).

---

## 🤝 Connect with the Architect

SpendTrace is actively maintained by **Vishesh Sanghvi**.

- 💬 **LinkedIn:** [Vishesh Sanghvi](https://www.linkedin.com/in/vishesh-sanghvi/)
- 🐙 **GitHub:** [@visheshsanghvi112](https://github.com/visheshsanghvi112)
- 🐞 **Report New SMS Formats:** Open a GitHub issue with the SMS layout (with account digits masked).
- ⭐ **Enjoying the project?** Give the repository a star on GitHub!

---

<div align="center">

**SPENDTRACE** • Architected & Built with ❤️ by **Vishesh Sanghvi**

</div>
