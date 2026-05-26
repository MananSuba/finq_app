import 'package:equatable/equatable.dart';

class WatchlistItem extends Equatable {
  final String id;
  final String symbol;
  final String exchange;
  final String company;
  final String? logoUrl;
  final DateTime addedAt;

  const WatchlistItem({
    required this.id,
    required this.symbol,
    required this.exchange,
    required this.company,
    this.logoUrl,
    required this.addedAt,
  });

  factory WatchlistItem.fromJson(Map<String, dynamic> json) {
    return WatchlistItem(
      id: json['id'] ?? '',
      symbol: json['symbol'] ?? '',
      exchange: json['exchange'] ?? '',
      company: json['company'] ?? json['symbol'] ?? '',
      logoUrl: json['logo_url'],
      addedAt: DateTime.tryParse(json['added_at'] ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, symbol, exchange];
}
