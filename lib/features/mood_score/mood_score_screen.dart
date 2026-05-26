import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../services/gemini_service.dart';
import '../../services/plan_service.dart';
import '../../services/stock_api_service.dart';
import '../../services/supabase_service.dart';
import '../../services/whatsapp_service.dart';
import '../premium/paywall_sheet.dart';

class MoodScoreNotifier extends AutoDisposeAsyncNotifier<List<Map<String, dynamic>>> {
  @override
  Future<List<Map<String, dynamic>>> build() => _fetch();

  Future<List<Map<String, dynamic>>> _fetch() async {
    // Short-circuit for free users — screen shows paywall, no API calls needed.
    if (!PlanService.limits.moodBriefingWA) return [];
    // Fetch watchlist items then get live prices directly — price_cache may be empty.
    final watchlist = await SupabaseService.getWatchlist();
    if (watchlist.isEmpty) return [];

    final futures = watchlist
        .take(8)
        .map((item) => StockApiService.getQuote(item.symbol, item.exchange));
    final results = await Future.wait(futures);
    final prices = results.whereType<dynamic>().where((q) => q != null).toList();
    if (prices.isEmpty) return [];

    final moods = <Map<String, dynamic>>[];
    for (final q in prices) {
      final m = await GeminiService.getMoodScore(
          q.symbol, q.lastPrice, q.changePct, q.currencySymbol);
      moods.add({
        ...m,
        'symbol': q.symbol,
        'exchange': q.exchange,
        'price': q.lastPrice,
        'change_pct': q.changePct,
        'currency': q.currencySymbol,
      });
    }
    return moods;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }
}

final moodScoreProvider =
    AutoDisposeAsyncNotifierProvider<MoodScoreNotifier, List<Map<String, dynamic>>>(
        MoodScoreNotifier.new);

class MoodScoreScreen extends ConsumerStatefulWidget {
  const MoodScoreScreen({super.key});
  @override
  ConsumerState<MoodScoreScreen> createState() => _MoodScoreScreenState();
}

class _MoodScoreScreenState extends ConsumerState<MoodScoreScreen> {
  bool _sending = false;

  Future<void> _send(List<Map<String, dynamic>> moods) async {
    if (!PlanService.limits.moodBriefingWA) {
      PaywallSheet.show(
        context,
        feature: 'Morning Mood Briefing on WhatsApp',
        description:
            'Get your personalised AI stock mood briefing every morning on WhatsApp.',
        icon: Icons.wb_sunny_rounded,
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
      final msg = WhatsAppService.moodBriefingMessage(moods);
      final ok = await WhatsAppService.sendMessage(waNumber, msg);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(ok ? '✓ Briefing sent to WhatsApp!' : 'Failed — check WA connection'),
          backgroundColor: ok ? AppTheme.success : AppTheme.danger,
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moods = ref.watch(moodScoreProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Morning Mood Briefing'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(moodScoreProvider.notifier).refresh(),
          ),
        ],
      ),
      body: !PlanService.limits.moodBriefingWA
          ? _PremiumGate(
              icon: Icons.wb_sunny_rounded,
              title: 'Morning Mood Briefing',
              subtitle: 'AI sentiment score for every stock in your watchlist, every morning.',
              features: const [
                'Mood score 1–10 per stock with emoji',
                'Plain-English reason for each move',
                'Up to 8 stocks analysed at once',
                'One-tap send to WhatsApp',
              ],
            )
          : moods.when(
        loading: () => const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(color: AppTheme.primary),
            SizedBox(height: 16),
            Text('AI analysing your stocks...', style: TextStyle(color: Colors.grey)),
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
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600)),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => ref.read(moodScoreProvider.notifier).refresh(),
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
        data: (list) {
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Add stocks to your watchlist\nto get mood briefings.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, height: 1.6),
                ),
              ),
            );
          }
          return Column(
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                color: AppTheme.primary.withValues(alpha: 0.06),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const Text('🌅 Good morning!',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text("Here's how your stocks are feeling today",
                      style:
                          TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                ]),
              ),

              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _MoodCard(data: list[i]),
                ),
              ),

              // WA send or premium banner
              if (!PlanService.limits.moodBriefingWA)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: GestureDetector(
                    onTap: () => PaywallSheet.show(context,
                        feature: 'Morning Mood Briefing on WhatsApp',
                        description:
                            'Get your personalised AI briefing every morning on WhatsApp.',
                        icon: Icons.wb_sunny_rounded),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFFFFB800), Color(0xFFFF6B00)]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(children: [
                        Icon(Icons.lock_rounded, color: Colors.white),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('Upgrade to Pro for WhatsApp briefings',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
                        ),
                        Icon(Icons.chevron_right_rounded, color: Colors.white),
                      ]),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _sending ? null : () => _send(list),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text(_sending ? 'Sending...' : 'Send Briefing to WhatsApp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ),
            ],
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

class _MoodCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _MoodCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final score = (data['score'] as num?)?.toInt() ?? 5;
    final changePct = (data['change_pct'] as num?)?.toDouble() ?? 0;
    final price = (data['price'] as num?)?.toDouble() ?? 0;
    final currency = data['currency'] as String? ?? '₹';
    final isUp = changePct >= 0;
    final color = score >= 7
        ? AppTheme.success
        : score >= 4
            ? AppTheme.warning
            : AppTheme.danger;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Column(children: [
            Text(data['emoji'] ?? '😐', style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 3),
            Text('$score/10',
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(data['symbol'] ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 3),
              Text(data['reason'] ?? '',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      height: 1.4)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            // FIX: use dynamic currency symbol
            Text('$currency${price.toStringAsFixed(2)}',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (isUp ? AppTheme.success : AppTheme.danger).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '${isUp ? '+' : ''}${changePct.toStringAsFixed(2)}%',
                style: TextStyle(
                  color: isUp ? AppTheme.success : AppTheme.danger,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
