import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/theme/app_theme.dart';
import '../presentation/auth_providers.dart';

// ══════════════════════════════════════════════════════════════════════════════
//  Login screen  —  60/30/10 palette
//
//  60%  Cloud White  → right panel / mobile background
//  30%  Cobalt       → left brand panel (desktop), mobile app bar strip
//  10%  Sunshine     → "Sign in" CTA button
// ══════════════════════════════════════════════════════════════════════════════

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey      = GlobalKey<FormState>();
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool  _showPassword = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(loginControllerProvider.notifier).signIn(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    // Surface errors as a snack bar.
    ref.listen(loginControllerProvider, (_, next) {
      if (next.hasError) {
        final msg = switch (next.error) {
          Failure f => f.message,
          _         => 'Sign-in failed. Please try again.',
        };
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      }
    });

    final isLoading = ref.watch(loginControllerProvider).isLoading;
    final isWide    = MediaQuery.sizeOf(context).width >= 800;

    return Scaffold(
      backgroundColor: AppColors.cloudWhite,
      body: isWide
          ? _WideLayout(
              formKey:      _formKey,
              emailCtrl:    _emailCtrl,
              passwordCtrl: _passwordCtrl,
              showPassword: _showPassword,
              isLoading:    isLoading,
              onTogglePass: () =>
                  setState(() => _showPassword = !_showPassword),
              onSubmit: _submit,
            )
          : _NarrowLayout(
              formKey:      _formKey,
              emailCtrl:    _emailCtrl,
              passwordCtrl: _passwordCtrl,
              showPassword: _showPassword,
              isLoading:    isLoading,
              onTogglePass: () =>
                  setState(() => _showPassword = !_showPassword),
              onSubmit: _submit,
            ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Wide layout  (≥ 800 px)
//  Left 50% = Cobalt brand panel   |   Right 50% = Cloud White form panel
// ══════════════════════════════════════════════════════════════════════════════

class _WideLayout extends StatelessWidget {
  const _WideLayout({
    required this.formKey,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.showPassword,
    required this.isLoading,
    required this.onTogglePass,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool showPassword;
  final bool isLoading;
  final VoidCallback onTogglePass;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // ── Left: 30% Cobalt brand panel ──────────────────────────────
        const Expanded(child: _BrandPanel()),

        // ── Right: 60% Cloud White form panel ─────────────────────────
        Expanded(
          child: Container(
            color: AppColors.cloudWhite,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(48),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _FormCard(
                    formKey:      formKey,
                    emailCtrl:    emailCtrl,
                    passwordCtrl: passwordCtrl,
                    showPassword: showPassword,
                    isLoading:    isLoading,
                    onTogglePass: onTogglePass,
                    onSubmit:     onSubmit,
                    isWide:       true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Narrow layout  (< 800 px)
// ══════════════════════════════════════════════════════════════════════════════

class _NarrowLayout extends StatelessWidget {
  const _NarrowLayout({
    required this.formKey,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.showPassword,
    required this.isLoading,
    required this.onTogglePass,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool showPassword;
  final bool isLoading;
  final VoidCallback onTogglePass;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Cobalt strip at the top with logo — keeps 30% Cobalt visible.
        _NarrowHeader(),

        // Form fills the rest of the Cloud White area.
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _FormCard(
                  formKey:      formKey,
                  emailCtrl:    emailCtrl,
                  passwordCtrl: passwordCtrl,
                  showPassword: showPassword,
                  isLoading:    isLoading,
                  onTogglePass: onTogglePass,
                  onSubmit:     onSubmit,
                  isWide:       false,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Cobalt narrow header (mobile) ─────────────────────────────────────────────

class _NarrowHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.cobalt,
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 24,
        left: 24,
        right: 24,
        bottom: 28,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.sunshine,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.people_rounded,
              color: AppColors.sunshineOnBtn,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'HR System',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Workforce management',
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Brand panel  (desktop left side — full Cobalt)
// ══════════════════════════════════════════════════════════════════════════════

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  static const _features = [
    (Icons.fact_check_outlined,   'Attendance & leave tracking'),
    (Icons.bar_chart_outlined,    'Performance management'),
    (Icons.payments_outlined,     'Payroll & expense claims'),
    (Icons.shield_outlined,       'Role-based access control'),
    (Icons.people_outline,        'Employee directory & profiles'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.cobalt,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(52),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Logo + wordmark ─────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.sunshine,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.people_rounded,
                    color: AppColors.sunshineOnBtn,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  'HR System',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 52),

            // ── Headline ────────────────────────────────────────────
            Text(
              'Manage your\nworkforce,\neffortlessly.',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 36,
                fontWeight: FontWeight.w700,
                height: 1.25,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'One platform for HR, managers, and employees.',
              style: GoogleFonts.inter(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 15,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 48),

            // ── Feature list ────────────────────────────────────────
            for (final f in _features)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Icon(f.$1, color: AppColors.sunshine, size: 18),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      f.$2,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 48),

            // ── Footer tagline ───────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_outlined,
                      color: AppColors.sunshine, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Firebase-powered · Real-time · Secure',
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Form card  (shared between wide and narrow)
// ══════════════════════════════════════════════════════════════════════════════

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.formKey,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.showPassword,
    required this.isLoading,
    required this.onTogglePass,
    required this.onSubmit,
    required this.isWide,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool showPassword;
  final bool isLoading;
  final VoidCallback onTogglePass;
  final VoidCallback onSubmit;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Greeting ──────────────────────────────────────────────
          Text(
            'Welcome back',
            style: GoogleFonts.poppins(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sign in to your work account to continue.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 36),

          // ── Email ─────────────────────────────────────────────────
          _FieldLabel(label: 'Work email'),
          const SizedBox(height: 6),
          TextFormField(
            controller: emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.onSurface),
            decoration: const InputDecoration(
              hintText: 'you@company.com',
              prefixIcon: Icon(Icons.alternate_email_rounded, size: 18),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter your email.';
              if (!v.contains('@')) return 'Enter a valid email address.';
              return null;
            },
          ),
          const SizedBox(height: 20),

          // ── Password ──────────────────────────────────────────────
          _FieldLabel(label: 'Password'),
          const SizedBox(height: 6),
          TextFormField(
            controller: passwordCtrl,
            obscureText: !showPassword,
            textInputAction: TextInputAction.done,
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.onSurface),
            onFieldSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              hintText: '••••••••',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
              suffixIcon: IconButton(
                icon: Icon(
                  showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
                tooltip: showPassword ? 'Hide password' : 'Show password',
                onPressed: onTogglePass,
              ),
            ),
            validator: (v) => (v == null || v.length < 6)
                ? 'Password must be at least 6 characters.'
                : null,
          ),

          // ── Forgot password ───────────────────────────────────────
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {},
              style: TextButton.styleFrom(
                foregroundColor: AppColors.cobaltLight,
                padding: const EdgeInsets.symmetric(
                    horizontal: 4, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Forgot password?',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.cobaltLight,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ── CTA  (10% Sunshine) ───────────────────────────────────
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: isLoading ? null : onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.sunshine,
                foregroundColor: AppColors.sunshineOnBtn,
                disabledBackgroundColor:
                    AppColors.sunshine.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: isLoading
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.sunshineOnBtn,
                      ),
                    )
                  : Text(
                      'Sign in',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: AppColors.sunshineOnBtn,
                      ),
                    ),
            ),
          ),

          // ── Divider + demo note ───────────────────────────────────
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(child: Divider(color: AppColors.outlineVariant)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'HR System · v1.0',
                  style: GoogleFonts.inter(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ),
              Expanded(child: Divider(color: AppColors.outlineVariant)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Field label helper ────────────────────────────────────────────────────────

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.onSurface,
        letterSpacing: 0.1,
      ),
    );
  }
}
