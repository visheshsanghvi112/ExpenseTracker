// lib/features/categories/categories_management_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/category_model.dart';
import '../../core/providers/expense_providers.dart';

class CategoriesManagementScreen extends ConsumerStatefulWidget {
  const CategoriesManagementScreen({super.key});

  @override
  ConsumerState<CategoriesManagementScreen> createState() => _CategoriesManagementScreenState();
}

class _CategoriesManagementScreenState extends ConsumerState<CategoriesManagementScreen> {
  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF9E9E9E);
    final clean = hex.replaceAll('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  void _showAddCategorySheet([CategoryModel? existingCategory]) {
    final isEditing = existingCategory != null;
    final nameController = TextEditingController(text: existingCategory?.name ?? '');
    final iconController = TextEditingController(text: existingCategory?.icon ?? '🛍️');
    final keywordsController = TextEditingController(text: existingCategory?.keywords.join(', ') ?? '');
    String selectedHex = existingCategory?.color ?? '#42A5F5';

    final presetColors = [
      '#FF7043', '#66BB6A', '#AB47BC', '#42A5F5', '#FFA726',
      '#26C6DA', '#EC407A', '#8D6E63', '#78909C', '#5C6BC0', '#26A69A',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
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
                  Text(
                    isEditing ? 'Edit Category' : 'Create Custom Category',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E1E1E)),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      // Emoji Icon Input
                      SizedBox(
                        width: 60,
                        child: TextField(
                          controller: iconController,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 24),
                          decoration: InputDecoration(
                            labelText: 'Icon',
                            labelStyle: const TextStyle(fontSize: 11),
                            filled: true,
                            fillColor: const Color(0xFFF9F9FB),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Name Input
                      Expanded(
                        child: TextField(
                          controller: nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: 'Category Name',
                            labelStyle: const TextStyle(fontSize: 12),
                            filled: true,
                            fillColor: const Color(0xFFF9F9FB),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Color Selector Chips
                  const Text('Color Accent', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF616161))),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: presetColors.map((hex) {
                      final c = _parseColor(hex);
                      final isSelected = selectedHex == hex;
                      return GestureDetector(
                        onTap: () => setSheetState(() => selectedHex = hex),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: isSelected ? Border.all(color: Colors.black, width: 2.5) : null,
                          ),
                          child: isSelected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Custom Keywords Input
                  TextField(
                    controller: keywordsController,
                    decoration: InputDecoration(
                      labelText: 'Keywords for SMS Matching (Comma separated)',
                      hintText: 'e.g. chai, tea, bakery, local shop',
                      hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF9E9E9E)),
                      labelStyle: const TextStyle(fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFFF9F9FB),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        final name = nameController.text.trim();
                        if (name.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter a category name')),
                          );
                          return;
                        }

                        final icon = iconController.text.trim().isEmpty ? '📦' : iconController.text.trim();
                        final kws = keywordsController.text
                            .split(',')
                            .map((s) => s.trim().toLowerCase())
                            .where((s) => s.isNotEmpty)
                            .toList();

                        final cat = CategoryModel(
                          id: existingCategory?.id,
                          name: name,
                          icon: icon,
                          color: selectedHex,
                          keywords: kws,
                          isDefault: existingCategory?.isDefault ?? false,
                        );

                        ref.read(categoriesProvider.notifier).saveCategory(cat);
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E1E1E),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(isEditing ? 'Save Changes' : 'Add Category'),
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

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Categories & SMS Keywords',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E1E1E),
            fontFamily: 'Inter',
          ),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];
          final color = _parseColor(cat.color);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEEEEEE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(cat.icon, style: const TextStyle(fontSize: 20)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF1E1E1E)),
                          ),
                          Text(
                            '${cat.keywords.length} SMS keyword rule${cat.keywords.length == 1 ? '' : 's'}',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF757575)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF757575)),
                      onPressed: () => _showAddCategorySheet(cat),
                    ),
                    if (!cat.isDefault && cat.id != null)
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                        onPressed: () => ref.read(categoriesProvider.notifier).deleteCategory(cat.id!),
                      ),
                  ],
                ),
                if (cat.keywords.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: cat.keywords.take(8).map((kw) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F5F7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          kw,
                          style: const TextStyle(fontSize: 10, color: Color(0xFF616161)),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddCategorySheet(),
        backgroundColor: const Color(0xFF1E1E1E),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Category'),
      ),
    );
  }
}
