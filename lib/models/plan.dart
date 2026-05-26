enum Plan {
  free('free'),
  pro('pro'),
  enterprise('enterprise');

  final String value;
  const Plan(this.value);

  static Plan fromValue(String? v) =>
      Plan.values.firstWhere((e) => e.value == v, orElse: () => Plan.free);
}

class PlanLimits {
  final Plan plan;
  final String name;
  final int maxWatchlist;
  final int maxAlerts;
  final bool whatsappAlerts;
  final bool advancedAlerts;
  final bool sleepScoreWA;
  final bool moodBriefingWA;
  final bool pledgeRadar;
  final bool shadowFii;
  final bool voiceAlerts;
  final bool familyVault;

  const PlanLimits({
    required this.plan,
    required this.name,
    required this.maxWatchlist,
    required this.maxAlerts,
    required this.whatsappAlerts,
    required this.advancedAlerts,
    required this.sleepScoreWA,
    required this.moodBriefingWA,
    required this.pledgeRadar,
    required this.shadowFii,
    required this.voiceAlerts,
    required this.familyVault,
  });

  static const free = PlanLimits(
    plan: Plan.free, name: 'Free',
    maxWatchlist: 5, maxAlerts: 3,
    whatsappAlerts: false, advancedAlerts: false,
    sleepScoreWA: false, moodBriefingWA: false,
    pledgeRadar: false, shadowFii: false,
    voiceAlerts: false, familyVault: false,
  );

  static const pro = PlanLimits(
    plan: Plan.pro, name: 'Pro',
    maxWatchlist: 30, maxAlerts: 30,
    whatsappAlerts: true, advancedAlerts: true,
    sleepScoreWA: true, moodBriefingWA: true,
    pledgeRadar: true, shadowFii: true,
    voiceAlerts: false, familyVault: false,
  );

  static const enterprise = PlanLimits(
    plan: Plan.enterprise, name: 'Enterprise',
    maxWatchlist: 500, maxAlerts: 500,
    whatsappAlerts: true, advancedAlerts: true,
    sleepScoreWA: true, moodBriefingWA: true,
    pledgeRadar: true, shadowFii: true,
    voiceAlerts: true, familyVault: true,
  );

  static PlanLimits forPlan(Plan p) {
    switch (p) {
      case Plan.pro:        return pro;
      case Plan.enterprise: return enterprise;
      default:              return free;
    }
  }

  bool get isPro => plan == Plan.pro || plan == Plan.enterprise;
}
