// lib/features/settings/ignored_senders_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/expense_providers.dart';

final ignoredSendersListProvider = StateNotifierProvider<IgnoredSendersNotifier, Set<String>>((ref) {
  return IgnoredSendersNotifier();
});

class IgnoredSendersNotifier extends StateNotifier<Set<String>> {
  IgnoredSendersNotifier() : super({});

  void toggleSender(String sender) {
    final lower = sender.toLowerCase().trim();
    if (state.contains(lower)) {
      state = {...state}..remove(lower);
    } else {
      state = {...state, lower};
    }
  }

  void addSender(String sender) {
    if (sender.trim().isNotEmpty) {
      state = {...state, sender.toLowerCase().trim()};
    }
  }
}

class IgnoredSendersScreen extends ConsumerStatefulWidget {
  const IgnoredSendersScreen({super.key});

  @override
  ConsumerState<IgnoredSendersScreen> createState() => _IgnoredSendersScreenState();
}

class _IgnoredSendersScreenState extends ConsumerState<IgnoredSendersScreen> {
  final TextEditingController _addController = TextEditingController();
  Set<String> _detectedSenders = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSenders();
  }

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  Future<void> _loadSenders() async {
    try {
      final smsService = ref.read(smsServiceProvider);
      final senders = await smsService.getAllSenders();
      setState(() {
        _detectedSenders = senders;
        _isLoading = false;
      });
    } catch (_) {
      setState(() {
        _detectedSenders = {'HDFCBK', 'SBIINB', 'ICICIB', 'GPAY', 'PAYTM', 'JIOOTP', 'PROMO'};
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ignoredSenders = ref.watch(ignoredSendersListProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Ignored SMS Senders',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E1E1E),
            fontFamily: 'Inter',
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Toggle senders you want to ignore during automatic SMS scanning (e.g. promotional or OTP senders).',
              style: TextStyle(fontSize: 12, color: Color(0xFF757575), height: 1.4),
            ),
            const SizedBox(height: 16),

            // Add Custom Ignored Sender
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _addController,
                    decoration: InputDecoration(
                      hintText: 'Add custom sender (e.g. PROMO)',
                      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF9E9E9E)),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFEEEEEE)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final text = _addController.text.trim();
                    if (text.isNotEmpty) {
                      ref.read(ignoredSendersListProvider.notifier).addSender(text);
                      _addController.clear();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E1E1E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  child: const Text('Add'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Text(
              'Detected Inbox Senders',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E1E1E)),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E1E1E)))
                  : ListView(
                      children: [
                        ..._detectedSenders.map((sender) {
                          final isIgnored = ignoredSenders.contains(sender.toLowerCase().trim());
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: Color(0xFFEEEEEE)),
                              ),
                              child: SwitchListTile(
                                activeThumbColor: const Color(0xFFE53935),
                                title: Text(
                                  sender,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1E1E1E)),
                                ),
                                subtitle: Text(
                                  isIgnored ? 'Ignored (SMS skipped during sync)' : 'Active (Scanned for transactions)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isIgnored ? const Color(0xFFE53935) : const Color(0xFF2E7D32),
                                  ),
                                ),
                                value: isIgnored,
                                onChanged: (_) {
                                  ref.read(ignoredSendersListProvider.notifier).toggleSender(sender);
                                },
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
