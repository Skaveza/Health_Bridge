import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/supabase_service.dart';

class ChwTriageScreen extends StatefulWidget {
  const ChwTriageScreen({super.key});

  @override
  State<ChwTriageScreen> createState() => _ChwTriageScreenState();
}

class _ChwTriageScreenState extends State<ChwTriageScreen> {
  int _step = 0;
  int? _selected;
  bool _loading = false;
  final List<_TriageOption> _answers = [];

  final _steps = const [
    _TriageStep(
      question: 'What best describes the situation?',
      options: [
        _TriageOption(
          label: 'Life-threatening emergency',
          sublabel: 'Chest pain, difficulty breathing, unconscious',
        ),
        _TriageOption(
          label: 'Serious but stable',
          sublabel: 'High fever, injury, severe pain',
        ),
        _TriageOption(
          label: 'Needs medical guidance',
          sublabel: 'Wound care, medication advice',
        ),
      ],
    ),
    _TriageStep(
      question: 'How many patients need help?',
      options: [
        _TriageOption(
          label: 'One patient',
          sublabel: 'Single person needs assistance',
        ),
        _TriageOption(
          label: 'Two to five patients',
          sublabel: 'Small group situation',
        ),
        _TriageOption(
          label: 'More than five',
          sublabel: 'Mass casualty or outbreak',
        ),
      ],
    ),
    _TriageStep(
      question: 'How is your connectivity right now?',
      options: [
        _TriageOption(
          label: 'Good connection',
          sublabel: 'Stable mobile or internet access',
        ),
        _TriageOption(
          label: 'Intermittent signal',
          sublabel: 'Connection drops frequently',
        ),
        _TriageOption(
          label: 'Very poor / offline risk',
          sublabel: 'May lose connection at any moment',
        ),
      ],
    ),
  ];

  Future<void> _next() async {
    if (_selected == null || _loading) return;
    _answers.add(_steps[_step].options[_selected!]);

    if (_step < _steps.length - 1) {
      setState(() {
        _step++;
        _selected = null;
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final urgency = _answers.first.label.contains('Life')
          ? 'urgent'
          : _answers.first.label.contains('Serious')
              ? 'moderate'
              : 'stable';

      final sessionId = await SupabaseService.createSession(urgency);
      if (mounted) context.go('/chw/chat/$sessionId');
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to connect: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];

    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 10),
              color: Colors.black.withOpacity(0.2),
              child: Row(
                children: [
                  const Icon(Icons.person_outline,
                      color: Colors.white70, size: 14),
                  const SizedBox(width: 8),
                  Text(
                    'Completing triage on behalf of patient',
                    style: GoogleFonts.ebGaramond(
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () => context.go('/chw'),
                    child: const Icon(Icons.arrow_back_ios,
                        color: Colors.white54, size: 16),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 6, height: 6,
                        decoration: const BoxDecoration(
                          color: AppTheme.encGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text('Encrypted',
                        style: GoogleFonts.ebGaramond(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: List.generate(_steps.length, (i) {
                  final isActive = i == _step;
                  final isDone = i < _step;
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(
                          right: i < _steps.length - 1 ? 6 : 0),
                      height: 3,
                      decoration: BoxDecoration(
                        color: isDone
                            ? Colors.white
                            : isActive
                                ? Colors.white60
                                : Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Step ${_step + 1} of ${_steps.length}',
                style: GoogleFonts.ebGaramond(
                  fontSize: 12,
                  color: Colors.white60,
                ),
              ),
            ),

            const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                step.question,
                style: GoogleFonts.ebGaramond(
                  fontSize: 26,
                  fontWeight: FontWeight.w400,
                  height: 1.25,
                  color: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 18),

            ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: step.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final opt = step.options[i];
                final isSelected = _selected == i;
                return InkWell(
                  onTap: () => setState(() => _selected = i),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white
                          : Colors.black.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.white24,
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(opt.label,
                                style: GoogleFonts.ebGaramond(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected
                                      ? AppTheme.primary
                                      : Colors.white,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(opt.sublabel,
                                style: GoogleFonts.ebGaramond(
                                  fontSize: 12,
                                  color: isSelected
                                      ? AppTheme.primaryLight
                                      : Colors.white60,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          Container(
                            width: 22, height: 22,
                            decoration: BoxDecoration(
                              color: AppTheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check,
                                size: 13, color: Colors.white),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: InkWell(
                onTap: _selected == null || _loading ? null : _next,
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: _selected == null
                        ? Colors.white24
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: _loading
                        ? const SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _step < _steps.length - 1
                                ? 'Continue'
                                : 'Connect to provider',
                            style: GoogleFonts.ebGaramond(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: _selected == null
                                  ? Colors.white38
                                  : AppTheme.primary,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TriageStep {
  final String question;
  final List<_TriageOption> options;
  const _TriageStep({required this.question, required this.options});
}

class _TriageOption {
  final String label;
  final String sublabel;
  const _TriageOption({required this.label, required this.sublabel});
}
