import 'package:equatable/equatable.dart';

enum AlertType {
  priceAbove('price_above', 'Price Above'),
  priceBelow('price_below', 'Price Below'),
  wk52High('52wk_high', '52-Week High'),
  wk52Low('52wk_low', '52-Week Low'),
  volumeSpike('volume_spike', 'Volume Spike'),
  percentChange('percent_change', '% Change'),
  dividend('dividend', 'Dividend'),
  results('results', 'Quarterly Results'),
  boardMeeting('board_meeting', 'Board Meeting'),
  bulkDeal('bulk_deal', 'Bulk Deal');

  final String value;
  final String label;
  const AlertType(this.value, this.label);

  static AlertType fromValue(String val) =>
      AlertType.values.firstWhere((e) => e.value == val, orElse: () => AlertType.priceAbove);
}

class AlertRule extends Equatable {
  final String id;
  final String userId;
  final String symbol;
  final String exchange;
  final AlertType alertType;
  final double? threshold;
  final bool isActive;
  final bool notifyWa;
  final bool notifyPush;
  final int cooldownMin;
  final DateTime? lastFiredAt;
  final DateTime createdAt;

  const AlertRule({
    required this.id,
    required this.userId,
    required this.symbol,
    required this.exchange,
    required this.alertType,
    this.threshold,
    required this.isActive,
    required this.notifyWa,
    required this.notifyPush,
    required this.cooldownMin,
    this.lastFiredAt,
    required this.createdAt,
  });

  factory AlertRule.fromJson(Map<String, dynamic> json) {
    return AlertRule(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      symbol: json['symbol'] ?? '',
      exchange: json['exchange'] ?? '',
      alertType: AlertType.fromValue(json['alert_type'] ?? ''),
      threshold: json['threshold']?.toDouble(),
      isActive: json['is_active'] ?? true,
      notifyWa: json['notify_wa'] ?? true,
      notifyPush: json['notify_push'] ?? true,
      cooldownMin: json['cooldown_min'] ?? 60,
      lastFiredAt: json['last_fired_at'] != null ? DateTime.tryParse(json['last_fired_at']) : null,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, symbol, exchange, alertType];
}
