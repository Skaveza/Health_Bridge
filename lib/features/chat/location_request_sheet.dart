import 'package:flutter/material.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/supabase_service.dart';

/// Bottom sheet the provider sees before sending a location request.
/// Forces selection of a typed reason — creates an audit trail and
/// raises the friction cost of abusive requests.
class LocationRequestSheet extends StatefulWidget {
  final String sessionId;

  const LocationRequestSheet({super.key, required this.sessionId});

  /// Show the sheet. Returns true if the request was sent successfully.
  static Future<bool> show(BuildContext context, String sessionId) async {
    final result = await showModalBottomSheet<bool>(
      context:        context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LocationRequestSheet(sessionId: sessionId),
    );
    return result ?? false;
  }

  @override
  State<LocationRequestSheet> createState() => _LocationRequestSheetState();
}

class _LocationRequestSheetState extends State<LocationRequestSheet> {
  static const _reasons = [
    (
      value: 'dispatching_ambulance',
      label: 'Dispatching ambulance',
      icon:  Icons.local_hospital_outlined,
    ),
    (
      value: 'coordinating_evacuation',
      label: 'Coordinating evacuation',
      icon:  Icons.directions_run,
    ),
    (
      value: 'confirming_delivery_point',
      label: 'Confirming delivery point',
      icon:  Icons.inventory_2_outlined,
    ),
    (
      value: 'search_and_rescue',
      label: 'Search and rescue',
      icon:  Icons.saved_search,
    ),
    (
      value: 'other',
      label: 'Other',
      icon:  Icons.more_horiz,
    ),
  ];

  String? _selectedReason;
  final _noteController = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    if (_selectedReason == null) {
      setState(() => _error = 'Please select a reason');
      return;
    }
    if (_selectedReason == 'other' &&
        _noteController.text.trim().isEmpty) {
      setState(() => _error = 'Please describe the reason');
      return;
    }

    setState(() { _loading = true; _error = null; });

    final sent = await SupabaseService.requestLocation(
      sessionId:  widget.sessionId,
      reason:     _selectedReason!,
      reasonNote: _selectedReason == 'other'
          ? _noteController.text.trim()
          : null,
    );

    if (!mounted) return;

    if (!sent) {
      setState(() {
        _loading = false;
        _error   = 'A location request has already been sent for this session.';
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left:   20,
          right:  20,
          top:    20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Handle
            Center(
              child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color:        Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Header
            Row(
              children: [
                Icon(Icons.location_on_outlined,
                    color: AppTheme.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Request patient location',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            Text(
              'Select a reason. This is logged and shown to the patient '
              'alongside your verified identity.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.ink.withOpacity(0.55),
                height: 1.4,
              ),
            ),

            const SizedBox(height: 16),

            // Reason options
            ..._reasons.map((r) => _ReasonTile(
              icon:     r.icon,
              label:    r.label,
              selected: _selectedReason == r.value,
              onTap:    () => setState(() => _selectedReason = r.value),
            )),

            // Free-text note (only when 'other' selected)
            if (_selectedReason == 'other') ...[
              const SizedBox(height: 12),
              TextField(
                controller:  _noteController,
                style: TextStyle(color: AppTheme.ink, fontSize: 13),
                decoration:  InputDecoration(
                  hintText: 'Briefly describe the reason…',
                  hintStyle: TextStyle(
                      color: AppTheme.ink.withOpacity(0.4), fontSize: 13),
                  filled:    true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                maxLines: 2,
              ),
            ],

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12)),
            ],

            const SizedBox(height: 20),

            // One-request-only warning
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      size: 14, color: Colors.amber.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You can only request location once per session.',
                      style: TextStyle(
                          fontSize: 12, color: Colors.amber.shade800),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Send location request',
                        style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  final IconData icon;
  final String   label;
  final bool     selected;
  final VoidCallback onTap;

  const _ReasonTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withOpacity(0.08)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? AppTheme.primary.withOpacity(0.4)
                : Colors.grey.shade200,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                size:  16,
                color: selected ? AppTheme.primary : AppTheme.ink.withOpacity(0.4)),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize:   13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color:      selected ? AppTheme.ink : AppTheme.ink.withOpacity(0.7),
              ),
            ),
            const Spacer(),
            if (selected)
              Icon(Icons.check_circle,
                  size: 16, color: AppTheme.primary),
          ],
        ),
      ),
    );
  }
}