import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../models/plan.dart';
import '../../services/plan_service.dart';

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  Plan _selected = Plan.pro;
  bool _loading  = false;
  bool _yearly   = false;
  bool _cancelling = false;

  Future<void> _upgrade() async {
    setState(() => _loading = true);
    try {
      // In production: integrate Razorpay payment here first
      // await RazorpayService.charge(amount, onSuccess: () => PlanService.upgradePlan(_selected));
      await PlanService.upgradePlan(_selected);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('🎉 Upgraded to ${_selected.name}! All features unlocked.'),
          backgroundColor: AppTheme.success,
          duration: const Duration(seconds: 3),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger));
      }
    }
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel Subscription?'),
        content: const Text(
          'You will immediately lose access to:\n\n'
          '• Sleep Score\n'
          '• Morning Mood Briefing\n'
          '• WhatsApp Alerts\n'
          '• Pledge Radar\n'
          '• Shadow FII Tracker\n\n'
          'Your plan will be downgraded to Free.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Plan'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Cancel',
                style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await PlanService.cancelPlan();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Subscription cancelled. You are now on Free plan.'),
          backgroundColor: AppTheme.danger,
          duration: Duration(seconds: 3),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentPlan = PlanService.plan;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFFFB800), Color(0xFFFF6B00)]),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text('UPGRADE',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1)),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    const Text(
                      'Unlock the full\npower of FinQ',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                          height: 1.2),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'WhatsApp alerts, AI insights,\nSleep Score, Pledge Radar & more.',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 14,
                          height: 1.6),
                    ),
                    const SizedBox(height: 20),

                    // Billing toggle
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          _BillingTab(
                            label: 'Monthly',
                            selected: !_yearly,
                            onTap: () => setState(() => _yearly = false),
                          ),
                          _BillingTab(
                            label: 'Yearly  (Save 25%)',
                            selected: _yearly,
                            onTap: () => setState(() => _yearly = true),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Current plan indicator
                    if (currentPlan != Plan.free)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppTheme.success.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppTheme.success.withOpacity(0.3)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppTheme.success, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'You are on ${currentPlan.name} plan',
                            style: const TextStyle(
                                color: AppTheme.success,
                                fontWeight: FontWeight.w600,
                                fontSize: 13),
                          ),
                        ]),
                      ),

                    // Plan cards
                    Row(children: [
                      _PlanCard(
                        name: 'Pro',
                        monthlyPrice: '₹79',
                        yearlyPrice: '₹699',
                        badge: 'POPULAR',
                        selected: _selected == Plan.pro,
                        yearly: _yearly,
                        isCurrent: currentPlan == Plan.pro,
                        onTap: () => setState(() => _selected = Plan.pro),
                        features: const [
                          '30 stocks & 30 alerts',
                          'WhatsApp price alerts',
                          'AI explanations',
                          'Sleep Score on WA',
                          'Morning mood briefing',
                          'Pledge Radar',
                          'Shadow FII tracker',
                        ],
                      ),
                      const SizedBox(width: 10),
                      _PlanCard(
                        name: 'Enterprise',
                        monthlyPrice: '₹199',
                        yearlyPrice: '₹1,799',
                        badge: 'BEST',
                        selected: _selected == Plan.enterprise,
                        yearly: _yearly,
                        isCurrent: currentPlan == Plan.enterprise,
                        onTap: () => setState(() => _selected = Plan.enterprise),
                        features: const [
                          '500 stocks & unlimited alerts',
                          'Voice alerts (Hindi/Gujarati)',
                          'Family Vault – 5 members',
                          'Priority support',
                          'All Pro features',
                        ],
                      ),
                    ]),
                    const SizedBox(height: 32),

                    // Feature list
                    const Text('What you get',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    _FeatureRow(Icons.chat_rounded, const Color(0xFF25D366),
                        'WhatsApp price alerts', Plan.pro),
                    _FeatureRow(Icons.nightlight_round, AppTheme.primary,
                        'Nightly Sleep Score on WhatsApp', Plan.pro),
                    _FeatureRow(Icons.wb_sunny_rounded, const Color(0xFFFFB800),
                        'Morning AI mood briefing', Plan.pro),
                    _FeatureRow(Icons.warning_amber_rounded, AppTheme.danger,
                        'Pledge Radar — promoter danger alerts', Plan.pro),
                    _FeatureRow(Icons.visibility_rounded, Colors.purple,
                        'Shadow FII tracker', Plan.pro),
                    _FeatureRow(Icons.mic_rounded, Colors.teal,
                        'Voice alerts (WA audio)', Plan.enterprise),
                    _FeatureRow(Icons.group_rounded, AppTheme.success,
                        'Family Vault (5 members)', Plan.enterprise),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _upgrade,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5))
                          : _selected == Plan.pro
                              ? Text(_yearly
                                  ? 'Start Pro — ₹699/yr'
                                  : 'Start Pro — ₹79/mo')
                              : Text(_yearly
                                  ? 'Start Enterprise — ₹1,799/yr'
                                  : 'Start Enterprise — ₹199/mo'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('Cancel anytime · Secure via Razorpay',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.3), fontSize: 11)),

                  // ── Cancel subscription (only visible for paid users) ──
                  if (currentPlan != Plan.free) ...[ 
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _cancelling ? null : () => _confirmCancel(context),
                        icon: _cancelling
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    color: AppTheme.danger, strokeWidth: 2))
                            : const Icon(Icons.cancel_outlined,
                                color: AppTheme.danger, size: 18),
                        label: Text(
                          _cancelling ? 'Cancelling...' : 'Cancel Subscription',
                          style: const TextStyle(
                              color: AppTheme.danger, fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: AppTheme.danger.withOpacity(0.4)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You will immediately lose access to premium features.',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.25), fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillingTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _BillingTab(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white.withOpacity(0.5),
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String name, monthlyPrice, yearlyPrice, badge;
  final bool selected, yearly, isCurrent;
  final VoidCallback onTap;
  final List<String> features;

  const _PlanCard({
    required this.name,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.badge,
    required this.selected,
    required this.yearly,
    required this.isCurrent,
    required this.onTap,
    required this.features,
  });

  @override
  Widget build(BuildContext context) {
    final price = yearly ? yearlyPrice : monthlyPrice;
    final period = yearly ? '/yr' : '/mo';

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primary.withOpacity(0.15)
                : Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppTheme.primary
                  : Colors.white.withOpacity(0.1),
              width: selected ? 1.5 : 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.primary
                        : Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(badge,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .5)),
                ),
                if (isCurrent) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.success.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('ACTIVE',
                        style: TextStyle(
                            color: AppTheme.success,
                            fontSize: 9,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ]),
              const SizedBox(height: 10),
              Text(name,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                Text(price,
                    style: TextStyle(
                        color: selected ? AppTheme.primary : Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                Text(period,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.4), fontSize: 12)),
              ]),
              const SizedBox(height: 12),
              ...features.map((f) => Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(children: [
                      const Icon(Icons.check_circle_rounded,
                          size: 13, color: AppTheme.success),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(f,
                            style:
                                const TextStyle(color: Colors.white, fontSize: 11),
                            maxLines: 2),
                      ),
                    ]),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final Plan requiredPlan;

  const _FeatureRow(this.icon, this.color, this.label, this.requiredPlan);

  @override
  Widget build(BuildContext context) {
    final isUnlocked = PlanService.limits.isPro;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: Colors.white, fontSize: 13))),
          if (isUnlocked &&
              (requiredPlan == Plan.pro ||
                  (requiredPlan == Plan.enterprise &&
                      PlanService.plan == Plan.enterprise)))
            const Icon(Icons.check_circle_rounded,
                color: AppTheme.success, size: 18)
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: requiredPlan == Plan.enterprise
                    ? const Color(0xFFFFB800).withOpacity(0.15)
                    : AppTheme.primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                requiredPlan == Plan.enterprise ? 'ENT' : 'PRO',
                style: TextStyle(
                  color: requiredPlan == Plan.enterprise
                      ? const Color(0xFFFFB800)
                      : AppTheme.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
