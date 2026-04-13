import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/notification_service.dart';

final _supabase = Supabase.instance.client;

class ProviderLoginScreen extends StatefulWidget {
  const ProviderLoginScreen({super.key});

  @override
  State<ProviderLoginScreen> createState() => _ProviderLoginScreenState();
}

class _ProviderLoginScreenState extends State<ProviderLoginScreen> {
  final _emailController = TextEditingController();
  final _passController  = TextEditingController();
  bool    _loading = false;
  String? _error;

  Future<void> _login() async {
    setState(() { _loading = true; _error = null; });
    try {
      final authResponse = await _supabase.auth.signInWithPassword(
        email:    _emailController.text.trim(),
        password: _passController.text,
      );

      final userId = authResponse.user?.id;
      if (userId == null) throw Exception('Authentication failed');

      // Check provider record: must exist, approved, not suspended
      final provider = await _supabase
          .from('providers')
          .select('approved, suspended')
          .eq('id', userId)
          .maybeSingle();

      if (provider == null) {
        await _supabase.auth.signOut();
        setState(() { _loading = false; _error = 'No provider account found.'; });
        return;
      }
      if (provider['suspended'] == true) {
        await _supabase.auth.signOut();
        setState(() { _loading = false; _error = 'This account has been suspended.'; });
        return;
      }
      if (provider['approved'] != true) {
        await _supabase.auth.signOut();
        setState(() {
          _loading = false;
          _error   = 'Your account is pending approval. You will be notified by email.';
        });
        return;
      }

      // Register FCM token — provider can now receive push notifications
      await NotificationService.registerProviderToken(userId: userId);

      if (mounted) context.go('/provider/queue');

    } on AuthException catch (e) {
      setState(() { _loading = false; _error = e.message; });
    } catch (e) {
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Row(
                children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.local_hospital_outlined,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Healthbridge',
                          style: TextStyle(fontSize: 18,
                              fontWeight: FontWeight.w700, color: AppTheme.ink)),
                      Text('Provider Portal',
                          style: TextStyle(fontSize: 12,
                              color: AppTheme.ink.withOpacity(0.5))),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 48),
              Text('Sign in', style: TextStyle(fontSize: 24,
                  fontWeight: FontWeight.w700, color: AppTheme.ink)),
              const SizedBox(height: 8),
              Text('Verified providers only',
                  style: TextStyle(fontSize: 13,
                      color: AppTheme.ink.withOpacity(0.5))),
              const SizedBox(height: 28),
              _field('Work email', _emailController,
                  keyboard: TextInputType.emailAddress),
              const SizedBox(height: 14),
              _field('Password', _passController, obscure: true),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(_error!,
                      style: TextStyle(fontSize: 13, color: Colors.red.shade700)),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _loading
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('Sign in',
                          style: TextStyle(color: Colors.white, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: () => context.push('/provider/register'),
                  child: Text('Request provider access →',
                      style: TextStyle(color: AppTheme.primary, fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(String hint, TextEditingController controller,
      {bool obscure = false, TextInputType keyboard = TextInputType.text}) =>
      TextField(
        controller: controller, obscureText: obscure, keyboardType: keyboard,
        style: const TextStyle(color: AppTheme.ink),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: AppTheme.ink.withOpacity(0.4), fontSize: 13),
          filled: true, fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppTheme.primary, width: 1.5)),
        ),
      );
}