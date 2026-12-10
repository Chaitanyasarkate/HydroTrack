import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import 'hydration_provider.dart';

/// Immutable offline local authentication & session state.
@immutable
class LocalAuthState {
  const LocalAuthState({
    this.isAuthenticated = false,
    this.isGuest = true,
    this.hasAccount = false,
    this.email = '',
    this.requireAuthOnLaunch = true,
  });

  final bool isAuthenticated;
  final bool isGuest;
  final bool hasAccount;
  final String email;
  final bool requireAuthOnLaunch;

  LocalAuthState copyWith({
    bool? isAuthenticated,
    bool? isGuest,
    bool? hasAccount,
    String? email,
    bool? requireAuthOnLaunch,
  }) {
    return LocalAuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isGuest: isGuest ?? this.isGuest,
      hasAccount: hasAccount ?? this.hasAccount,
      email: email ?? this.email,
      requireAuthOnLaunch: requireAuthOnLaunch ?? this.requireAuthOnLaunch,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocalAuthState &&
        other.isAuthenticated == isAuthenticated &&
        other.isGuest == isGuest &&
        other.hasAccount == hasAccount &&
        other.email == email &&
        other.requireAuthOnLaunch == requireAuthOnLaunch;
  }

  @override
  int get hashCode => Object.hash(
        isAuthenticated,
        isGuest,
        hasAccount,
        email,
        requireAuthOnLaunch,
      );
}

/// Result returned by offline local sign-in / registration actions.
@immutable
class AuthActionResult {
  const AuthActionResult.ok()
      : success = true,
        errorMessage = null;

  const AuthActionResult.error(this.errorMessage) : success = false;

  final bool success;
  final String? errorMessage;
}

/// Manages 100% offline account registration, sign-in, session locking,
/// and guest mode using Hive local storage (no network or backend).
class AuthNotifier extends StateNotifier<LocalAuthState> {
  AuthNotifier({required Box<dynamic> settingsBox})
      : _settingsBox = settingsBox,
        super(readInitialState(settingsBox));

  final Box<dynamic> _settingsBox;

  static const String emailKey = 'auth_local_email';
  static const String passwordHashKey = 'auth_local_password_hash';
  static const String hasAccountKey = 'auth_has_local_account';
  static const String isGuestKey = 'auth_is_guest';
  static const String requireAuthKey = 'auth_require_on_launch';

  static LocalAuthState readInitialState(Box<dynamic> box) {
    final hasAccount = box.get(hasAccountKey, defaultValue: false) == true;
    final rawEmail = box.get(emailKey);
    final email = rawEmail is String ? rawEmail : '';
    final isGuest = box.get(isGuestKey, defaultValue: !hasAccount) == true;
    final requireAuth = box.get(requireAuthKey, defaultValue: true) == true;

    return LocalAuthState(
      isAuthenticated: !requireAuth,
      isGuest: isGuest,
      hasAccount: hasAccount,
      email: email,
      requireAuthOnLaunch: requireAuth,
    );
  }

  /// Registers a local offline account in Hive and signs in immediately.
  Future<AuthActionResult> registerLocalAccount({
    required String email,
    required String password,
    bool requireOnLaunch = true,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!_isValidEmail(normalizedEmail)) {
      return const AuthActionResult.error('Please enter a valid email address.');
    }
    if (password.length < 4) {
      return const AuthActionResult.error(
        'Password must be at least 4 characters.',
      );
    }

    final hash = _hashPassword(normalizedEmail, password);
    await _settingsBox.put(emailKey, normalizedEmail);
    await _settingsBox.put(passwordHashKey, hash);
    await _settingsBox.put(hasAccountKey, true);
    await _settingsBox.put(isGuestKey, false);
    await _settingsBox.put(requireAuthKey, requireOnLaunch);

    state = LocalAuthState(
      isAuthenticated: true,
      isGuest: false,
      hasAccount: true,
      email: normalizedEmail,
      requireAuthOnLaunch: requireOnLaunch,
    );
    return const AuthActionResult.ok();
  }

  /// Validates credentials against the locally stored Hive account.
  Future<AuthActionResult> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!_isValidEmail(normalizedEmail) || password.isEmpty) {
      return const AuthActionResult.error('Enter your email and password.');
    }

    final storedEmail = _settingsBox.get(emailKey) as String? ?? '';
    final storedHash = _settingsBox.get(passwordHashKey) as String? ?? '';
    if (storedEmail.isEmpty || storedHash.isEmpty) {
      return const AuthActionResult.error(
        'No local account found on this device. Create an account first.',
      );
    }

    final candidateHash = _hashPassword(normalizedEmail, password);
    if (normalizedEmail != storedEmail || candidateHash != storedHash) {
      return const AuthActionResult.error('Incorrect email or password.');
    }

    await _settingsBox.put(isGuestKey, false);
    state = state.copyWith(
      isAuthenticated: true,
      isGuest: false,
      hasAccount: true,
      email: storedEmail,
    );
    return const AuthActionResult.ok();
  }

  /// Continues into the app in offline guest mode.
  Future<void> continueAsGuest() async {
    await _settingsBox.put(isGuestKey, true);
    state = state.copyWith(
      isAuthenticated: true,
      isGuest: true,
    );
  }

  /// Signs out / locks the current session back to the authentication screen.
  Future<void> signOut() async {
    state = state.copyWith(isAuthenticated: false);
  }

  /// Toggles whether the authentication screen is required on app startup.
  Future<void> setRequireAuthOnLaunch(bool value) async {
    await _settingsBox.put(requireAuthKey, value);
    state = state.copyWith(requireAuthOnLaunch: value);
  }

  /// Clears stored local credentials and resets back to the auth launch gate.
  Future<void> clearAccount() async {
    await _settingsBox.delete(emailKey);
    await _settingsBox.delete(passwordHashKey);
    await _settingsBox.put(hasAccountKey, false);
    await _settingsBox.put(isGuestKey, true);
    await _settingsBox.put(requireAuthKey, true);
    state = const LocalAuthState();
  }

  static bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  static String _hashPassword(String email, String password) {
    // Deterministic local FNV-1a 64-bit style salted digest (pure Dart, offline).
    final input = 'hydrotrack::$email::$password';
    int hash = 0x811c9dc5;
    for (int i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    int hash2 = 0x9e3779b9;
    for (int i = input.length - 1; i >= 0; i--) {
      hash2 ^= input.codeUnitAt(i) + i;
      hash2 = (hash2 * 0x85ebca6b) & 0x7fffffff;
    }
    return '${hash.toRadixString(16)}_${hash2.toRadixString(16)}';
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, LocalAuthState>((ref) {
  return AuthNotifier(
    settingsBox: ref.watch(hydrationSettingsBoxProvider),
  );
});
