import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../services/supabase_service.dart';

class WALinkScreen extends StatefulWidget {
  const WALinkScreen({super.key});
  @override
  State<WALinkScreen> createState() => _WALinkScreenState();
}

class _WALinkScreenState extends State<WALinkScreen> {
  final _ctrl = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final num = _ctrl.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (num.length < 10) {
      setState(() => _error = 'Enter a valid WhatsApp number with country code');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await SupabaseService.linkWhatsApp('+$num');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('WhatsApp linked successfully! 🎉')),
        );
        context.pop();
      }
    } catch (e) {
      setState(() { _error = e.toString(); _saving = false; });
    }
  }

  Future<void> _openWhatsApp() async {
    final uri = Uri.parse('https://wa.me/');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Link WhatsApp')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Illustration
              Center(
                child: Container(
                  width: 100, height: 100,
                  decoration: BoxDecoration(
                    color: Color(0xFF25D366).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Center(
                    child: Text('💬', style: TextStyle(fontSize: 44)),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'Get alerts on WhatsApp',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter your WhatsApp number. FinQ will send you real-time stock alerts directly to your WhatsApp.',
                style: TextStyle(
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),

              const Text('WhatsApp Number', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: _ctrl,
                keyboardType: TextInputType.phone,
                autofocus: true,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                decoration: const InputDecoration(
                  hintText: '919876543210',
                  prefixText: '+',
                  prefixStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  helperText: 'Include country code (e.g. 91 for India)',
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 13)),
              ],

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  child: _saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : const Text('Link WhatsApp'),
                ),
              ),

              const SizedBox(height: 32),

              // Steps info card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.black.withOpacity(0.07)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('How it works', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 12),
                    _step('1', 'Enter your WhatsApp number above'),
                    _step('2', 'FinQ sends alerts when your rules trigger'),
                    _step('3', 'Reply STOP anytime to pause alerts'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(String n, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(
              color: Color(0xFF25D366).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(n, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF25D366))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
