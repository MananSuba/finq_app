import 'package:dio/dio.dart';
import '../app_secrets.dart';
import 'package:flutter/material.dart';
import '../models/stock_quote.dart';







class StockApiService {
  static final _dio =
      Dio(BaseOptions(connectTimeout: const Duration(seconds: 10)));

  // ── Known Indian stocks that Finnhub misses ───────────────
  // These are added as fallback results when Finnhub returns nothing.
  static const _knownIndianStocks = <String, Map<String, String>>{
    'NSDL': {
      'symbol': 'NSDL.NS',
      'company': 'National Securities Depository Limited',
      'exchange': 'NSE',
      'type': 'Common Stock',
    },
    'CDSL': {
      'symbol': 'CDSL.NS',
      'company': 'Central Depository Services (India) Limited',
      'exchange': 'NSE',
      'type': 'Common Stock',
    },
    'BSE': {
      'symbol': 'BSE.NS',
      'company': 'BSE Limited',
      'exchange': 'NSE',
      'type': 'Common Stock',
    },
    'CAMS': {
      'symbol': 'CAMS.NS',
      'company': 'Computer Age Management Services Ltd',
      'exchange': 'NSE',
      'type': 'Common Stock',
    },
    'KFINTECH': {
      'symbol': 'KFINTECH.NS',
      'company': 'KFin Technologies Limited',
      'exchange': 'NSE',
      'type': 'Common Stock',
    },
  };

  // ── Search stocks globally ────────────────────────────────
  static const _acceptedTypes = {
    'Common Stock',
    'EQS',
    'ADR',
    'GDR',
    'DR',
    'ETF',
    'UNIT',
    'Right',
    'Ltd',
    '',
  };

  static Future<List<Map<String, String>>> searchStocks(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    // 1. Check known Indian stocks first (case-insensitive prefix match)
    final knownMatches = _knownIndianStocks.entries
        .where((e) =>
            e.key.toUpperCase().startsWith(q.toUpperCase()) ||
            (e.value['company'] ?? '').toUpperCase().contains(q.toUpperCase()))
        .map((e) => Map<String, String>.from(e.value))
        .toList();

    // 2. Finnhub search
    List<Map<String, String>> finnhubResults = [];
    try {
      final res = await _dio.get(
        'https://finnhub.io/api/v1/search',
        queryParameters: {'q': q, 'token': AppSecrets.finnhubKey},
      );
      final results = res.data['result'] as List? ?? [];
      finnhubResults = results
          .where((r) {
            final type = (r['type'] as String? ?? '').trim();
            return _acceptedTypes.contains(type) || type.isEmpty;
          })
          .take(25)
          .map<Map<String, String>>((r) {
            final rawSymbol = r['symbol'] as String? ?? '';
            final exchange = _parseExchange(rawSymbol, r['primaryExchange']);
            return {
              'symbol': rawSymbol,
              'company': r['description'] ?? '',
              'exchange': exchange,
              'type': r['type'] ?? '',
            };
          })
          .toList();
    } catch (e) {
      debugPrint('SEARCH ERROR (Finnhub): $e');
    }

    // 3. Yahoo Finance fallback for Indian stocks when Finnhub returns nothing
    //    or when the query looks like an Indian ticker (no dot suffix)
    List<Map<String, String>> yahooResults = [];
    final looksIndian = !q.contains('.') &&
        (finnhubResults.isEmpty ||
            finnhubResults.every(
                (r) => r['exchange'] != 'NSE' && r['exchange'] != 'BSE'));
    if (looksIndian) {
      yahooResults = await _yahooSearch(q);
    }

    // 4. Merge: known first, then Yahoo, then Finnhub — deduplicate by symbol
    final seen = <String>{};
    final merged = <Map<String, String>>[];
    for (final item in [...knownMatches, ...yahooResults, ...finnhubResults]) {
      final sym = (item['symbol'] ?? '').toUpperCase();
      if (seen.add(sym)) merged.add(item);
    }
    return merged.take(30).toList();
  }

  /// Yahoo Finance symbol search (no API key needed).
  static Future<List<Map<String, String>>> _yahooSearch(String query) async {
    try {
      final res = await _dio.get(
        'https://query1.finance.yahoo.com/v1/finance/search',
        queryParameters: {
          'q': query,
          'quotesCount': '10',
          'newsCount': '0',
          'enableFuzzyQuery': 'false',
          'quotesQueryId': 'tss_match_phrase_query',
        },
        options: Options(headers: {'User-Agent': 'Mozilla/5.0'}),
      );
      final quotes = res.data['quotes'] as List? ?? [];
      return quotes.where((q) {
        final type = (q['quoteType'] as String? ?? '').toUpperCase();
        return type == 'EQUITY' || type == 'ETF' || type == 'MUTUALFUND';
      }).map<Map<String, String>>((q) {
        final sym = (q['symbol'] as String? ?? '');
        final exch = _parseExchange(sym, q['exchange']);
        return {
          'symbol': sym,
          'company': q['longname'] ?? q['shortname'] ?? sym,
          'exchange': exch,
          'type': q['quoteType'] ?? '',
        };
      }).toList();
    } catch (e) {
      debugPrint('SEARCH ERROR (Yahoo): $e');
      return [];
    }
  }

  // ── Get live quote (Traffic Cop) ──────────────────────────
  static Future<StockQuote?> getQuote(String symbol, String exchange) async {
    try {
      // 1. ROUTE NSE STOCKS TO YAHOO
      if (exchange == 'NSE' || symbol.endsWith('.NS')) {
        final cleanSymbol = symbol.replaceAll('.NS', '');
        return _getYahooQuote('$cleanSymbol.NS', 'NSE');
      }

      // 2. ROUTE BSE STOCKS TO YAHOO
      if (exchange == 'BSE' || symbol.endsWith('.BO')) {
        final cleanSymbol = symbol.replaceAll('.BO', '');
        return _getYahooQuote('$cleanSymbol.BO', 'BSE');
      }

      // 3. ROUTE US STOCKS TO FINNHUB
      final ticker = _toFinnhubTicker(symbol, exchange);
      final res = await _dio.get(
        'https://finnhub.io/api/v1/quote',
        queryParameters: {'symbol': ticker, 'token': AppSecrets.finnhubKey},
      );
      if (res.data['c'] == null || res.data['c'] == 0) return null;
      return StockQuote.fromFinnhub(symbol, exchange, res.data);
    } catch (e) {
      print('QUOTE ERROR: $e');
      return null;
    }
  }

  // ── Get company profile ───────────────────────────────────
  static Future<Map<String, dynamic>?> getCompanyProfile(
      String symbol, String exchange) async {
    try {
      final ticker = _toFinnhubTicker(symbol, exchange);
      final res = await _dio.get(
        'https://finnhub.io/api/v1/stock/profile2',
        queryParameters: {'symbol': ticker, 'token': AppSecrets.finnhubKey},
      );
      return res.data;
    } catch (e) {
      print('PROFILE ERROR: $e');
      return null;
    }
  }

  // ── Get historical candles (Alpha Vantage) ────────────────
  static Future<List<Map<String, dynamic>>> getCandles(
    String symbol,
    String exchange, {
    String interval = 'daily',
  }) async {
    try {
      final cleanSymbol = symbol.replaceAll('.NS', '').replaceAll('.BO', '');
      final ticker = (exchange == 'NSE' ||
              exchange == 'BSE' ||
              symbol.endsWith('.NS') ||
              symbol.endsWith('.BO'))
          ? '$cleanSymbol.BSE'
          : symbol;

      final fn =
          interval == 'intraday' ? 'TIME_SERIES_INTRADAY' : 'TIME_SERIES_DAILY';
      final queryParams = <String, String>{
        'function': fn,
        'symbol': ticker,
        'apikey': AppSecrets.alphaKey,
        'outputsize': 'compact',
      };
      if (interval == 'intraday') queryParams['interval'] = '5min';

      final res = await _dio.get(
        'https://www.alphavantage.co/query',
        queryParameters: queryParams,
      );

      final key =
          interval == 'intraday' ? 'Time Series (5min)' : 'Time Series (Daily)';
      final series = res.data[key] as Map<String, dynamic>? ?? {};

      return series.entries.take(90).map((e) {
        final v = e.value as Map<String, dynamic>;
        return {
          'date': e.key,
          'open': double.tryParse(v['1. open'] ?? '0') ?? 0,
          'high': double.tryParse(v['2. high'] ?? '0') ?? 0,
          'low': double.tryParse(v['3. low'] ?? '0') ?? 0,
          'close': double.tryParse(v['4. close'] ?? '0') ?? 0,
          'volume': int.tryParse(v['5. volume'] ?? '0') ?? 0,
        };
      }).toList();
    } catch (e) {
      print('CHART ERROR: $e');
      return [];
    }
  }

  // ── Yahoo Finance quote (primary: v7/quote, fallback: v8/chart) ──────────
  static Future<StockQuote?> _getYahooQuote(
      String yahooTicker, String exchange) async {
    // Try v7/quote first — most reliable for current price
    try {
      final res = await _dio.get(
        'https://query1.finance.yahoo.com/v7/finance/quote',
        queryParameters: {
          'symbols': yahooTicker,
          'fields':
              'regularMarketPrice,regularMarketPreviousClose,regularMarketOpen,regularMarketDayHigh,regularMarketDayLow,regularMarketVolume,fiftyTwoWeekHigh,fiftyTwoWeekLow,longName,shortName,regularMarketChangePercent'
        },
        options: Options(headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          'Accept': 'application/json',
        }),
      );

      final quoteList = res.data?['quoteResponse']?['result'] as List?;
      if (quoteList != null && quoteList.isNotEmpty) {
        final q = quoteList[0] as Map<String, dynamic>;
        final lastPrice = _toDouble(q['regularMarketPrice']);
        final prevClose = _toDouble(q['regularMarketPreviousClose']);
        double changePct = _toDouble(q['regularMarketChangePercent']);
        if (changePct == 0 && prevClose > 0) {
          changePct = ((lastPrice - prevClose) / prevClose) * 100;
        }
        if (lastPrice > 0) {
          return StockQuote(
            symbol: yahooTicker,
            exchange: exchange,
            company: (q['longName'] ?? q['shortName'] ?? yahooTicker) as String,
            lastPrice: lastPrice,
            open: _toDouble(q['regularMarketOpen']),
            high: _toDouble(q['regularMarketDayHigh']),
            low: _toDouble(q['regularMarketDayLow']),
            closePrev: prevClose,
            changePct: changePct,
            volume: (q['regularMarketVolume'] ?? 0) as int,
            wk52High: _toDouble(q['fiftyTwoWeekHigh']),
            wk52Low: _toDouble(q['fiftyTwoWeekLow']),
            updatedAt: DateTime.now(),
          );
        }
      }
    } catch (e) {
      debugPrint('YAHOO v7 ERROR for $yahooTicker: $e');
    }

    // Fallback: v8/chart endpoint
    try {
      final res = await _dio.get(
        'https://query1.finance.yahoo.com/v8/finance/chart/$yahooTicker',
        options: Options(headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        }),
      );
      final result = res.data?['chart']?['result'];
      if (result == null || (result as List).isEmpty) return null;
      final meta = result[0]['meta'] as Map<String, dynamic>? ?? {};

      final lastPrice = _toDouble(meta['regularMarketPrice']);
      final prevClose =
          _toDouble(meta['chartPreviousClose'] ?? meta['previousClose']);
      double changePct = 0;
      if (prevClose > 0 && lastPrice > 0) {
        changePct = ((lastPrice - prevClose) / prevClose) * 100;
      }
      if (lastPrice == 0) return null;

      return StockQuote(
        symbol: yahooTicker,
        exchange: exchange,
        company:
            (meta['longName'] ?? meta['shortName'] ?? yahooTicker) as String,
        lastPrice: lastPrice,
        open: _toDouble(meta['regularMarketOpen']),
        high: _toDouble(meta['regularMarketDayHigh']),
        low: _toDouble(meta['regularMarketDayLow']),
        closePrev: prevClose,
        changePct: changePct,
        volume: (meta['regularMarketVolume'] ?? 0) is int
            ? meta['regularMarketVolume'] as int
            : (meta['regularMarketVolume'] ?? 0).toInt(),
        wk52High: _toDouble(meta['fiftyTwoWeekHigh']),
        wk52Low: _toDouble(meta['fiftyTwoWeekLow']),
        updatedAt: DateTime.now(),
      );
    } catch (e) {
      debugPrint('YAHOO v8 ERROR for $yahooTicker: $e');
      return null;
    }
  }

  /// Safe double conversion for Yahoo's mixed number types
  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  // ── Helpers ───────────────────────────────────────────────
  static String _toFinnhubTicker(String symbol, String exchange) {
    switch (exchange) {
      case 'NSE':
        return '$symbol.NS';
      case 'BSE':
        return '$symbol.BO';
      default:
        return symbol;
    }
  }

  static String _parseExchange(String symbol, [dynamic primaryExchange]) {
    final sym = symbol.toUpperCase();
    final exch = (primaryExchange as String? ?? '').toUpperCase();

    if (sym.endsWith('.NS')) return 'NSE';
    if (sym.endsWith('.BO')) return 'BSE';
    if (sym.contains('.L')) return 'LSE';
    if (sym.endsWith('.SI')) return 'SGX';
    if (sym.endsWith('.HK')) return 'HKEX';

    if (exch.contains('NSE') || exch.contains('NATIONAL STOCK')) return 'NSE';
    if (exch.contains('BSE') || exch.contains('BOMBAY')) return 'BSE';
    if (exch.contains('LONDON')) return 'LSE';
    if (exch.contains('NASDAQ')) return 'NASDAQ';
    if (exch.contains('NYSE')) return 'NYSE';

    return 'NASDAQ';
  }
}
