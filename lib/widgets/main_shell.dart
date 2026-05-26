import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../app/theme.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  int _idx(BuildContext context) {
    final loc = GoRouterState.of(context).matchedLocation;
    if (loc == '/') return 0;
    if (loc == '/alerts') return 1;
    if (loc == '/settings') return 2;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Premium feature quick-strip ─────────────────────
          Container(
            height: 50,
            color: const Color(0xFF0D0D1A),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _Chip(icon: '😴', label: 'Sleep Score',  onTap: () => context.push('/sleep-score')),
                _Chip(icon: '🌅', label: 'Mood Brief',   onTap: () => context.push('/mood-score')),
                _Chip(icon: '⚠️', label: 'Pledge Radar', onTap: () => context.push('/pledge-radar')),
                _Chip(icon: '💎', label: 'Go Pro',       onTap: () => context.push('/premium'), highlight: true),
              ],
            ),
          ),

          // ── Bottom navigation ────────────────────────────────
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              ),
            ),
            child: BottomNavigationBar(
              currentIndex: _idx(context),
              onTap: (i) {
                switch (i) {
                  case 0: context.go('/');
                  case 1: context.go('/alerts');
                  case 2: context.go('/settings');
                }
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_rounded), label: 'Watchlist'),
                BottomNavigationBarItem(
                  icon: Icon(Icons.notifications_outlined),
                  activeIcon: Icon(Icons.notifications_rounded),
                  label: 'Alerts'),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline_rounded),
                  activeIcon: Icon(Icons.person_rounded),
                  label: 'Profile'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String icon, label;
  final VoidCallback onTap;
  final bool highlight;
  const _Chip({required this.icon, required this.label, required this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: highlight ? AppTheme.primary.withOpacity(0.2) : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: highlight ? AppTheme.primary.withOpacity(0.5) : Colors.white.withOpacity(0.1),
          ),
        ),
        child: Row(children: [
          Text(icon, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w500,
                color: highlight ? AppTheme.primary : Colors.white.withOpacity(0.8),
              )),
        ]),
      ),
    );
  }
}
