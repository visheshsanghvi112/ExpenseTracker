// lib/app.dart

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/providers/expense_providers.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'features/udhaari/udhaari_screen.dart';
import 'features/analytics/analytics_screen.dart';

class ExpenseTrackerApp extends ConsumerStatefulWidget {
  const ExpenseTrackerApp({super.key});

  @override
  ConsumerState<ExpenseTrackerApp> createState() => _ExpenseTrackerAppState();
}

class _ExpenseTrackerAppState extends ConsumerState<ExpenseTrackerApp> with WidgetsBindingObserver {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};

  static const _screens = [
    DashboardScreen(),
    TransactionsScreen(),
    UdhaariScreen(),
    AnalyticsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!kIsWeb && state == AppLifecycleState.resumed) {
      ref.read(smsPermissionProvider.notifier).checkPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpendTrace',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        splashFactory: InkSparkle.splashFactory,
        scaffoldBackgroundColor: const Color(0xFFF6F8FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F172A),
          primary: const Color(0xFF0F172A),
          secondary: const Color(0xFF334155),
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
            TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          },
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
      home: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 720;
          final bodyContent = IndexedStack(
            index: _currentIndex,
            sizing: StackFit.expand,
            children: List.generate(_screens.length, (i) {
              if (!_visitedTabs.contains(i)) return const SizedBox.shrink();
              final active = i == _currentIndex;
              return TickerMode(
                enabled: active,
                child: _TabReveal(
                  isActive: active,
                  child: _screens[i],
                ),
              );
            }),
          );

          return Scaffold(
            body: isWide
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: bodyContent,
                    ),
                  )
                : bodyContent,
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
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isWide ? 680 : double.infinity),
                    child: NavigationBar(
                      selectedIndex: _currentIndex,
                      onDestinationSelected: (idx) {
                        if (idx == _currentIndex) return;
                        setState(() {
                          _visitedTabs.add(idx);
                          _currentIndex = idx;
                        });
                      },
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
                          label: 'Khatabook',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.pie_chart_outline_rounded, color: Color(0xFF64748B), size: 22),
                          selectedIcon: Icon(Icons.pie_chart_rounded, color: Colors.white, size: 22),
                          label: 'Summary',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TabReveal extends StatefulWidget {
  final bool isActive;
  final Widget child;

  const _TabReveal({
    required this.isActive,
    required this.child,
  });

  @override
  State<_TabReveal> createState() => _TabRevealState();
}

class _TabRevealState extends State<_TabReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      value: 1.0,
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(covariant _TabReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: widget.child,
    );
  }
}
