import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/firebase_config.dart';
import '../config/supabase_config.dart';
import '../models/user_model.dart';
import 'profile_service.dart';

class EmailNotVerifiedException implements Exception {
  final String message;
  const EmailNotVerifiedException([
    this.message =
        'Your email is not verified yet. Please check your inbox and verify your email.',
  ]);
  @override
  String toString() => message;
}

class NotAdminException implements Exception {
  final String message;
  const NotAdminException([
    this.message = 'This account is not an administrator.',
  ]);
  @override
  String toString() => message;
}

class SessionPrepException implements Exception {
  final String message;
  const SessionPrepException(this.message);
  @override
  String toString() => message;
}

/// Authentication Service (Firebase Auth = LOGIN ONLY).
/// All user profiles and app data live in Supabase.
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const Duration _networkTimeout = Duration(seconds: 20);
  bool _googleSignInInitialized = false;

  FirebaseAuth get _auth =>
      FirebaseConfig.isInitialized ? FirebaseConfig.auth : FirebaseAuth.instance;

  UserModel? _currentUser;
  String _currentRole = 'student';

  UserModel? get currentUser => _currentUser;
  String get currentRole => _currentRole;

  User? get currentFirebaseUser {
    if (!FirebaseConfig.isInitialized) return null;
    try {
      return _auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  bool get isAuthenticated => currentFirebaseUser != null;
  bool get isEmailVerified => currentFirebaseUser?.emailVerified ?? false;
  bool get isAdmin => _currentRole == 'admin';

  Stream<User?> get authStateChanges {
    if (!FirebaseConfig.isInitialized) return const Stream.empty();
    try {
      return _auth.authStateChanges();
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// User-friendly error message resolution. Never exposes raw exception text unless in debug mode.
  static String getErrorMessage(dynamic error) {
    if (kDebugMode) {
      return error.toString();
    }
    debugPrint('AuthService error [${error.runtimeType}]: $error');

    if (error is EmailNotVerifiedException) {
      return error.message;
    }
    if (error is NotAdminException) {
      return error.message;
    }
    if (error is SessionPrepException) {
      return error.message;
    }
    if (error is TimeoutException) {
      return 'Request timed out. Please check your internet connection and try again.';
    }
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'user-not-found':
          return 'No account found with this email. Please create an account first.';
        case 'wrong-password':
          return 'Incorrect password. Try again or use Forgot Password.';
        case 'invalid-credential':
          return "Incorrect email or password. If you're new, create an account first.";
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'too-many-requests':
          return 'Too many attempts. Try again later.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'email-already-in-use':
          return 'This email is already registered. Please log in or reset your password.';
        case 'weak-password':
          return 'Password is too weak. Please use at least 6 characters.';
        case 'user-disabled':
          return 'This account has been disabled. Please contact support.';
        case 'operation-not-allowed':
          return 'Email/Password sign-in is currently unavailable.';
        default:
          return 'Authentication failed. Please try again.';
      }
    }
    return 'Something went wrong. Please check your connection and try again.';
  }

  static bool isValidEmail(String email) {
    final trimmed = email.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
  }

  /// Sign up with email & password, send verification email, save pending profile,
  /// and sign out so the user verifies their email before logging in.
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
    String? studentId,
    String? department,
  }) async {
    await FirebaseConfig.initialize();
    final trimmedEmail = email.trim();
    final trimmedName = fullName.trim();

    final credential = await _auth
        .createUserWithEmailAndPassword(
          email: trimmedEmail,
          password: password,
        )
        .timeout(_networkTimeout);

    final user = credential.user;
    if (user == null) {
      throw const SessionPrepException('Account creation failed. Please try again.');
    }

    if (trimmedName.isNotEmpty) {
      await user.updateDisplayName(trimmedName).timeout(_networkTimeout);
    }

    await user.sendEmailVerification().timeout(_networkTimeout);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      ProfileService.pendingKey(user.uid),
      jsonEncode({
        'full_name': trimmedName,
        'student_id': studentId?.trim() ?? '',
        'department': department?.trim() ?? '',
      }),
    );

    await _auth.signOut();
    _currentUser = null;
    _currentRole = 'student';
  }

  /// Sign in with email & password, verify email, prepare Supabase session, and return role.
  Future<String> login(
    String email,
    String password, {
    bool adminMode = false,
  }) async {
    await FirebaseConfig.initialize();
    final credential = await _auth
        .signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        )
        .timeout(_networkTimeout);

    final user = credential.user;
    if (user == null) {
      throw const SessionPrepException('Login failed. Please try again.');
    }

    await user.reload().timeout(_networkTimeout);
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null || !refreshedUser.emailVerified) {
      await _auth.signOut();
      _currentUser = null;
      _currentRole = 'student';
      throw const EmailNotVerifiedException();
    }

    final role = await prepareSession();
    if (adminMode && role != 'admin') {
      await signOut();
      throw const NotAdminException();
    }
    return role;
  }

  /// Resend verification email on a fresh sign-in, then sign out.
  Future<void> resendVerificationEmail(String email, String password) async {
    await FirebaseConfig.initialize();
    final credential = await _auth
        .signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        )
        .timeout(_networkTimeout);
    final user = credential.user;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification().timeout(_networkTimeout);
    }
    await _auth.signOut();
  }

  /// Reload Firebase user, call Supabase Edge Function `grant-role`, refresh token,
  /// ensure Supabase profile row exists, and return `profiles.role`.
  Future<String> prepareSession() async {
    await FirebaseConfig.initialize();
    final user = _auth.currentUser;
    if (user == null) {
      throw const SessionPrepException('No active user session.');
    }

    await user.reload().timeout(_networkTimeout);
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw const SessionPrepException('Session expired. Please log in again.');
    }
    if (!currentUser.emailVerified) {
      throw const EmailNotVerifiedException();
    }

    final token = await currentUser.getIdToken(true).timeout(_networkTimeout);
    if (token == null || token.isEmpty) {
      throw const SessionPrepException('Could not obtain authentication token.');
    }

    final uri = Uri.parse(
      '${SupabaseConfig.url}/functions/v1/${SupabaseConfig.grantRoleFunction}',
    );
    final response = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': SupabaseConfig.anonKey,
            'Content-Type': 'application/json',
          },
        )
        .timeout(_networkTimeout);

    if (response.statusCode == 200) {
      await currentUser.getIdToken(true).timeout(_networkTimeout);
    } else if (response.statusCode == 403) {
      debugPrint(
        '${SupabaseConfig.grantRoleFunction} returned 403: ${response.body}',
      );
      throw const EmailNotVerifiedException();
    } else {
      debugPrint(
        '${SupabaseConfig.grantRoleFunction} failed (${response.statusCode}): ${response.body}',
      );
      throw const SessionPrepException(
        'Could not verify campus access. Please try again.',
      );
    }

    final profile = await ProfileService()
        .ensureProfile()
        .timeout(_networkTimeout);

    final role = (profile['role'] as String?)?.toLowerCase() ?? 'student';
    _currentRole = role;
    _currentUser = UserModel(
      userId: currentUser.uid,
      name: (profile['full_name'] as String?) ??
          currentUser.displayName ??
          'Student',
      email: (profile['university_email'] as String?) ??
          currentUser.email ??
          '',
      role: role == 'admin' ? 'Admin' : 'Student',
      department: profile['department'] as String?,
      studentId: profile['student_id'] as String?,
      profilePhotoUrl: profile['avatar_url'] as String?,
      emailVerified: currentUser.emailVerified,
    );

    return role;
  }

  Future<void> sendPasswordReset(String email) async {
    await FirebaseConfig.initialize();
    await _auth
        .sendPasswordResetEmail(email: email.trim())
        .timeout(_networkTimeout);
  }

  /// Backwards-compatible alias used by ForgotPasswordScreen.
  Future<void> sendPasswordResetEmail(String email) =>
      sendPasswordReset(email);

  Future<void> _ensureGoogleSignInInitialized() async {
    if (kIsWeb) return;
    if (!_googleSignInInitialized) {
      try {
        await GoogleSignIn.instance.initialize();
        _googleSignInInitialized = true;
      } catch (e) {
        debugPrint('GoogleSignIn.initialize warning: $e');
      }
    }
  }

  /// Sign in with Google, validate email format, and run prepareSession().
  Future<String?> signInWithGoogle({bool adminMode = false}) async {
    await FirebaseConfig.initialize();
    UserCredential userCredential;

    if (kIsWeb) {
      final GoogleAuthProvider authProvider = GoogleAuthProvider();
      userCredential =
          await _auth.signInWithPopup(authProvider).timeout(_networkTimeout);
    } else {
      await _ensureGoogleSignInInitialized();
      final GoogleSignInAccount googleUser;
      try {
        googleUser = await GoogleSignIn.instance.authenticate();
      } catch (e) {
        debugPrint('Google Sign-In canceled or aborted: $e');
        return null;
      }

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      userCredential =
          await _auth.signInWithCredential(credential).timeout(_networkTimeout);
    }

    final user = userCredential.user;
    if (user == null) {
      throw const SessionPrepException('Google sign-in returned no user.');
    }

    final email = user.email ?? '';
    if (!isValidEmail(email)) {
      await signOut();
      throw const SessionPrepException('Enter a valid email address.');
    }

    final role = await prepareSession();
    if (adminMode && role != 'admin') {
      await signOut();
      throw const NotAdminException();
    }
    return role;
  }

  /// Backwards-compatible helper (used by legacy SplashScreen).
  Future<UserModel?> loadCurrentUserProfile() async {
    final user = currentFirebaseUser;
    if (user == null || !user.emailVerified) return null;
    await prepareSession();
    return _currentUser;
  }

  /// Backwards-compatible profile update helper (used by ProfileScreen until Phase 4).
  Future<void> updateProfile({
    String? name,
    String? phone,
    String? phoneNumber,
    String? department,
    String? studentId,
  }) async {
    final user = currentFirebaseUser;
    if (user == null) return;
    if (name != null && name.trim().isNotEmpty) {
      await user.updateDisplayName(name.trim());
    }
  }

  Future<void> signOut() async {
    try {
      if (!kIsWeb && _googleSignInInitialized) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }
      await _auth.signOut();
    } catch (e) {
      debugPrint('AuthService.signOut error: $e');
    } finally {
      _currentUser = null;
      _currentRole = 'student';
    }
  }
}
