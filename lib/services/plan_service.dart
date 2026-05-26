import '../models/plan.dart';
import 'supabase_service.dart';

class PlanService {
  static PlanLimits _limits = PlanLimits.free;

  static PlanLimits get limits => _limits;
  static Plan       get plan   => _limits.plan;
  static bool       get isPro  => _limits.isPro;

  /// Call once at app start (after Supabase init) to load the user's plan.
  static Future<PlanLimits> load() async {
    try {
      if (!SupabaseService.isLoggedIn) {
        _limits = PlanLimits.free;
        return _limits;
      }
      final profile = await SupabaseService.getProfile();
      final p = Plan.fromValue(profile?['plan']);
      _limits = PlanLimits.forPlan(p);
      return _limits;
    } catch (_) {
      _limits = PlanLimits.free;
      return _limits;
    }
  }

  /// Force-set locally (e.g. after purchase or for testing)
  static void set(PlanLimits l) => _limits = l;

  static bool canAddWatchlist(int current) => current < _limits.maxWatchlist;
  static bool canAddAlert(int current)     => current < _limits.maxAlerts;

  /// Upgrades plan in Supabase and refreshes local cache.
  static Future<void> upgradePlan(Plan p) async {
    await SupabaseService.updateProfile({'plan': p.value});
    _limits = PlanLimits.forPlan(p);
  }

  /// Call after sign-in to make sure limits are fresh.
  static Future<void> reload() => load();

  /// Cancels the current paid plan — sets profile back to free in Supabase
  /// and clears the local cache immediately so all feature gates trip instantly.
  static Future<void> cancelPlan() async {
    await SupabaseService.updateProfile({
      'plan': Plan.free.value,
      'plan_cancelled_at': DateTime.now().toIso8601String(),
    });
    _limits = PlanLimits.free;
  }
}
