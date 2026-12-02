import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;
import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'config/firebase_config.dart';
import 'config/supabase_config.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/main_navigation_screen.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await FirebaseConfig.initialize();
    debugPrint(
      'Firebase initialized successfully with project: ${FirebaseConfig.app.options.projectId}',
    );
  } catch (e, stackTrace) {
    debugPrint('Firebase initialization error: $e\n$stackTrace');
  }

  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
      accessToken: () async =>
          await FirebaseAuth.instance.currentUser?.getIdToken(),
    );
    debugPrint('Supabase initialized successfully');
  } catch (e, stackTrace) {
    debugPrint('Supabase initialization error: $e\n$stackTrace');
  }

  runApp(const SmuctLostAndFoundApp());
}

/// SMUCT Lost & Found Mobile Application
class SmuctLostAndFoundApp extends StatelessWidget {
  const SmuctLostAndFoundApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SMUCT Lost & Found Portal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const AuthGate(),
      routes: AppRoutes.getRoutes(),
    );
  }
}

/// Entry gate that routes signed-out/unverified users to Login,
/// and prepares the Supabase session for verified users.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

enum _GateState { loading, loggedOut, ready, error }

class _AuthGateState extends State<AuthGate> {
  _GateState _state = _GateState.loading;
  String _role = 'student';
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _resolveSession();
  }

  Future<void> _resolveSession() async {
    setState(() {
      _state = _GateState.loading;
      _errorMessage = '';
    });

    try {
      await FirebaseConfig.initialize();
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || !user.emailVerified) {
        if (!mounted) return;
        setState(() => _state = _GateState.loggedOut);
        return;
      }

      final role = await AuthService().prepareSession();
      if (!mounted) return;
      setState(() {
        _role = role;
        _state = _GateState.ready;
      });
    } on EmailNotVerifiedException {
      await AuthService().signOut();
      if (!mounted) return;
      setState(() => _state = _GateState.loggedOut);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AuthService.getErrorMessage(e);
        _state = _GateState.error;
      });
    }
  }

  Future<void> _handleLogout() async {
    await AuthService().signOut();
    if (!mounted) return;
    setState(() => _state = _GateState.loggedOut);
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _GateState.loggedOut:
        return const LoginScreen();
      case _GateState.ready:
        return _role == 'admin'
            ? const AdminDashboardScreen()
            : const MainNavigationScreen();
      case _GateState.loading:
        return Scaffold(
          backgroundColor: AppTheme.darkBackground,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 112,
                    height: 112,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(
                    color: AppTheme.accentCyan,
                    strokeWidth: 3,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Preparing your campus session...',
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        );
      case _GateState.error:
        return Scaffold(
          backgroundColor: const Color(0xFFF4F7FB),
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 64,
                      color: Color(0xFF0284C7),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Unable to Start Session',
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _errorMessage,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _resolveSession,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _handleLogout,
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Log out'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0F172A),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    }
  }
}
