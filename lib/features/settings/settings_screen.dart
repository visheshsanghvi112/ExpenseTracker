// lib/features/settings/settings_screen.dart

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/models/category_model.dart';
import '../../core/providers/expense_providers.dart';
import '../../core/services/sms_service.dart';
import '../categories/categories_management_screen.dart';
import '../onboarding/permission_card.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isCapturing = false;
  int _capturedCount = 0;
  int _totalToCapture = 0;
  SmsDumpResult? _lastDump;
  String? _captureError;

  static final NumberFormat _intFmt = NumberFormat('#,##,###');
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');

  Future<void> _captureAllSms() async {
    if (kIsWeb || _isCapturing) return;

    final permNotifier = ref.read(smsPermissionProvider.notifier);
    var status = await permNotifier.checkPermission();
    if (!status.isGranted) {
      status = await permNotifier.requestPermissionStatus();
    }
    if (!status.isGranted) {
      if (!mounted) return;
      await askAndRequestSmsPermission(context, ref);
      status = await permNotifier.checkPermission();
      if (!status.isGranted) return;
    }

    setState(() {
      _isCapturing = true;
      _capturedCount = 0;
      _totalToCapture = 0;
      _captureError = null;
    });

    try {
      final smsService = ref.read(smsServiceProvider);
      final categories = ref.read(categoriesProvider);
      final userRules = ref.read(merchantRulesProvider);

      final result = await smsService.exportAllSmsJson(
        categories: categories.isEmpty ? defaultCategories : categories,
        userRules: userRules,
        onProgress: (processed, total) {
          if (!mounted) return;
          setState(() {
            _capturedCount = processed;
            _totalToCapture = total;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isCapturing = false;
        _lastDump = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCapturing = false;
        _captureError = e.toString();
      });
    }
  }

  Future<void> _shareLastDump() async {
    final dump = _lastDump;
    if (dump == null) return;
    try {
      await ref.read(smsServiceProvider).shareExportedFile(dump.cacheFilePath);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Share sheet: $e')),
      );
    }
  }

  Future<void> _pickTrackingStartDate() async {
    final current = ref.read(trackingStartDateProvider) ?? DateTime.now().subtract(const Duration(days: 90));
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      ref.read(trackingStartDateProvider.notifier).state = picked;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPureManual = ref.watch(isPureManualModeProvider);
    final trackingStart = ref.watch(trackingStartDateProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final ignoredRules = ref.watch(ignoredSmsProvider);
    final dump = _lastDump;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Settings',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SMS Capture & Export Card (For fixing parser / filtering spam)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.dataset_outlined, color: Color(0xFF4338CA), size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Capture All SMS Data',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Export raw inbox + parser tags (.json)',
                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Captures every SMS on your device along with how the parser classified it into a single .json file in Downloads so we can fix missed alerts and spam false positives.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.45),
                  ),
                  const SizedBox(height: 14),

                  if (_isCapturing) ...[
                    LinearProgressIndicator(
                      value: _totalToCapture > 0
                          ? (_capturedCount / _totalToCapture).clamp(0.0, 1.0)
                          : null,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _totalToCapture > 0
                          ? 'Capturing ${_intFmt.format(_capturedCount)} / ${_intFmt.format(_totalToCapture)} SMS...'
                          : 'Reading SMS count...',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          dump == null ? 'Capture All SMS to JSON' : 'Re-Capture All SMS to JSON',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: kIsWeb ? null : _captureAllSms,
                      ),
                    ),

                  if (_captureError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        _captureError!,
                        style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
                      ),
                    ),
                  ],

                  if (dump != null) ...[
                    const SizedBox(height: 14),
                    const Divider(color: Color(0xFFE2E8F0), height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _statChip('Total SMS', _intFmt.format(dump.totalSms), const Color(0xFF0F172A)),
                        const SizedBox(width: 8),
                        _statChip('Parsed Tx', _intFmt.format(dump.parsedFinancialCount), const Color(0xFF16A34A)),
                        const SizedBox(width: 8),
                        _statChip('Review', _intFmt.format(dump.needsReviewCount), const Color(0xFFD97706)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF16A34A)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              dump.downloadsDisplayPath != null
                                  ? 'Saved to ${dump.downloadsDisplayPath}'
                                  : 'Captured ${dump.fileName}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: const Text('Share / Send JSON File', style: TextStyle(fontWeight: FontWeight.w800)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0F172A),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _shareLastDump,
                      ),
                    ),
                    if (dump.financialSample.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'LATEST PARSED SAMPLE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 220),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(10),
                          itemCount: dump.financialSample.length,
                          separatorBuilder: (_, __) => const Divider(height: 12, color: Color(0xFFE2E8F0)),
                          itemBuilder: (_, idx) {
                            final item = dump.financialSample[dump.financialSample.length - 1 - idx];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${item.sender} • ${item.merchant ?? "Unknown"}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    Text(
                                      '${item.type == "debit" ? "-" : "+"}₹${item.amount.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: item.type == 'debit'
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFF16A34A),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Sync & Mode Settings Card
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  if (!kIsWeb) ...[
                    SwitchListTile(
                      title: const Text(
                        'Manual Mode Only',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Hide SMS entries & skip automatic scanning',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      value: isPureManual,
                      activeThumbColor: const Color(0xFF0F172A),
                      onChanged: (v) => ref.read(isPureManualModeProvider.notifier).setManualMode(v),
                    ),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ListTile(
                      leading: const Icon(Icons.sync_rounded, color: Color(0xFF0F172A)),
                      title: const Text(
                        'Full SMS Rescan',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        syncStatus.isSyncing
                            ? (syncStatus.message ?? 'Scanning...')
                            : 'Re-parse entire SMS inbox with current rules',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      trailing: syncStatus.isSyncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                      onTap: syncStatus.isSyncing
                          ? null
                          : () => askAndRequestSmsPermission(context, ref, fullRescan: true),
                    ),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ListTile(
                      leading: const Icon(Icons.date_range_rounded, color: Color(0xFF0F172A)),
                      title: const Text(
                        'Tracking Start Date',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        trackingStart == null
                            ? 'Scanning all SMS history'
                            : 'From ${_dateFmt.format(trackingStart)}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      trailing: trackingStart != null
                          ? TextButton(
                              onPressed: () => ref.read(trackingStartDateProvider.notifier).state = null,
                              child: const Text('All'),
                            )
                          : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                      onTap: _pickTrackingStartDate,
                    ),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ListTile(
                      leading: const Icon(Icons.shield_outlined, color: Color(0xFF0F172A)),
                      title: const Text(
                        'Ignored Spam Rules',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        ignoredRules.totalRuleCount == 0
                            ? 'No SMS manually marked as spam'
                            : '${ignoredRules.hashes.length} messages • ${ignoredRules.patterns.length + ignoredRules.senders.length} blocked patterns',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      trailing: ignoredRules.totalRuleCount > 0
                          ? TextButton(
                              onPressed: () async {
                                await ref.read(ignoredSmsProvider.notifier).clearAll();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Cleared ignored SMS spam rules')),
                                  );
                                }
                              },
                              child: const Text('Clear'),
                            )
                          : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                      onTap: ignoredRules.totalRuleCount == 0
                          ? null
                          : () {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Ignored Spam Rules', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                                  content: SingleChildScrollView(
                                    child: Text(
                                      [
                                        'Ignored specific SMS: ${ignoredRules.hashes.length}',
                                        if (ignoredRules.patterns.isNotEmpty)
                                          'Blocked signatures: ${ignoredRules.patterns.join(", ")}',
                                        if (ignoredRules.senders.isNotEmpty)
                                          'Blocked senders: ${ignoredRules.senders.join(", ")}',
                                      ].join('\n\n'),
                                      style: const TextStyle(fontSize: 13, height: 1.4),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () async {
                                        await ref.read(ignoredSmsProvider.notifier).clearAll();
                                        if (ctx.mounted) Navigator.of(ctx).pop();
                                      },
                                      child: const Text('Clear All', style: TextStyle(color: Color(0xFFDC2626))),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              );
                            },
                    ),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  ],
                  ListTile(
                    leading: const Icon(Icons.category_outlined, color: Color(0xFF0F172A)),
                    title: const Text(
                      'Manage Categories',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Edit auto-categorization keywords',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CategoriesManagementScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }
}
