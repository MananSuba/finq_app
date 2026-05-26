import 'package:equatable/equatable.dart';

class StockQuote extends Equatable {
  final String symbol;
  final String exchange;
  final String company;
  final double lastPrice;
  final double open;
  final double high;
  final double low;
  final double closePrev;
  final double changePct;
  final int volume;
  final double wk52High;
  final double wk52Low;
  final DateTime updatedAt;

  const StockQuote({
    required this.symbol,
    required this.exchange,
    required this.company,
    required this.lastPrice,
    required this.open,
    required this.high,
    required this.low,
    required this.closePrev,
    required this.changePct,
    required this.volume,
    required this.wk52High,
    required this.wk52Low,
    required this.updatedAt,
  });

  bool get isUp => changePct >= 0;
  double get change => lastPrice - closePrev;

  /// Returns ₹ for Indian exchanges, $ for everything else
  String get currencySymbol {
    if (exchange == 'NSE' || exchange == 'BSE' ||
        symbol.endsWith('.NS') || symbol.endsWith('.BO')) {
      return '₹';
    }
    return '\$';
  }

  /// True if this is an Indian stock
  bool get isIndian =>
      exchange == 'NSE' ||
      exchange == 'BSE' ||
      symbol.endsWith('.NS') ||
      symbol.endsWith('.BO');

  factory StockQuote.fromSupabase(Map<String, dynamic> json) {
    return StockQuote(
      symbol: json['symbol'] ?? '',
      exchange: json['exchange'] ?? '',
      company: json['watchlist']?['company'] ?? json['symbol'] ?? '',
      lastPrice: (json['last_price'] ?? 0).toDouble(),
      open: (json['open'] ?? 0).toDouble(),
      high: (json['high'] ?? 0).toDouble(),
      low: (json['low'] ?? 0).toDouble(),
      closePrev: (json['close_prev'] ?? 0).toDouble(),
      changePct: (json['change_pct'] ?? 0).toDouble(),
      volume: (json['volume'] ?? 0).toInt(),
      wk52High: (json['wk52_high'] ?? 0).toDouble(),
      wk52Low: (json['wk52_low'] ?? 0).toDouble(),
      updatedAt: DateTime.tryParse(json['updated_at'] ?? '') ?? DateTime.now(),
    );
  }

  factory StockQuote.fromFinnhub(String symbol, String exchange, Map<String, dynamic> json) {
    return StockQuote(
      symbol: symbol,
      exchange: exchange,
      company: symbol,
      lastPrice: (json['c'] ?? 0).toDouble(),
      open: (json['o'] ?? 0).toDouble(),
      high: (json['h'] ?? 0).toDouble(),
      low: (json['l'] ?? 0).toDouble(),
      closePrev: (json['pc'] ?? 0).toDouble(),
      changePct: (json['dp'] ?? 0).toDouble(),
      volume: 0,
      wk52High: (json['52WeekHigh'] ?? 0).toDouble(),
      wk52Low: (json['52WeekLow'] ?? 0).toDouble(),
      updatedAt: DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [symbol, exchange, lastPrice, updatedAt];
}
