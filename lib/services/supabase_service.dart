import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/watchlist_item.dart';
import '../models/alert_rule.dart';
import '../models/alert_sent.dart';
import '../models/stock_quote.dart';

class SupabaseService {
  static final _db = Supabase.instance.client;

  static User? get currentUser => _db.auth.currentUser;
  static String? get userId => currentUser?.id;
  static bool get isLoggedIn => currentUser != null;

  // ── AUTH ─────────────────────────────────────────────────
  static Future<AuthResponse> signInWithEmail(
    String email,
    String password,
  ) async {
    return await _db.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  static Future<AuthResponse> registerWithEmail(
    String email,
    String password,
  ) async {
    return await _db.auth.signUp(
      email: email,
      password: password,
    );
  }

  static Future<void> signOut() async {
    await _db.auth.signOut();
  }

  static Stream<AuthState> get authStream => _db.auth.onAuthStateChange;

  // ── PROFILE ───────────────────────────────────────────────
  static Future<Map<String, dynamic>?> getProfile() async {
    final res =
        await _db.from('profiles').select().eq('id', userId!).maybeSingle();

    return res;
  }

  static Future<void> updateProfile(
    Map<String, dynamic> data,
  ) async {
    await _db.from('profiles').update(data).eq('id', userId!);
  }

  static Future<void> linkWhatsApp(
    String waNumber,
  ) async {
    await _db.from('profiles').update({
      'wa_number': waNumber,
      'wa_linked': true,
    }).eq('id', userId!);
  }

  // ── WATCHLIST ─────────────────────────────────────────────
  static Future<List<WatchlistItem>> getWatchlist() async {
    final res =
        await _db.from('watchlist').select().eq('user_id', userId!).order(
              'added_at',
              ascending: false,
            );

    return (res as List)
        .map(
          (e) => WatchlistItem.fromJson(e),
        )
        .toList();
  }

  // ── FIXED WATCHLIST WITH PRICES ──────────────────────────
  static Future<List<StockQuote>> getWatchlistWithPrices() async {
    try {
      final uid = userId;

      if (uid == null) {
        print('User not logged in');
        return [];
      }

      // Fetch watchlist
      final watchlistRes =
          await _db.from('watchlist').select().eq('user_id', uid);

      final watchlist = (watchlistRes as List)
          .map(
            (e) => WatchlistItem.fromJson(e),
          )
          .toList();

      debugPrint(
        'WATCHLIST COUNT = ${watchlist.length}',
      );

      if (watchlist.isEmpty) {
        return [];
      }

      List<StockQuote> quotes = [];

      // Fetch price data
      for (final item in watchlist) {
        try {
          // Build candidate symbol keys to try against price_cache.
          // The watchlist may store "RELIANCE.NS" but the cache stores "RELIANCE",
          // or vice-versa. We try the raw symbol first, then stripped/suffixed
          // variants so either convention in the DB works.
          final rawSymbol      = item.symbol;
          final strippedSymbol = rawSymbol.replaceAll('.NS', '').replaceAll('.BO', '');
          final nsSuffix       = '$strippedSymbol.NS';
          final boSuffix       = '$strippedSymbol.BO';

          final isIndian = item.exchange == 'NSE' || item.exchange == 'BSE' ||
              rawSymbol.endsWith('.NS') || rawSymbol.endsWith('.BO');
          final candidates = isIndian
              ? [rawSymbol, strippedSymbol, nsSuffix, boSuffix]
              : [rawSymbol, strippedSymbol];

          Map<String, dynamic>? priceRes;
          String? matchedSymbol;
          for (final candidate in candidates) {
            priceRes = await _db
                .from('price_cache')
                .select()
                .eq('symbol', candidate)
                .maybeSingle();
            if (priceRes != null) {
              matchedSymbol = candidate;
              break;
            }
          }

          if (priceRes != null) {
            quotes.add(
              StockQuote(
                symbol: item.symbol,
                exchange: item.exchange,
                company: item.company,
                lastPrice: (priceRes['last_price'] ?? 0).toDouble(),
                open: (priceRes['open'] ?? 0).toDouble(),
                high: (priceRes['high'] ?? 0).toDouble(),
                low: (priceRes['low'] ?? 0).toDouble(),
                closePrev: (priceRes['close_prev'] ?? 0).toDouble(),
                changePct: (priceRes['change_pct'] ?? 0).toDouble(),
                volume: (priceRes['volume'] ?? 0).toInt(),
                wk52High: (priceRes['wk52_high'] ?? 0).toDouble(),
                wk52Low: (priceRes['wk52_low'] ?? 0).toDouble(),
                updatedAt: DateTime.tryParse(priceRes['updated_at'] ?? '') ??
                    DateTime.now(),
              ),
            );
            debugPrint('Price matched ${item.symbol} via "$matchedSymbol"');
          } else {
            debugPrint(
              'No price data found for ${item.symbol} '
              '(tried: ${candidates.join(", ")})',
            );
          }
        } catch (e) {
          debugPrint('Price fetch error for ${item.symbol}: $e');
        }
      }

      debugPrint(
        'QUOTES COUNT = ${quotes.length}',
      );

      return quotes;
    } catch (e) {
      debugPrint(
        'getWatchlistWithPrices ERROR: $e',
      );
      return [];
    }
  }

  static Future<void> addToWatchlist({
    required String symbol,
    required String exchange,
    String? company,
    String? logoUrl,
  }) async {
    await _db.from('watchlist').insert({
      'user_id': userId,
      'symbol': symbol,
      'exchange': exchange,
      'company': company ?? symbol,
      'logo_url': logoUrl,
    });
  }

  static Future<void> removeFromWatchlist(
    String id,
  ) async {
    await _db.from('watchlist').delete().eq('id', id).eq('user_id', userId!);
  }

  static Future<bool> isInWatchlist(
    String symbol,
    String exchange,
  ) async {
    final res = await _db
        .from('watchlist')
        .select('id')
        .eq('user_id', userId!)
        .eq('symbol', symbol)
        .eq('exchange', exchange)
        .maybeSingle();

    return res != null;
  }

  // ── PRICE CACHE ───────────────────────────────────────────
  static Future<StockQuote?> getPrice(
    String symbol,
    String exchange,
  ) async {
    final res = await _db
        .from('price_cache')
        .select()
        .eq('symbol', symbol)
        .eq('exchange', exchange)
        .maybeSingle();

    if (res == null) return null;

    return StockQuote.fromSupabase(res);
  }

  // ── ALERT RULES ───────────────────────────────────────────
  static Future<List<AlertRule>> getAlertRules({
    String? symbol,
  }) async {
    var query = _db.from('alert_rules').select().eq('user_id', userId!);

    if (symbol != null) {
      query = query.eq('symbol', symbol);
    }

    final res = await query.order(
      'created_at',
      ascending: false,
    );

    return (res as List)
        .map(
          (e) => AlertRule.fromJson(e),
        )
        .toList();
  }

  static Future<void> createAlertRule({
    required String symbol,
    required String exchange,
    required String alertType,
    double? threshold,
    bool notifyWa = true,
    bool notifyPush = true,
    int cooldownMin = 60,
  }) async {
    await _db.from('alert_rules').insert({
      'user_id': userId,
      'symbol': symbol,
      'exchange': exchange,
      'alert_type': alertType,
      'threshold': threshold,
      'notify_wa': notifyWa,
      'notify_push': notifyPush,
      'cooldown_min': cooldownMin,
    });
  }

  static Future<void> toggleAlertRule(
    String id,
    bool isActive,
  ) async {
    await _db.from('alert_rules').update({
      'is_active': isActive,
    }).eq('id', id);
  }

  static Future<void> deleteAlertRule(
    String id,
  ) async {
    await _db.from('alert_rules').delete().eq('id', id);
  }

  // ── ALERTS HISTORY ────────────────────────────────────────
  static Future<List<AlertSent>> getAlertsHistory({
    int limit = 100,
  }) async {
    final res = await _db
        .from('alerts_sent')
        .select()
        .eq('user_id', userId!)
        .order(
          'sent_at',
          ascending: false,
        )
        .limit(limit);

    return (res as List)
        .map(
          (e) => AlertSent.fromJson(e),
        )
        .toList();
  }

  // ── REALTIME ──────────────────────────────────────────────
  static RealtimeChannel subscribeToPrices(
    void Function() onUpdate,
  ) {
    return _db
        .channel('price-updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'price_cache',
          callback: (_) => onUpdate(),
        )
        .subscribe();
  }

  static RealtimeChannel subscribeToAlerts(
    void Function() onUpdate,
  ) {
    return _db
        .channel('alerts-updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'alerts_sent',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId!,
          ),
          callback: (_) => onUpdate(),
        )
        .subscribe();
  }

  // ── CORP EVENTS ───────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getCorpEvents(
    String symbol,
    String exchange,
  ) async {
    final res = await _db
        .from('corp_events')
        .select()
        .eq('symbol', symbol)
        .eq('exchange', exchange)
        .order(
          'event_date',
          ascending: false,
        )
        .limit(20);

    return List<Map<String, dynamic>>.from(
      res,
    );
  }
}
