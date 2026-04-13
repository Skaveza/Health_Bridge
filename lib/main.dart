import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/notification_service.dart';
import 'features/auth/role_select_screen.dart';
import 'features/triage/triage_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/provider/provider_queue_screen.dart';
import 'features/provider/provider_chat_screen.dart';
import 'features/provider/provider_login_screen.dart';
import 'features/provider/provider_register_screen.dart';
import 'features/chw/chw_home_screen.dart';
import 'features/chw/chw_triage_screen.dart';
import 'shared/theme/app_theme.dart';

// ── Background message handler ───────────────────────────────
// Must be a top-level function (not inside a class).
// Called when a push notification arrives while the app is terminated.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(message) async {
  // Firebase must be initialized even in background isolate
  await Firebase.initializeApp();
  // We don't process the message here — the user tapping the
  // notification will open the app and GoRouter handles navigation.
}

// ── Entry point ──────────────────────────────────────────────
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Firebase (required before FirebaseMessaging calls)
  await Firebase.initializeApp();

  // 2. Supabase
  await Supabase.initialize(
    url:     'https://niepwyxyqdpfinijsvuc.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5pZXB3eXh5cWRwZmluaWpzdnVjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ3NDAzNjAsImV4cCI6MjA5MDMxNjM2MH0.rgA6LgKYs5F1z_VIt6mBGssi52riuFcFzMGKdBuTEEc',
  );

  // 3. Register background message handler
  // This must be called before runApp
  await NotificationService.registerBackgroundHandler(
    _firebaseMessagingBackgroundHandler,
  );

  // 4. Initialize notifications for the foreground
  // onSessionTap is called when user taps a notification — GoRouter
  // handles the actual navigation via the global _router instance.
  await NotificationService.initialize(
    onSessionTap: (sessionId, role) {
      // role is 'provider' or 'patient' — routes to the correct chat screen
      if (role == 'provider') {
        _router.go('/provider/chat/$sessionId');
      } else {
        _router.go('/patient/chat/$sessionId');
      }
    },
  );

  // 5. If a provider is already logged in, register their push token
  final user = Supabase.instance.client.auth.currentUser;
  if (user != null) {
    await NotificationService.registerProviderToken(userId: user.id);
  }

  runApp(const ProviderScope(child: HealthbridgeApp()));
}

// ── App ──────────────────────────────────────────────────────
class HealthbridgeApp extends StatelessWidget {
  const HealthbridgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Healthbridge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppTheme.primary,
        colorScheme: ColorScheme.light(
          primary: AppTheme.primary,
          surface: AppTheme.surface,
        ),
      ),
      routerConfig: _router,
      builder: (context, child) {
        return Container(
          color: const Color(0xFF3A2E26),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Stack(
                children: [
                  ClipRect(child: child!),
                  Positioned(
                    top: 20,
                    right: 20,
                    child: SafeArea(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _router.go('/'),
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryDark,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white24,
                                width: 0.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.home_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Router ───────────────────────────────────────────────────
final _router = GoRouter(
  initialLocation: '/',
  routes: [

    // ── Public ──────────────────────────────────────────────
    GoRoute(
      path: '/',
      builder: (context, state) => const RoleSelectScreen(),
    ),

    // ── Patient ──────────────────────────────────────────────
    GoRoute(
      path: '/patient/triage',
      builder: (context, state) => const TriageScreen(),
    ),
    GoRoute(
      path: '/patient/chat/:sessionId',
      builder: (context, state) => ChatScreen(
        sessionId: state.pathParameters['sessionId']!,
      ),
    ),

    // ── CHW ──────────────────────────────────────────────────
    GoRoute(
      path: '/chw',
      builder: (context, state) => const ChwHomeScreen(),
    ),
    GoRoute(
      path: '/chw/triage',
      builder: (context, state) => const ChwTriageScreen(),
    ),
    GoRoute(
      path: '/chw/chat/:sessionId',
      builder: (context, state) => ChatScreen(
        sessionId: state.pathParameters['sessionId']!,
      ),
    ),

    // ── Provider (auth-gated) ─────────────────────────────────
    GoRoute(
      path: '/provider/login',
      builder: (context, state) => const ProviderLoginScreen(),
    ),
    GoRoute(
      path: '/provider/register',
      builder: (context, state) => const ProviderRegisterScreen(),
    ),
    GoRoute(
      path: '/provider/queue',
      // Redirect to login if not authenticated
      redirect: (context, state) {
        final user = Supabase.instance.client.auth.currentUser;
        if (user == null) return '/provider/login';
        return null;
      },
      builder: (context, state) => const ProviderQueueScreen(),
    ),
    GoRoute(
      path: '/provider/chat/:sessionId',
      redirect: (context, state) {
        final user = Supabase.instance.client.auth.currentUser;
        if (user == null) return '/provider/login';
        return null;
      },
      builder: (context, state) => ProviderChatScreen(
        sessionId: state.pathParameters['sessionId']!,
      ),
    ),
  ],
);