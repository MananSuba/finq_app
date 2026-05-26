import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../app_secrets.dart';

class WhatsAppService {
  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  ));

  static String _clean(String phone) =>
      phone.replaceAll(RegExp(r'[^\d]'), '');

  // ── Send text message ─────────────────────────────────────────
  static Future<bool> sendMessage(String phone, String message) async {
    try {
      final res = await _dio.post(
        'https://wasenderapi.com/api/send-message',
        options: Options(headers: {
          'Authorization': 'Bearer ${AppSecrets.wasenderKey}',
          'Content-Type': 'application/json',
        }),
        data: {'phone': _clean(phone), 'message': message},
      );
      if (res.statusCode == 200) {
        debugPrint('WA sent ✓');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('WasenderAPI error: $e — trying Green API');
      return _greenApi(phone, message);
    }
  }

  // ── Green API fallback ────────────────────────────────────────
  static Future<bool> _greenApi(String phone, String message) async {
    try {
      final res = await _dio.post(
        'https://api.green-api.com/waInstance${AppSecrets.greenInstanceId}/sendMessage/${AppSecrets.greenToken}',
        data: {'chatId': '${_clean(phone)}@c.us', 'message': message},
      );
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('Green API failed: $e');
      return false;
    }
  }

  // ── Message formatters ────────────────────────────────────────

  static String alertMessage({
    required String symbol,
    required double price,
    required double changePct,
    required String alertType,
    double? threshold,
    String currency = '₹',
  }) {
    final sign = changePct >= 0 ? '+' : '';
    final chg  = changePct.toStringAsFixed(2);
    final p    = price.toStringAsFixed(2);

    switch (alertType) {
      case 'price_above':
        return '📈 *$symbol* crossed $currency${threshold?.toStringAsFixed(2)}!\n'
            'Price: $currency$p ($sign$chg%)\n\nReply *WHY* for AI analysis\n_FinQ Alert_';
      case 'price_below':
        return '📉 *$symbol* dropped below $currency${threshold?.toStringAsFixed(2)}!\n'
            'Price: $currency$p ($sign$chg%)\n\nReply *WHY* for AI analysis\n_FinQ Alert_';
      case 'percent_change':
        final dir = changePct >= 0 ? '📈 UP' : '📉 DOWN';
        return '$dir *$symbol* moved $sign$chg% today!\n'
            'Price: $currency$p\n\nReply *WHY* for AI analysis\n_FinQ Alert_';
      case '52wk_high':
        return '🏆 *$symbol* near 52-week HIGH!\n'
            'Price: $currency$p ($sign$chg%)\n\nReply *WHY* for AI analysis\n_FinQ Alert_';
      case '52wk_low':
        return '⚠️ *$symbol* near 52-week LOW!\n'
            'Price: $currency$p ($sign$chg%)\n\nReply *WHY* for AI analysis\n_FinQ Alert_';
      default:
        return '🔔 *$symbol* alert triggered!\nPrice: $currency$p ($sign$chg%)\n_FinQ Alert_';
    }
  }

  static String sleepScoreMessage(Map<String, dynamic> data) {
    final score      = data['score'] ?? 5;
    final summary    = data['summary'] ?? '';
    final stocks     = data['stocks'] as List? ?? [];
    final suggestion = data['suggestion'] ?? '';
    final emoji      = score >= 8 ? '😴' : score >= 6 ? '🙂' : score >= 4 ? '😐' : '😟';

    final lines = stocks
        .map((s) => '${s['emoji'] ?? '•'} ${s['symbol']}: ${s['note']}')
        .join('\n');

    return '$emoji *Sleep Score: $score/10*\n$summary\n\n'
        '${lines.isNotEmpty ? '$lines\n\n' : ''}'
        '💡 $suggestion\n\n_FinQ Nightly Report_';
  }

  static String moodBriefingMessage(List<Map<String, dynamic>> moods) {
    final lines = moods.map((m) {
      final e = m['emoji'] ?? '😐';
      return '$e *${m['symbol']}* ${m['score']}/10 — ${m['reason']}';
    }).join('\n\n');
    return '🌅 *Good morning! Your stocks mood:*\n\n$lines\n\n'
        '_Reply any symbol for details_\n_FinQ Morning Brief_';
  }

  static String pledgeAlertMessage({
    required String symbol,
    required double newPct,
    required double oldPct,
    required String explanation,
  }) {
    final diff = (newPct - oldPct).toStringAsFixed(1);
    return '⚠️ *PLEDGE RADAR: $symbol*\n\n'
        'Promoter pledge: ${oldPct.toStringAsFixed(1)}% → *${newPct.toStringAsFixed(1)}%*\n'
        '(+$diff% increase)\n\n$explanation\n\n'
        'Reply *HISTORY* for 4-quarter trend\n_FinQ Pledge Radar_';
  }
}
