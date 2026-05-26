// ============================================================
// lib/app_secrets.dart
// ⚠️  KEEP THIS FILE SECRET — never commit to GitHub!
//     It is listed in .gitignore automatically.
// ============================================================

class AppSecrets {
  // ── Supabase ──────────────────────────────────────────────
  static const supabaseUrl = 'https://pugbnbfkzejflgnfyghr.supabase.co';
  static const supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InB1Z2JuYmZremVqZmxnbmZ5Z2hyIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzk0Mzk3OTYsImV4cCI6MjA5NTAxNTc5Nn0.aajMK-iEohPcRtgELYoEEy-gK9t42ZH8wppU1RuP4yQ';

  // ── Gemini AI ─────────────────────────────────────────────
  static const geminiKey = 'AIzaSyDoAXjAqE5zGaY7Sy3pTUO5Nth03YMsdIs';

  // ── Groq AI (fallback) ────────────────────────────────────
  static const groqKey =
      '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';

  // ── WhatsApp — WasenderAPI ────────────────────────────────
  static const wasenderKey = 'YOUR_WASENDER_API_KEY';

  // ── WhatsApp — Green API (fallback) ───────────────────────
  static const greenToken = 'YOUR_GREEN_TOKEN';
  static const greenInstanceId = 'YOUR_GREEN_INSTANCE_ID';

  // ── Stock Data — Finnhub ──────────────────────────────────
  static const finnhubKey = 'd88qnd1r01qs9ff5q0mgd88qnd1r01qs9ff5q0n0';

  // ── Stock Data — Alpha Vantage ────────────────────────────
  static const alphaKey = '67W68RRN8TIRO44W';
}
