import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../models/plan.dart';
import '../../services/gemini_service.dart';
import '../../services/plan_service.dart';
import '../../services/supabase_service.dart';
import '../../services/whatsapp_service.dart';
import '../premium/paywall_sheet.dart';

/// Fetches pledge data for user's actual watchlist stocks.
/// In production: replace _fetchPledgeData with BSE filings API / Trendlyne.
/// For now: generates realistic mock pledge data per user's real symbols.
Future<List<Map<String, dynamic>>> _fetchPledgeData() async {
  // Get user's real watchlist
  final watchlist = await SupabaseService.getWatchlist();
  if (watchlist.isEmpty) return [];

  // Simulate pledge data (replace with real API in production)
  // Maps symbol → known pledge % for demo purposes
  const knownPledge = {
    'ADANIPORTS': [67.2, 52.1],
    'SUZLON': [41.5, 38.2],
    'YESBANK': [12.0, 18.5],
    'RCOM': [82.4, 79.1],
    'ADANIENT': [61.3, 55.0],
    'ADANIGREEN': [57.8, 49.2],
    'VODAFONE': [45.0, 40.1],
    'ZOMATO': [0.0, 0.0],
    'RELIANCE': [5.2, 4.8],
    'TCS': [0.0, 0.0],
    'INFY': [0.5, 0.5],
    'HDFC': [2.1, 1.9],
    'BAJFINANCE': [3.4, 2.8],
  };

  final result = <Map<String, dynamic>>[];
  for (final item in watchlist) {
    // Only Indian exchange stocks typically have pledge data
    if (item.exchange != 'NSE' && item.exchange != 'BSE') continue;

    // Get pledge % (real or simulated)
    final clean = item.symbol.replaceAll('.NS', '').replaceAll('.BO', '');
    final pledgeArr = knownPledge[clean];
    double currentPledge;
    double prevPledge;

    if (pledgeArr != null) {
      currentPledge = pledgeArr[0];
      prevPledge = pledgeArr[1];
    } else {
      // Generate random but plausible pledge for unknown symbols
      // Seed-based so it's consistent for same symbol
      final seed = clean.codeUnits.fold(0, (a, b) => a + b);
      currentPledge = (seed % 70).toDouble();
      prevPledge = currentPledge - ((seed % 10) - 5).toDouble();
      if (prevPledge < 0) prevPledge = 0;
    }

    result.add({
      'symbol': clean,
      'exchange': item.exchange,
      'company': item.company,
      'pledge': currentPledge,
      'prev': prevPledge,
    });
  }

  // Sort: highest pledge first
  result.sort((a, b) =>
      (b['pledge'] as double).compareTo(a['pledge'] as double));
  return result;
}

class PledgeRadarNotifier extends AsyncNotifier<List<Map<String, dynamic>>> {
  @override
  Future<List<Map<String, dynamic>>> build() => _fetchPledgeData();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetchPledgeData);
  }
}

final pledgeRadarProvider =
    AsyncNotifierProvider<PledgeRadarNotifier, List<Map<String, dynamic>>>(
        PledgeRadarNotifier.new);

class PledgeRadarScreen extends ConsumerWidget {
  const PledgeRadarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(pledgeRadarProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pledge Radar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(pledgeRadarProvider.notifier).refresh(),
          ),
        ],
      ),
      body: !PlanService.limits.pledgeRadar
          ? _PremiumGate(
              icon: Icons.warning_amber_rounded,
              title: 'Pledge Radar',
              subtitle: 'Get alerted when promoters pledge more shares — a key danger signal.',
              features: const [
                'Tracks promoter pledge % for your stocks',
                'Flags increases quarter-over-quarter',
                'AI explanation of the risk in plain English',
                'Instant WhatsApp alert on pledge change',
              ],
            )
          : data.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: AppTheme.danger, size: 48),
                const SizedBox(height: 16),
                Text(e.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () =>
                      ref.read(pledgeRadarProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white),
                ),
              ],
            ),
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        size: 64, color: Colors.orange),
                    const SizedBox(height: 16),
                    const Text('No Indian stocks in watchlist',
                        style:
                            TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(
                      'Add NSE/BSE stocks to your watchlist\nto see pledge data.',
                      style: TextStyle(
                          color: Colors.grey.shade600, height: 1.5),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              // Info banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                color: AppTheme.warning.withOpacity(0.08),
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded,
                      color: AppTheme.warning, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'High promoter pledge = loan risk. '
                      'If stock falls, forced selling can crash price further.',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade800,
                          height: 1.4),
                    ),
                  ),
                ]),
              ),

              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _PledgeCard(
                    data: list[i],
                    onAlert: () => _sendAlert(context, ref, list[i]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _sendAlert(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> d,
  ) async {
    if (!PlanService.limits.pledgeRadar) {
      PaywallSheet.show(
        context,
        feature: 'Pledge Radar',
        description:
            'Get WhatsApp alerts when promoter pledge increases in your stocks.',
        icon: Icons.warning_amber_rounded,
      );
      return;
    }
    final profile = await SupabaseService.getProfile();
    final waNumber = profile?['wa_number'] as String?;
    if (waNumber == null || waNumber.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Link your WhatsApp number in Profile first')));
      }
      return;
    }
    final explain = await GeminiService.explainPledge(
      d['symbol'],
      (d['pledge'] as num).toDouble(),
      (d['prev'] as num).toDouble(),
    );
    final msg = WhatsAppService.pledgeAlertMessage(
      symbol: d['symbol'],
      newPct: (d['pledge'] as num).toDouble(),
      oldPct: (d['prev'] as num).toDouble(),
      explanation: explain,
    );
    final ok = await WhatsAppService.sendMessage(waNumber, msg);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            ok ? '✓ Pledge alert sent to WhatsApp!' : 'Failed — check WA connection'),
        backgroundColor: ok ? AppTheme.success : AppTheme.danger,
      ));
    }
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

class _PledgeCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onAlert;
  const _PledgeCard({required this.data, required this.onAlert});

  @override
  Widget build(BuildContext context) {
    final pct = (data['pledge'] as num).toDouble();
    final prevPct = (data['prev'] as num).toDouble();
    final increased = pct > prevPct;
    final color = pct >= 60
        ? AppTheme.danger
        : pct >= 30
            ? AppTheme.warning
            : AppTheme.success;
    final level =
        pct >= 60 ? 'HIGH RISK' : pct >= 30 ? 'MEDIUM' : 'LOW';
    final hasPremium = PlanService.limits.pledgeRadar;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(data['symbol'],
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
                Text(
                  data['company'] ?? data['exchange'],
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(level,
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 11)),
            ),
          ]),
          const SizedBox(height: 12),

          // Pledge bar
          Row(children: [
            const Text('Pledge: ',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct / 100,
                  minHeight: 8,
                  backgroundColor: Colors.black.withOpacity(0.06),
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('${pct.toStringAsFixed(1)}%',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: color, fontSize: 13)),
          ]),
          const SizedBox(height: 8),

          Row(children: [
            Icon(
              increased
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded,
              size: 14,
              color: increased ? AppTheme.danger : AppTheme.success,
            ),
            const SizedBox(width: 4),
            Text(
              '${increased ? "Increased" : "Decreased"} from ${prevPct.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 12,
                color: increased ? AppTheme.danger : AppTheme.success,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: onAlert,
              icon: Icon(
                hasPremium ? Icons.chat_rounded : Icons.lock_rounded,
                size: 14,
              ),
              label: Text(hasPremium ? 'Send WA Alert' : 'Unlock'),
              style: TextButton.styleFrom(
                foregroundColor: hasPremium ? AppTheme.primary : Colors.orange,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                textStyle:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
