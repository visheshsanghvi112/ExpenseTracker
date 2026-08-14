// lib/features/tools/sms_tester_dialog.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/category_model.dart';
import '../../core/providers/expense_providers.dart';
import '../../core/services/sms_parser_service.dart';

class SmsTesterDialog extends ConsumerStatefulWidget {
  const SmsTesterDialog({super.key});

  @override
  ConsumerState<SmsTesterDialog> createState() => _SmsTesterDialogState();
}

class _SmsTesterDialogState extends ConsumerState<SmsTesterDialog> {
  final TextEditingController _smsController = TextEditingController();
  final TextEditingController _senderController = TextEditingController(text: 'HDFCBK');

  ParsedSmsResult? _parsedResult;
  CategoryModel? _matchedCategory;

  @override
  void dispose() {
    _smsController.dispose();
    _senderController.dispose();
    super.dispose();
  }

  void _testSms() {
    final body = _smsController.text.trim();
    if (body.isEmpty) return;

    final parser = ref.read(smsParserProvider);
    final categories = ref.read(categoriesProvider);

    final sender = _senderController.text.trim().isEmpty ? null : _senderController.text.trim();
    final res = parser.parse(body, sender: sender);

    CategoryModel? cat;
    if (res.isFinancial && res.amount != null) {
      final catId = parser.matchCategory(body, res.merchant, categories);
      cat = categories.firstWhere(
        (c) => c.id == catId,
        orElse: () => const CategoryModel(name: 'Other', icon: '📦', color: '#9E9E9E'),
      );
    }

    setState(() {
      _parsedResult = res;
      _matchedCategory = cat;
    });
  }

  void _loadPreset(String text, String sender) {
    _smsController.text = text;
    _senderController.text = sender;
    _testSms();
  }

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF9E9E9E);
    final clean = hex.replaceAll('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.psychology_outlined, color: Color(0xFF1E1E1E), size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Live SMS Parser Tester',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E1E1E),
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20, color: Color(0xFF757575)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Paste any SMS or try sample presets to test the NLP-lite extraction logic.',
              style: TextStyle(fontSize: 12, color: Color(0xFF757575)),
            ),
            const SizedBox(height: 16),

            // Quick Preset Chips
            const Text('Sample Indian Bank SMS Presets:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF616161))),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _presetChip('Swiggy (HDFC)', 'Rs.340.00 debited from A/c **4321 at Swiggy on 12-Aug-26 via UPI.', 'HDFCBK'),
                  _presetChip('Amazon (SBI)', 'Rs 2499.00 debited from A/C X9876 at Amazon India on 10/08/26. SBI', 'SBIINB'),
                  _presetChip('Salary (ICICI)', 'INR 45000.00 credited to A/c XX1234 on 01-Aug-26 towards July Salary.', 'ICICIB'),
                  _presetChip('Uber (GPay)', 'Paid Rs.210 to Uber Rides using UPI. Ref: 9812739.', 'GPAY'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Sender Input
            TextField(
              controller: _senderController,
              decoration: InputDecoration(
                labelText: 'Sender ID (e.g. HDFCBK, SBIINB, GPAY)',
                labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF757575)),
                filled: true,
                fillColor: const Color(0xFFF9F9FB),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // SMS Body Input
            TextField(
              controller: _smsController,
              maxLines: 3,
              onChanged: (_) => _testSms(),
              decoration: InputDecoration(
                hintText: 'Paste SMS body here...',
                hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9E9E9E)),
                filled: true,
                fillColor: const Color(0xFFF9F9FB),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Parse SMS'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E1E1E),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: _testSms,
              ),
            ),

            // Results Display Card
            if (_parsedResult != null) ...[
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _parsedResult!.isFinancial ? const Color(0xFFF4FBF7) : const Color(0xFFFFF5F5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _parsedResult!.isFinancial ? const Color(0xFFA5D6A7) : const Color(0xFFEF9A9A),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _parsedResult!.isFinancial ? Icons.check_circle_outline : Icons.cancel_outlined,
                          color: _parsedResult!.isFinancial ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _parsedResult!.isFinancial ? 'Financial SMS Detected' : 'Non-Financial SMS',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _parsedResult!.isFinancial ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          ),
                        ),
                      ],
                    ),
                    if (_parsedResult!.isFinancial) ...[
                      const Divider(height: 20),
                      _resultRow('Extracted Amount', '₹${_parsedResult!.amount?.toStringAsFixed(2) ?? "N/A"}'),
                      _resultRow('Transaction Type', _parsedResult!.type?.toUpperCase() ?? 'DEBIT'),
                      _resultRow('Extracted Merchant', _parsedResult!.merchant ?? 'Not explicitly named'),
                      _resultRow('Account Last 4', _parsedResult!.accountLast4 != null ? '••${_parsedResult!.accountLast4}' : 'N/A'),
                      if (_matchedCategory != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Auto Category', style: TextStyle(fontSize: 12, color: Color(0xFF757575))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _parseColor(_matchedCategory!.color).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Text(_matchedCategory!.icon, style: const TextStyle(fontSize: 14)),
                                    const SizedBox(width: 4),
                                    Text(
                                      _matchedCategory!.name,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _parseColor(_matchedCategory!.color),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _presetChip(String label, String text, String sender) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: false,
        onSelected: (_) => _loadPreset(text, sender),
        backgroundColor: const Color(0xFFF5F5F7),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  Widget _resultRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF757575))),
          Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E1E1E))),
        ],
      ),
    );
  }
}
