// lib/features/onboarding/permission_card.dart

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/providers/expense_providers.dart';

/// Asks the user before triggering Android's runtime SMS permission dialog,
/// and guides them through App Settings / Restricted Settings if needed.
Future<void> askAndRequestSmsPermission(
  BuildContext context,
  WidgetRef ref, {
  bool fullRescan = false,
}) async {
  if (kIsWeb) return;

  final notifier = ref.read(smsPermissionProvider.notifier);
  final currentStatus = await notifier.checkPermission();
  if (currentStatus.isGranted) {
    await ref.read(transactionsProvider.notifier).syncSms(fullRescan: fullRescan);
    return;
  }

  if (!context.mounted) return;

  if (currentStatus.isPermanentlyDenied || currentStatus.isRestricted) {
    await _showSettingsGuideDialog(context, ref);
    return;
  }

  final proceed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Allow SMS Access?',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
      ),
      content: const Text(
        'SpendTrace reads bank, card, and UPI alert SMS offline on your phone to automatically log expenses.\n\n'
        'Your messages never leave this device. You can also skip and log expenses manually.',
        style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () {
            ref.read(isPureManualModeProvider.notifier).setManualMode(true);
            Navigator.pop(ctx, false);
          },
          child: const Text('Use Manual Mode'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F172A),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Allow SMS'),
        ),
      ],
    ),
  );

  if (proceed != true || !context.mounted) return;

  final updatedStatus = await notifier.requestPermissionStatus();
  if (!context.mounted) return;

  if (updatedStatus.isGranted) {
    await ref.read(transactionsProvider.notifier).syncSms(fullRescan: fullRescan);
  } else if (updatedStatus.isPermanentlyDenied || updatedStatus.isRestricted) {
    await _showSettingsGuideDialog(context, ref);
  }
}

Future<void> _showSettingsGuideDialog(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Enable SMS in Android Settings',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
      ),
      content: const Text(
        'Android keeps SMS permission disabled by default for directly installed APKs or after denial.\n\n'
        '1. Tap "Open Settings" below\n'
        '2. If SMS is greyed out, tap ⋮ (top right) -> Allow restricted settings\n'
        '3. Open Permissions -> SMS -> Allow',
        style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () {
            ref.read(isPureManualModeProvider.notifier).setManualMode(true);
            Navigator.pop(ctx);
          },
          child: const Text('Use Manual Mode'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F172A),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () async {
            Navigator.pop(ctx);
            await openAppSettings();
            await ref.read(smsPermissionProvider.notifier).checkPermission();
          },
          child: const Text('Open Settings'),
        ),
      ],
    ),
  );
}

class PermissionCard extends ConsumerWidget {
  const PermissionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) return const SizedBox.shrink();

    final status = ref.watch(smsPermissionProvider);
    final isPureManual = ref.watch(isPureManualModeProvider);
    final syncStatus = ref.watch(syncStatusProvider);

    if (isPureManual || status.isGranted) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.sms_rounded, color: Color(0xFF0F172A), size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Import Expenses from SMS',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '100% offline. Scans bank & UPI alerts on your phone.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => ref.read(isPureManualModeProvider.notifier).setManualMode(true),
                  child: const Text('Manual Only', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  icon: syncStatus.isSyncing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 16),
                  label: Text(
                    syncStatus.isSyncing ? 'Scanning...' : 'Allow & Scan SMS',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: syncStatus.isSyncing
                      ? null
                      : () => askAndRequestSmsPermission(context, ref),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
