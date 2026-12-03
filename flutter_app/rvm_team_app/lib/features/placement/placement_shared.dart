import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_stage2_models.dart';
import '../../platform/call_launcher.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// The placement team's Campus home, the one job and drive link that stays
/// outside the Team app (Pack 06 N12, N04).
const placementCampusUrl = 'https://jobs.rvmcad.org';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Fri 20 Nov", the pack's short day.
String placementDay(DateTime? value) {
  if (value == null) return '—';
  final d = value.toLocal();
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

/// "Fri 20 Nov 2026", for a letter or a joining date.
String placementFullDay(DateTime? value) {
  if (value == null) return '—';
  final d = value.toLocal();
  return '${placementDay(d)} ${d.year}';
}

/// "Mon 7 Dec · 11:00".
String placementDateTime(DateTime? value) {
  if (value == null) return '—';
  final d = value.toLocal();
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${placementDay(d)} · $h:${d.minute.toString().padLeft(2, '0')}';
}

/// The company's square initials: Kaveriya Precision Tools gives KP.
String placementInitials(String? name) {
  final words = (name ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '—';
  if (words.length == 1) {
    final w = words.first;
    return (w.length == 1 ? w : w.substring(0, 2)).toUpperCase();
  }
  return (words.first[0] + words.last[0]).toUpperCase();
}

/// The follow-up's state line: Overdue 10 days, Due today 11:30, Coming up
/// Fri 4 Dec, Closed.
String placementFollowupState(PlacementFollowup f) {
  if (f.isClosed) {
    return f.status == 'not_converted' ? 'Closed · not converted' : 'Closed';
  }
  final days = f.daysOverdue;
  if (days == null) return (f.status ?? 'Follow-up').replaceAll('_', ' ');
  if (days > 0) return 'Overdue $days ${days == 1 ? 'day' : 'days'}';
  if (days == 0) return 'Due today';
  return 'Due ${placementDay(f.followUpDate)}';
}

/// The state's pill tone.
TeamPillTone placementFollowupTone(PlacementFollowup f) {
  final days = f.daysOverdue;
  if (f.isClosed) return TeamPillTone.success;
  if (days != null && days > 0) return TeamPillTone.danger;
  if (days != null && days == 0) return TeamPillTone.warning;
  return TeamPillTone.neutral;
}

/// The contact and number line, with only the parts the row really has.
String placementContactLine(PlacementFollowup f) {
  final parts = [
    if ((f.contactName ?? '').isNotEmpty) f.contactName!,
    if ((f.contactRole ?? '').isNotEmpty) f.contactRole!,
    f.phoneMasked ?? 'Number masked',
  ];
  return parts.join(' · ');
}

/// The day clock (Pack 06: day count plus bar; day 15 onward is late). The
/// task's day 1 is [ageDays] 0: day N of 14.
class PlacementDayClock extends StatelessWidget {
  const PlacementDayClock({super.key, required this.ageDays, this.onShell = false});

  final int ageDays;
  final bool onShell;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final day = ageDays + 1;
    final late = day > 14;
    final ratio = (day / 14).clamp(0.0, 1.0).toDouble();
    final accent = late
        ? (onShell ? p.dangerOnShell : p.danger)
        : (onShell ? p.shellMuted : p.textMuted);
    final barFill = late ? p.danger : null;
    final textStyle = RvmType.caption.copyWith(
        color: accent, fontWeight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TeamFitText('Day $day of 14',
                  oneLine: true, style: textStyle),
            ),
            const SizedBox(width: RvmSpacing.sm),
            Flexible(
              child: TeamFitText(
                late
                    ? '${day - 14} ${day - 14 == 1 ? 'day' : 'days'} late'
                    : '${14 - day} ${14 - day == 1 ? 'day' : 'days'} left',
                oneLine: true,
                textAlign: TextAlign.right,
                style: textStyle,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(RvmRadius.full),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: onShell ? p.shellSurface2 : p.surface2,
            valueColor: AlwaysStoppedAnimation<Color>(
                barFill ?? (ratio >= 1 ? p.accent : p.primary)),
          ),
        ),
      ],
    );
  }
}

/// The pack's square company initials on the dark hero.
class PlacementCompanyAvatar extends StatelessWidget {
  const PlacementCompanyAvatar({super.key, required this.name, this.size = 48});

  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.shellSurface2,
        borderRadius: BorderRadius.circular(RvmRadius.md),
      ),
      child: Text(
        placementInitials(name),
        style: RvmType.label.copyWith(
          color: p.onShell,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

/// The pack's student avatar on the verification hero (a circle).
class PlacementStudentAvatar extends StatelessWidget {
  const PlacementStudentAvatar({super.key, required this.name, this.size = 48});

  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.shellSurface2,
        shape: BoxShape.circle,
      ),
      child: Text(
        placementInitials(name),
        style: RvmType.label.copyWith(
          color: p.onShell,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.32,
        ),
      ),
    );
  }
}

/// The big orange call disc on a company card (`.iconbtn.call`).
class PlacementCallButton extends StatelessWidget {
  const PlacementCallButton({super.key, required this.onPressed, this.tooltip});

  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onPressed != null;
    return SizedBox(
      width: RvmSize.tapMin,
      height: RvmSize.tapMin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled ? p.primaryGradient : null,
          color: enabled ? null : p.surface2,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(Icons.call_rounded,
              color: enabled ? p.onPrimary : p.textMuted),
        ),
      ),
    );
  }
}

/// One company in the follow-up list: the name, city and turnover when the
/// server sends them, the follow-up state and call count, the contact with
/// the masked number, the latest remark, and the call disc.
class PlacementCompanyCard extends StatelessWidget {
  const PlacementCompanyCard({
    super.key,
    required this.followup,
    this.onTap,
    this.onCall,
    this.readOnly = false,
  });

  final PlacementFollowup followup;
  final VoidCallback? onTap;
  final VoidCallback? onCall;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = followup;
    final meta = [
      if ((f.city ?? '').isNotEmpty) f.city!,
      if ((f.contactRole ?? '').isNotEmpty && (f.contactName ?? '').isEmpty)
        f.contactRole!,
    ].join(', ');
    return TeamCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.companyName ?? 'Company',
                    style: RvmType.h3.copyWith(color: p.text)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (meta.isNotEmpty)
                      Text(meta,
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    if ((f.turnoverBand ?? '').isNotEmpty)
                      TeamPill(label: f.turnoverBand!, dense: true),
                    TeamPill(
                      label: placementFollowupState(f),
                      tone: placementFollowupTone(f),
                      dense: true,
                    ),
                    if (f.callCount != null)
                      Text(
                          '${f.callCount} ${f.callCount == 1 ? 'call' : 'calls'}',
                          style:
                              RvmType.caption.copyWith(color: p.textMuted)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  readOnly
                      ? 'Number hidden · not your company'
                      : placementContactLine(f),
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
                if ((f.latestRemark ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('“${f.latestRemark}”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
              ],
            ),
          ),
          if (!readOnly && onCall != null) ...[
            const SizedBox(width: RvmSpacing.sm),
            PlacementCallButton(
              tooltip: 'Call ${f.companyName ?? 'company'}',
              onPressed: onCall,
            ),
          ],
        ],
      ),
    );
  }
}

/// The orange tint highlight card the pack uses for the proof past 14 days.
class PlacementBadNote extends StatelessWidget {
  const PlacementBadNote({
    super.key,
    required this.title,
    required this.message,
    this.child,
  });

  final String title, message;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      color: p.dangerTint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TeamPill(label: title, tone: TeamPillTone.danger),
          const SizedBox(height: RvmSpacing.sm),
          Text(message, style: RvmType.bodySm.copyWith(color: p.text)),
          if (child != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            child!,
          ],
        ],
      ),
    );
  }
}

/// One proof check card in the queue: the student, the source, the company,
/// the day clock and the two call pills.
class PlacementProofCard extends StatelessWidget {
  const PlacementProofCard({super.key, required this.proof, this.onTap});

  final PlacementVerification proof;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final studentConfirmed = proof.studentConfirmed;
    final companyConfirmed = proof.companyConfirmed;
    final subtitle = [
      if ((proof.course ?? '').isNotEmpty) proof.course!,
      if ((proof.role ?? '').isNotEmpty) proof.role!,
      if ((proof.joiningDate ?? proof.createdAt) != null)
        'joined ${placementDay(proof.joiningDate ?? proof.createdAt)}',
    ].join(' · ');
    return TeamCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(proof.studentName ?? 'Student',
                  style: RvmType.h3.copyWith(color: p.text)),
              TeamPill(
                label: proof.fromCompany
                    ? 'Company marked hired'
                    : 'Student sent proof',
                tone: proof.fromCompany
                    ? TeamPillTone.dark
                    : TeamPillTone.orange,
                dense: true,
              ),
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(subtitle,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          if ((proof.company ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(proof.company!,
                style: RvmType.bodySm.copyWith(
                    color: p.text, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: RvmSpacing.s3),
          PlacementDayClock(ageDays: proof.ageDays),
          const SizedBox(height: RvmSpacing.s3),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              TeamPill(
                label: studentConfirmed
                    ? 'Student confirmed'
                    : 'Student not called',
                tone: studentConfirmed
                    ? TeamPillTone.success
                    : TeamPillTone.neutral,
                dense: true,
              ),
              TeamPill(
                label: companyConfirmed
                    ? 'Company confirmed'
                    : 'Company not called',
                tone: companyConfirmed
                    ? TeamPillTone.success
                    : TeamPillTone.neutral,
                dense: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A done proof as one compact row with its real end state.
class PlacementProofDoneRow extends StatelessWidget {
  const PlacementProofDoneRow({super.key, required this.proof, this.onTap});

  final PlacementVerification proof;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = proof.doneLabel;
    final tone = switch (label) {
      'Paid' => TeamPillTone.success,
      'Rejected' || 'Payout failed' => TeamPillTone.danger,
      _ => TeamPillTone.neutral,
    };
    final when = proof.approvedAt ?? proof.createdAt;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TeamIconBadge(icon: Icons.fact_check_outlined),
            const SizedBox(width: RvmSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${proof.studentName ?? 'Student'} · ${proof.company ?? 'Company'}',
                    style: RvmType.body.copyWith(
                        color: p.text, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      '$label ${placementDay(when)}',
                      if ((proof.approvedBy ?? '').isNotEmpty)
                        'by ${proof.approvedBy}',
                      if ((proof.rejectionReason ?? '').isNotEmpty)
                        proof.rejectionReason!,
                    ].join(' · '),
                    style: RvmType.bodySm.copyWith(color: p.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: RvmSpacing.sm),
            TeamPill(label: label, tone: tone, dense: true),
          ],
        ),
      ),
    );
  }
}

/// What a company call screen needs: the row it came from and the number the
/// server revealed at the tap. The number lives only in memory, never in a
/// route or a log.
class PlacementCallArgs {
  const PlacementCallArgs({required this.followup, this.phone});

  final PlacementFollowup followup;
  final String? phone;
}

/// What a verification call form needs.
class PlacementVerifyCallArgs {
  const PlacementVerifyCallArgs({
    required this.proof,
    required this.kind,
  });

  final PlacementVerification proof;
  final String kind;
}

/// Reveals the company number (the logged call start), opens the phone's
/// dialer and then the Calling screen. A closed or someone else's company is
/// refused before the number is asked for.
Future<void> startPlacementCall(BuildContext context, PlacementFollowup f) async {
  if (f.isClosed) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('This follow-up is closed. Set a new follow-up first.')));
    return;
  }
  if (f.isMine == false) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('This company is allotted to someone else.')));
    return;
  }
  final repo = stage2RepositoryOrNull();
  final launcher = GetIt.instance.isRegistered<CallLauncher>()
      ? GetIt.instance<CallLauncher>()
      : null;
  if (repo == null || launcher == null) return;
  String phone;
  try {
    phone = await repo.revealCompany(f.entryId,
        key: 'company-reveal-${DateTime.now().microsecondsSinceEpoch}');
  } on Failure catch (failure) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
    return;
  }
  final opened = await launcher.dialNumber(phone);
  if (!context.mounted) return;
  if (opened is CallDialerOpened) {
    context.push('/placement/call/${f.entryId}',
        extra: PlacementCallArgs(followup: f, phone: phone));
  } else {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(opened.message)));
  }
}

/// Reveals the student's or company's number for a proof check (the logged
/// call start), opens the dialer and then the verification call form.
Future<void> startPlacementVerifyCall(
    BuildContext context, PlacementVerification proof,
    {required String kind}) async {
  final repo = stage2RepositoryOrNull();
  final launcher = GetIt.instance.isRegistered<CallLauncher>()
      ? GetIt.instance<CallLauncher>()
      : null;
  if (repo == null || launcher == null) return;
  String phone;
  try {
    phone = await repo.revealPlacement(proof.id,
        kind: kind, key: 'place-reveal-${DateTime.now().microsecondsSinceEpoch}');
  } on Failure catch (failure) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
    return;
  }
  final opened = await launcher.dialNumber(phone);
  if (!context.mounted) return;
  if (opened is CallDialerOpened) {
    context.push('/placement/verify/${proof.id}/call/$kind',
        extra: PlacementVerifyCallArgs(proof: proof, kind: kind));
  } else {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(opened.message)));
  }
}

/// The common "Call again" action on the Calling screen.
Future<void> placementCallAgain(BuildContext context, PlacementFollowup f) async {
  final repo = stage2RepositoryOrNull();
  final launcher = GetIt.instance.isRegistered<CallLauncher>()
      ? GetIt.instance<CallLauncher>()
      : null;
  if (repo == null || launcher == null) return;
  try {
    final phone = await repo.revealCompany(f.entryId,
        key: 'company-reveal-${DateTime.now().microsecondsSinceEpoch}');
    final opened = await launcher.dialNumber(phone);
    if (context.mounted && opened is! CallDialerOpened) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(opened.message)));
    }
  } on Failure catch (failure) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}


/// A fixed 56 px app-bar title at large text: the words keep a readable
/// size and cut with an ellipsis instead of overflowing the bar.
Widget placementTitle(String text) => MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
    );

/// A pill in an app bar's actions at large text.
Widget placementBarPill(Widget child) =>
    MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child);
