import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../complaints/complaints_screens.dart';
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_pack.dart';
import '../stage2/stage2_shared.dart';

AppRole _role(BuildContext context) =>
    context.read<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown;

/// `/desk` — the student desk queues (Pack 04, team.desk_home).
class DeskHomeScreen extends StatefulWidget {
  const DeskHomeScreen({super.key});
  @override
  State<DeskHomeScreen> createState() => _DeskHomeScreenState();
}

class _DeskHomeScreenState extends State<DeskHomeScreen> {
  Future<List<DeskQueue>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<DeskQueue>>? _load() {
    setState(() {
      _future = stage2Repository().deskCounts();
    });
    return _future;
  }

  static const _copy = {
    'paid_number_not_linked': (
      'Link a phone number',
      'Paid at the centre, number not on the admission',
      Icons.link_rounded
    ),
    'number_not_linked': (
      'Link a phone number',
      'Paid at the centre, number not on the admission',
      Icons.link_rounded
    ),
    'unlinked_paid': (
      'Link a phone number',
      'Paid at the centre, number not on the admission',
      Icons.link_rounded
    ),
    'phone_change_requests': (
      'Phone changes',
      'Lost or new phone · approve after checking ID',
      Icons.phone_iphone_rounded
    ),
    'phone_changes': (
      'Phone changes',
      'Lost or new phone · approve after checking ID',
      Icons.phone_iphone_rounded
    ),
    'phone_changes_open': (
      'Phone changes',
      'Lost or new phone · approve after checking ID',
      Icons.phone_iphone_rounded
    ),
    'extra_view_requests': (
      'Extra video views',
      'Ran out of the one view',
      Icons.play_circle_outline_rounded
    ),
    'view_requests': (
      'Extra video views',
      'Ran out of the one view',
      Icons.play_circle_outline_rounded
    ),
    'view_requests_open': (
      'Extra video views',
      'Ran out of the one view',
      Icons.play_circle_outline_rounded
    ),
    'complaints_open': (
      'Complaints',
      'Open complaints from the student app',
      Icons.chat_bubble_outline_rounded
    ),
    'complaints_reply_overdue': (
      'Complaints with no reply',
      'Reply due now · Past 48 hours moves to the Head of Operations',
      Icons.chat_bubble_outline_rounded
    ),
    'complaints_resolve_overdue': (
      'Complaints past 48 hours',
      'With the Head of Operations',
      Icons.chat_bubble_outline_rounded
    ),
    'complaints_escalated': (
      'Escalated complaints',
      'With the Head of Operations',
      Icons.chat_bubble_outline_rounded
    ),
    'fee_plan_pending': (
      'Fee plans to enter',
      'App sign-ups waiting for a plan',
      Icons.assignment_outlined
    ),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hoo = canSeeFeeFigures(_role(context));
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Student desk'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<List<DeskQueue>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the desk queues…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final counts = snapshot.data ?? const <DeskQueue>[];
          final fees = counts.where((q) => q.key == 'fee_plan_pending');
          final rest = counts.where((q) => q.key != 'fee_plan_pending');
          final ordered = hoo ? [...fees, ...rest] : [...rest, ...fees];
          if (ordered.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => stage2Pull(_load),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: stage2BodyPadding,
                children: [
                  stage2Empty('Nothing waiting'),
                  stage2Gap,
                  const TeamNotice(
                    text:
                        'New requests from the student app arrive here with a push.',
                    icon: Icons.notifications_none_rounded,
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                TeamListCard(rows: [
                  for (final q in ordered) _queueRow(context, q, hoo),
                ]),
                stage2Gap,
                const TeamNotice(
                  text:
                      'New requests from the student app arrive here with a push.',
                  icon: Icons.notifications_none_rounded,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _queueRow(BuildContext context, DeskQueue q, bool hoo) {
    final copy = _copy[q.key];
    final title = copy?.$1 ?? q.label;
    final base = copy?.$2 ?? (q.available ? '' : 'Not available yet');
    final detail = q.detail;
    final extra = <String>[
      if (detail?.oldestAgeHours != null && detail!.oldestAgeHours! > 0)
        'oldest ${detail.oldestAgeHours} h',
      if (detail?.doneToday != null && detail!.doneToday! > 0)
        '${detail.doneToday} done today',
      if (detail != null && detail.kinds.isNotEmpty)
        detail.kinds.entries.map((e) => '${e.key} ${e.value}').join(', '),
    ];
    final caption = extra.isEmpty
        ? base
        : [if (base.isNotEmpty) base, ...extra].join(' · ');
    final locked = q.key == 'fee_plan_pending' && !hoo;
    return TeamListRow(
      title: title,
      subtitle: locked ? 'The Head of Operations enters the plan' : caption,
      icon: copy?.$3,
      onTap: locked ? null : () => _open(q.key),
      trailing: locked
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PackCount(q.count),
                const SizedBox(width: 6),
                Icon(Icons.lock_outline_rounded,
                    size: 18, color: context.palette.textMuted),
              ],
            )
          : PackCount(q.count, zero: q.count == 0),
    );
  }

  void _open(String key) {
    switch (key) {
      case 'paid_number_not_linked':
      case 'number_not_linked':
      case 'unlinked_paid':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const LinkPhoneScreen()));
      case 'phone_change_requests':
      case 'phone_changes':
      case 'phone_changes_open':
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PhoneChangesScreen()));
      case 'extra_view_requests':
      case 'view_requests':
      case 'view_requests_open':
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ViewRequestsScreen()));
      case 'complaints_open':
      case 'complaints_reply_overdue':
      case 'complaints_resolve_overdue':
      case 'complaints_escalated':
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ComplaintsScreen(
                initialFilter: key == 'complaints_reply_overdue'
                    ? 'open'
                    : key == 'complaints_resolve_overdue' ||
                            key == 'complaints_escalated'
                        ? 'overdue'
                        : 'open')));
      case 'fee_plan_pending':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const FeePlanScreen()));
      default:
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('This queue opens on the Scheduler web.')));
    }
  }
}

/// `/desk/link` — find an admission and link the student's number.
class LinkPhoneScreen extends StatefulWidget {
  const LinkPhoneScreen({super.key});
  @override
  State<LinkPhoneScreen> createState() => _LinkPhoneScreenState();
}

class _LinkPhoneScreenState extends State<LinkPhoneScreen> {
  final _search = TextEditingController();
  final _phone = TextEditingController();
  final _phone2 = TextEditingController();
  List<LinkCandidate>? _candidates;
  LinkCandidate? _picked;
  String? _error;
  String? _success;
  bool _busy = false;
  bool _searched = false;
  Future<List<LinkRequest>>? _requests;

  @override
  void initState() {
    super.initState();
    _requests = stage2Repository().linkRequests();
  }

  @override
  void dispose() {
    _search.dispose();
    _phone.dispose();
    _phone2.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _search.clear();
      _phone.clear();
      _phone2.clear();
      _candidates = null;
      _picked = null;
      _error = null;
      _success = null;
      _searched = false;
    });
    _requests = stage2Repository().linkRequests();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_success != null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Link a phone')),
        body: ListView(
          padding: stage2BodyPadding,
          children: [
            TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TeamFitText(_success!,
                      style: RvmType.h2.copyWith(color: p.text)),
                  const SizedBox(height: RvmSpacing.xs),
                  Text(
                      'He can sign in with this number and tap "I have already paid".',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
              ),
            ),
            stage2Gap,
            TeamDarkButton(
                label: 'Link another', block: true, onPressed: _reset),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Link a phone')),
      body: ListView(
        padding: stage2BodyPadding,
        children: [
          FutureBuilder<List<LinkRequest>>(
            future: _requests,
            builder: (context, snapshot) {
              final requests = snapshot.data ?? const <LinkRequest>[];
              if (requests.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: RvmSpacing.md),
                child: Stage2Section(title: 'Waiting to be linked', children: [
                  TeamListCard(rows: [
                    for (final r in requests)
                      TeamListRow(
                        title: r.studentName,
                        subtitle: '${r.admissionNumber}'
                            '${r.phoneMasked == null ? '' : ' · ${r.phoneMasked}'}',
                        onTap: () {
                          _search.text = r.admissionNumber;
                          _find();
                        },
                      ),
                  ]),
                ]),
              );
            },
          ),
          TeamField(
            label: 'Name, admission number or phone',
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _find(),
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamOutlineButton(
            label: 'Find admission',
            icon: Icons.search_rounded,
            block: true,
            onPressed: _find,
          ),
          if (_candidates != null && _candidates!.isNotEmpty) ...[
            stage2Gap,
            PackSection(
                title: 'Pick the admission',
                caption: '${_candidates!.length} found'),
            const SizedBox(height: RvmSpacing.sm),
            TeamListCard(rows: [
              for (final c in _candidates!)
                TeamListRow(
                  title: c.name,
                  subtitle:
                      '${c.admissionNumber} · ${c.course}${c.batch.isEmpty ? '' : ' · ${c.batch}'}'
                      '${c.phoneMasked == null ? '' : ' · ${c.phoneMasked}'}',
                  onTap: () => setState(() => _picked = c),
                  trailing: Semantics(
                    inMutuallyExclusiveGroup: true,
                    checked: _picked == c,
                    child: Icon(
                      _picked == c
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: RvmSize.iconMd,
                      color: _picked == c ? p.text : p.textMuted,
                    ),
                  ),
                ),
            ]),
          ] else if (_searched && _candidates != null) ...[
            stage2Gap,
            TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No admission found',
                      style: RvmType.body.copyWith(
                          fontWeight: FontWeight.w700, color: p.text)),
                  const SizedBox(height: 2),
                  Text(
                      'Try the admission number from his receipt, or the phone number on the admission form.',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
              ),
            ),
          ],
          stage2Gap,
          TeamField(
            label: 'Student number',
            child: TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              maxLength: 16,
              buildCounter: TeamField.limitCounter,
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Enter it again',
            child: TextField(
              controller: _phone2,
              keyboardType: TextInputType.phone,
              maxLength: 16,
              buildCounter: TeamField.limitCounter,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
          ],
          stage2Gap,
          TeamFadeButton(
            label: _busy ? 'Linking…' : 'Link this phone',
            icon: Icons.link_rounded,
            block: true,
            onPressed: _busy || _picked == null ? null : _link,
          ),
          stage2Gap,
          const TeamNotice(
            text:
                'The student can then sign in with this number and tap "I have already paid".',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }

  Future<void> _find() async {
    setState(() => _error = null);
    try {
      final rows = await stage2Repository().linkCandidates(_search.text.trim());
      if (mounted) {
        setState(() {
          _candidates = rows;
          _picked = rows.length == 1 ? rows.first : null;
          _searched = true;
        });
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    }
  }

  Future<void> _link() async {
    final a = _phone.text.trim();
    final b = _phone2.text.trim();
    if (a.length < 10) {
      setState(() => _error = 'Enter the full ten-digit number.');
      return;
    }
    if (a != b) {
      setState(() => _error = 'The two numbers do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await stage2Repository().linkStudent(
          admissionId: _picked!.studentId,
          phone: a,
          reason: 'Linked from the Team app',
          key: 'link-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        setState(() => _success = '${_picked!.name}\'s phone is linked');
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.title,
    required this.lines,
    required this.yes,
    required this.onYes,
    required this.onNo,
    this.extra,
    this.yesEnabled = true,
  });

  final String title;
  final List<String> lines;
  final String yes;
  final VoidCallback onYes;
  final VoidCallback onNo;
  final Widget? extra;
  final bool yesEnabled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText(title,
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          for (final line in lines)
            TeamFitText(line,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (extra != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            extra!,
          ],
          const SizedBox(height: RvmSpacing.s3),
          TeamButtonPair(
            size: TeamButtonSize.md,
            labels: [(label: yes, icon: null), (label: 'Refuse', icon: null)],
            builder: (paired) => [
              TeamDarkButton(
                label: yes,
                size: TeamButtonSize.md,
                block: true,
                horizontalPadding: paired ? teamButtonPairedPadding : null,
                onPressed: yesEnabled ? onYes : null,
              ),
              TeamOutlineButton(
                label: 'Refuse',
                size: TeamButtonSize.md,
                block: true,
                horizontalPadding: paired ? teamButtonPairedPadding : null,
                onPressed: onNo,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `/desk/phone-changes` — approve or refuse with an ID check.
class PhoneChangesScreen extends StatefulWidget {
  const PhoneChangesScreen({super.key});
  @override
  State<PhoneChangesScreen> createState() => _PhoneChangesScreenState();
}

class _PhoneChangesScreenState extends State<PhoneChangesScreen> {
  Future<List<PhoneChangeRequest>>? _future;
  final _checked = <String>{};
  String? _banner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<PhoneChangeRequest>>? _load() {
    setState(() {
      _future = stage2Repository().phoneChanges();
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.palette.bg,
        appBar: AppBar(
          title: const Text('Phone changes'),
          actions: [
            IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded)),
          ],
        ),
        body: FutureBuilder<List<PhoneChangeRequest>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const AppLoading(label: 'Loading phone changes…');
            }
            if (snapshot.hasError) {
              return stage2Failure(
                  snapshot.error is Failure ? snapshot.error as Failure : null,
                  onRetry: _load);
            }
            final rows = snapshot.data ?? const [];
            return RefreshIndicator(
              onRefresh: () => stage2Pull(_load),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: stage2BodyPadding,
                children: [
                  if (_banner != null) ...[
                    TeamCard(
                      variant: TeamCardVariant.goodNews,
                      child: Text(_banner!,
                          style: RvmType.bodySm
                              .copyWith(fontWeight: FontWeight.w700)),
                    ),
                    stage2Gap,
                  ],
                  if (rows.isEmpty)
                    stage2Empty(
                        'No phone change waiting. Students ask from the sign-in screen of the new phone.')
                  else ...[
                    PackSection(
                        title: '${rows.length} waiting',
                        caption: 'oldest first'),
                    const SizedBox(height: RvmSpacing.sm),
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) const SizedBox(height: RvmSpacing.s3),
                      _RequestCard(
                        title: rows[i].studentName,
                        lines: [
                          'Old phone ${rows[i].oldMasked ?? '—'} → '
                              'new ${rows[i].newMasked ?? '—'}',
                          if (rows[i].reason != null &&
                              rows[i].reason!.isNotEmpty)
                            'Asked: ${rows[i].reason}',
                          if (rows[i].note != null &&
                              rows[i].note!.isNotEmpty)
                            'Note: ${rows[i].note}',
                        ],
                        yes: 'Approve',
                        yesEnabled: _checked.contains(rows[i].id),
                        extra: CheckboxListTile(
                          value: _checked.contains(rows[i].id),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _checked.add(rows[i].id);
                            } else {
                              _checked.remove(rows[i].id);
                            }
                          }),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('ID checked'),
                          subtitle: const Text('Required before approving'),
                        ),
                        onYes: () => _approve(rows[i]),
                        onNo: () => _refuse(rows[i]),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        ),
      );

  Future<void> _approve(PhoneChangeRequest r) async {
    try {
      await stage2Repository().decidePhoneChange(r.id,
          approve: true,
          reason: 'ID checked at the desk',
          idChecked: true,
          key: 'phone-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('Approved. ${r.studentName}\'s old phone is signed out.')));
      _checked.remove(r.id);
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _refuse(PhoneChangeRequest r) async {
    final out = await showTeamSheet<({String reason, String note})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RefuseSheet(
        title: 'Refuse ${r.studentName}\'s request',
        reasons: const [
          'Did not come with ID',
          'Number is someone else\'s',
          'Asked too often',
          'Other',
        ],
      ),
    );
    if (out == null) return;
    try {
      await stage2Repository().decidePhoneChange(r.id,
          approve: false,
          reason: out.reason,
          note: out.note.isEmpty ? null : out.note,
          key: 'phone-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }
}

class _RefuseSheet extends StatefulWidget {
  const _RefuseSheet({required this.title, required this.reasons});
  final String title;
  final List<String> reasons;
  @override
  State<_RefuseSheet> createState() => _RefuseSheetState();
}

class _RefuseSheetState extends State<_RefuseSheet> {
  String _reason = '';
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(title: widget.title),
              const SizedBox(height: RvmSpacing.s3),
              TeamFitText('Why', style: RvmType.label.copyWith(color: p.text)),
              const SizedBox(height: 6),
              Wrap(
                spacing: RvmSpacing.sm,
                runSpacing: RvmSpacing.xs,
                children: [
                  for (final reason in widget.reasons)
                    ChoiceChip(
                      selected: _reason == reason,
                      label: Text(reason),
                      onSelected: (_) => setState(() => _reason = reason),
                    ),
                ],
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Note to the student',
                child: TextField(
                  controller: _note,
                  minLines: 2,
                  maxLines: 4,
                  decoration:
                      const InputDecoration(hintText: 'Shown in the app'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: RvmSpacing.sm),
                Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamDarkButton(
                label: 'Send refusal',
                block: true,
                onPressed: () {
                  if (_reason.isEmpty) {
                    setState(() => _error = 'Pick a reason.');
                    return;
                  }
                  Navigator.of(context)
                      .pop((reason: _reason, note: _note.text.trim()));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `/desk/views` — extra video views.
class ViewRequestsScreen extends StatefulWidget {
  const ViewRequestsScreen({super.key});
  @override
  State<ViewRequestsScreen> createState() => _ViewRequestsScreenState();
}

class _ViewRequestsScreenState extends State<ViewRequestsScreen> {
  Future<List<ViewRequest>>? _future;
  String? _banner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<ViewRequest>>? _load() {
    setState(() {
      _future = stage2Repository().viewRequests();
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.palette.bg,
        appBar: AppBar(
          title: const Text('Extra video views'),
          actions: [
            IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded)),
          ],
        ),
        body: FutureBuilder<List<ViewRequest>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const AppLoading(label: 'Loading view requests…');
            }
            if (snapshot.hasError) {
              return stage2Failure(
                  snapshot.error is Failure ? snapshot.error as Failure : null,
                  onRetry: _load);
            }
            final rows = snapshot.data ?? const [];
            return RefreshIndicator(
              onRefresh: () => stage2Pull(_load),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: stage2BodyPadding,
                children: [
                  if (_banner != null) ...[
                    TeamCard(
                      variant: TeamCardVariant.goodNews,
                      child: Text(_banner!,
                          style: RvmType.bodySm
                              .copyWith(fontWeight: FontWeight.w700)),
                    ),
                    stage2Gap,
                  ],
                  if (rows.isEmpty)
                    stage2Empty(
                        'No requests waiting. Students ask from the video screen when their one view is used.')
                  else ...[
                    PackSection(
                        title: '${rows.length} waiting',
                        caption:
                            'no limit on grants · every grant is logged with your name'),
                    const SizedBox(height: RvmSpacing.sm),
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) const SizedBox(height: RvmSpacing.s3),
                      _RequestCard(
                        title: rows[i].studentName,
                        lines: [
                          'Video: ${rows[i].videoTitle.isEmpty ? 'this video' : rows[i].videoTitle}',
                          if (rows[i].asked != null &&
                              rows[i].asked!.isNotEmpty)
                            'Asked: ${rows[i].asked}',
                          if (rows[i].watchedPct != null)
                            'Watched ${rows[i].watchedPct!.toStringAsFixed(1)}%',
                          if (rows[i].accessEndsOn != null &&
                              rows[i].accessEndsOn!.isNotEmpty)
                            'Access ends ${rows[i].accessEndsOn}',
                        ],
                        yes: 'Grant one',
                        onYes: () => _grant(rows[i]),
                        onNo: () => _refuse(rows[i]),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        ),
      );

  Future<void> _grant(ViewRequest r) async {
    try {
      await stage2Repository().decideViewRequest(r.id,
          grant: true,
          note: 'Granted from the Team app',
          key: 'view-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      setState(() => _banner =
          'Granted. ${r.studentName} can watch ${r.videoTitle} once more.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Granted. ${r.studentName} can watch ${r.videoTitle} once more.')));
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _refuse(ViewRequest r) async {
    final out = await showTeamSheet<({String reason, String note})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RefuseSheet(
        title: 'Refuse ${r.studentName}',
        reasons: const ['Already given extra', 'Watched fully', 'Other'],
      ),
    );
    if (out == null) return;
    try {
      await stage2Repository().decideViewRequest(r.id,
          grant: false,
          note: out.note.isEmpty ? null : out.note,
          reason: out.reason,
          key: 'view-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }
}

/// `/desk/fee-plan` — enter an instalment plan.
class FeePlanScreen extends StatefulWidget {
  const FeePlanScreen({super.key});
  @override
  State<FeePlanScreen> createState() => _FeePlanScreenState();
}

class _FeePlanScreenState extends State<FeePlanScreen> {
  final _admission = TextEditingController();
  final _total = TextEditingController();
  final _count = TextEditingController(text: '3');
  DateTime _firstDue = DateTime.now();
  bool _busy = false;
  Future<List<FeePlanPending>>? _pending;

  List<FeePlanPending> _plans = const [];

  @override
  void initState() {
    super.initState();
    _pending = stage2Repository().feePlans();
    if (canSeeFeeFigures(_role(context))) _loadPlans();
  }

  Future<void> _loadPlans() async {
    try {
      final plans = await stage2Repository().feePlans();
      if (mounted) setState(() => _plans = plans);
    } catch (_) {
      // The price list is optional; the Scheduler still checks the sum on save.
    }
  }

  FeePlanPending? _planFor(String admissionId) {
    if (admissionId.isEmpty) return null;
    for (final p in _plans) {
      if (p.admissionId == admissionId) return p;
    }
    return null;
  }

  @override
  void dispose() {
    _admission.dispose();
    _total.dispose();
    _count.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final day = await showRvmDatePicker(
        context: context,
        initialDate: _firstDue,
        firstDate: DateTime.now().subtract(const Duration(days: 30)),
        lastDate: DateTime.now().add(const Duration(days: 730)));
    if (day != null && mounted) setState(() => _firstDue = day);
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  List<(int, DateTime)> _preview() {
    final total = int.tryParse(_total.text.trim()) ?? 0;
    final count = int.tryParse(_count.text.trim()) ?? 0;
    if (total <= 0 || count <= 0) return const [];
    final base = total ~/ count;
    final remainder = total % count;
    return [
      for (var i = 0; i < count; i++)
        (
          base + (i == count - 1 ? remainder : 0),
          DateTime(_firstDue.year, _firstDue.month + i, _firstDue.day)
        ),
    ];
  }

  Future<void> _save() async {
    final admissionId = _admission.text.trim();
    final totalRupees = int.tryParse(_total.text.trim());
    final count = int.tryParse(_count.text.trim()) ?? 0;
    if (admissionId.isEmpty ||
        totalRupees == null ||
        totalRupees <= 0 ||
        count <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Enter the admission id, course fee and instalment count.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final preview = _preview();
      final instalments = <Map<String, dynamic>>[
        for (final p in preview) {'amount': p.$1, 'due_date': _iso(p.$2)},
      ];
      await stage2Repository().setFeePlan(admissionId, instalments,
          key: 'fee-plan-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Fee plan saved.')));
        Navigator.of(context).pop(true);
      }
    } on Failure catch (failure) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final canEnter = canSeeFeeFigures(_role(context));
    if (!canEnter) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Fee plan')),
        body: FutureBuilder<List<FeePlanPending>>(
          future: _pending,
          builder: (context, snapshot) {
            final count = snapshot.data?.length;
            return ListView(
              padding: stage2BodyPadding,
              children: [
                TeamCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TeamFitText('The Head of Operations enters fee plans',
                          style: RvmType.h2.copyWith(color: p.text)),
                      const SizedBox(height: RvmSpacing.xs),
                      Text(
                        'Fee plans carry amounts, and Admin Managers never see amounts.'
                        '${count == null ? '' : ' $count app sign-ups are waiting; the Head of Operations has been told.'}',
                        style: RvmType.bodySm.copyWith(color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                stage2Gap,
                TeamOutlineButton(
                  label: 'Go back',
                  block: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            );
          },
        ),
      );
    }
    final preview = _preview();
    final sum = preview.fold<int>(0, (s, i) => s + i.$1);
    final plan = _planFor(_admission.text.trim());
    final expectedRupees =
        plan?.courseFeePaise == null ? null : (plan!.courseFeePaise! / 100).round();
    final matches = preview.isNotEmpty &&
        (expectedRupees == null ? sum > 0 : sum == expectedRupees);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Fee plan')),
      body: ListView(
        padding: stage2BodyPadding,
        children: [
          FutureBuilder<List<FeePlanPending>>(
            future: _pending,
            builder: (context, snapshot) {
              final rows = snapshot.data ?? const <FeePlanPending>[];
              if (rows.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: RvmSpacing.md),
                child: Stage2Section(title: 'Waiting for a plan', children: [
                  TeamListCard(rows: [
                    for (final r in rows)
                      TeamListRow(
                        title: r.studentName,
                        subtitle:
                            '${r.admissionNumber} · ${r.admissionChannel}',
                        onTap: () {
                          _admission.text = r.admissionId;
                          final p2 = _planFor(r.admissionId);
                          if (p2?.courseFeePaise != null) {
                            _total.text = '${(p2!.courseFeePaise! / 100).round()}';
                          }
                          setState(() {});
                        },
                      ),
                  ]),
                ]),
              );
            },
          ),
          TeamField(
            label: 'Admission id',
            child: TextField(
                controller: _admission, onChanged: (_) => setState(() {})),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Course fee (₹)',
            child: TextField(
                controller: _total,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {})),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Instalments',
            child: TextField(
                controller: _count,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {})),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'First instalment due',
            child: TeamOutlineButton(
              label: _iso(_firstDue),
              icon: Icons.event_outlined,
              block: true,
              onPressed: _pickDue,
            ),
          ),
          if (plan != null && plan.hasPrice) ...[
            stage2Gap,
            TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TeamInfoRow(
                      label: 'Course fee',
                      value: RvmMoney.fromPaise(plan.courseFeePaise ?? 0),
                      mono: true),
                  TeamInfoRow(
                      label: 'Paid',
                      value: RvmMoney.fromPaise(plan.paidPaise ?? 0),
                      mono: true),
                  TeamInfoRow(
                      label: 'Balance',
                      value: RvmMoney.fromPaise(plan.balancePaise ?? 0),
                      mono: true),
                  if (plan.courses != null && plan.courses!.trim().isNotEmpty)
                    TeamInfoRow(label: 'Courses', value: plan.courses!),
                  if (plan.installments.isNotEmpty)
                    TeamInfoRow(
                        label: 'Stored instalments',
                        value: '${plan.installments.length}',
                        mono: true),
                  for (final (i, installment) in plan.installments.indexed)
                    TeamInfoRow(
                        label: 'Stored ${i + 1}',
                        value:
                            '${RvmMoney.fromPaise(installment.amountPaise)} · ${installment.dueDate}',
                        mono: true),
                ],
              ),
            ),
          ],
          if (preview.isNotEmpty) ...[
            stage2Gap,
            PackSection(title: 'Instalments', caption: 'amount · due date'),
            const SizedBox(height: RvmSpacing.sm),
            TeamListCard(rows: [
              for (var i = 0; i < preview.length; i++)
                TeamListRow(
                  title: 'Instalment ${i + 1}',
                  subtitle: '₹${preview[i].$1} · ${_iso(preview[i].$2)}',
                  trailing: PackCount(i + 1, zero: true),
                ),
            ]),
            const SizedBox(height: RvmSpacing.xs),
            TeamFitText(
                expectedRupees == null
                    ? 'Adds up to ₹$sum. The Scheduler checks the course price list when saving.'
                    : sum == expectedRupees
                        ? 'Adds up to ₹$sum, the course fee on the price list.'
                        : 'Adds up to ₹$sum, but the course fee is ₹$expectedRupees.',
                style: RvmType.bodySm.copyWith(
                    color: expectedRupees != null && sum != expectedRupees
                        ? p.danger
                        : p.textMuted)),
          ],
          if (expectedRupees == null) ...[
            stage2Gap,
            const TeamNotice(
              text:
                  'The course fee is not on this admission\'s price list reply. The Scheduler still checks the sum on save.',
              icon: Icons.info_outline_rounded,
            ),
          ],
          const SizedBox(height: RvmSpacing.lg),
          TeamFadeButton(
            label: 'Save plan',
            block: true,
            busy: _busy,
            onPressed: _busy || !matches ? null : _save,
          ),
        ],
      ),
    );
  }
}
