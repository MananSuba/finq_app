import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../models/alert_rule.dart';
import '../../models/stock_quote.dart';
import '../../services/stock_api_service.dart';
import '../../services/supabase_service.dart';
import 'alert_rule_sheet.dart';

class StockDetailScreen extends ConsumerStatefulWidget {
  final String symbol;
  final String exchange;
  final String company;

  const StockDetailScreen({
    super.key,
    required this.symbol,
    required this.exchange,
    required this.company,
  });

  @override
  ConsumerState<StockDetailScreen> createState() => _StockDetailScreenState();
}

class _StockDetailScreenState extends ConsumerState<StockDetailScreen> {
  StockQuote? _quote;
  List<Map<String, dynamic>> _candles = [];
  List<AlertRule> _rules = [];
  bool _inWatchlist = false;
  bool _loadingQuote = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loadingQuote = true);
    final quote       = await StockApiService.getQuote(widget.symbol, widget.exchange);
    final candles     = await StockApiService.getCandles(widget.symbol, widget.exchange);
    final rules       = await SupabaseService.getAlertRules(symbol: widget.symbol);
    final inWatchlist = await SupabaseService.isInWatchlist(widget.symbol, widget.exchange);
    if (mounted) {
      setState(() {
        _quote       = quote;
        _candles     = candles;
        _rules       = rules;
        _inWatchlist = inWatchlist;
        _loadingQuote = false;
      });
    }
  }

  // Determines the correct currency symbol based on exchange
  String get _currency {
    if (widget.exchange == 'NSE' || widget.exchange == 'BSE' ||
        widget.symbol.endsWith('.NS') || widget.symbol.endsWith('.BO')) {
      return '₹';
    }
    return '\$';
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00');
    final isUp = (_quote?.isUp ?? true);
    final color = isUp ? AppTheme.success : AppTheme.danger;
    final currency = _currency;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.symbol),
        actions: [
          if (_inWatchlist)
            IconButton(
              icon: const Icon(Icons.notification_add_outlined),
              onPressed: () => _showAddAlert(),
            ),
          IconButton(
            icon: Icon(_inWatchlist ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                color: _inWatchlist ? AppTheme.primary : null),
            onPressed: _toggleWatchlist,
          ),
        ],
      ),
      body: _loadingQuote
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : RefreshIndicator(
              onRefresh: _loadAll,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 40),
                children: [
                  // Price header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.company,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              // FIX: use dynamic currency, not hardcoded ₹
                              _quote != null
                                  ? '$currency${fmt.format(_quote!.lastPrice)}'
                                  : '—',
                              style: const TextStyle(
                                  fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1),
                            ),
                            const SizedBox(width: 10),
                            if (_quote != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${isUp ? '+' : ''}${_quote!.changePct.toStringAsFixed(2)}%',
                                  style: TextStyle(
                                      color: color, fontWeight: FontWeight.w700, fontSize: 14),
                                ),
                              ),
                          ],
                        ),
                        if (_quote != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${isUp ? '+' : ''}$currency${_quote!.change.abs().toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 14,
                              color: color,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Exchange badge
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.exchange,
                            style: const TextStyle(
                                color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            currency == '₹' ? 'INR' : 'USD',
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Chart
                  if (_candles.isNotEmpty) _PriceChart(candles: _candles, color: color),

                  // Stats row — passes currency so no ₹ hardcoding there
                  if (_quote != null)
                    _StatsRow(quote: _quote!, currency: currency),

                  // Alert rules
                  _AlertRulesSection(
                    rules: _rules,
                    currency: currency,
                    onAdd: _showAddAlert,
                    onDelete: (id) async {
                      await SupabaseService.deleteAlertRule(id);
                      _loadAll();
                    },
                    onToggle: (id, v) async {
                      await SupabaseService.toggleAlertRule(id, v);
                      _loadAll();
                    },
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _toggleWatchlist() async {
    if (_inWatchlist) {
      final items = await SupabaseService.getWatchlist();
      final item = items.firstWhere(
        (i) => i.symbol == widget.symbol && i.exchange == widget.exchange,
        orElse: () => throw Exception('not found'),
      );
      await SupabaseService.removeFromWatchlist(item.id);
    } else {
      await SupabaseService.addToWatchlist(
        symbol: widget.symbol,
        exchange: widget.exchange,
        company: widget.company,
      );
    }
    setState(() => _inWatchlist = !_inWatchlist);
  }

  void _showAddAlert() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AlertRuleSheet(
        symbol: widget.symbol,
        exchange: widget.exchange,
        currentPrice: _quote?.lastPrice ?? 0,
        onSaved: _loadAll,
      ),
    );
  }
}

class _PriceChart extends StatelessWidget {
  final List<Map<String, dynamic>> candles;
  final Color color;
  const _PriceChart({required this.candles, required this.color});

  @override
  Widget build(BuildContext context) {
    final reversed = candles.reversed.toList();
    final spots = reversed.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), (e.value['close'] as num).toDouble());
    }).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SizedBox(
        height: 180,
        child: LineChart(
          LineChartData(
            gridData: const FlGridData(show: false),
            titlesData: const FlTitlesData(show: false),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: color,
                barWidth: 2,
                isStrokeCapRound: true,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: color.withOpacity(0.08),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final StockQuote quote;
  final String currency;
  const _StatsRow({required this.quote, required this.currency});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              _stat(context, 'Open',   '$currency${fmt.format(quote.open)}'),
              _stat(context, 'High',   '$currency${fmt.format(quote.high)}'),
              _stat(context, 'Low',    '$currency${fmt.format(quote.low)}'),
              _stat(context, 'Prev',   '$currency${fmt.format(quote.closePrev)}'),
            ],
          ),
          if (quote.wk52High > 0) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                _stat(context, '52W High', '$currency${fmt.format(quote.wk52High)}'),
                _stat(context, '52W Low',  '$currency${fmt.format(quote.wk52Low)}'),
                _stat(context, 'Volume',   _fmtVolume(quote.volume)),
                _stat(context, 'Exchange', quote.exchange),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _fmtVolume(int v) {
    if (v >= 10000000) return '${(v / 10000000).toStringAsFixed(1)}Cr';
    if (v >= 100000)   return '${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000)     return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toString();
  }

  Widget _stat(BuildContext context, String label, String value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.03),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(label,
                style: TextStyle(fontSize: 11, color: Colors.black.withOpacity(0.45))),
            const SizedBox(height: 4),
            Text(value,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _AlertRulesSection extends StatelessWidget {
  final List<AlertRule> rules;
  final String currency;
  final VoidCallback onAdd;
  final void Function(String id) onDelete;
  final void Function(String id, bool v) onToggle;

  const _AlertRulesSection({
    required this.rules,
    required this.currency,
    required this.onAdd,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Alert Rules',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const Spacer(),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
                style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
              ),
            ],
          ),
          if (rules.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.03),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('No alerts set. Tap Add to create one.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey)),
            )
          else
            ...rules.map((r) => _AlertRuleTile(
                rule: r, currency: currency, onDelete: onDelete, onToggle: onToggle)),
        ],
      ),
    );
  }
}

class _AlertRuleTile extends StatelessWidget {
  final AlertRule rule;
  final String currency;
  final void Function(String) onDelete;
  final void Function(String, bool) onToggle;
  const _AlertRuleTile(
      {required this.rule,
      required this.currency,
      required this.onDelete,
      required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child:
              const Icon(Icons.notifications_outlined, size: 18, color: AppTheme.primary),
        ),
        title: Text(rule.alertType.label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        // FIX: use dynamic currency instead of hardcoded ₹
        subtitle: rule.threshold != null
            ? Text('$currency${rule.threshold!.toStringAsFixed(2)}')
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch.adaptive(
              value: rule.isActive,
              onChanged: (v) => onToggle(rule.id, v),
              activeColor: AppTheme.primary,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppTheme.danger, size: 20),
              onPressed: () => onDelete(rule.id),
            ),
          ],
        ),
      ),
    );
  }
}
