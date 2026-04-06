import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme/app_theme.dart';

class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(flex: 2),

              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white24),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline,
                  color: Colors.white54,
                  size: 20,
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Healthbridge',
                style: GoogleFonts.ebGaramond(
                  fontSize: 48,
                  fontWeight: FontWeight.w400,
                  fontStyle: FontStyle.italic,
                  color: Colors.white,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Emergency healthcare access',
                style: GoogleFonts.ebGaramond(
                  fontSize: 13,
                  color: Colors.white60,
                ),
              ),

              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.15),
                  border: Border.all(color: Colors.white24),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6, height: 6,
                      decoration: const BoxDecoration(
                        color: AppTheme.encGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'E2E encrypted · No location stored · Anonymous',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 12,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(flex: 2),

              _RoleButton(
                label: 'I need medical help',
                sublabel: 'Patient',
                isPrimary: true,
                onTap: () => context.go('/patient/triage'),
              ),
              const SizedBox(height: 10),
              _RoleButton(
                label: 'Community health worker',
                sublabel: 'Request on behalf of patient',
                onTap: () => context.go('/chw'),
              ),
              const SizedBox(height: 10),
              _RoleButton(
                label: 'Healthcare provider',
                sublabel: 'Doctor / clinic login',
                onTap: () => context.go('/provider/queue'),
              ),

              const SizedBox(height: 32),

              Center(
                child: Text(
                  'Your identity is never stored · Open source',
                  style: GoogleFonts.ebGaramond(
                    fontSize: 11,
                    color: Colors.white38,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  final String label;
  final String sublabel;
  final VoidCallback onTap;
  final bool isPrimary;

  const _RoleButton({
    required this.label,
    required this.sublabel,
    required this.onTap,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
            horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: isPrimary
              ? Colors.white
              : Colors.black.withOpacity(0.15),
          border: Border.all(
            color: isPrimary ? Colors.white : Colors.white24,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.ebGaramond(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: isPrimary ? AppTheme.primary : Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sublabel,
              style: GoogleFonts.ebGaramond(
                fontSize: 13,
                color: isPrimary
                    ? AppTheme.primaryLight
                    : Colors.white54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
