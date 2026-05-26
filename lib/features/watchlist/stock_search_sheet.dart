import 'dart:async';
import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../services/stock_api_service.dart';
import '../../services/supabase_service.dart';

class StockSearchSheet extends StatefulWidget {
  final VoidCallback onAdded;
  const StockSearchSheet({super.key, required this.onAdded});

  @override
  State<StockSearchSheet> createState() => _StockSearchSheetState();
}

class _StockSearchSheetState extends State<StockSearchSheet> {
  final _ctrl = TextEditingController();
  List<Map<String, String>> _results = [];
  bool _searching = false;
  Timer? _debounce;
  final Set<String> _adding = {};

  void _search(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() => _searching = true);
      final res = await StockApiService.searchStocks(q);
      if (mounted)
        setState(() {
          _results = res;
          _searching = false;
        });
    });
  }

  Future<void> _add(Map<String, String> item) async {
    final key = '${item['symbol']}-${item['exchange']}';
    setState(() => _adding.add(key));
    try {
      await SupabaseService.addToWatchlist(
        symbol: item['symbol']!,
        exchange: item['exchange']!,
        company: item['company'],
      );
      widget.onAdded();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Already in watchlist: ${item['symbol']}')),
        );
      }
    } finally {
      if (mounted) setState(() => _adding.remove(key));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Search Stocks',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _search,
                decoration: const InputDecoration(
                  hintText: 'Search symbol or company name...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Popular exchanges hint
            if (_ctrl.text.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    'RELIANCE',
                    'TCS',
                    'INFY',
                    'AAPL',
                    'TSLA',
                    'GOOGL',
                    'MSFT'
                  ]
                      .map((s) => ActionChip(
                            label: Text(s),
                            onPressed: () {
                              _ctrl.text = s;
                              _search(s);
                            },
                          ))
                      .toList(),
                ),
              ),

            if (_searching)
              const Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(
                    color: AppTheme.primary, strokeWidth: 2.5),
              )
            else
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.only(bottom: 40),
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => Divider(
                      height: 1,
                      indent: 16,
                      color: Colors.black.withOpacity(0.06)),
                  itemBuilder: (_, i) {
                    final item = _results[i];
                    final key = '${item['symbol']}-${item['exchange']}';
                    final isAdding = _adding.contains(key);

                    return ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            (item['symbol'] ?? 'S').substring(
                                0, item['symbol']!.length >= 2 ? 2 : 1),
                            style: const TextStyle(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 12),
                          ),
                        ),
                      ),
                      title: Text(item['symbol'] ?? '',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      subtitle: Text(item['company'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.black.withOpacity(0.45))),
                      trailing: isAdding
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppTheme.primary))
                          : ElevatedButton(
                              onPressed: () => _add(item),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                textStyle: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              child: const Text('Add'),
                            ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
