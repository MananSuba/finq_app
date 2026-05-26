import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../services/plan_service.dart';
import '../../services/supabase_service.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Login fields
  final _loginEmailCtrl    = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  // Register fields
  final _regEmailCtrl    = TextEditingController();
  final _regPasswordCtrl = TextEditingController();
  final _regConfirmCtrl  = TextEditingController();

  bool _loginLoading   = false;
  bool _regLoading     = false;
  bool _loginObscure   = true;
  bool _regObscure     = true;
  bool _regConfObscure = true;
  String? _loginError;
  String? _regError;
  String? _regSuccess;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {
          _loginError  = null;
          _regError    = null;
          _regSuccess  = null;
        }));
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginEmailCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _regEmailCtrl.dispose();
    _regPasswordCtrl.dispose();
    _regConfirmCtrl.dispose();
    super.dispose();
  }

  // ── LOGIN ────────────────────────────────────────────────
  Future<void> _login() async {
    final email    = _loginEmailCtrl.text.trim();
    final password = _loginPasswordCtrl.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _loginError = 'Enter a valid email address');
      return;
    }
    if (password.length < 6) {
      setState(() => _loginError = 'Password must be at least 6 characters');
      return;
    }
    setState(() { _loginLoading = true; _loginError = null; });
    try {
      await SupabaseService.signInWithEmail(email, password);
      await PlanService.reload();
      if (mounted) context.go('/');
    } catch (e) {
      setState(() {
        _loginError  = _friendlyError(e.toString());
        _loginLoading = false;
      });
    }
  }

  // ── REGISTER ─────────────────────────────────────────────
  Future<void> _register() async {
    final email    = _regEmailCtrl.text.trim();
    final password = _regPasswordCtrl.text;
    final confirm  = _regConfirmCtrl.text;

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _regError = 'Enter a valid email address');
      return;
    }
    if (password.length < 6) {
      setState(() => _regError = 'Password must be at least 6 characters');
      return;
    }
    if (password != confirm) {
      setState(() => _regError = 'Passwords do not match');
      return;
    }
    setState(() { _regLoading = true; _regError = null; _regSuccess = null; });
    try {
      final res = await SupabaseService.registerWithEmail(email, password);
      // If Supabase returns a session immediately (email confirm disabled)
      if (res.session != null) {
        await PlanService.reload();
        if (mounted) context.go('/');
      } else {
        // Email confirmation required
        setState(() {
          _regSuccess  = 'Account created! Check your email to confirm.';
          _regLoading  = false;
        });
      }
    } catch (e) {
      setState(() {
        _regError   = _friendlyError(e.toString());
        _regLoading = false;
      });
    }
  }

  String _friendlyError(String raw) {
    if (raw.contains('Invalid login credentials')) return 'Incorrect email or password.';
    if (raw.contains('Email not confirmed'))        return 'Please confirm your email first.';
    if (raw.contains('User already registered'))    return 'This email is already registered.';
    if (raw.contains('Password should be'))         return 'Password is too weak.';
    return raw.replaceFirst('Exception: ', '');
  }

  // ── BUILD ─────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              // Brand
              Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
                ),
                child: const Center(
                  child: Text('📈', style: TextStyle(fontSize: 30)),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'FinQ',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1),
              ),
              const SizedBox(height: 6),
              Text(
                'AI-powered stock alerts\non WhatsApp',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 16,
                    height: 1.4),
              ),

              const SizedBox(height: 36),

              // Tab bar
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white54,
                  labelStyle: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14),
                  tabs: const [
                    Tab(text: 'Login'),
                    Tab(text: 'Register'),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _loginTab(),
                    _registerTab(),
                  ],
                ),
              ),

              Center(
                child: Text(
                  'By continuing you agree to our Terms & Privacy Policy',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.2), fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ── LOGIN TAB ─────────────────────────────────────────────
  Widget _loginTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Email'),
          const SizedBox(height: 8),
          _emailField(_loginEmailCtrl, 'you@example.com'),
          const SizedBox(height: 16),
          _label('Password'),
          const SizedBox(height: 8),
          _passwordField(
            _loginPasswordCtrl,
            'Enter your password',
            _loginObscure,
            () => setState(() => _loginObscure = !_loginObscure),
          ),
          if (_loginError != null) ...[
            const SizedBox(height: 14),
            _errorBox(_loginError!),
          ],
          const SizedBox(height: 24),
          _submitButton(
            label: 'Login →',
            loading: _loginLoading,
            onTap: _login,
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () => _tabController.animateTo(1),
              child: Text(
                "Don't have an account? Register",
                style: TextStyle(
                    color: Colors.white.withOpacity(0.45), fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── REGISTER TAB ──────────────────────────────────────────
  Widget _registerTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Email'),
          const SizedBox(height: 8),
          _emailField(_regEmailCtrl, 'you@example.com'),
          const SizedBox(height: 16),
          _label('Password'),
          const SizedBox(height: 8),
          _passwordField(
            _regPasswordCtrl,
            'Min. 6 characters',
            _regObscure,
            () => setState(() => _regObscure = !_regObscure),
          ),
          const SizedBox(height: 16),
          _label('Confirm Password'),
          const SizedBox(height: 8),
          _passwordField(
            _regConfirmCtrl,
            'Re-enter password',
            _regConfObscure,
            () => setState(() => _regConfObscure = !_regConfObscure),
          ),
          if (_regError != null) ...[
            const SizedBox(height: 14),
            _errorBox(_regError!),
          ],
          if (_regSuccess != null) ...[
            const SizedBox(height: 14),
            _successBox(_regSuccess!),
          ],
          const SizedBox(height: 24),
          _submitButton(
            label: 'Create Account →',
            loading: _regLoading,
            onTap: _register,
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () => _tabController.animateTo(0),
              child: Text(
                'Already have an account? Login',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.45), fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── SHARED WIDGETS ────────────────────────────────────────
  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
            color: Colors.white60, fontSize: 13, fontWeight: FontWeight.w600),
      );

  Widget _emailField(TextEditingController ctrl, String hint) => TextField(
        controller: ctrl,
        keyboardType: TextInputType.emailAddress,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        decoration: _inputDec(hint),
      );

  Widget _passwordField(
    TextEditingController ctrl,
    String hint,
    bool obscure,
    VoidCallback toggle,
  ) =>
      TextField(
        controller: ctrl,
        obscureText: obscure,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        decoration: _inputDec(hint).copyWith(
          suffixIcon: IconButton(
            onPressed: toggle,
            icon: Icon(
              obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: Colors.white38,
              size: 20,
            ),
          ),
        ),
      );

  InputDecoration _inputDec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.25)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.07),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
        ),
      );

  Widget _errorBox(String msg) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.danger.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded,
              color: AppTheme.danger, size: 16),
          const SizedBox(width: 8),
          Expanded(
              child: Text(msg,
                  style: const TextStyle(color: AppTheme.danger, fontSize: 13))),
        ]),
      );

  Widget _successBox(String msg) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.success.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.success.withOpacity(0.3)),
        ),
        child: Row(children: [
          const Icon(Icons.check_circle_outline_rounded,
              color: AppTheme.success, size: 16),
          const SizedBox(width: 8),
          Expanded(
              child: Text(msg,
                  style: const TextStyle(
                      color: AppTheme.success, fontSize: 13))),
        ]),
      );

  Widget _submitButton({
    required String label,
    required bool loading,
    required VoidCallback onTap,
  }) =>
      SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: loading ? null : onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2.5))
              : Text(label),
        ),
      );
}
