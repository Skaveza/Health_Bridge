import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme/app_theme.dart';

class ChwHomeScreen extends StatelessWidget {
  const ChwHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Healthbridge',
                    style: GoogleFonts.ebGaramond(
                      fontSize: 20,
                      fontStyle: FontStyle.italic,
                      color: Colors.white,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('CHW',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 11,
                        color: Colors.white70,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              Text(
                'Community\nhealth worker',
                style: GoogleFonts.ebGaramond(
                  fontSize: 36,
                  fontWeight: FontWeight.w400,
                  fontStyle: FontStyle.italic,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Request emergency care on behalf of a patient in your community.',
                style: GoogleFonts.ebGaramond(
                  fontSize: 14,
                  color: Colors.white60,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 40),

              _ActionCard(
                label: 'Start emergency triage',
                sublabel: 'New patient consultation request',
                icon: Icons.medical_services_outlined,
                isPrimary: true,
                onTap: () => context.go('/chw/triage'),
              ),

              const SizedBox(height: 12),

              _ActionCard(
                label: 'Active sessions',
                sublabel: 'View ongoing consultations',
                icon: Icons.chat_outlined,
                onTap: () {},
              ),

              const Spacer(),

              InkWell(
                onTap: () => context.go('/'),
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.arrow_back_ios,
                        color: Colors.white38, size: 12),
                    const SizedBox(width: 4),
                    Text('Back to role select',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 12,
                        color: Colors.white38,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String label;
  final String sublabel;
  final IconData icon;
  final VoidCallback onTap;
  final bool isPrimary;

  const _ActionCard({
    required this.label,
    required this.sublabel,
    required this.icon,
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
            horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: isPrimary
              ? Colors.white
              : Colors.black.withOpacity(0.2),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isPrimary ? Colors.white : Colors.white24,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: isPrimary
                    ? AppTheme.primary.withOpacity(0.1)
                    : Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18,
                color: isPrimary ? AppTheme.primary : Colors.white70),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                    style: GoogleFonts.ebGaramond(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isPrimary ? AppTheme.primary : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(sublabel,
                    style: GoogleFonts.ebGaramond(
                      fontSize: 12,
                      color: isPrimary
                          ? AppTheme.primaryLight
                          : Colors.white54,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 14,
              color: isPrimary
                  ? AppTheme.primary.withOpacity(0.4)
                  : Colors.white24),
          ],
        ),
      ),
    );
  }
}
