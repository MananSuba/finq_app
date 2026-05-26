import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../app_secrets.dart';

class GeminiService {
  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
  ));

  // ── Gemini (batch tasks: sleep score, mood briefing) ─────────
  static Future<String> ask(String prompt) async {
    try {
      final res = await _dio.post(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-preview-05-20:generateContent?key=${AppSecrets.geminiKey}',
        data: {
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {'temperature': 0.3, 'maxOutputTokens': 400},
        },
      );
      final text = res.data['candidates'][0]['content']['parts'][0]['text'];
      return (text as String).trim();
    } catch (e) {
      debugPrint('Gemini error: $e — falling back to Groq');
      return _askGroq(prompt);
    }
  }

  // ── Groq (real-time WA replies — ultra fast) ─────────────────
  static Future<String> _askGroq(String prompt) async {
    try {
      final res = await _dio.post(
        'https://api.groq.com/openai/v1/chat/completions',
        options: Options(headers: {
          'Authorization': 'Bearer ${AppSecrets.groqKey}',
          'Content-Type': 'application/json',
        }),
        data: {
          'model': 'llama-3.3-70b-versatile',
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
          'max_tokens': 400,
          'temperature': 0.3,
        },
      );
      return res.data['choices'][0]['message']['content'].toString().trim();
    } catch (e) {
      debugPrint('Groq error: $e');
      return 'Analysis unavailable right now. Please try again.';
    }
  }

  /// Robustly strips markdown fences and extracts JSON from AI response
  static String _cleanJson(String raw) {
    var clean = raw
        .replaceAll(RegExp(r'```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```\s*', multiLine: true), '')
        .trim();

    final objMatch = RegExp(r'\{[\s\S]*\}').firstMatch(clean);
    if (objMatch != null) return objMatch.group(0)!;
    final arrMatch = RegExp(r'\[[\s\S]*\]').firstMatch(clean);
    if (arrMatch != null) return arrMatch.group(0)!;
    return clean;
  }

  // ── Sleep Score — nightly portfolio risk 1-10 ─────────────────
  static Future<Map<String, dynamic>> getSleepScore(
      List<Map<String, dynamic>> stocks) async {
    final stockList = stocks
        .map((s) => '${s['symbol']}: ${s['currency']}${s['last_price']} (${s['change_pct']}%)')
        .join(', ');

    final prompt =
        'You are a stock analyst. Rate this portfolio overnight risk as Sleep Score 1-10 '
        '(10=very safe, 1=very risky). Stocks: $stockList\n'
        'Respond ONLY in valid JSON, no markdown, no extra text:\n'
        '{"score":7,"summary":"Mostly safe tonight","stocks":[{"symbol":"X","note":"reason","emoji":"✅"}],"suggestion":"one action tip"}';

    try {
      final raw = await ask(prompt);
      final clean = _cleanJson(raw);
      return json.decode(clean) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('getSleepScore parse error: $e');
      return {
        'score': 5,
        'summary': 'Analysis unavailable — try again',
        'stocks': [],
        'suggestion': 'Review positions manually'
      };
    }
  }

  // ── Mood Score — morning sentiment 1-10 ──────────────────────
  static Future<Map<String, dynamic>> getMoodScore(
      String symbol, double price, double changePct, String currency) async {
    final prompt =
        'Rate market mood for $symbol ($currency${price.toStringAsFixed(2)}, ${changePct.toStringAsFixed(2)}% today) '
        'on 1-10 scale (10=very bullish).\n'
        'Respond ONLY in valid JSON, no markdown, no extra text:\n'
        '{"score":7,"emoji":"😊","reason":"Brief reason under 12 words"}';
    try {
      final raw = await ask(prompt);
      final clean = _cleanJson(raw);
      return json.decode(clean) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('getMoodScore parse error: $e');
      return {'score': 5, 'emoji': '😐', 'reason': 'Analysis unavailable'};
    }
  }

  // ── Alert explanation — WHY did this stock move? ─────────────
  static Future<String> explainAlert(
      String symbol, double price, double changePct, {String currency = '₹'}) async {
    final sign = changePct >= 0 ? '+' : '';
    final prompt =
        '$symbol is at $currency${price.toStringAsFixed(2)} ($sign${changePct.toStringAsFixed(2)}% today). '
        'In 2 sentences explain why this might be happening and what a retail investor should know. '
        'Be factual and under 80 words.';
    return _askGroq(prompt);
  }

  // ── Pledge danger explanation ─────────────────────────────────
  static Future<String> explainPledge(
      String symbol, double newPct, double oldPct) async {
    final prompt =
        '$symbol promoter pledge went from ${oldPct.toStringAsFixed(1)}% to ${newPct.toStringAsFixed(1)}%. '
        'Explain the risk in 2 simple sentences. Under 70 words.';
    return ask(prompt);
  }
}
