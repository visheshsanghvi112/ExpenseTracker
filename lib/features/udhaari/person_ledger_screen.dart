// lib/features/udhaari/person_ledger_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/udhaari_model.dart';
import '../../core/providers/expense_providers.dart';

enum StatementPeriod {
  allTime,
  thisMonth,
  lastMonth,
  last90Days,
  custom,
}

class PersonLedgerScreen extends ConsumerStatefulWidget {
  final String personName;

  const PersonLedgerScreen({
    super.key,
    required this.personName,
  });

  @override
  ConsumerState<PersonLedgerScreen> createState() => _PersonLedgerScreenState();
}

class _PersonLedgerScreenState extends ConsumerState<PersonLedgerScreen> {
  late String _currentPersonName;
  StatementPeriod _selectedPeriod = StatementPeriod.allTime;
  DateTimeRange? _customDateRange;

  static final NumberFormat _currencyFmt = NumberFormat('#,##,###');
  static final DateFormat _shortDateFmt = DateFormat('dd MMM');
  static final DateFormat _fullDateFmt = DateFormat('dd MMM yyyy');
  static final DateFormat _entryDateTimeFmt = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  void initState() {
    super.initState();
    _currentPersonName = widget.personName;
  }

  Color _getAvatarColor(String name) {
    const colors = [
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
      Color(0xFF059669),
      Color(0xFFD97706),
      Color(0xFFDC2626),
      Color(0xFF0891B2),
      Color(0xFF4F46E5),
    ];
    final hash = name.codeUnits.fold(0, (prev, elem) => prev + elem);
    return colors[hash % colors.length];
  }

  String _formatAmount(double value) {
    if (value % 1 == 0) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
  }

  List<UdhaariModel> _filterEntries(List<UdhaariModel> entries) {
    final now = DateTime.now();
    return entries.where((e) {
      if (_selectedPeriod == StatementPeriod.thisMonth) {
        return e.date.year == now.year && e.date.month == now.month;
      } else if (_selectedPeriod == StatementPeriod.lastMonth) {
        final lastMonth = DateTime(now.year, now.month - 1, 1);
        return e.date.year == lastMonth.year && e.date.month == lastMonth.month;
      } else if (_selectedPeriod == StatementPeriod.last90Days) {
        final ninetyDaysAgo = now.subtract(const Duration(days: 90));
        return e.date.isAfter(ninetyDaysAgo);
      } else if (_selectedPeriod == StatementPeriod.custom && _customDateRange != null) {
        return e.date.isAfter(_customDateRange!.start.subtract(const Duration(seconds: 1))) &&
            e.date.isBefore(_customDateRange!.end.add(const Duration(days: 1)));
      }
      return true;
    }).toList();
  }

  void _showEntrySheet(
    BuildContext context, {
    required String initialType,
    String? existingPhone,
    UdhaariModel? existingEntry,
    double? prefillAmount,
    String? prefillNote,
  }) {
    final isEditing = existingEntry != null;
    String type = existingEntry?.type ?? initialType;
    final amountCtrl = TextEditingController(
      text: existingEntry != null
          ? _formatAmount(existingEntry.amount)
          : (prefillAmount != null ? _formatAmount(prefillAmount) : ''),
    );
    final noteCtrl = TextEditingController(
      text: existingEntry?.note ?? prefillNote ?? '',
    );
    DateTime date = existingEntry?.date ?? DateTime.now();
    DateTime? dueDate = existingEntry?.dueDate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final isGave = type == UdhaariType.given;

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              top: 20,
              left: 20,
              right: 20,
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
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isGave ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isGave ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditing
                                  ? 'Edit Entry'
                                  : (isGave ? 'You Gave (Maine Diye)' : 'You Got (Mujhe Mile)'),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                              ),
                            ),
                            Text(
                              'Khata for $_currentPersonName',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      if (isEditing && existingEntry.id != null)
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
                          tooltip: 'Delete Entry',
                          onPressed: () async {
                            await ref.read(udhaariProvider.notifier).deleteUdhaari(existingEntry.id!);
                            if (context.mounted) Navigator.pop(context);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (isEditing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheetState(() => type = UdhaariType.given),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isGave ? const Color(0xFFFEE2E2) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isGave ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'YOU GAVE',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isGave ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheetState(() => type = UdhaariType.taken),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !isGave ? const Color(0xFFDCFCE7) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: !isGave ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'YOU GOT',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: !isGave ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Amount input
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    autofocus: !isEditing && prefillAmount == null,
                    onChanged: (_) => setSheetState(() {}),
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                    ),
                    decoration: InputDecoration(
                      prefixText: '₹ ',
                      prefixStyle: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                      ),
                      hintText: '0.00',
                      hintStyle: const TextStyle(color: Color(0xFFCBD5E1)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Description Note
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: 'Note / Reason (optional)',
                      hintText: 'e.g. Lunch split, Cab fare, Cash loan',
                      prefixIcon: const Icon(Icons.note_alt_outlined, size: 20, color: Color(0xFF64748B)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Date & Due Date Row
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(const Duration(days: 1)),
                            );
                            if (picked != null) {
                              setSheetState(() => date = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF64748B)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Txn Date', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                                      Text(
                                        _fullDateFmt.format(date),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dueDate ?? DateTime.now().add(const Duration(days: 7)),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setSheetState(() => dueDate = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: dueDate != null ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: dueDate != null ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.alarm_rounded,
                                  size: 16,
                                  color: dueDate != null ? const Color(0xFFD97706) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Due Date', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                                      Text(
                                        dueDate != null ? _shortDateFmt.format(dueDate!) : 'Set Reminder',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: dueDate != null ? const Color(0xFFB45309) : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (dueDate != null)
                                  GestureDetector(
                                    onTap: () => setSheetState(() => dueDate = null),
                                    child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFB45309)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () async {
                        final val = double.tryParse(amountCtrl.text.trim());
                        if (val == null || val <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter a valid amount')),
                          );
                          return;
                        }

                        final note = noteCtrl.text.trim().isNotEmpty ? noteCtrl.text.trim() : null;
                        if (isEditing) {
                          final updated = UdhaariModel(
                            id: existingEntry.id,
                            contactId: existingEntry.contactId,
                            personName: existingEntry.personName,
                            phoneNumber: existingEntry.phoneNumber,
                            sourceTransactionId: existingEntry.sourceTransactionId,
                            amount: val,
                            type: type,
                            date: date,
                            dueDate: dueDate,
                            note: note,
                            createdAt: existingEntry.createdAt,
                          );
                          try {
                            await ref.read(udhaariProvider.notifier).updateUdhaari(updated);
                          } on ArgumentError catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.message?.toString() ?? 'Amount exceeds linked split expense.')),
                              );
                            }
                            return;
                          }
                        } else {
                          await ref.read(udhaariProvider.notifier).addUdhaari(
                            personName: _currentPersonName,
                            phoneNumber: existingPhone,
                            amount: val,
                            type: type,
                            date: date,
                            dueDate: dueDate,
                            note: note,
                          );
                        }

                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Text(
                        isEditing
                            ? 'Update Entry (₹${amountCtrl.text.trim()})'
                            : (amountCtrl.text.trim().isNotEmpty
                                ? '${isGave ? "Save Gave" : "Save Got"} (₹${amountCtrl.text.trim()})'
                                : (isGave ? 'Save Gave Entry' : 'Save Got Entry')),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEditContactDialog(BuildContext context, PersonLedgerSummary summary) {
    final nameCtrl = TextEditingController(text: _currentPersonName);
    final phoneCtrl = TextEditingController(text: summary.phoneNumber ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Contact', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Contact Name',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Phone Number (optional)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final newName = nameCtrl.text.trim();
              if (newName.isEmpty) return;
              await ref.read(udhaariProvider.notifier).updatePersonContact(
                _currentPersonName,
                newName,
                phoneCtrl.text.trim(),
              );
              if (mounted) {
                setState(() => _currentPersonName = newName);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showReminderDialog(BuildContext context, PersonLedgerSummary summary) {
    final net = summary.netBalance;
    final isOwed = net > 0;
    final formattedAmt = '₹${_currencyFmt.format(net.abs().round())}';
    final dateStr = _fullDateFmt.format(DateTime.now());

    final message = isOwed
        ? 'Hi ${summary.personName}, this is a friendly reminder that your pending balance with me is $formattedAmt as of $dateStr. Please clear it via UPI at your convenience. Thanks!'
        : 'Hi ${summary.personName}, I have a pending balance of $formattedAmt to pay you as of $dateStr. Let me know your UPI ID so I can settle it. Thanks!';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.share_rounded, color: Color(0xFF16A34A), size: 20),
            ),
            const SizedBox(width: 10),
            const Text('Payment Reminder', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isOwed
                  ? 'Copy & send this reminder to ${summary.personName} for $formattedAmt:'
                  : 'Copy this message to settle $formattedAmt with ${summary.personName}:',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SelectableText(
                message,
                style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), height: 1.45),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Message', style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: message));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Reminder copied to clipboard!')),
              );
              Navigator.pop(ctx);
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showStatementDialog(BuildContext context, PersonLedgerSummary summary, List<UdhaariModel> filteredEntries) {
    double totalGave = 0.0;
    double totalGot = 0.0;
    for (final e in filteredEntries) {
      if (e.isGiven) {
        totalGave += e.amount;
      } else {
        totalGot += e.amount;
      }
    }
    final net = totalGave - totalGot;

    final buffer = StringBuffer();
    buffer.writeln('========================================');
    buffer.writeln('SPENDTRACE KHATA STATEMENT');
    buffer.writeln('Contact: ${summary.personName}');
    if (summary.phoneNumber != null) buffer.writeln('Phone: ${summary.phoneNumber}');
    buffer.writeln('Generated on: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}');
    buffer.writeln('----------------------------------------');
    buffer.writeln('Total Gave: ₹${_currencyFmt.format(totalGave.round())}');
    buffer.writeln('Total Got:  ₹${_currencyFmt.format(totalGot.round())}');
    buffer.writeln('Net Balance: ${net >= 0 ? "You will get ₹" : "You will give ₹"}${_currencyFmt.format(net.abs().round())}');
    buffer.writeln('========================================\n');
    buffer.writeln('TRANSACTION HISTORY:');

    double runningBal = 0.0;
    for (final e in filteredEntries) {
      if (e.isGiven) {
        runningBal += e.amount;
      } else {
        runningBal -= e.amount;
      }

      final dateStr = DateFormat('dd-MM-yyyy').format(e.date);
      final typeStr = e.isGiven ? 'YOU GAVE' : 'YOU GOT';
      final noteStr = e.note != null && e.note!.isNotEmpty ? ' (${e.note})' : '';
      buffer.writeln('$dateStr | $typeStr: ₹${_formatAmount(e.amount)}$noteStr | Bal: ₹${_formatAmount(runningBal)}');
    }
    buffer.writeln('\n========================================');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF2563EB), size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Khata Statement',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SelectableText(
                buffer.toString(),
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace', height: 1.4),
              ),
            ),
          ),
        ),
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Statement'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: buffer.toString()));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Statement copied to clipboard!')),
              );
              Navigator.pop(ctx);
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ledgers = ref.watch(personLedgersProvider);
    final contacts = ref.watch(contactsProvider);
    final matchingContact = contacts
        .where((c) => c.name.trim().toLowerCase() == _currentPersonName.trim().toLowerCase())
        .firstOrNull;
    final summary = ledgers.firstWhere(
      (l) => l.personName.trim().toLowerCase() == _currentPersonName.trim().toLowerCase(),
      orElse: () => PersonLedgerSummary(
        contactId: matchingContact?.id,
        personName: _currentPersonName,
        phoneNumber: matchingContact?.phone,
        isPinned: matchingContact?.isPinned ?? false,
        totalGiven: 0.0,
        totalGot: 0.0,
        netBalance: 0.0,
        totalTransactions: 0,
        lastDate: DateTime.now(),
        isSettled: true,
        entries: [],
      ),
    );

    // Compute running balance chronologically across all entries before period filtering
    final Map<int?, double> runningBalancesByEntryId = {};
    double running = 0.0;
    for (final e in summary.entries) {
      running += e.isGiven ? e.amount : -e.amount;
      runningBalancesByEntryId[e.id] = running;
    }

    final filteredEntries = _filterEntries(summary.entries).reversed.toList();
    final net = summary.netBalance;
    final isGet = net > 0;
    final isSettled = net.abs() < 0.01;
    final avatarBg = _getAvatarColor(_currentPersonName);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: avatarBg,
              child: Text(
                _currentPersonName.isNotEmpty ? _currentPersonName[0].toUpperCase() : '?',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _currentPersonName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  if (summary.phoneNumber != null)
                    Text(
                      summary.phoneNumber!,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              summary.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              color: summary.isPinned ? const Color(0xFF4F46E5) : const Color(0xFF64748B),
              size: 20,
            ),
            tooltip: summary.isPinned ? 'Unpin from Quick-Bar' : 'Pin to Quick-Bar',
            onPressed: () {
              ref.read(contactsProvider.notifier).setPinnedByName(
                    summary.personName,
                    !summary.isPinned,
                    phone: summary.phoneNumber,
                  );
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined, color: Color(0xFF0F172A), size: 20),
            tooltip: 'Khata Statement',
            onPressed: () => _showStatementDialog(context, summary, _filterEntries(summary.entries)),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined, color: Color(0xFF16A34A), size: 20),
            tooltip: 'Payment Reminder',
            onPressed: () => _showReminderDialog(context, summary),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF64748B)),
            onSelected: (val) async {
              if (val == 'edit_contact') {
                _showEditContactDialog(context, summary);
              } else if (val == 'settle') {
                await ref.read(udhaariProvider.notifier).settlePersonBalance(
                  summary.personName,
                  summary.netBalance,
                  phoneNumber: summary.phoneNumber,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Khata with ${summary.personName} settled!')),
                  );
                }
              } else if (val == 'delete') {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete Khata Ledger?'),
                    content: Text('Are you sure you want to delete all transaction history with ${summary.personName}?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete All'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await ref.read(udhaariProvider.notifier).deletePerson(summary.personName);
                  if (context.mounted) Navigator.pop(context);
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit_contact',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, color: Color(0xFF0F172A), size: 18),
                    SizedBox(width: 10),
                    Text('Edit Contact Info'),
                  ],
                ),
              ),
              if (!isSettled)
                const PopupMenuItem(
                  value: 'settle',
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline, color: Color(0xFF16A34A), size: 18),
                      SizedBox(width: 10),
                      Text('Settle Full Balance'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
                    SizedBox(width: 10),
                    Text('Delete Person Khata', style: TextStyle(color: Color(0xFFDC2626))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Net Outstanding Banner Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isSettled
                    ? [const Color(0xFF334155), const Color(0xFF1E293B)]
                    : isGet
                        ? [const Color(0xFF15803D), const Color(0xFF166534)]
                        : [const Color(0xFFB91C1C), const Color(0xFF991B1B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: (isSettled ? Colors.black : isGet ? const Color(0xFF16A34A) : const Color(0xFFDC2626))
                      .withValues(alpha: 0.2),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSettled
                          ? 'ALL DUES SETTLED'
                          : isGet
                              ? 'YOU WILL RECEIVE'
                              : 'YOU HAVE TO PAY',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white70,
                        letterSpacing: 1.0,
                      ),
                    ),
                    if (!isSettled && summary.nextDueDate != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.alarm_rounded, size: 12, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              'Due: ${_shortDateFmt.format(summary.nextDueDate!)}',
                              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '₹${_currencyFmt.format(net.abs().round())}',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const Spacer(),
                    if (!isSettled) ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          // Opens pre-filled settlement entry (allows full or partial payment!)
                          _showEntrySheet(
                            context,
                            initialType: isGet ? UdhaariType.taken : UdhaariType.given,
                            existingPhone: summary.phoneNumber,
                            prefillAmount: net.abs(),
                            prefillNote: 'Settlement Payment',
                          );
                        },
                        child: const Text('Settle', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: isGet ? const Color(0xFF166534) : const Color(0xFF991B1B),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.notifications_active_rounded, size: 14),
                        label: const Text('Remind', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                        onPressed: () => _showReminderDialog(context, summary),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white24, height: 1),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Gave: ₹${_currencyFmt.format(summary.totalGiven.round())}',
                      style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Got: ₹${_currencyFmt.format(summary.totalGot.round())}',
                      style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${summary.totalTransactions} entries',
                      style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Statement Date Range Filter Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _periodChip('All Time', StatementPeriod.allTime),
                  const SizedBox(width: 8),
                  _periodChip('This Month', StatementPeriod.thisMonth),
                  const SizedBox(width: 8),
                  _periodChip('Last Month', StatementPeriod.lastMonth),
                  const SizedBox(width: 8),
                  _periodChip('Last 90 Days', StatementPeriod.last90Days),
                  const SizedBox(width: 8),
                  _customRangeChip(context),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Passbook Column Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            color: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ENTRIES (TAP TO EDIT)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
                Row(
                  children: [
                    Text('GAVE (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                    SizedBox(width: 32),
                    Text('GOT (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                  ],
                ),
              ],
            ),
          ),

          // Timeline of Entries (newest first, with chronological running balance)
          Expanded(
            child: filteredEntries.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.menu_book_rounded, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'No entries for this period',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Use the buttons below to log money given or received.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    itemCount: filteredEntries.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    itemBuilder: (context, index) {
                      final item = filteredEntries[index];
                      final isGave = item.isGiven;
                      final rowBal = runningBalancesByEntryId[item.id] ?? 0.0;

                      return Dismissible(
                        key: ValueKey(item.id ?? '${item.date.millisecondsSinceEpoch}_$index'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          color: const Color(0xFFEF4444),
                          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                        ),
                        onDismissed: (_) {
                          if (item.id != null) {
                            ref.read(udhaariProvider.notifier).deleteUdhaari(item.id!);
                          }
                        },
                        child: InkWell(
                          onTap: () => _showEntrySheet(
                            context,
                            initialType: item.type,
                            existingPhone: summary.phoneNumber,
                            existingEntry: item,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _entryDateTimeFmt.format(item.date),
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        (item.note != null && item.note!.trim().isNotEmpty)
                                            ? item.note!
                                            : (isGave ? 'Money Lent / Paid' : 'Money Received / Returned'),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          Text(
                                            rowBal.abs() < 0.01
                                                ? 'Bal: Settled'
                                                : 'Bal: ₹${_currencyFmt.format(rowBal.abs().round())} ${rowBal > 0 ? "(Get)" : "(Give)"}',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                          if (item.dueDate != null) ...[
                                            const Text(' • ', style: TextStyle(color: Color(0xFFCBD5E1))),
                                            const Icon(Icons.alarm_rounded, size: 11, color: Color(0xFFD97706)),
                                            const SizedBox(width: 2),
                                            Text(
                                              'Due ${_shortDateFmt.format(item.dueDate!)}',
                                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFB45309)),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 76,
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: isGave
                                            ? Text(
                                                '₹${_currencyFmt.format(item.amount.round())}',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w900,
                                                  color: Color(0xFFDC2626),
                                                ),
                                              )
                                            : const Text('-', style: TextStyle(color: Color(0xFFCBD5E1))),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    SizedBox(
                                      width: 76,
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: !isGave
                                            ? Text(
                                                '₹${_currencyFmt.format(item.amount.round())}',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w900,
                                                  color: Color(0xFF16A34A),
                                                ),
                                              )
                                            : const Text('-', style: TextStyle(color: Color(0xFFCBD5E1))),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Khatabook Signature Dual Action Bottom Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                      label: const Text(
                        'YOU GAVE ₹',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      onPressed: () => _showEntrySheet(
                        context,
                        initialType: UdhaariType.given,
                        existingPhone: summary.phoneNumber,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: const Icon(Icons.arrow_downward_rounded, size: 20),
                      label: const Text(
                        'YOU GOT ₹',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      onPressed: () => _showEntrySheet(
                        context,
                        initialType: UdhaariType.taken,
                        existingPhone: summary.phoneNumber,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _periodChip(String label, StatementPeriod period) {
    final isSelected = _selectedPeriod == period;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedPeriod = period),
      selectedColor: const Color(0xFF0F172A),
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: isSelected ? Colors.white : const Color(0xFF475569),
      ),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isSelected ? Colors.transparent : const Color(0xFFE2E8F0)),
      ),
    );
  }

  Widget _customRangeChip(BuildContext context) {
    final isSelected = _selectedPeriod == StatementPeriod.custom;
    return ActionChip(
      avatar: Icon(Icons.date_range_rounded, size: 14, color: isSelected ? Colors.white : const Color(0xFF475569)),
      label: Text(
        _customDateRange != null
            ? '${_shortDateFmt.format(_customDateRange!.start)} - ${_shortDateFmt.format(_customDateRange!.end)}'
            : 'Custom Range',
      ),
      onPressed: () async {
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          initialDateRange: _customDateRange ?? DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 30)),
            end: DateTime.now(),
          ),
        );
        if (picked != null) {
          setState(() {
            _customDateRange = picked;
            _selectedPeriod = StatementPeriod.custom;
          });
        }
      },
      backgroundColor: isSelected ? const Color(0xFF0F172A) : Colors.white,
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: isSelected ? Colors.white : const Color(0xFF475569),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isSelected ? Colors.transparent : const Color(0xFFE2E8F0)),
      ),
    );
  }
}
