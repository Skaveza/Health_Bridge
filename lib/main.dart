import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/role_select_screen.dart';
import 'features/triage/triage_screen.dart';
import 'shared/theme/app_theme.dart';
import 'features/chat/chat_screen.dart';
import 'features/provider/provider_queue_screen.dart';
import 'features/provider/provider_chat_screen.dart';
import 'features/chw/chw_home_screen.dart';
import 'features/chw/chw_triage_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    // Replace with your Supabase project URL and anon key
    url:     'YOUR_SUPABASE_URL',
    anonKey: 'YOUR_SUPABASE_ANON_KEY',
  );

  runApp(const ProviderScope(child: HealthbridgeApp()));
}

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
        colorScheme: ColorScheme.dark(
          primary: AppTheme.primary,
          surface: AppTheme.primary,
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

final _router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const RoleSelectScreen(),
    ),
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
    GoRoute(
      path: '/provider/queue',
      builder: (context, state) => const ProviderQueueScreen(),
    ),
    GoRoute(
      path: '/provider/chat/:sessionId',
      builder: (context, state) => ProviderChatScreen(
        sessionId: state.pathParameters['sessionId']!,
      ),
    ),
  ],
);
