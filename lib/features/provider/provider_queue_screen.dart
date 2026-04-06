import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/supabase_service.dart';

class ProviderQueueScreen extends StatefulWidget {
  const ProviderQueueScreen({super.key});

  @override
  State<ProviderQueueScreen> createState() => _ProviderQueueScreenState();
}

class _ProviderQueueScreenState extends State<ProviderQueueScreen> {
  late Stream<List<Map<String, dynamic>>> _sessionsStream;

  @override
  void initState() {
    super.initState();
    _sessionsStream = SupabaseService.sessionsStream();
  }

  String _summaryFromUrgency(String urgency) => switch (urgency) {
    'urgent'   => 'Life-threatening emergency',
    'moderate' => 'Serious but stable',
    _          => 'Needs medical guidance',
  };

  String _timeAgo(String isoString) {
    final created = DateTime.parse(isoString);
    final diff    = DateTime.now().difference(created);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    return '${diff.inHours}h ago';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _sessionsStream,
          builder: (context, snapshot) {
            final allSessions = snapshot.data ?? [];
            final sessions = allSessions
                .where((s) => s['status'] == 'waiting')
                .toList();

            final urgent   = sessions.where((s) => s['urgency'] == 'urgent').length;
            final moderate = sessions.where((s) => s['urgency'] == 'moderate').length;
            final stable   = sessions.where((s) => s['urgency'] == 'stable').length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Container(
                  color: AppTheme.primary,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Healthbridge',
                            style: GoogleFonts.ebGaramond(
                              fontSize: 20,
                              fontStyle: FontStyle.italic,
                              color: Colors.white,
                            ),
                          ),
                          Text('Provider dashboard',
                            style: GoogleFonts.ebGaramond(
                              fontSize: 11,
                              color: Colors.white54,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            width: 7, height: 7,
                            decoration: const BoxDecoration(
                              color: AppTheme.encGreen,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('On call',
                            style: GoogleFonts.ebGaramond(
                              fontSize: 12,
                              color: AppTheme.encGreen,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      _StatCard(value: '${sessions.length}', label: 'Waiting', color: AppTheme.primary),
                      const SizedBox(width: 8),
                      _StatCard(value: '$urgent',   label: 'Urgent',   color: const Color(0xFFB94040)),
                      const SizedBox(width: 8),
                      _StatCard(value: '$moderate', label: 'Moderate', color: const Color(0xFFA07830)),
                      const SizedBox(width: 8),
                      _StatCard(value: '$stable',   label: 'Stable',   color: const Color(0xFF3A7A5A)),
                    ],
                  ),
                ),

                const Divider(height: 0.5),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    'INCOMING REQUESTS — ANONYMOUS SESSIONS',
                    style: GoogleFonts.ebGaramond(
                      fontSize: 10,
                      color: AppTheme.ink.withOpacity(0.4),
                      letterSpacing: 0.1,
                    ),
                  ),
                ),

                Expanded(
                  child: snapshot.connectionState == ConnectionState.waiting
                      ? const Center(child: CircularProgressIndicator())
                      : sessions.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.inbox_outlined, size: 48,
                                      color: AppTheme.ink.withOpacity(0.15)),
                                  const SizedBox(height: 12),
                                  Text('No active sessions',
                                    style: GoogleFonts.ebGaramond(
                                      fontSize: 16,
                                      color: AppTheme.ink.withOpacity(0.3),
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('Waiting for patients to connect',
                                    style: GoogleFonts.ebGaramond(
                                      fontSize: 12,
                                      color: AppTheme.ink.withOpacity(0.2),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              itemCount: sessions.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final s = sessions[i];
                                return _QueueCard(
                                  session: _SessionItem(
                                    sessionId: s['id'] as String,
                                    urgency:   s['urgency'] as String,
                                    summary:   _summaryFromUrgency(s['urgency'] as String),
                                    waitTime:  _timeAgo(s['created_at'] as String),
                                  ),
                                  onTap: () => context.go('/provider/chat/${s['id']}'),
                                );
                              },
                            ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SessionItem {
  final String sessionId;
  final String urgency;
  final String summary;
  final String waitTime;
  const _SessionItem({
    required this.sessionId,
    required this.urgency,
    required this.summary,
    required this.waitTime,
  });
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _StatCard({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(value,
              style: GoogleFonts.ebGaramond(
                fontSize: 24,
                fontWeight: FontWeight.w400,
                color: color,
              ),
            ),
            Text(label,
              style: GoogleFonts.ebGaramond(
                fontSize: 10,
                color: AppTheme.ink.withOpacity(0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  final _SessionItem session;
  final VoidCallback onTap;
  const _QueueCard({super.key, required this.session, required this.onTap});

  Color get _urgencyColor => switch (session.urgency) {
    'urgent'   => const Color(0xFFB94040),
    'moderate' => const Color(0xFFA07830),
    _          => const Color(0xFF3A7A5A),
  };

  Color get _urgencyBg => switch (session.urgency) {
    'urgent'   => const Color(0xFFF9EAEA),
    'moderate' => const Color(0xFFFDF3E3),
    _          => const Color(0xFFE8F5EE),
  };

  String get _urgencyLabel => switch (session.urgency) {
    'urgent'   => 'Urgent',
    'moderate' => 'Moderate',
    _          => 'Stable',
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 4, height: 80,
              decoration: BoxDecoration(
                color: _urgencyColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(10),
                  bottomLeft: Radius.circular(10),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SESSION #${session.sessionId}',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 10,
                        color: AppTheme.ink.withOpacity(0.4),
                        letterSpacing: 0.06,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(session.summary,
                      style: GoogleFonts.ebGaramond(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text('Arrived ${session.waitTime}',
                          style: GoogleFonts.ebGaramond(
                            fontSize: 11,
                            color: AppTheme.ink.withOpacity(0.4),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('No location stored',
                          style: GoogleFonts.ebGaramond(
                            fontSize: 11,
                            color: AppTheme.ink.withOpacity(0.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _urgencyBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(_urgencyLabel,
                  style: GoogleFonts.ebGaramond(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _urgencyColor,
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
