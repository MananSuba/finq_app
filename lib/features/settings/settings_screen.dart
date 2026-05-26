import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../models/plan.dart';
import '../../services/plan_service.dart';
import '../../services/supabase_service.dart';

final profileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  return SupabaseService.getProfile();
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 60),
        children: [
          // Profile header
          profile.when(
            loading: () => const _ProfileHeaderSkeleton(),
            error: (_, __) => const SizedBox.shrink(),
            data: (p) => _ProfileHeader(profile: p),
          ),

          const SizedBox(height: 8),

          // WhatsApp section
          _SectionHeader('Notifications'),
          _SettingsTile(
            icon: Icons.chat_rounded,
            iconColor: const Color(0xFF25D366),
            title: 'Link WhatsApp',
            subtitle: 'Receive alerts on WhatsApp',
            onTap: () => context.push('/link-whatsapp').then((_) => ref.invalidate(profileProvider)),
          ),

          const SizedBox(height: 8),

          // App section
          _SectionHeader('App'),
          _SettingsTile(
            icon: Icons.share_rounded,
            iconColor: AppTheme.primary,
            title: 'Share FinQ',
            subtitle: 'Tell friends about stock alerts',
            onTap: () => Share.share('Check out FinQ — AI-powered stock alerts on WhatsApp! 📈'),
          ),
          _SettingsTile(
            icon: Icons.star_rounded,
            iconColor: const Color(0xFFFFB800),
            title: 'Rate the App',
            subtitle: 'Love FinQ? Leave a review',
            onTap: () async {
              final uri = Uri.parse('https://play.google.com/store');
              if (await canLaunchUrl(uri)) await launchUrl(uri);
            },
          ),
          _SettingsTile(
            icon: Icons.help_outline_rounded,
            iconColor: Colors.grey,
            title: 'Help & Support',
            subtitle: 'FAQs and contact us',
            onTap: () async {
              final uri = Uri.parse('mailto:support@finq.in');
              if (await canLaunchUrl(uri)) await launchUrl(uri);
            },
          ),

          const SizedBox(height: 8),

          // Legal
          _SectionHeader('Legal'),
          _SettingsTile(
            icon: Icons.privacy_tip_outlined,
            iconColor: Colors.grey,
            title: 'Privacy Policy',
            onTap: () async {
              final uri = Uri.parse('https://finq.in/privacy');
              if (await canLaunchUrl(uri)) await launchUrl(uri);
            },
          ),
          _SettingsTile(
            icon: Icons.description_outlined,
            iconColor: Colors.grey,
            title: 'Terms of Service',
            onTap: () async {
              final uri = Uri.parse('https://finq.in/terms');
              if (await canLaunchUrl(uri)) await launchUrl(uri);
            },
          ),

          const SizedBox(height: 8),

          // Subscription management (only for paid users)
          if (PlanService.plan != Plan.free) ...[
            _SectionHeader('Subscription'),
            _SettingsTile(
              icon: Icons.workspace_premium_rounded,
              iconColor: const Color(0xFFFFB800),
              title: 'Manage Plan',
              subtitle: 'Currently on ${PlanService.plan.name} plan',
              onTap: () => context.push('/premium'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton.icon(
                onPressed: () => _confirmCancel(context, ref),
                icon: const Icon(Icons.cancel_outlined,
                    color: AppTheme.danger, size: 18),
                label: const Text('Cancel Subscription',
                    style: TextStyle(
                        color: AppTheme.danger, fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  side: BorderSide(color: AppTheme.danger.withOpacity(0.35)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          const SizedBox(height: 24),

          // Sign out
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: () => _confirmSignOut(context, ref),
              icon: const Icon(Icons.logout_rounded, color: AppTheme.danger),
              label: const Text('Sign Out',
                  style: TextStyle(
                      color: AppTheme.danger, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppTheme.danger.withOpacity(0.3)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),

          const SizedBox(height: 16),
          const Center(
            child: Text('FinQ v1.0.0',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
    if (confirmed != true) return;
    try {
      await PlanService.cancelPlan();
      ref.invalidate(profileProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Subscription cancelled. You are now on Free plan.'),
          backgroundColor: AppTheme.danger,
          duration: Duration(seconds: 3),
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'),
              backgroundColor: AppTheme.danger),
        );
      }
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sign Out?'),
        content: const Text('You will be logged out of your account.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out',
                style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await SupabaseService.signOut();
      if (context.mounted) context.go('/auth');
    }
  }
}

// ── PROFILE HEADER ────────────────────────────────────────────────────────────
class _ProfileHeader extends StatelessWidget {
  final Map<String, dynamic>? profile;
  const _ProfileHeader({this.profile});

  @override
  Widget build(BuildContext context) {
    // Use email from current Supabase session (fixes "Unknown" after email login)
    final email = SupabaseService.currentUser?.email ??
        profile?['email'] ??
        'Unknown';
    final waLinked = profile?['wa_linked'] == true;
    final plan = profile?['plan'] ?? 'free';

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primary, Color(0xFF3B7AFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_rounded,
                color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _Badge(
                      label: plan.toUpperCase(),
                      color: plan == 'pro'
                          ? const Color(0xFFFFB800)
                          : Colors.white.withOpacity(0.25),
                    ),
                    const SizedBox(width: 6),
                    if (waLinked)
                      _Badge(
                          label: 'WA Linked',
                          color:
                              const Color(0xFF25D366).withOpacity(0.8)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
      child: Text(label,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700)),
    );
  }
}

class _ProfileHeaderSkeleton extends StatelessWidget {
  const _ProfileHeaderSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      height: 100,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: Theme.of(context)
              .colorScheme
              .onSurface
              .withOpacity(0.45),
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: iconColor),
      ),
      title: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.w500, fontSize: 15)),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.5)))
          : null,
      trailing: Icon(Icons.chevron_right_rounded,
          color: Colors.grey.withOpacity(0.5)),
      onTap: onTap,
    );
  }
}
