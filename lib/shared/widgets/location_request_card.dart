import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/location_service.dart';
import '../../core/supabase_service.dart';

/// Shown to the patient when a provider requests their location.
///
/// Security additions vs. original:
///   - Displays the verified provider name + organisation with a badge
///   - Shows the typed reason the provider submitted
///   - Patient can see who is asking and why before deciding
///   - Decline sends an encrypted message; location is always E2E encrypted
class LocationRequestCard extends StatefulWidget {
  final String sessionId;
  final String reason;          // from location_requests.reason
  final String? reasonNote;     // from location_requests.reason_note
  final Future<void> Function(String) onRespond;

  const LocationRequestCard({
    super.key,
    required this.sessionId,
    required this.reason,
    this.reasonNote,
    required this.onRespond,
  });

  @override
  State<LocationRequestCard> createState() => _LocationRequestCardState();
}

class _LocationRequestCardState extends State<LocationRequestCard> {
  bool _loading   = false;
  bool _responded = false;
  String? _responseLabel;

  // Provider identity — loaded once
  Map<String, dynamic>? _providerIdentity;
  bool _identityLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadProviderIdentity();
  }

  Future<void> _loadProviderIdentity() async {
    final identity = await SupabaseService.fetchSessionProviderIdentity(
        widget.sessionId);
    if (mounted) {
      setState(() {
        _providerIdentity = identity;
        _identityLoaded   = true;
      });
    }
  }

  Future<void> _shareExact() async {
    setState(() => _loading = true);
    try {
      final location = await LocationService.getExactLocation();
      final link     = LocationService.toMapsLink(location);
      final message  = '📍 Exact location: $link';
      await widget.onRespond(message);
      await SupabaseService.markLocationResponded(widget.sessionId);
      _setResponded('Exact location shared');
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
      await SupabaseService.markLocationResponded(widget.sessionId);
      _setResponded('Approximate area shared');
    } catch (e) {
      setState(() => _loading = false);
      _showError('Could not get location: $e');
    }
  }

  Future<void> _decline() async {
    await widget.onRespond('📍 Patient declined to share location.');
    await SupabaseService.markLocationResponded(widget.sessionId);
    _setResponded('Location request declined');
  }

  void _setResponded(String label) {
    if (!mounted) return;
    setState(() {
      _responded      = true;
      _responseLabel  = label;
      _loading        = false;
    });
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  String _reasonLabel(String reason) => switch (reason) {
    'dispatching_ambulance'      => 'Dispatching ambulance',
    'coordinating_evacuation'    => 'Coordinating evacuation',
    'confirming_delivery_point'  => 'Confirming delivery point',
    'search_and_rescue'          => 'Search and rescue',
    _                            => widget.reasonNote ?? 'Other',
  };

  @override
  Widget build(BuildContext context) {
    // ── Responded state ──────────────────────────────────────
    if (_responded) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color:        AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border, width: 0.5),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_outline,
                size: 14, color: AppTheme.encGreen),
            const SizedBox(width: 8),
            Text(
              _responseLabel ?? 'Responded',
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
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── Provider identity banner ─────────────────────
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.05),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12)),
              border: Border(
                bottom: BorderSide(
                    color: AppTheme.border, width: 0.5),
              ),
            ),
            child: !_identityLoaded
                ? const SizedBox(
                    height: 20,
                    child: Center(
                      child: LinearProgressIndicator(),
                    ),
                  )
                : _providerIdentity == null
                    ? _UnverifiedBanner()
                    : _VerifiedBanner(identity: _providerIdentity!),
          ),

          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // ── Reason ───────────────────────────────
                Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 13,
                        color: AppTheme.ink.withOpacity(0.4)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Reason: ${_reasonLabel(widget.reason)}',
                        style: GoogleFonts.ebGaramond(
                          fontSize: 12,
                          color: AppTheme.ink.withOpacity(0.6),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 4),

                Text(
                  'Choose what to share. You can always decline.',
                  style: GoogleFonts.ebGaramond(
                    fontSize: 12,
                    color: AppTheme.ink.withOpacity(0.45),
                  ),
                ),

                const SizedBox(height: 14),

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
                      _LocationOption(
                        icon:     Icons.gps_fixed,
                        label:    'Share exact location',
                        sublabel: 'Precise GPS coordinates',
                        color:    AppTheme.primary,
                        onTap:    _shareExact,
                      ),
                      const SizedBox(height: 8),
                      _LocationOption(
                        icon:     Icons.location_searching,
                        label:    'Share approximate area',
                        sublabel: 'District or county level only',
                        color:    const Color(0xFFA07830),
                        onTap:    _shareApproximate,
                      ),
                      const SizedBox(height: 8),
                      _LocationOption(
                        icon:     Icons.location_off_outlined,
                        label:    'Decline',
                        sublabel: 'Do not share location',
                        color:    const Color(0xFFB94040),
                        onTap:    _decline,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Verified organisation banner ─────────────────────────────────────────────
class _VerifiedBanner extends StatelessWidget {
  final Map<String, dynamic> identity;
  const _VerifiedBanner({required this.identity});

  @override
  Widget build(BuildContext context) {
    final isVerified = identity['org_verified'] == true;
    return Row(
      children: [
        // Organisation icon
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            color: isVerified
                ? AppTheme.primary.withOpacity(0.1)
                : Colors.grey.shade100,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isVerified
                ? Icons.verified_outlined
                : Icons.help_outline,
            size:  16,
            color: isVerified ? AppTheme.primary : Colors.grey,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      identity['provider_name'] ?? 'Unknown provider',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (identity['provider_role'] != null) ...[
                    Text(
                      ' · ${identity['provider_role']}',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 12,
                        color: AppTheme.ink.withOpacity(0.5),
                      ),
                    ),
                  ],
                ],
              ),
              Row(
                children: [
                  if (isVerified)
                    const Icon(Icons.check_circle,
                        size: 11, color: AppTheme.encGreen),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      isVerified
                          ? '${identity['org_name']} — Verified organisation'
                          : identity['org_name'] ?? 'Unknown organisation',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 11,
                        color: isVerified
                            ? AppTheme.encGreen
                            : Colors.grey,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Shown if provider identity can't be loaded ───────────────────────────────
class _UnverifiedBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.warning_amber_outlined,
            size: 16, color: Colors.orange),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Provider identity could not be verified. '
            'Be cautious about sharing your location.',
            style: GoogleFonts.ebGaramond(
              fontSize: 12,
              color: Colors.orange.shade800,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Location option tile (unchanged from original) ───────────────────────────
class _LocationOption extends StatelessWidget {
  final IconData icon;
  final String   label;
  final String   sublabel;
  final Color    color;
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
      onTap:        onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width:   double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.2), width: 0.5),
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
                      fontSize:   13,
                      fontWeight: FontWeight.w600,
                      color:      AppTheme.ink,
                    ),
                  ),
                  Text(sublabel,
                    style: GoogleFonts.ebGaramond(
                      fontSize: 11,
                      color:    AppTheme.ink.withOpacity(0.45),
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