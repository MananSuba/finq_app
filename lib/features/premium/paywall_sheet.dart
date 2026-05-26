import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';

class PaywallSheet extends StatelessWidget {
  final String feature;
  final String description;
  final IconData icon;

  const PaywallSheet({
    super.key,
    required this.feature,
    required this.description,
    this.icon = Icons.lock_rounded,
  });

  static Future<void> show(
    BuildContext context, {
    required String feature,
    required String description,
    IconData icon = Icons.lock_rounded,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => PaywallSheet(
        feature: feature,
        description: description,
        icon: icon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D0D1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 36, height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),

          // Icon
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFB800), Color(0xFFFF6B00)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, color: Colors.white, size: 30),
          ),
          const SizedBox(height: 16),

          Text(feature,
              style: const TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(description,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.55), fontSize: 14, height: 1.5),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),

          // Benefits
          _benefit(Icons.chat_rounded,         const Color(0xFF25D366), 'WhatsApp alerts on every price move'),
          _benefit(Icons.nightlight_round,     AppTheme.primary,        'Nightly Sleep Score for your portfolio'),
          _benefit(Icons.wb_sunny_rounded,     const Color(0xFFFFB800), 'Morning AI mood briefing on WhatsApp'),
          _benefit(Icons.warning_amber_rounded, AppTheme.danger,         'Pledge Radar — promoter danger alerts'),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity, height: 52,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                context.push('/premium');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              child: const Text('Upgrade to Pro — ₹79/mo'),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Maybe later',
                style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _benefit(IconData icon, Color color, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
