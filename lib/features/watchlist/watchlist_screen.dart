import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../models/stock_quote.dart';
import '../../models/watchlist_item.dart';
import '../../services/supabase_service.dart';
import '../../services/stock_api_service.dart'; // <-- Added API import
import '../../widgets/loading_shimmer.dart';
import '../../widgets/stock_tile.dart';
import 'stock_search_sheet.dart';

final watchlistProvider = FutureProvider<List<WatchlistItem>>((ref) async {
  return SupabaseService.getWatchlist();
});

// --- UPDATED: Now fetches live data from Finnhub ---
final pricesProvider = FutureProvider<List<StockQuote>>((ref) async {
  // 1. Get the user's saved stocks
  final watchlist = await ref.watch(watchlistProvider.future);

  // 2. Ask Finnhub for the live price of EVERY stock simultaneously
  final futures = watchlist
      .map((item) => StockApiService.getQuote(item.symbol, item.exchange));

  // 3. Wait for all the prices to finish downloading
  final quotes = await Future.wait(futures);

  // 4. Return the valid quotes (ignoring any nulls)
  return quotes.whereType<StockQuote>().toList();
});
// ---------------------------------------------------

class WatchlistScreen extends ConsumerStatefulWidget {
  const WatchlistScreen({super.key});
  @override
  ConsumerState<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends ConsumerState<WatchlistScreen> {
  late final _channel = SupabaseService.subscribeToPrices(() {
    ref.invalidate(pricesProvider);
  });

  @override
  void dispose() {
    _channel.unsubscribe();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(watchlistProvider);
    ref.invalidate(pricesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final watchlist = ref.watch(watchlistProvider);
    final prices = ref.watch(pricesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('FinQ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.go('/alerts'),
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showSearch(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        color: AppTheme.primary,
        child: watchlist.when(
          loading: () => const LoadingShimmer(),
          error: (e, _) => _ErrorView(error: e.toString(), onRetry: _refresh),
          data: (items) {
            if (items.isEmpty)
              return _EmptyState(onAdd: () => _showSearch(context));

            // Build price map
            final priceMap = <String, StockQuote>{};
            prices.whenData((list) {
              for (final q in list) {
                priceMap['${q.symbol}-${q.exchange}'] = q;
              }
            });

            return ListView.separated(
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: items.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                indent: 72,
                color: Theme.of(context).dividerColor.withOpacity(0.06),
              ),
              itemBuilder: (context, i) {
                final item = items[i];
                final key = '${item.symbol}-${item.exchange}';
                final quote = priceMap[key] ??
                    StockQuote(
                      symbol: item.symbol,
                      exchange: item.exchange,
                      company: item.company,
                      lastPrice: 0,
                      open: 0,
                      high: 0,
                      low: 0,
                      closePrev: 0,
                      changePct: 0,
                      volume: 0,
                      wk52High: 0,
                      wk52Low: 0,
                      updatedAt: DateTime.now(),
                    );

                return Dismissible(
                  key: Key(item.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: AppTheme.danger.withOpacity(0.1),
                    child: const Icon(Icons.delete_outline_rounded,
                        color: AppTheme.danger),
                  ),
                  confirmDismiss: (_) => _confirmRemove(context, item.symbol),
                  onDismissed: (_) async {
                    await SupabaseService.removeFromWatchlist(item.id);
                    ref.invalidate(watchlistProvider);
                  },
                  child: StockTile(
                    quote: quote,
                    onTap: () => context.push(
                      '/stock/${item.symbol}/${item.exchange}?company=${Uri.encodeComponent(item.company)}',
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<bool?> _confirmRemove(BuildContext context, String symbol) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Remove $symbol?'),
        content:
            const Text('This will also delete all alert rules for this stock.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Remove', style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
  }

  void _showSearch(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StockSearchSheet(
        onAdded: () {
          ref.invalidate(watchlistProvider);
          Navigator.pop(context);
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.show_chart_rounded,
                  size: 36, color: AppTheme.primary),
            ),
            const SizedBox(height: 20),
            const Text('Your watchlist is empty',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              'Add stocks to get real-time\nalerts on WhatsApp',
              style: TextStyle(
                  color:
                      Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Stocks'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.danger)),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
