import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/auth/auth_screen.dart';
import '../features/watchlist/watchlist_screen.dart';
import '../features/stock_detail/stock_detail_screen.dart';
import '../features/alerts/alerts_screen.dart';
import '../features/whatsapp/wa_link_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/premium/premium_screen.dart';
import '../features/sleep_score/sleep_score_screen.dart';
import '../features/mood_score/mood_score_screen.dart';
import '../features/pledge_radar/pledge_radar_screen.dart';
import '../widgets/main_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final supabase = Supabase.instance.client;
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isLoggedIn = supabase.auth.currentUser != null;
      final isAuth     = state.matchedLocation == '/auth';
      if (!isLoggedIn && !isAuth) return '/auth';
      if (isLoggedIn  &&  isAuth) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/auth', builder: (_, __) => const AuthScreen()),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(path: '/',         builder: (_, __) => const WatchlistScreen()),
          GoRoute(path: '/alerts',   builder: (_, __) => const AlertsScreen()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        ],
      ),
      GoRoute(
        path: '/stock/:symbol/:exchange',
        builder: (context, state) => StockDetailScreen(
          symbol:   state.pathParameters['symbol']!,
          exchange: state.pathParameters['exchange']!,
          company:  state.uri.queryParameters['company'] ?? '',
        ),
      ),
      GoRoute(path: '/link-whatsapp', builder: (_, __) => const WALinkScreen()),
      GoRoute(path: '/premium',       builder: (_, __) => const PremiumScreen()),
      GoRoute(path: '/sleep-score',   builder: (_, __) => const SleepScoreScreen()),
      GoRoute(path: '/mood-score',    builder: (_, __) => const MoodScoreScreen()),
      GoRoute(path: '/pledge-radar',  builder: (_, __) => const PledgeRadarScreen()),
    ],
  );
});
