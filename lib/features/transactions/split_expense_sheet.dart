// lib/features/transactions/split_expense_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/db/transaction_dao.dart';
import '../../core/models/category_model.dart';
import '../../core/models/contact_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/models/udhaari_model.dart';
import '../../core/providers/expense_providers.dart';

class SplitMath {
  SplitMath._();

  /// Divides [totalPaise] across [count] participants, distributing remainder
  /// paise (+1 to the first `totalPaise % count` entries) so the sum always
  /// equals [totalPaise].
  static List<int> splitEquallyPaise(int totalPaise, int count) {
    if (count <= 0) {
      throw ArgumentError.value(count, 'count', 'Must be at least 1');
    }
    if (totalPaise < 0) {
      throw ArgumentError.value(totalPaise, 'totalPaise', 'Cannot be negative');
    }
    final base = totalPaise ~/ count;
    final remainder = totalPaise % count;
    return List<int>.generate(
      count,
      (index) => base + (index < remainder ? 1 : 0),
    );
  }

  /// Validates custom participant split amounts against [totalPaise] and
  /// returns the payer's remaining share (`mySharePaise`).
  static int validateCustomSplits({
    required int totalPaise,
    required List<int> participantSplitsPaise,
  }) {
    if (totalPaise < 0) {
      throw ArgumentError.value(totalPaise, 'totalPaise', 'Cannot be negative');
    }
    int sum = 0;
    for (final s in participantSplitsPaise) {
      if (s < 0) {
        throw ArgumentError.value(s, 'participantSplitsPaise', 'Split cannot be negative');
      }
      sum += s;
    }
    if (sum > totalPaise) {
      throw ArgumentError(
        'Participant splits ($sum paise) exceed transaction total ($totalPaise paise)',
      );
    }
    return totalPaise - sum;
  }
}

class SplitExpenseSheet extends ConsumerStatefulWidget {
  final TransactionModel transaction;
  final CategoryModel? category;

  const SplitExpenseSheet({
    super.key,
    required this.transaction,
    this.category,
  });

  @override
  ConsumerState<SplitExpenseSheet> createState() => _SplitExpenseSheetState();
}

class _SplitExpenseSheetState extends ConsumerState<SplitExpenseSheet> {
  static final NumberFormat _fmt = NumberFormat('#,##,##0.##');

  bool _isCustomMode = false;
  bool _includeMe = true;
  bool _isLoadingExisting = true;
  bool _isSaving = false;
  bool _showAddPerson = false;

  final Set<int> _selectedContactIds = <int>{};
  final Map<int, TextEditingController> _customControllers = <int, TextEditingController>{};
  final TextEditingController _newPersonNameCtrl = TextEditingController();
  final TextEditingController _newPersonPhoneCtrl = TextEditingController();
  bool _pinNewPerson = true;

  List<UdhaariModel> _existingSplits = const [];

  @override
  void initState() {
    super.initState();
    _loadExistingSplits();
  }

  @override
  void dispose() {
    for (final ctrl in _customControllers.values) {
      ctrl.dispose();
    }
    _newPersonNameCtrl.dispose();
    _newPersonPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadExistingSplits() async {
    final txId = widget.transaction.id;
    if (txId == null) {
      if (mounted) setState(() => _isLoadingExisting = false);
      return;
    }

    final existing = await ref.read(udhaariDaoProvider).getBySourceTransactionId(txId);
    if (!mounted) return;

    if (existing.isNotEmpty) {
      final myShare = widget.transaction.mySharePaise ?? 0;
      _includeMe = myShare > 0;
      for (final row in existing) {
        final cId = row.contactId;
        if (cId != null) {
          _selectedContactIds.add(cId);
          _controllerFor(cId).text = _formatRupeesInput(row.amountPaise);
        }
      }

      final participantCount = existing.length + (_includeMe ? 1 : 0);
      final expectedEqual = SplitMath.splitEquallyPaise(
        widget.transaction.amountPaise,
        participantCount,
      );
      final expectedMyShare = _includeMe ? expectedEqual.first : 0;
      final expectedOthers = _includeMe ? expectedEqual.sublist(1) : expectedEqual;
      bool matchesEqual = myShare == expectedMyShare && existing.length == expectedOthers.length;
      if (matchesEqual) {
        for (int i = 0; i < existing.length; i++) {
          if (existing[i].amountPaise != expectedOthers[i]) {
            matchesEqual = false;
            break;
          }
        }
      }
      _isCustomMode = !matchesEqual;
    }

    setState(() {
      _existingSplits = existing;
      _isLoadingExisting = false;
    });
  }

  TextEditingController _controllerFor(int contactId) {
    return _customControllers.putIfAbsent(contactId, () => TextEditingController());
  }

  String _formatRupeesInput(int paise) {
    final rupees = paise / 100.0;
    return paise % 100 == 0 ? rupees.toStringAsFixed(0) : rupees.toStringAsFixed(2);
  }

  String _formatPaiseLabel(int paise) {
    return '₹${_fmt.format(paise / 100.0)}';
  }

  int _parsePaise(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return 0;
    final val = double.tryParse(clean);
    if (val == null || val < 0) return -1;
    return (val * 100).round();
  }

  List<ContactModel> _sortedContacts(List<ContactModel> contacts) {
    final sorted = [...contacts];
    sorted.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  List<ContactModel> _selectedOrdered(List<ContactModel> sortedContacts) {
    return sortedContacts.where((c) => c.id != null && _selectedContactIds.contains(c.id)).toList();
  }

  Map<int, int> _computeEqualAllocations(List<ContactModel> selected) {
    final map = <int, int>{};
    if (selected.isEmpty) return map;
    final count = selected.length + (_includeMe ? 1 : 0);
    final shares = SplitMath.splitEquallyPaise(widget.transaction.amountPaise, count);
    final startIdx = _includeMe ? 1 : 0;
    for (int i = 0; i < selected.length; i++) {
      final id = selected[i].id;
      if (id != null) {
        map[id] = shares[startIdx + i];
      }
    }
    return map;
  }

  void _switchMode(bool custom, List<ContactModel> selected) {
    if (custom == _isCustomMode) return;
    if (custom) {
      final equalMap = _computeEqualAllocations(selected);
      for (final c in selected) {
        final id = c.id;
        if (id != null) {
          final paise = equalMap[id] ?? 0;
          _controllerFor(id).text = paise > 0 ? _formatRupeesInput(paise) : '';
        }
      }
    }
    setState(() => _isCustomMode = custom);
  }

  void _toggleContact(ContactModel contact, List<ContactModel> sortedContacts) {
    final id = contact.id;
    if (id == null) return;
    setState(() {
      if (_selectedContactIds.contains(id)) {
        _selectedContactIds.remove(id);
      } else {
        _selectedContactIds.add(id);
        if (_isCustomMode && _controllerFor(id).text.trim().isEmpty) {
          final equalMap = _computeEqualAllocations(_selectedOrdered(sortedContacts));
          final suggested = equalMap[id] ?? 0;
          if (suggested > 0) {
            _controllerFor(id).text = _formatRupeesInput(suggested);
          }
        }
      }
    });
  }

  Future<void> _addPersonInline() async {
    final name = _newPersonNameCtrl.text.trim();
    if (name.isEmpty) return;
    final phone = _newPersonPhoneCtrl.text.trim();
    final contactId = await ref.read(contactsProvider.notifier).getOrCreateContact(
          name,
          phone: phone.isEmpty ? null : phone,
        );
    if (_pinNewPerson) {
      await ref.read(contactsProvider.notifier).setPinnedByName(
            name,
            true,
            phone: phone.isEmpty ? null : phone,
          );
    }
    if (!mounted) return;
    setState(() {
      _selectedContactIds.add(contactId);
      _newPersonNameCtrl.clear();
      _newPersonPhoneCtrl.clear();
      _showAddPerson = false;
    });
  }

  Future<void> _save(List<ContactModel> selected) async {
    if (_isSaving || selected.isEmpty) return;

    final totalPaise = widget.transaction.amountPaise;
    final splits = <SplitAllocationInput>[];
    int mySharePaise;

    if (_isCustomMode) {
      final customValues = <int>[];
      for (final c in selected) {
        final id = c.id!;
        final paise = _parsePaise(_controllerFor(id).text);
        if (paise <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Enter a valid amount greater than ₹0 for ${c.name}.')),
          );
          return;
        }
        customValues.add(paise);
        splits.add(SplitAllocationInput(
          personName: c.name,
          phone: c.phone,
          amountPaise: paise,
        ));
      }
      try {
        mySharePaise = SplitMath.validateCustomSplits(
          totalPaise: totalPaise,
          participantSplitsPaise: customValues,
        );
      } on ArgumentError {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Split amounts cannot exceed total paid amount.')),
        );
        return;
      }
    } else {
      final shares = SplitMath.splitEquallyPaise(
        totalPaise,
        selected.length + (_includeMe ? 1 : 0),
      );
      mySharePaise = _includeMe ? shares.first : 0;
      final offset = _includeMe ? 1 : 0;
      for (int i = 0; i < selected.length; i++) {
        final c = selected[i];
        splits.add(SplitAllocationInput(
          personName: c.name,
          phone: c.phone,
          amountPaise: shares[offset + i],
        ));
      }
    }

    setState(() => _isSaving = true);
    final label = widget.transaction.merchant ?? widget.category?.name ?? 'Expense';
    await ref.read(transactionsProvider.notifier).saveSplit(
          transaction: widget.transaction,
          mySharePaise: mySharePaise,
          splits: splits,
          splitNote: 'Split: $label',
        );

    if (!mounted) return;
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Split saved · Your share ${_formatPaiseLabel(mySharePaise)}',
        ),
      ),
    );
  }

  Future<void> _removeSplit() async {
    final txId = widget.transaction.id;
    if (_isSaving || txId == null) return;
    setState(() => _isSaving = true);
    await ref.read(transactionsProvider.notifier).clearSplit(txId);
    if (!mounted) return;
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Split removed from this expense.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allContacts = _sortedContacts(ref.watch(contactsProvider));
    final selected = _selectedOrdered(allContacts);
    final pinned = allContacts.where((c) => c.isPinned).toList();
    final others = allContacts.where((c) => !c.isPinned).toList();

    final totalPaise = widget.transaction.amountPaise;
    int othersSumPaise = 0;
    int mySharePaise = totalPaise;
    bool hasInvalidCustom = false;

    if (selected.isNotEmpty) {
      if (_isCustomMode) {
        for (final c in selected) {
          final paise = _parsePaise(_controllerFor(c.id!).text);
          if (paise < 0) {
            hasInvalidCustom = true;
          } else {
            othersSumPaise += paise;
          }
        }
        mySharePaise = totalPaise - othersSumPaise;
      } else {
        final equalMap = _computeEqualAllocations(selected);
        othersSumPaise = equalMap.values.fold(0, (a, b) => a + b);
        mySharePaise = totalPaise - othersSumPaise;
      }
    }

    final isOverTotal = othersSumPaise > totalPaise;
    final canSave = !_isSaving &&
        selected.isNotEmpty &&
        !hasInvalidCustom &&
        !isOverTotal &&
        (!_isCustomMode ||
            selected.every((c) => _parsePaise(_controllerFor(c.id!).text) > 0));

    final equalPreview = _isCustomMode ? const <int, int>{} : _computeEqualAllocations(selected);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
        top: 14,
        left: 20,
        right: 20,
      ),
      child: _isLoadingExisting
          ? const SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Header
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.transaction.isSplit || _existingSplits.isNotEmpty
                                ? 'Edit Expense Split'
                                : 'Split Expense',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${widget.transaction.merchant ?? widget.category?.name ?? "Expense"} • Paid ${_formatPaiseLabel(totalPaise)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    if (widget.transaction.isSplit || _existingSplits.isNotEmpty)
                      TextButton.icon(
                        onPressed: _isSaving ? null : _removeSplit,
                        icon: const Icon(Icons.link_off_rounded, size: 16, color: Color(0xFFDC2626)),
                        label: const Text(
                          'Remove',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Equal vs Custom 1-tap toggle
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _modeTab(
                          label: 'Equal Split',
                          selected: !_isCustomMode,
                          onTap: () => _switchMode(false, selected),
                        ),
                      ),
                      Expanded(
                        child: _modeTab(
                          label: 'Custom Amounts',
                          selected: _isCustomMode,
                          onTap: () => _switchMode(true, selected),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Include Me row (Equal) + Add Person button
                Row(
                  children: [
                    if (!_isCustomMode)
                      FilterChip(
                        selected: _includeMe,
                        onSelected: (v) => setState(() => _includeMe = v),
                        label: Text(
                          _includeMe ? 'Me (Included)' : 'Me (Excluded)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _includeMe ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                          ),
                        ),
                        selectedColor: const Color(0xFFE0E7FF),
                        backgroundColor: const Color(0xFFF8FAFC),
                        side: BorderSide(
                          color: _includeMe ? const Color(0xFF6366F1) : const Color(0xFFE2E8F0),
                        ),
                      ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => setState(() => _showAddPerson = !_showAddPerson),
                      icon: Icon(
                        _showAddPerson ? Icons.close_rounded : Icons.person_add_alt_1_rounded,
                        size: 16,
                        color: const Color(0xFF0F172A),
                      ),
                      label: Text(
                        _showAddPerson ? 'Cancel' : '+ Add person',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),

                // Inline Add Person Form
                if (_showAddPerson) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _newPersonNameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  hintText: 'Name (e.g. Rohan)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                  fillColor: Colors.white,
                                  filled: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 118,
                              child: TextField(
                                controller: _newPersonPhoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  hintText: 'Phone (opt)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                  fillColor: Colors.white,
                                  filled: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () => setState(() => _pinNewPerson = !_pinNewPerson),
                              child: Row(
                                children: [
                                  Icon(
                                    _pinNewPerson ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                    size: 16,
                                    color: _pinNewPerson ? const Color(0xFF4F46E5) : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'Pin to quick-bar',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            ElevatedButton(
                              onPressed: _addPersonInline,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Add', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // Contacts List (Pinned first, then others)
                Flexible(
                  child: allContacts.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Text(
                            'No contacts yet. Tap "+ Add person" above to split with your brothers or friends.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView(
                          shrinkWrap: true,
                          children: [
                            if (pinned.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.only(bottom: 6),
                                child: Text(
                                  'PINNED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF64748B),
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                              ...pinned.map(
                                (c) => _contactRow(c, allContacts, equalPreview[c.id]),
                              ),
                              if (others.isNotEmpty) const SizedBox(height: 8),
                            ],
                            if (others.isNotEmpty) ...[
                              if (pinned.isNotEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    'ALL CONTACTS',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF64748B),
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ),
                              ...others.map(
                                (c) => _contactRow(c, allContacts, equalPreview[c.id]),
                              ),
                            ],
                          ],
                        ),
                ),
                const SizedBox(height: 12),

                // Live Remaining / Your Share Summary
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isOverTotal ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isOverTotal ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selected.isEmpty
                                ? 'Select at least 1 person'
                                : '${selected.length} ${selected.length == 1 ? "person" : "people"} owe you',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                          ),
                          Text(
                            _formatPaiseLabel(othersSumPaise),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isOverTotal ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            isOverTotal ? 'Exceeds paid total!' : 'Your Share',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isOverTotal ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            isOverTotal
                                ? '-${_formatPaiseLabel(mySharePaise.abs())}'
                                : _formatPaiseLabel(mySharePaise),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isOverTotal ? const Color(0xFFDC2626) : const Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Save Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFCBD5E1),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: canSave ? () => _save(selected) : null,
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            selected.isEmpty
                                ? 'Select People to Split'
                                : 'Save Split (${_formatPaiseLabel(othersSumPaise)} in Khata)',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _modeTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _contactRow(ContactModel contact, List<ContactModel> allContacts, int? equalPaise) {
    final id = contact.id;
    final isSelected = id != null && _selectedContactIds.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFF8FAFC) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _toggleContact(contact, allContacts),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    if (contact.isPinned) ...[
                      const SizedBox(width: 5),
                      const Icon(Icons.push_pin_rounded, size: 12, color: Color(0xFF6366F1)),
                    ],
                  ],
                ),
              ),
              if (isSelected && !_isCustomMode && equalPaise != null)
                Text(
                  _formatPaiseLabel(equalPaise),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF4F46E5),
                  ),
                ),
              if (isSelected && _isCustomMode)
                SizedBox(
                  width: 98,
                  child: TextField(
                    controller: _controllerFor(id),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                    ],
                    textAlign: TextAlign.right,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      prefixText: '₹ ',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
