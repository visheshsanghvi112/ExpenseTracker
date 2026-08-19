// lib/features/tools/dev_sms_extractor_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/expense_providers.dart';

class DevSmsExtractorScreen extends ConsumerStatefulWidget {
  const DevSmsExtractorScreen({super.key});

  @override
  ConsumerState<DevSmsExtractorScreen> createState() => _DevSmsExtractorScreenState();
}

class _DevSmsExtractorScreenState extends ConsumerState<DevSmsExtractorScreen> {
  bool _isLoading = false;
  bool _isSaving = false;
  List<Map<String, dynamic>> _rawSmsList = [];
  Set<String> _senders = {};
  int _financialCount = 0;
  String _searchQuery = '';
  String _selectedSenderFilter = 'ALL';
  String _format = 'json'; // 'json' | 'financial_only' | 'text'

  @override
  void initState() {
    super.initState();
    _loadSmsData();
  }

  Future<void> _loadSmsData() async {
    setState(() => _isLoading = true);
    try {
      final smsService = ref.read(smsServiceProvider);
      final parser = ref.read(smsParserProvider);

      // Request permission if not already granted
      final hasPermission = await smsService.requestPermission();
      if (!hasPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('SMS Permission is required to extract dataset.'),
              backgroundColor: Color(0xFFDC2626),
            ),
          );
        }
        setState(() => _isLoading = false);
        return;
      }

      final rawList = await smsService.fetchRawSmsList();
      final senderSet = <String>{};
      int financial = 0;

      for (final item in rawList) {
        final sender = item['sender'] as String? ?? '';
        final body = item['body'] as String? ?? '';
        if (sender.isNotEmpty) senderSet.add(sender.toUpperCase());
        final parsed = parser.parse(body, sender: sender);
        if (parsed.isFinancial) financial++;
      }

      setState(() {
        _rawSmsList = rawList;
        _senders = senderSet;
        _financialCount = financial;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error extracting SMS: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  String _getFileName() {
    final now = DateTime.now();
    final dateStr = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    if (_format == 'text') {
      return 'spendtrace_sms_dataset_$dateStr.txt';
    }
    return 'spendtrace_sms_dataset_$dateStr.json';
  }

  String _getMimeType() {
    return _format == 'text' ? 'text/plain' : 'application/json';
  }

  String _generateExportData() {
    final parser = ref.read(smsParserProvider);
    var filtered = _rawSmsList;

    if (_selectedSenderFilter != 'ALL') {
      filtered = filtered
          .where((m) => (m['sender'] as String? ?? '').toUpperCase() == _selectedSenderFilter)
          .toList();
    }

    if (_format == 'financial_only') {
      filtered = filtered.where((m) {
        final body = m['body'] as String? ?? '';
        final sender = m['sender'] as String? ?? '';
        return parser.parse(body, sender: sender).isFinancial;
      }).toList();
    }

    if (_format == 'text') {
      final buffer = StringBuffer();
      buffer.writeln('=== DEV SMS DATASET EXPORT ===');
      buffer.writeln('Export Date: ${DateTime.now().toIso8601String()}');
      buffer.writeln('Total SMS in File: ${filtered.length}');
      buffer.writeln('Total Inbox Count: ${_rawSmsList.length}');
      buffer.writeln('--------------------------------------------------\n');
      for (int i = 0; i < filtered.length; i++) {
        final m = filtered[i];
        buffer.writeln('[${i + 1}] SENDER: ${m['sender']} | DATE: ${m['date']}');
        buffer.writeln('BODY: ${m['body']}');
        buffer.writeln('--------------------------------------------------');
      }
      return buffer.toString();
    }

    // Default JSON format
    final payload = {
      'export_date': DateTime.now().toIso8601String(),
      'total_count': filtered.length,
      'total_inbox_messages': _rawSmsList.length,
      'financial_count': _financialCount,
      'unique_senders_count': _senders.length,
      'messages': filtered.map((m) => {
        'sender': m['sender'],
        'date': m['date'],
        'body': m['body'],
      }).toList(),
    };

    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(payload);
  }

  Future<void> _downloadFile() async {
    if (_rawSmsList.isEmpty) return;
    setState(() => _isSaving = true);
    try {
      final smsService = ref.read(smsServiceProvider);
      final fileName = _getFileName();
      final content = _generateExportData();
      final mimeType = _getMimeType();

      final savedPath = await smsService.saveFileToDownloads(
        fileName: fileName,
        content: content,
        mimeType: mimeType,
      );

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 24),
                SizedBox(width: 10),
                Text('File Downloaded!', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your SMS dataset has been saved to:',
                  style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: SelectableText(
                    savedPath ?? 'Downloads folder',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'You can open your phone\'s Files/Downloads app or share it directly to your laptop.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _shareFile();
                },
                icon: const Icon(Icons.share_rounded, size: 16),
                label: const Text('Share File Now'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save file: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareFile() async {
    if (_rawSmsList.isEmpty) return;
    setState(() => _isSaving = true);
    try {
      final smsService = ref.read(smsServiceProvider);
      final fileName = _getFileName();
      final content = _generateExportData();
      final mimeType = _getMimeType();

      await smsService.shareFile(
        fileName: fileName,
        content: content,
        mimeType: mimeType,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Share failed: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _copyToClipboard() async {
    if (_rawSmsList.isEmpty) return;
    try {
      final data = _generateExportData();
      await Clipboard.setData(ClipboardData(text: data));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Copied SMS dataset to clipboard!',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF16A34A),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Clipboard copy error ($e). Use "Download File" or "Share" instead!'),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayedList = _rawSmsList.where((item) {
      final sender = (item['sender'] as String? ?? '').toUpperCase();
      final body = (item['body'] as String? ?? '').toLowerCase();
      final matchesSearch = _searchQuery.isEmpty ||
          sender.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          body.contains(_searchQuery.toLowerCase());
      final matchesSender = _selectedSenderFilter == 'ALL' || sender == _selectedSenderFilter;
      return matchesSearch && matchesSender;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dev SMS Dataset Extractor',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
            ),
            Text(
              'Download, Share, or Copy inbox SMS for testing',
              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0F172A)),
            tooltip: 'Rescan Inbox',
            onPressed: (_isLoading || _isSaving) ? null : _loadSmsData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF0F172A)),
                  SizedBox(height: 16),
                  Text(
                    'Reading all inbox SMS...',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Top Summary Stats Cards
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              title: 'Total SMS',
                              value: '${_rawSmsList.length}',
                              icon: Icons.mark_email_read_rounded,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _statCard(
                              title: 'Financial',
                              value: '$_financialCount',
                              icon: Icons.payments_rounded,
                              color: const Color(0xFF16A34A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _statCard(
                              title: 'Senders',
                              value: '${_senders.length}',
                              icon: Icons.people_alt_rounded,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Format Dropdown
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _format,
                            isExpanded: true,
                            icon: const Icon(Icons.arrow_drop_down_rounded, size: 20),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            items: const [
                              DropdownMenuItem(value: 'json', child: Text('Format: JSON Dataset (All Messages)')),
                              DropdownMenuItem(value: 'financial_only', child: Text('Format: JSON Dataset (Financial Only)')),
                              DropdownMenuItem(value: 'text', child: Text('Format: Plain Text (.txt lines)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setState(() => _format = val);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Main Action Buttons (Download, Share, Copy)
                      Row(
                        children: [
                          // 1. Download File Button
                          Expanded(
                            flex: 3,
                            child: ElevatedButton.icon(
                              onPressed: (_rawSmsList.isEmpty || _isSaving) ? null : _downloadFile,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: _isSaving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.download_rounded, size: 18),
                              label: const Text(
                                'Download File',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // 2. Share File Button
                          Expanded(
                            flex: 2,
                            child: OutlinedButton.icon(
                              onPressed: (_rawSmsList.isEmpty || _isSaving) ? null : _shareFile,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0F172A),
                                side: const BorderSide(color: Color(0xFFCBD5E1)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.share_rounded, size: 16),
                              label: const Text(
                                'Share',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // 3. Copy Button
                          Expanded(
                            flex: 2,
                            child: OutlinedButton.icon(
                              onPressed: (_rawSmsList.isEmpty || _isSaving) ? null : _copyToClipboard,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF2563EB),
                                side: const BorderSide(color: Color(0xFFBFDBFE)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              label: const Text(
                                'Copy',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Search and Filter Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Search SMS text or sender...',
                            hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          style: const TextStyle(fontSize: 13),
                          onChanged: (val) => setState(() => _searchQuery = val),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Sender Dropdown filter
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedSenderFilter,
                            icon: const Icon(Icons.filter_list_rounded, size: 18),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            items: [
                              const DropdownMenuItem(value: 'ALL', child: Text('All Senders')),
                              ..._senders.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                            ],
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedSenderFilter = val);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // SMS Count Label
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Showing ${displayedList.length} of ${_rawSmsList.length} messages',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                      ),
                      GestureDetector(
                        onTap: () {
                          final data = _generateExportData();
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                              title: const Text('Export Preview', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              content: SizedBox(
                                width: double.maxFinite,
                                height: 320,
                                child: SingleChildScrollView(
                                  child: SelectableText(
                                    data,
                                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                                  ),
                                ),
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _downloadFile();
                                  },
                                  icon: const Icon(Icons.download_rounded, size: 16),
                                  label: const Text('Download File'),
                                ),
                              ],
                            ),
                          );
                        },
                        child: const Text(
                          'Preview Text',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)),
                        ),
                      ),
                    ],
                  ),
                ),

                // SMS Messages List
                Expanded(
                  child: displayedList.isEmpty
                      ? const Center(
                          child: Text(
                            'No SMS messages found.',
                            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: displayedList.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final item = displayedList[idx];
                            final sender = item['sender'] as String? ?? 'UNKNOWN';
                            final body = item['body'] as String? ?? '';
                            final date = item['date'] as String? ?? '';
                            final parser = ref.read(smsParserProvider);
                            final parsed = parser.parse(body, sender: sender);

                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: parsed.isFinancial ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
                                  width: parsed.isFinancial ? 1.2 : 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              sender,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          if (parsed.isFinancial)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFDCFCE7),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '₹${parsed.amount?.toStringAsFixed(2) ?? '0'} • ${parsed.type?.toUpperCase() ?? 'FINANCIAL'}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF16A34A),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      Text(
                                        date.length >= 10 ? date.substring(0, 10) : date,
                                        style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    body,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF334155), height: 1.35),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                title,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }
}
