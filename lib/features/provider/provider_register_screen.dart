import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/theme/app_theme.dart';

final _supabase = Supabase.instance.client;

class ProviderRegisterScreen extends StatefulWidget {
  const ProviderRegisterScreen({super.key});

  @override
  State<ProviderRegisterScreen> createState() => _ProviderRegisterScreenState();
}

class _ProviderRegisterScreenState extends State<ProviderRegisterScreen> {
  final _formKey        = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passController  = TextEditingController();
  final _roleController  = TextEditingController();

  List<Map<String, dynamic>> _organisations = [];
  String? _selectedOrgId;
  bool _loading    = false;
  bool _submitted  = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadOrganisations();
  }

  Future<void> _loadOrganisations() async {
    final data = await _supabase
        .from('organisations')
        .select('id, name, type, country')
        .eq('verified', true)
        .order('name');
    setState(() => _organisations = List<Map<String, dynamic>>.from(data));
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedOrgId == null) {
      setState(() => _error = 'Please select your organisation');
      return;
    }

    setState(() { _loading = true; _error = null; });

    try {
      // 1. Create Supabase Auth account
      final authResponse = await _supabase.auth.signUp(
        email:    _emailController.text.trim(),
        password: _passController.text,
      );

      final userId = authResponse.user?.id;
      if (userId == null) throw Exception('Registration failed — no user returned');

      // 2. Insert provider row (approved = false — you approve in dashboard)
      await _supabase.from('providers').insert({
        'id':              userId,
        'organisation_id': _selectedOrgId,
        'full_name':       _nameController.text.trim(),
        'role':            _roleController.text.trim(),
        'approved':        false,
      });

      setState(() { _loading = false; _submitted = true; });
    } on AuthException catch (e) {
      setState(() { _loading = false; _error = e.message; });
    } catch (e) {
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) return _PendingApprovalScreen();

    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        title: const Text('Provider Registration',
            style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // Info banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppTheme.primary.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_outlined,
                        color: AppTheme.primary, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Provider accounts are linked to a verified organisation '
                        'and require manual approval before activation.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.ink.withOpacity(0.7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              _label('Full name'),
              _field(
                controller: _nameController,
                hint: 'Dr. Jane Wanjiru',
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Required' : null,
              ),

              const SizedBox(height: 16),

              _label('Role / Title'),
              _field(
                controller: _roleController,
                hint: 'Nurse, Paramedic, Field Coordinator…',
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Required' : null,
              ),

              const SizedBox(height: 16),

              _label('Work email'),
              _field(
                controller: _emailController,
                hint: 'you@organisation.org',
                keyboard: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (!v.contains('@')) return 'Enter a valid email';
                  return null;
                },
              ),

              const SizedBox(height: 16),

              _label('Password'),
              _field(
                controller: _passController,
                hint: '8+ characters',
                obscure: true,
                validator: (v) => (v == null || v.length < 8)
                    ? 'Minimum 8 characters' : null,
              ),

              const SizedBox(height: 16),

              _label('Organisation'),
              const SizedBox(height: 8),

              if (_organisations.isEmpty)
                const Center(child: CircularProgressIndicator())
              else
                DropdownButtonFormField<String>(
                  value: _selectedOrgId,
                  decoration: _inputDecoration('Select your organisation'),
                  items: _organisations.map((org) {
                    return DropdownMenuItem<String>(
                      value: org['id'] as String,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(org['name'] as String,
                              style: const TextStyle(
                                  fontSize: 14, color: AppTheme.ink)),
                          Text(
                            '${_orgTypeLabel(org['type'])} · ${org['country']}',
                            style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.ink.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _selectedOrgId = v),
                ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],

              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _register,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('Request Access',
                          style: TextStyle(color: Colors.white, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text,
        style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.ink)),
  );

  Widget _field({
    required TextEditingController controller,
    required String hint,
    bool obscure = false,
    TextInputType keyboard = TextInputType.text,
    String? Function(String?)? validator,
  }) =>
      TextFormField(
        controller:   controller,
        obscureText:  obscure,
        keyboardType: keyboard,
        validator:    validator,
        style: const TextStyle(color: AppTheme.ink),
        decoration:   _inputDecoration(hint),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: AppTheme.ink.withOpacity(0.4), fontSize: 13),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: AppTheme.primary, width: 1.5),
    ),
  );

  String _orgTypeLabel(String type) => switch (type) {
    'ngo'         => 'NGO',
    'hospital'    => 'Hospital',
    'emergency'   => 'Emergency Services',
    'government'  => 'Government',
    _             => 'Other',
  };
}

// ── Shown after registration — provider waits for your approval ─────────────
class _PendingApprovalScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72, height: 72,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.hourglass_top_rounded,
                    size: 36, color: AppTheme.primary),
              ),
              const SizedBox(height: 24),
              Text(
                'Registration received',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Your account is pending approval. You will receive an email '
                'once your credentials have been verified. This usually takes '
                'less than 24 hours.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.ink.withOpacity(0.6),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}