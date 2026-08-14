// lib/app.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'features/udhaari/udhaari_screen.dart';
import 'features/analytics/analytics_screen.dart';

class ExpenseTrackerApp extends ConsumerStatefulWidget {
  const ExpenseTrackerApp({super.key});

  @override
  ConsumerState<ExpenseTrackerApp> createState() => _ExpenseTrackerAppState();
}

class _ExpenseTrackerAppState extends ConsumerState<ExpenseTrackerApp> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpendTrace',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Inter',
        scaffoldBackgroundColor: const Color(0xFFF6F8FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F172A),
          primary: const Color(0xFF0F172A),
          secondary: const Color(0xFF334155),
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: IconThemeData(color: Color(0xFF0F172A)),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
          ),
        ),
      ),
      home: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: const [
            DashboardScreen(),
            TransactionsScreen(),
            UdhaariScreen(),
            AnalyticsScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            backgroundColor: Colors.white,
            elevation: 0,
            height: 68,
            indicatorColor: const Color(0xFF0F172A),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined, color: Color(0xFF64748B), size: 22),
                selectedIcon: Icon(Icons.dashboard_rounded, color: Colors.white, size: 22),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined, color: Color(0xFF64748B), size: 22),
                selectedIcon: Icon(Icons.receipt_long_rounded, color: Colors.white, size: 22),
                label: 'Transactions',
              ),
              NavigationDestination(
                icon: Icon(Icons.handshake_outlined, color: Color(0xFF64748B), size: 22),
                selectedIcon: Icon(Icons.handshake_rounded, color: Colors.white, size: 22),
                label: 'Udhaari',
              ),
              NavigationDestination(
                icon: Icon(Icons.pie_chart_outline_rounded, color: Color(0xFF64748B), size: 22),
                selectedIcon: Icon(Icons.pie_chart_rounded, color: Colors.white, size: 22),
                label: 'Analytics',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
