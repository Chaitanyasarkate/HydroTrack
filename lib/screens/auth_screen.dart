import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';

/// Offline-first local authentication screen supporting local account creation,
/// sign-in, and offline guest access stored exclusively in Hive.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.isModalRoute = false,
  });

  /// When true, completing sign-in or guest mode pops the current route.
  final bool isModalRoute;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  late bool _isCreateMode;
  bool _obscurePassword = true;
  bool _requireOnLaunch = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    final profile = ref.read(profileProvider);
    _isCreateMode = !auth.hasAccount;
    _nameController = TextEditingController(
      text: profile.name == 'Hydro User' ? '' : profile.name,
    );
    _emailController = TextEditingController(text: auth.email);
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final authNotifier = ref.read(authProvider.notifier);
    AuthActionResult result;

    if (_isCreateMode) {
      final name = _nameController.text.trim();
      if (name.isEmpty) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Please enter your name.';
        });
        return;
      }
      result = await authNotifier.registerLocalAccount(
        email: _emailController.text,
        password: _passwordController.text,
        requireOnLaunch: _requireOnLaunch,
      );
      if (result.success) {
        await ref.read(profileProvider.notifier).updateName(name);
      }
    } else {
      result = await authNotifier.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!result.success) {
      setState(() => _errorMessage = result.errorMessage);
      return;
    }

    if (widget.isModalRoute && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _continueAsGuest() async {
    await ref.read(authProvider.notifier).continueAsGuest();
    if (!mounted) return;
    if (widget.isModalRoute && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hydro = context.hydroColors;
    final auth = ref.watch(authProvider);

    return Scaffold(
      appBar: widget.isModalRoute
          ? AppBar(
              title: const Text('Local Account'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [hydro.waterTop, hydro.waterBottom],
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Icon(
                        Icons.water_drop_rounded,
                        size: 36,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isCreateMode
                        ? 'Create Local Account'
                        : 'Welcome Back to HydroTrack',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '100% offline authentication stored securely on your device.',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        icon: Icon(Icons.login_rounded, size: 18),
                        label: Text('Sign In'),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        icon: Icon(Icons.person_add_rounded, size: 18),
                        label: Text('Create Account'),
                      ),
                    ],
                    selected: <bool>{_isCreateMode},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _isCreateMode = selection.first;
                        _errorMessage = null;
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_isCreateMode) ...[
                            TextField(
                              controller: _nameController,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Full Name',
                                hintText: 'e.g. Alex Morgan',
                                prefixIcon: const Icon(Icons.badge_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Email',
                              hintText: 'you@example.com',
                              prefixIcon: const Icon(Icons.email_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: 'Minimum 4 characters',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () {
                                  setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  );
                                },
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_rounded
                                      : Icons.visibility_off_rounded,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          if (_isCreateMode) ...[
                            const SizedBox(height: 8),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: _requireOnLaunch,
                              onChanged: (value) {
                                setState(() {
                                  _requireOnLaunch = value ?? true;
                                });
                              },
                              title: Text(
                                'Require sign-in when opening app',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.error
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _isSubmitting ? null : _submit,
                            icon: Icon(
                              _isCreateMode
                                  ? Icons.person_add_rounded
                                  : Icons.login_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _isCreateMode
                                  ? 'Create Account & Sign In'
                                  : 'Sign In',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _continueAsGuest,
                    child: const Text('Continue as Offline Guest'),
                  ),
                  if (auth.hasAccount && !_isCreateMode) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Saved local account: ${auth.email}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
