import 'package:equatable/equatable.dart';

class AlertSent extends Equatable {
  final String id;
  final String symbol;
  final String exchange;
  final String alertType;
  final double? price;
  final String message;
  final String channel;
  final String status;
  final DateTime sentAt;

  const AlertSent({
    required this.id,
    required this.symbol,
    required this.exchange,
    required this.alertType,
    this.price,
    required this.message,
    required this.channel,
    required this.status,
    required this.sentAt,
  });

  factory AlertSent.fromJson(Map<String, dynamic> json) {
    return AlertSent(
      id: json['id'] ?? '',
      symbol: json['symbol'] ?? '',
      exchange: json['exchange'] ?? '',
      alertType: json['alert_type'] ?? '',
      price: json['price']?.toDouble(),
      message: json['message'] ?? '',
      channel: json['channel'] ?? 'push',
      status: json['status'] ?? 'sent',
      sentAt: DateTime.tryParse(json['sent_at'] ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id];
}
