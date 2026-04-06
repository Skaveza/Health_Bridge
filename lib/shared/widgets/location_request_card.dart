import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/location_service.dart';

class LocationRequestCard extends StatefulWidget {
  final Future<void> Function(String) onRespond;

  const LocationRequestCard({super.key, required this.onRespond});

  @override
  State<LocationRequestCard> createState() => _LocationRequestCardState();
}

class _LocationRequestCardState extends State<LocationRequestCard> {
  bool _loading = false;
  bool _responded = false;
  String? _response;

  Future<void> _shareExact() async {
    setState(() => _loading = true);
    try {
      final location = await LocationService.getExactLocation();
      final link     = LocationService.toMapsLink(location);
      final message  = '📍 Exact location: $link';
      await widget.onRespond(message);
      setState(() {
        _responded = true;
        _response  = 'Exact location shared';
        _loading   = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _showError('Could not get location: $e');
    }
  }

  Future<void> _shareApproximate() async {
    setState(() => _loading = true);
    try {
      final area    = await LocationService.getApproximateArea();
      final message = '📍 $area';
      await widget.onRespond(message);
      setState(() {
        _responded = true;
        _response  = 'Approximate area shared';
        _loading   = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _showError('Could not get location: $e');
    }
  }

  Future<void> _decline() async {
    await widget.onRespond('📍 Patient declined to share location.');
    setState(() {
      _responded = true;
      _response  = 'Location request declined';
    });
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_responded) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border, width: 0.5),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_outline,
                size: 14, color: AppTheme.encGreen),
            const SizedBox(width: 8),
            Text(
              _response ?? 'Responded',
              style: GoogleFonts.ebGaramond(
                fontSize: 13,
                color: AppTheme.ink.withOpacity(0.5),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // Header
          Row(
            children: [
              Container(
                width: 28, height: 28,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.location_on_outlined,
                    size: 14, color: AppTheme.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Provider is requesting your location',
                  style: GoogleFonts.ebGaramond(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            'Choose what to share. You can always decline.',
            style: GoogleFonts.ebGaramond(
              fontSize: 12,
              color: AppTheme.ink.withOpacity(0.5),
            ),
          ),

          const SizedBox(height: 12),

          if (_loading)
            const Center(
              child: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Column(
              children: [

                // Exact GPS
                _LocationOption(
                  icon: Icons.gps_fixed,
                  label: 'Share exact location',
                  sublabel: 'Precise GPS coordinates',
                  color: AppTheme.primary,
                  onTap: _shareExact,
                ),

                const SizedBox(height: 8),

                // Approximate
                _LocationOption(
                  icon: Icons.location_searching,
                  label: 'Share approximate area',
                  sublabel: 'District or county level only',
                  color: const Color(0xFFA07830),
                  onTap: _shareApproximate,
                ),

                const SizedBox(height: 8),

                // Decline
                _LocationOption(
                  icon: Icons.location_off_outlined,
                  label: 'Decline',
                  sublabel: 'Do not share location',
                  color: const Color(0xFFB94040),
                  onTap: _decline,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LocationOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sublabel;
  final Color color;
  final VoidCallback onTap;

  const _LocationOption({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
            horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: color.withOpacity(0.2), width: 0.5),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                    style: GoogleFonts.ebGaramond(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  Text(sublabel,
                    style: GoogleFonts.ebGaramond(
                      fontSize: 11,
                      color: AppTheme.ink.withOpacity(0.45),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                size: 16, color: color.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }
}