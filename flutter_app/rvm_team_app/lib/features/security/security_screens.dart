import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../bloc/team_auth_bloc.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// The server's answer about this phone (#52): waiting for HR, signed in
/// elsewhere, not punched in, or outside the shift. It loads `/team/access`
/// and never guesses.
///
/// team.security_wait as a template pass (kit team.security_wait): the dark
/// app bar, then the kit's centred state (the icon in its circle, the real
/// title and message), the action as the kit's pill and Sign out as the
/// crimson outline. The first answer ("waiting for HR") draws its action as
/// the screen's one orange fade; the others, which have no main action of
/// their own, draw the dark pill, as the kit's control map does.
class SecurityWaitScreen extends StatefulWidget {
  const SecurityWaitScreen({super.key});
  @override
  State<SecurityWaitScreen> createState() => _SecurityWaitScreenState();
}

class _SecurityWaitScreenState extends State<SecurityWaitScreen> {
  Future<TeamAccess>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().access();
      });

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Access',
      body: FutureBuilder<TeamAccess>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Checking this phone…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final access = snapshot.data;
          if (access == null) return stage2Empty('No access answer.');
          if (access.devicePending) {
            return _WaitPanel(
              icon: Icons.phone_android,
              title: 'This phone is waiting for HR',
              message:
                  'HR has to approve this phone before the Team app opens here. '
                  'Use your old phone, or sign in again after HR approves it.',
              onCheck: _load,
              onSignOut: () => context
                  .read<TeamAuthBloc>()
                  .add(const TeamSignedOut()),
              primary: true,
            );
          }
          if (!access.sessionLive || access.sessionSuperseded) {
            return _WaitPanel(
              icon: Icons.devices_other,
              title: 'Signed in on another phone',
              message:
                  'This sign-in ended when you signed in on another phone. '
                  'Sign in again here to use this phone.',
              onCheck: _load,
              onSignOut: () => context
                  .read<TeamAuthBloc>()
                  .add(const TeamSignedOut()),
            );
          }
          if (!access.punchedIn) {
            return _WaitPanel(
              icon: Icons.fingerprint,
              title: 'Punch in first',
              message: 'Punch in for today to use this screen.',
              onCheck: () => context.push('/me/punch').then((_) => _load()),
              actionLabel: 'Punch in',
            );
          }
          if (!access.onShift) {
            return _WaitPanel(
              icon: Icons.schedule,
              title: 'Outside your shift',
              message:
                  'This screen is open during your shift. Ask HR if the hours look wrong.',
              onCheck: _load,
            );
          }
          return _WaitPanel(
            icon: Icons.verified_user_outlined,
            title: 'You have access',
            message: 'This phone is approved and you are punched in.',
            onCheck: () => context.go('/home'),
            actionLabel: 'Open Home',
          );
        },
      ),
    );
  }
}

class _WaitPanel extends StatelessWidget {
  const _WaitPanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.onCheck,
    this.onSignOut,
    this.actionLabel = 'Check again',
    this.primary = false,
  });
  final IconData icon;
  final String title, message, actionLabel;
  final VoidCallback onCheck;
  final VoidCallback? onSignOut;

  /// The screen's one orange fade on the first answer; the dark pill on the
  /// rest (the kit's control map: button primary-lg for C01, dark-lg for the
  /// others).
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final action = primary
        ? TeamFadeButton(
            label: actionLabel,
            icon: Icons.refresh_rounded,
            block: true,
            onPressed: onCheck,
          )
        : TeamDarkButton(
            label: actionLabel,
            icon: Icons.refresh_rounded,
            block: true,
            onPressed: onCheck,
          );
    return TeamStateFrame(
      icon: icon,
      children: [
        Text(title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        Text(message,
            textAlign: TextAlign.center,
            style: RvmType.body.copyWith(color: p.textMuted)),
        action,
        if (onSignOut != null)
          TeamDangerOutlineButton(
            label: 'Sign out',
            block: true,
            onPressed: onSignOut,
          ),
      ],
    );
  }
}

/// HR and Super Admin: the phones waiting for approval (#52 item 5).
///
/// team.phone_approvals as a template pass (kit team.phone_approvals): the
/// dark app bar, then each phone as a kit card with its name, its real
/// status as a pill (pending is the yellow outline, approved the yellow
/// fill, refused the crimson), and Refuse (the outline) beside Approve.
/// Approve is the dark pill, not a fade: several phones can be waiting and
/// the fade is the screen's one main action (build plan rule 1, as the
/// approval cards do). The refusal dialog is not in the kit: "needs design".
class PhoneApprovalsScreen extends StatefulWidget {
  const PhoneApprovalsScreen({super.key});
  @override
  State<PhoneApprovalsScreen> createState() => _PhoneApprovalsScreenState();
}

class _PhoneApprovalsScreenState extends State<PhoneApprovalsScreen> {
  Future<List<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().deviceRequests();
      });

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Phones waiting',
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading phones…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final rows = snapshot.data ?? const [];
          if (rows.isEmpty) {
            return stage2Empty('No phone is waiting for approval.');
          }
          return ListView.separated(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: RvmSpacing.s3),
            itemBuilder: (_, i) => _PhoneCard(
              row: rows[i],
              onApprove: () => _decide(rows[i], approve: true),
              onRefuse: () => _decide(rows[i], approve: false),
            ),
          );
        },
      ),
    );
  }

  Future<void> _decide(Map<String, dynamic> row, {required bool approve}) async {
    final id = row['id']?.toString();
    if (id == null) return;
    String? note;
    if (!approve) {
      note = await _reason(context);
      if (note == null) return;
    }
    try {
      await stage2Repository().decideDevice(id,
          approve: approve,
          note: note,
          key: 'device-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(approve ? 'Phone approved.' : 'Phone refused.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<String?> _reason(BuildContext context) async {
    final out = await showTeamDialog<String>(
      context: context,
      builder: (_) => const _RefuseReasonDialog(),
    );
    return out != null && out.length >= 3 ? out : null;
  }
}

/// One phone waiting for HR. The real name, status and the two decisions.
class _PhoneCard extends StatelessWidget {
  const _PhoneCard({
    required this.row,
    required this.onApprove,
    required this.onRefuse,
  });

  final Map<String, dynamic> row;
  final VoidCallback onApprove;
  final VoidCallback onRefuse;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = row['employee_name'] ?? row['full_name'] ?? 'Employee';
    final status = row['status']?.toString() ?? 'pending';
    final pending = status.trim().toLowerCase() == 'pending';
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name.toString(),
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeamPill(
              label: status,
              tone: _statusTone(status),
              dense: true,
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamButtonPair(
            labels: const [
              (label: 'Approve', icon: null),
              (label: 'Refuse', icon: null),
            ],
            size: TeamButtonSize.lg,
            builder: (paired) => [
              TeamDarkButton(
                label: 'Approve',
                size: TeamButtonSize.lg,
                block: true,
                horizontalPadding:
                    paired ? teamButtonPairedPadding : null,
                onPressed: pending ? onApprove : null,
              ),
              TeamOutlineButton(
                label: 'Refuse',
                size: TeamButtonSize.lg,
                block: true,
                horizontalPadding:
                    paired ? teamButtonPairedPadding : null,
                onPressed: pending ? onRefuse : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The kit's colour meanings: approved is good news (the yellow fill),
  /// refused is bad (crimson), pending waits (the yellow outline).
  static TeamPillTone _statusTone(String status) =>
      switch (status.trim().toLowerCase()) {
        'approved' || 'accepted' => TeamPillTone.success,
        'rejected' || 'refused' || 'denied' => TeamPillTone.danger,
        'pending' => TeamPillTone.warning,
        _ => TeamPillTone.info,
      };
}

/// "Why refuse this phone?": the reason given back trimmed on Refuse
/// (nothing on Cancel). The dialog owns its field's controller and lets it go
/// only once it is gone: it used to be disposed as soon as the dialog
/// answered, while its closing transition still drew the TextField ("A
/// TextEditingController was used after being disposed", the same bug commit
/// 6dfeda0 fixed in the CRM lead's reference dialog).
class _RefuseReasonDialog extends StatefulWidget {
  const _RefuseReasonDialog();

  @override
  State<_RefuseReasonDialog> createState() => _RefuseReasonDialogState();
}

class _RefuseReasonDialogState extends State<_RefuseReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Why refuse this phone?'),
        content: TextField(
            controller: _reason,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(_reason.text.trim()),
              child: const Text('Refuse')),
        ],
      );
}

/// HR, CEO and Super Admin: the security alerts of the last days (#52 item 11).
///
/// team.security_alerts as a template pass (kit team.security_alerts): the
/// dark app bar, then the alerts as kit rows in one soft grey card (the
/// kind's icon box, the real title and the employee, code and day under
/// it). No action, so no fade.
class SecurityAlertsScreen extends StatefulWidget {
  const SecurityAlertsScreen({super.key});
  @override
  State<SecurityAlertsScreen> createState() => _SecurityAlertsScreenState();
}

class _SecurityAlertsScreenState extends State<SecurityAlertsScreen> {
  Future<List<TeamSecurityAlert>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().securityAlerts();
      });

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Security alerts',
      body: FutureBuilder<List<TeamSecurityAlert>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading alerts…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final alerts = snapshot.data ?? const [];
          if (alerts.isEmpty) return stage2Empty('No security alerts.');
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamListCard(rows: [
                for (final a in alerts) _AlertRow(alert: a),
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert});

  final TeamSecurityAlert alert;

  @override
  Widget build(BuildContext context) {
    final who = [
      alert.employeeName ?? 'Employee',
      if (alert.employeeCode != null) alert.employeeCode!,
      alert.day,
    ].join(' · ');
    return TeamListRow(
      icon: switch (alert.kind) {
        'new_phone' => Icons.phone_android,
        'outside_shift' => Icons.schedule,
        _ => Icons.visibility_outlined,
      },
      title: alert.title,
      subtitle: who,
    );
  }
}
