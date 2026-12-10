import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/user_profile.dart';
import 'profile_providers.dart';

/// Top-level profile screen.
///
/// Desktop: 2-column — identity card left, edit form right.
/// Mobile: TabBar with Overview and Edit tabs.
///
/// Route: /profile
///
/// NOTE: AppShell already wraps this in a Scaffold, so we must NOT
/// create another Scaffold here — doing so causes zero-size render boxes
/// and an exception storm on every pointer event.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final isDesktop    = context.isDesktop;

    // Resolve profile once so both branches share the same value.
    final user = ref.watch(currentUserProvider);

    if (isDesktop) {
      // Desktop: single-scroll layout, no tabs needed.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Action bar
          Padding(
            padding: const EdgeInsets.fromLTRB(48, 16, 48, 0),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => context.go('/profile/change-password'),
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Change password'),
              ),
            ),
          ),
          Expanded(
            child: profileAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                message: e is Failure ? e.message : 'Failed to load profile.',
                onRetry: () => ref.invalidate(profileProvider),
              ),
              data: (profile) {
                final resolved = profile ??
                    UserProfile(
                      uid: user?.uid ?? '',
                      email: user?.email ?? '',
                      displayName: user?.displayName ?? user?.email ?? '',
                    );
                return _DesktopLayout(profile: resolved);
              },
            ),
          ),
        ],
      );
    }

    // Mobile/tablet: TabBar + TabBarView without an extra Scaffold.
    return Column(
      children: [
        // Header row with change-password button and tab bar.
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/profile/change-password'),
                    icon: const Icon(Icons.lock_outline, size: 18),
                    label: const Text('Change password'),
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(icon: Icon(Icons.person_outline), text: 'Overview'),
                  Tab(icon: Icon(Icons.edit_outlined),  text: 'Edit'),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorView(
              message: e is Failure ? e.message : 'Failed to load profile.',
              onRetry: () => ref.invalidate(profileProvider),
            ),
            data: (profile) {
              final resolved = profile ??
                  UserProfile(
                    uid: user?.uid ?? '',
                    email: user?.email ?? '',
                    displayName: user?.displayName ?? user?.email ?? '',
                  );
              return TabBarView(
                controller: _tabController,
                children: [
                  _OverviewTab(profile: resolved),
                  _EditTab(profile: resolved),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Desktop 2-col layout
// ────────────────────────────────────────────────────────────────────────────

class _DesktopLayout extends StatelessWidget {
  const _DesktopLayout({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: responsivePadding(context),
      child: ContentConstraint(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left — identity card (fixed width)
            SizedBox(
              width: 300,
              child: _IdentityCard(profile: profile),
            ),
            const SizedBox(width: 24),
            // Right — edit form
            Expanded(child: _EditCard(profile: profile)),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Identity card (left on desktop / overview tab on mobile)
// ────────────────────────────────────────────────────────────────────────────

class _IdentityCard extends ConsumerWidget {
  const _IdentityCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Avatar with upload button
            _AvatarPicker(profile: profile),
            const SizedBox(height: 16),
            Text(
              profile.displayName.isEmpty ? 'No name set' : profile.displayName,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              profile.email,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (profile.jobTitle != null && profile.jobTitle!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Chip(
                label: Text(profile.jobTitle!),
                visualDensity: VisualDensity.compact,
                side: BorderSide.none,
                backgroundColor: colorScheme.secondaryContainer,
              ),
            ],
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            if (profile.phone != null && profile.phone!.isNotEmpty)
              _MiniRow(icon: Icons.phone_outlined, value: profile.phone!),
            if (profile.department != null && profile.department!.isNotEmpty)
              _MiniRow(icon: Icons.business_outlined, value: profile.department!),
            if (profile.location != null && profile.location!.isNotEmpty)
              _MiniRow(icon: Icons.location_on_outlined, value: profile.location!),
            if (profile.bio != null && profile.bio!.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                profile.bio!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniRow extends StatelessWidget {
  const _MiniRow({required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Avatar with camera picker overlay
// ────────────────────────────────────────────────────────────────────────────

class _AvatarPicker extends ConsumerStatefulWidget {
  const _AvatarPicker({required this.profile});
  final UserProfile profile;

  @override
  ConsumerState<_AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends ConsumerState<_AvatarPicker> {
  File? _pending;

  Future<void> _pick() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 800,
    );
    if (picked == null) return;
    final file = File(picked.path);
    setState(() => _pending = file);
    await ref.read(updateProfileControllerProvider.notifier).uploadAvatar(file);
    if (mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const radius = 56.0;

    return GestureDetector(
      onTap: _pick,
      child: Stack(
        children: [
          _Avatar(profile: widget.profile, radius: radius, pendingFile: _pending),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
                border: Border.all(color: colorScheme.surface, width: 2),
              ),
              child: const Icon(Icons.camera_alt, size: 15, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Edit card (right on desktop)
// ────────────────────────────────────────────────────────────────────────────

class _EditCard extends StatelessWidget {
  const _EditCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Edit profile', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 20),
            _EditForm(profile: profile),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Mobile overview tab
// ────────────────────────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: _IdentityCard(profile: profile),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Mobile edit tab
// ────────────────────────────────────────────────────────────────────────────

class _EditTab extends StatelessWidget {
  const _EditTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: _EditForm(profile: profile),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Shared edit form
// ────────────────────────────────────────────────────────────────────────────

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.profile});
  final UserProfile profile;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  final _formKey     = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _bioCtrl;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameCtrl     = TextEditingController(text: p.displayName);
    _phoneCtrl    = TextEditingController(text: p.phone ?? '');
    _locationCtrl = TextEditingController(text: p.location ?? '');
    _bioCtrl      = TextEditingController(text: p.bio ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _locationCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(updateProfileControllerProvider.notifier).save(
          displayName: _nameCtrl.text.trim(),
          phone:    _phoneCtrl.text.trim().isEmpty    ? null : _phoneCtrl.text.trim(),
          location: _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
          bio:      _bioCtrl.text.trim().isEmpty      ? null : _bioCtrl.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final ctrlState = ref.watch(updateProfileControllerProvider);
    final isSaving  = ctrlState.isLoading;
    final isDesktop = context.isDesktop;

    ref.listen(updateProfileControllerProvider, (_, next) {
      if (!context.mounted) return;
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Failed to save profile.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(msg),
            backgroundColor: Theme.of(context).colorScheme.error,
          ));
      } else if (next.hasValue && !next.isLoading) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Profile saved.')));
      }
    });

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name field — full width
          TextFormField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Display name *',
              prefixIcon: Icon(Icons.person_outline),
            ),
            textCapitalization: TextCapitalization.words,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Name is required' : null,
          ),
          const SizedBox(height: 14),

          // Phone + Location side-by-side on desktop
          isDesktop
              ? Row(
                  children: [
                    Expanded(child: _phoneField()),
                    const SizedBox(width: 14),
                    Expanded(child: _locationField()),
                  ],
                )
              : Column(
                  children: [
                    _phoneField(),
                    const SizedBox(height: 14),
                    _locationField(),
                  ],
                ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _bioCtrl,
            decoration: const InputDecoration(
              labelText: 'Bio',
              prefixIcon: Icon(Icons.notes_outlined),
              alignLabelWithHint: true,
            ),
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 24),

          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: isSaving ? null : _save,
              icon: isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(isSaving ? 'Saving…' : 'Save changes'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _phoneField() => TextFormField(
        controller: _phoneCtrl,
        decoration: const InputDecoration(
          labelText: 'Phone',
          prefixIcon: Icon(Icons.phone_outlined),
        ),
        keyboardType: TextInputType.phone,
      );

  Widget _locationField() => TextFormField(
        controller: _locationCtrl,
        decoration: const InputDecoration(
          labelText: 'Location',
          prefixIcon: Icon(Icons.location_on_outlined),
        ),
        textCapitalization: TextCapitalization.words,
      );
}

// ────────────────────────────────────────────────────────────────────────────
// Avatar widget (network / file / initials)
// ────────────────────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.profile,
    required this.radius,
    this.pendingFile,
  });

  final UserProfile profile;
  final double radius;
  final File? pendingFile;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (pendingFile != null) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: FileImage(pendingFile!),
      );
    }

    final url = profile.photoUrl;
    if (url != null && url.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: colorScheme.surfaceContainerHighest,
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: url,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            placeholder: (ctx, url2) =>
                const CircularProgressIndicator(strokeWidth: 2),
            errorWidget: (ctx, url2, err) => _InitialsAvatar(
              initials: profile.initials,
              radius: radius,
            ),
          ),
        ),
      );
    }

    return _InitialsAvatar(initials: profile.initials, radius: radius);
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials, required this.radius});
  final String initials;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colorScheme.primaryContainer,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: radius * 0.55,
          fontWeight: FontWeight.w600,
          color: colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
