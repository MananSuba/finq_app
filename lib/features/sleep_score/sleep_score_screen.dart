import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../models/plan.dart';
import '../../services/gemini_service.dart';
import '../../services/plan_service.dart';
import '../../services/stock_api_service.dart';
import '../../services/supabase_service.dart';
import '../../services/whatsapp_service.dart';
import '../premium/paywall_sheet.dart';

// Use AutoDisposeAsyncNotifier for proper refresh support
class SleepScoreNotifier extends AutoDisposeAsyncNotifier<Map<String, dynamic>> {
  @override
  Future<Map<String, dynamic>> build() => _fetch();

  Future<Map<String, dynamic>> _fetch() async {
    // Short-circuit for free users — screen shows paywall, no API calls needed.
    if (!PlanService.limits.sleepScoreWA) return {
      'score': 0, 'summary': '', 'stocks': [], 'suggestion': ''
    };
    // Fetch watchlist then get live prices directly — price_cache may be empty.
    final watchlist = await SupabaseService.getWatchlist();
    if (watchlist.isEmpty) {
      return {
        'score': 5,
        'summary': 'Add stocks to get your Sleep Score',
        'stocks': [],
        'suggestion': 'Add at least one stock to your watchlist',
      };
    }

    final futures = watchlist
        .map((item) => StockApiService.getQuote(item.symbol, item.exchange));
    final results = await Future.wait(futures);
    final prices = results.where((q) => q != null).cast<dynamic>().toList();

    if (prices.isEmpty) {
      return {
        'score': 5,
        'summary': 'Could not fetch prices right now',
        'stocks': [],
        'suggestion': 'Check your internet connection and try again',
      };
    }

    final stocks = prices.map((q) => {
          'symbol': q.symbol,
          'currency': q.currencySymbol,
          'last_price': q.lastPrice.toStringAsFixed(2),
          'change_pct': q.changePct.toStringAsFixed(2),
        }).toList();
    return GeminiService.getSleepScore(stocks);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }
}

final sleepScoreProvider =
    AutoDisposeAsyncNotifierProvider<SleepScoreNotifier, Map<String, dynamic>>(
        SleepScoreNotifier.new);

class SleepScoreScreen extends ConsumerStatefulWidget {
  const SleepScoreScreen({super.key});
  @override
  ConsumerState<SleepScoreScreen> createState() => _SleepScoreScreenState();
}

class _SleepScoreScreenState extends ConsumerState<SleepScoreScreen> {
  bool _sending = false;

  Future<void> _sendToWA(Map<String, dynamic> data) async {
    if (!PlanService.limits.sleepScoreWA) {
      PaywallSheet.show(
        context,
        feature: 'Sleep Score on WhatsApp',
        description:
            'Get your nightly Sleep Score sent to WhatsApp automatically. Available on Pro plan.',
        icon: Icons.nightlight_round,
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final profile = await SupabaseService.getProfile();
      final waNumber = profile?['wa_number'] as String?;
      if (waNumber == null || waNumber.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Link your WhatsApp number in Profile first')));
        }
        return;
      }
      final msg = WhatsAppService.sleepScoreMessage(data);
      final ok = await WhatsAppService.sendMessage(waNumber, msg);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok ? '✓ Sent to WhatsApp!' : 'Failed — check WA connection'),
          backgroundColor: ok ? AppTheme.success : AppTheme.danger,
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(sleepScoreProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0D1A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Sleep Score',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            onPressed: () => ref.read(sleepScoreProvider.notifier).refresh(),
          ),
        ],
      ),
      body: !PlanService.limits.sleepScoreWA
          ? _PremiumGate(
              icon: Icons.nightlight_round,
              title: 'Sleep Score',
              subtitle: 'Know if your portfolio will let you sleep tonight.',
              features: const [
                'AI risk rating 1–10 for your portfolio',
                'Per-stock breakdown with emoji indicators',
                'Actionable overnight suggestion',
                'Auto-send to WhatsApp at 4 PM daily',
              ],
            )
          : data.when(
        loading: () => const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(color: AppTheme.primary),
            SizedBox(height: 16),
            Text('AI analysing your portfolio...',
                style: TextStyle(color: Colors.white54)),
          ]),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppTheme.danger, size: 48),
                const SizedBox(height: 16),
                Text(e.toString(),
                    style: const TextStyle(color: Colors.white70),
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => ref.read(sleepScoreProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try Again'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        data: (d) {
          final score = (d['score'] as num?)?.toInt() ?? 5;
          final summary = d['summary'] as String? ?? '';
          final stocks = d['stocks'] as List? ?? [];
          final suggestion = d['suggestion'] as String? ?? '';
          final color = score >= 7
              ? AppTheme.success
              : score >= 4
                  ? AppTheme.warning
                  : AppTheme.danger;
          final emoji = score >= 8
              ? '😴'
              : score >= 6
                  ? '🙂'
                  : score >= 4
                      ? '😐'
                      : '😟';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 16),

                // Score circle
                Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 4),
                    color: color.withValues(alpha: 0.1),
                  ),
                  child:
                      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(emoji, style: const TextStyle(fontSize: 36)),
                    const SizedBox(height: 4),
                    Text('$score',
                        style: TextStyle(
                            color: color,
                            fontSize: 44,
                            fontWeight: FontWeight.w900)),
                    Text('/10',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4), fontSize: 16)),
                  ]),
                ),
                const SizedBox(height: 20),

                Text(summary,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center),
                const SizedBox(height: 24),

                // Stock breakdown
                if (stocks.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('YOUR STOCKS TONIGHT',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .5)),
                        const SizedBox(height: 12),
                        ...stocks.map((s) {
                          final sMap = s as Map<String, dynamic>;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(children: [
                              Text(sMap['emoji'] ?? '•',
                                  style: const TextStyle(fontSize: 18)),
                              const SizedBox(width: 10),
                              Text(sMap['symbol'] ?? '',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(sMap['note'] ?? '',
                                      style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.5),
                                          fontSize: 12))),
                            ]),
                          );
                        }),
                      ],
                    ),
                  ),

                if (suggestion.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.lightbulb_outline_rounded,
                          color: AppTheme.primary, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(suggestion,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13, height: 1.5))),
                    ]),
                  ),
                ],

                const SizedBox(height: 28),

                // Premium lock or WA button
                if (!PlanService.limits.sleepScoreWA)
                  _PremiumBanner(
                    icon: Icons.nightlight_round,
                    title: 'Auto Sleep Score on WhatsApp',
                    subtitle: 'Upgrade to Pro to get this sent at 4 PM daily.',
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _sending ? null : () => _sendToWA(d),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label:
                          Text(_sending ? 'Sending...' : 'Send to WhatsApp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),

                const SizedBox(height: 10),
                Text('Auto-sends every day at 4:00 PM after market close',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.25), fontSize: 11),
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PremiumGate extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> features;
  const _PremiumGate({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.features,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFFFFB800), Color(0xFFFF6B00)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(icon, color: Colors.white, size: 34),
          ),
          const SizedBox(height: 20),
          Text(title,
              style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w900),
              textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(subtitle,
              style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.5),
                  fontSize: 14,
                  height: 1.5),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ...features.map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.check_rounded,
                        color: AppTheme.primary, size: 17),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(f,
                          style: const TextStyle(fontSize: 13))),
                ]),
              )),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity, height: 52,
            child: ElevatedButton.icon(
              onPressed: () => context.push('/premium'),
              icon: const Icon(Icons.workspace_premium_rounded, size: 18),
              label: const Text('Upgrade to Pro — ₹79/mo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Sleep Score · Mood Briefing · Pledge Radar · WhatsApp Alerts',
              style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.3),
                  fontSize: 11),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _PremiumBanner extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _PremiumBanner(
      {required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => PaywallSheet.show(context,
          feature: title,
          description: subtitle,
          icon: icon),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFFB800), Color(0xFFFF6B00)]),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
            ]),
          ),
          const Icon(Icons.lock_rounded, color: Colors.white, size: 18),
        ]),
      ),
    );
  }
}
