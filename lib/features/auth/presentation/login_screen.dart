import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../presentation/auth_providers.dart';

/// Email + password sign-in screen.
///
/// Desktop (≥ 800px): split panel — brand gradient left, form right.
/// Mobile: single-column centered form.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey        = GlobalKey<FormState>();
  final _emailCtrl      = TextEditingController();
  final _passwordCtrl   = TextEditingController();
  bool  _showPassword   = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(loginControllerProvider.notifier).signIn(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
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

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(child: _BrandPanel()),
            Expanded(child: _FormPanel(
              formKey:      _formKey,
              emailCtrl:    _emailCtrl,
              passwordCtrl: _passwordCtrl,
              showPassword: _showPassword,
              isLoading:    isLoading,
              onTogglePass: () => setState(() => _showPassword = !_showPassword),
              onSubmit:     _submit,
            )),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: _FormPanel(
                formKey:      _formKey,
                emailCtrl:    _emailCtrl,
                passwordCtrl: _passwordCtrl,
                showPassword: _showPassword,
                isLoading:    isLoading,
                onTogglePass: () =>
                    setState(() => _showPassword = !_showPassword),
                onSubmit: _submit,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Brand panel (left side on desktop)
// ────────────────────────────────────────────────────────────────────────────

class _BrandPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primary,
            colorScheme.tertiary,
          ],
        ),
      ),
      // SingleChildScrollView prevents the 'RenderFlex overflowed' assertion
      // that fires on short browser viewports (the 51-pixel overflow in the
      // web debug console).
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Logo mark
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.people_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 40),

            Text(
              'HR System',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),

            Text(
              'Manage your workforce,\neffortlessly.',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: 48),

            // Feature bullets
            for (final item in _features)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.$1, color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      item.$2,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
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

  static const _features = [
    (Icons.fact_check_outlined,   'Attendance & leave management'),
    (Icons.bar_chart_outlined,    'Performance tracking'),
    (Icons.payments_outlined,     'Payroll & expense claims'),
    (Icons.shield_outlined,       'Role-based access control'),
  ];
}

// ────────────────────────────────────────────────────────────────────────────
// Form panel (right side on desktop, full page on mobile)
// ────────────────────────────────────────────────────────────────────────────

class _FormPanel extends StatelessWidget {
  const _FormPanel({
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
    final colorScheme = Theme.of(context).colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 800;

    Widget content = Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          if (!isWide) ...[
            Icon(
              Icons.people_rounded,
              size: 48,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 20),
          ],
          Text(
            'Welcome back',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Sign in with your work account to continue.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 32),

          // Email
          TextFormField(
            controller: emailCtrl,
            decoration: const InputDecoration(
              labelText: 'Work email',
              prefixIcon: Icon(Icons.alternate_email),
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter your work email.';
              if (!v.contains('@')) return 'Enter a valid email address.';
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Password
          TextFormField(
            controller: passwordCtrl,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  showPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: onTogglePass,
                tooltip: showPassword ? 'Hide password' : 'Show password',
              ),
            ),
            obscureText: !showPassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onSubmit(),
            validator: (v) => (v == null || v.length < 6)
                ? 'Password must be at least 6 characters.'
                : null,
          ),
          const SizedBox(height: 8),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {},   // placeholder — extend later
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: 20),

          // Submit
          FilledButton(
            onPressed: isLoading ? null : onSubmit,
            child: isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Sign in'),
          ),
        ],
      ),
    );

    if (isWide) {
      // Centered card in the right panel
      return Container(
        color: colorScheme.surface,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(48),
              child: content,
            ),
          ),
        ),
      );
    }

    return content;
  }
}
