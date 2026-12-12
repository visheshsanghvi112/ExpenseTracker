// lib/features/udhaari/udhaari_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/contact_model.dart';
import '../../core/models/udhaari_model.dart';
import '../../core/providers/expense_providers.dart';
import 'person_ledger_screen.dart';

class UdhaariScreen extends ConsumerStatefulWidget {
  const UdhaariScreen({super.key});

  @override
  ConsumerState<UdhaariScreen> createState() => _UdhaariScreenState();
}

class _UdhaariScreenState extends ConsumerState<UdhaariScreen> {
  String _filter = 'all'; // 'all', 'get', 'give', 'overdue', 'settled'
  final TextEditingController _searchController = TextEditingController();

  static final NumberFormat _currencyFmt = NumberFormat('#,##,###');
  static final DateFormat _shortDateFmt = DateFormat('dd MMM');
  static final DateFormat _fullDateFmt = DateFormat('dd MMM yyyy');

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  bool _isOverdue(PersonLedgerSummary s, DateTime todayStart) {
    return !s.isSettled && s.nextDueDate != null && s.nextDueDate!.isBefore(todayStart);
  }

  void _showPinnedQuickActionSheet(
    BuildContext context,
    ContactModel contact,
    PersonLedgerSummary? ledger,
  ) {
    final formKey = GlobalKey<FormState>();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String type = UdhaariType.given;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final isGave = type == UdhaariType.given;
          final net = ledger?.netBalance ?? 0.0;
          final isSettled = ledger?.isSettled ?? true;

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              top: 16,
              left: 20,
              right: 20,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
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
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: _getAvatarColor(contact.name),
                          child: Text(
                            contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                contact.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                isSettled
                                    ? 'Settled ✓'
                                    : (net > 0
                                        ? "You'll get ₹${_currencyFmt.format(net.abs().round())}"
                                        : "You'll give ₹${_currencyFmt.format(net.abs().round())}"),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isSettled
                                      ? const Color(0xFF64748B)
                                      : (net > 0 ? const Color(0xFF16A34A) : const Color(0xFFDC2626)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.push_pin_rounded, color: Color(0xFF4F46E5), size: 20),
                          tooltip: 'Unpin',
                          onPressed: () async {
                            await ref.read(contactsProvider.notifier).togglePin(contact);
                            if (context.mounted) Navigator.pop(ctx);
                          },
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              this.context,
                              MaterialPageRoute(
                                builder: (_) => PersonLedgerScreen(personName: contact.name),
                              ),
                            );
                          },
                          child: const Text('Ledger →', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheetState(() => type = UdhaariType.given),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: isGave ? const Color(0xFFFEE2E2) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isGave ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0),
                                  width: isGave ? 2 : 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'YOU GAVE ₹',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isGave ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheetState(() => type = UdhaariType.taken),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: !isGave ? const Color(0xFFDCFCE7) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: !isGave ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                                  width: !isGave ? 2 : 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'YOU GOT ₹',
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
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountCtrl,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        prefixText: '₹ ',
                        labelText: 'Amount *',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) return 'Enter a valid amount';
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: noteCtrl,
                      decoration: InputDecoration(
                        labelText: 'Note (optional)',
                        hintText: 'e.g. Lunch, Petrol, Rent',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final val = double.parse(amountCtrl.text.trim());
                          await ref.read(udhaariProvider.notifier).addUdhaari(
                                personName: contact.name,
                                phoneNumber: contact.phone,
                                amount: val,
                                type: type,
                                date: DateTime.now(),
                                note: noteCtrl.text.trim().isNotEmpty ? noteCtrl.text.trim() : null,
                              );
                          if (context.mounted) Navigator.pop(ctx);
                        },
                        child: Text(
                          isGave ? 'Save Gave Entry' : 'Save Got Entry',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAddCustomerSheet(BuildContext context, List<PersonLedgerSummary> existingLedgers) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String type = UdhaariType.given;
    DateTime date = DateTime.now();
    DateTime? dueDate;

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
              child: Form(
                key: formKey,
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
                    const Text(
                      'Add Khata Entry',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Log money given to or received from a person',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    if (existingLedgers.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: existingLedgers.take(8).length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (_, idx) {
                            final person = existingLedgers[idx];
                            final selected = nameCtrl.text.trim().toLowerCase() ==
                                person.personName.trim().toLowerCase();
                            return ActionChip(
                              label: Text(
                                person.personName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : const Color(0xFF334155),
                                ),
                              ),
                              backgroundColor: selected ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              onPressed: () {
                                setSheetState(() {
                                  nameCtrl.text = person.personName;
                                  if ((person.phoneNumber ?? '').isNotEmpty) {
                                    phoneCtrl.text = person.phoneNumber!;
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // Person Name
                    TextFormField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Person / Contact Name *',
                        hintText: 'e.g. Rahul, Sharmaji Store',
                        prefixIcon: const Icon(Icons.person_outline_rounded, size: 20, color: Color(0xFF64748B)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a name' : null,
                    ),
                    const SizedBox(height: 12),

                    // Phone number
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Phone Number (optional)',
                        hintText: 'e.g. 9876543210',
                        prefixIcon: const Icon(Icons.phone_outlined, size: 20, color: Color(0xFF64748B)),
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

                    // Transaction Type Selector (Gave vs Got)
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setSheetState(() => type = UdhaariType.given),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: isGave ? const Color(0xFFFEE2E2) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isGave ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0),
                                  width: isGave ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.arrow_upward_rounded, size: 18, color: isGave ? const Color(0xFFDC2626) : const Color(0xFF64748B)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'YOU GAVE ₹\n(Maine Diye)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: isGave ? const Color(0xFFDC2626) : const Color(0xFF64748B),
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
                            onTap: () => setSheetState(() => type = UdhaariType.taken),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: !isGave ? const Color(0xFFDCFCE7) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: !isGave ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                                  width: !isGave ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.arrow_downward_rounded, size: 18, color: !isGave ? const Color(0xFF16A34A) : const Color(0xFF64748B)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'YOU GOT ₹\n(Mujhe Mile)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: !isGave ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Amount Field
                    TextFormField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setSheetState(() {}),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Amount *',
                        prefixText: '₹ ',
                        prefixStyle: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: isGave ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val <= 0) return 'Enter a valid amount';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Note
                    TextFormField(
                      controller: noteCtrl,
                      decoration: InputDecoration(
                        labelText: 'Note / Reason',
                        hintText: 'e.g. Dinner share, Rent, Cash advance',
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
                              if (picked != null) setSheetState(() => date = picked);
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF64748B)),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Date', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                                      Text(
                                        _shortDateFmt.format(date),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                      ),
                                    ],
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
                              if (picked != null) setSheetState(() => dueDate = picked);
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                                          dueDate != null ? _shortDateFmt.format(dueDate!) : 'Set Due',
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

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () async {
                          if (formKey.currentState!.validate()) {
                            final val = double.parse(amountCtrl.text.trim());
                            await ref.read(udhaariProvider.notifier).addUdhaari(
                              personName: nameCtrl.text.trim(),
                              phoneNumber: phoneCtrl.text.trim().isNotEmpty ? phoneCtrl.text.trim() : null,
                              amount: val,
                              type: type,
                              date: date,
                              dueDate: dueDate,
                              note: noteCtrl.text.trim().isNotEmpty ? noteCtrl.text.trim() : null,
                            );
                            if (context.mounted) Navigator.pop(context);
                          }
                        },
                        child: Text(
                          amountCtrl.text.trim().isNotEmpty
                              ? 'Save Khata Entry (₹${amountCtrl.text.trim()})'
                              : 'Save Khata Entry',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showReminderDialog(BuildContext context, PersonLedgerSummary summary) {
    final net = summary.netBalance;
    final formattedAmt = '₹${_currencyFmt.format(net.abs().round())}';
    final dateStr = _fullDateFmt.format(DateTime.now());

    final message = net > 0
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
              'Copy & send this reminder to ${summary.personName} for $formattedAmt:',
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

  @override
  Widget build(BuildContext context) {
    final ledgers = ref.watch(personLedgersProvider);
    final contacts = ref.watch(contactsProvider);
    final pinnedContacts = contacts.where((c) => c.isPinned).toList();
    final ledgerByLowerName = <String, PersonLedgerSummary>{
      for (final l in ledgers) l.personName.trim().toLowerCase(): l,
    };
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    double totalYouGet = 0.0;
    double totalYouGive = 0.0;
    int getCount = 0;
    int giveCount = 0;
    int overdueCount = 0;
    int settledCount = 0;

    for (final l in ledgers) {
      if (l.netBalance > 0.01) {
        totalYouGet += l.netBalance;
        getCount++;
      } else if (l.netBalance < -0.01) {
        totalYouGive += l.netBalance.abs();
        giveCount++;
      }
      if (l.isSettled) settledCount++;
      if (_isOverdue(l, todayStart)) overdueCount++;
    }
    final netTotal = totalYouGet - totalYouGive;

    final query = _searchController.text.trim().toLowerCase();
    final filtered = ledgers.where((l) {
      if (query.isNotEmpty) {
        final matchesName = l.personName.toLowerCase().contains(query);
        final matchesPhone = (l.phoneNumber ?? '').contains(query);
        if (!matchesName && !matchesPhone) return false;
      }

      if (_filter == 'get') return l.netBalance > 0.01;
      if (_filter == 'give') return l.netBalance < -0.01;
      if (_filter == 'overdue') return _isOverdue(l, todayStart);
      if (_filter == 'settled') return l.isSettled;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Khata Book',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 18),
            ),
            tooltip: 'Add Khata Entry',
            onPressed: () => _showAddCustomerSheet(context, ledgers),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
            // Top Summary Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.15),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.arrow_downward_rounded, size: 14, color: Color(0xFF34D399)),
                                SizedBox(width: 4),
                                Text(
                                  "YOU'LL GET",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF94A3B8),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '₹${_currencyFmt.format(totalYouGet.round())}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF34D399),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 44, color: Colors.white12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.arrow_upward_rounded, size: 14, color: Color(0xFFF87171)),
                                  SizedBox(width: 4),
                                  Text(
                                    "YOU'LL GIVE",
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF94A3B8),
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '₹${_currencyFmt.format(totalYouGive.round())}',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFF87171),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Net: ${netTotal >= 0 ? "+" : "-"}₹${_currencyFmt.format(netTotal.abs().round())}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: netTotal >= 0 ? const Color(0xFF34D399) : const Color(0xFFF87171),
                        ),
                      ),
                      Text(
                        overdueCount > 0
                            ? '$overdueCount overdue • ${ledgers.length} contacts'
                            : '${ledgers.length} contacts',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: overdueCount > 0 ? FontWeight.w700 : FontWeight.w500,
                          color: overdueCount > 0 ? const Color(0xFFFBBF24) : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Pinned Brothers Quick-Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'PINNED BROTHERS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  pinnedContacts.isEmpty ? 'Tap 📌 on a contact to pin' : 'Tap to log in 2 taps',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (pinnedContacts.isNotEmpty)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: pinnedContacts.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final contact = pinnedContacts[index];
                    final summary = ledgerByLowerName[contact.name.trim().toLowerCase()];
                    final net = summary?.netBalance ?? 0.0;
                    final isSettled = summary?.isSettled ?? true;
                    final isGet = net > 0;

                    return Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showPinnedQuickActionSheet(context, contact, summary),
                        onLongPress: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PersonLedgerScreen(personName: contact.name),
                            ),
                          );
                        },
                        child: Container(
                          width: 134,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: _getAvatarColor(contact.name),
                                child: Text(
                                  contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      contact.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isSettled
                                            ? const Color(0xFFF1F5F9)
                                            : isGet
                                                ? const Color(0xFFDCFCE7)
                                                : const Color(0xFFFEE2E2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isSettled
                                            ? '₹0'
                                            : '${isGet ? "+" : "-"}₹${_currencyFmt.format(net.abs().round())}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: isSettled
                                              ? const Color(0xFF64748B)
                                              : isGet
                                                  ? const Color(0xFF16A34A)
                                                  : const Color(0xFFDC2626),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 14),

            // Search Bar
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search name or phone...',
                hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF64748B)),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Filter Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('All (${ledgers.length})', 'all'),
                  const SizedBox(width: 8),
                  _filterChip("You'll Get ($getCount)", 'get'),
                  const SizedBox(width: 8),
                  _filterChip("You'll Give ($giveCount)", 'give'),
                  if (overdueCount > 0) ...[
                    const SizedBox(width: 8),
                    _filterChip('Overdue ($overdueCount)', 'overdue'),
                  ],
                  const SizedBox(width: 8),
                  _filterChip('Settled ($settledCount)', 'settled'),
                ],
              ),
            ),
            const SizedBox(height: 16),
                ],
              ),
            ),
          ),

          // Customers / Khata List (O(viewport) lazy sliver rendering)
          if (filtered.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.handshake_outlined, size: 36, color: Color(0xFF94A3B8)),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No Khata Accounts Found',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Track money lent or borrowed with full running balances, partial settlements, and reminders.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add First Khata Entry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                        onPressed: () => _showAddCustomerSheet(context, ledgers),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final summary = filtered[index];
                  final net = summary.netBalance;
                  final isGet = net > 0;
                  final isSettled = summary.isSettled;
                  final overdue = _isOverdue(summary, todayStart);
                  final avatarBg = _getAvatarColor(summary.personName);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: overdue ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PersonLedgerScreen(personName: summary.personName),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: avatarBg,
                                child: Text(
                                  summary.personName.isNotEmpty ? summary.personName[0].toUpperCase() : '?',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            summary.personName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                        if (overdue) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEE2E2),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'OVERDUE',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFFDC2626),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Text(
                                          _shortDateFmt.format(summary.lastDate),
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                        ),
                                        const Text(' • ', style: TextStyle(color: Color(0xFFCBD5E1))),
                                        Text(
                                          '${summary.totalTransactions} ${summary.totalTransactions == 1 ? "entry" : "entries"}',
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                        ),
                                        if (!isSettled && summary.nextDueDate != null) ...[
                                          const Text(' • ', style: TextStyle(color: Color(0xFFCBD5E1))),
                                          Icon(
                                            Icons.alarm_rounded,
                                            size: 12,
                                            color: overdue ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            _shortDateFmt.format(summary.nextDueDate!),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: overdue ? const Color(0xFFDC2626) : const Color(0xFFB45309),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    isSettled
                                        ? '₹0'
                                        : '₹${_currencyFmt.format(net.abs().round())}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: isSettled
                                          ? const Color(0xFF64748B)
                                          : isGet
                                              ? const Color(0xFF16A34A)
                                              : const Color(0xFFDC2626),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isSettled
                                        ? 'Settled ✓'
                                        : isGet
                                            ? "YOU'LL GET ↓"
                                            : "YOU'LL GIVE ↑",
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: isSettled
                                          ? const Color(0xFF64748B)
                                          : isGet
                                              ? const Color(0xFF16A34A)
                                              : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: Icon(
                                  summary.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                  color: summary.isPinned ? const Color(0xFF4F46E5) : const Color(0xFF94A3B8),
                                  size: 18,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                tooltip: summary.isPinned ? 'Unpin' : 'Pin to Quick-Bar',
                                onPressed: () {
                                  ref.read(contactsProvider.notifier).setPinnedByName(
                                        summary.personName,
                                        !summary.isPinned,
                                        phone: summary.phoneNumber,
                                      );
                                },
                              ),
                              const SizedBox(width: 4),
                              if (isGet)
                                IconButton(
                                  icon: const Icon(Icons.notifications_active_outlined, color: Color(0xFF16A34A), size: 18),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  tooltip: 'Send Reminder',
                                  onPressed: () => _showReminderDialog(context, summary),
                                )
                              else
                                const Icon(Icons.chevron_right_rounded, color: Color(0xFFCBD5E1), size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
        label: const Text('Add Entry', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        onPressed: () => _showAddCustomerSheet(context, ledgers),
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final isSelected = _filter == value;
    return Material(
      color: isSelected ? const Color(0xFF0F172A) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        onTap: () => setState(() => _filter = value),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
