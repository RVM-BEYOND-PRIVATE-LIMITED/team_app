import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/desk` — the student desk queues (#56).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.desk_home): the app bar "Student desk", then the queues as rows in
/// one card (C02: the queue, its count at the end in the kit's h3, "Not
/// available yet" under a queue that does not open), then "Refresh" as the
/// outline pill (C01; it was an icon in the app bar). No fade.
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Student desk')),
      body: FutureBuilder<List<DeskQueue>>(
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final Widget content;
          if (loading && !snapshot.hasData) {
            content = const AppLoading(label: 'Loading the desk queues…');
          } else if (snapshot.hasError) {
            content = stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          } else {
            final counts = snapshot.data ?? const <DeskQueue>[];
            content = counts.isEmpty
                ? stage2Empty('Nothing in the desk queues.')
                : TeamListCard(rows: [
                    for (final q in counts)
                      TeamListRow(
                        title: q.label,
                        subtitle: q.available ? null : 'Not available yet',
                        onTap: q.available ? () => _open(q.key) : null,
                        trailing: Stage2Count(q.count, opens: q.available),
                      ),
                  ]);
          }
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                content,
                stage2Gap,
                TeamOutlineButton(
                  label: 'Refresh',
                  icon: Icons.refresh_rounded,
                  block: true,
                  busy: loading && snapshot.hasData,
                  onPressed: _load,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _open(String key) {
    switch (key) {
      case 'paid_number_not_linked':
      case 'number_not_linked':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const LinkPhoneScreen()));
      case 'phone_change_requests':
      case 'phone_changes':
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PhoneChangesScreen()));
      case 'extra_view_requests':
      case 'view_requests':
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ViewRequestsScreen()));
      case 'fee_plan_pending':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const FeePlanScreen()));
      default:
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('This queue opens on the Scheduler web.')));
    }
  }
}

/// `/desk/link` — find an admission and link the student's number (#56 item 3).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.link_phone): the app bar "Link a phone", then the kit's order: the
/// search field (C01), "Find admission" as the outline pill (C02), the
/// admissions found as rows in one card, the chosen one marked, the two
/// number fields (C03, C04: labels above the boxes), the message in
/// crimson, then "Link this phone" as the screen's one fade (C05). The
/// requests waiting to be linked (added after the kit's inventory) stay
/// first, as rows in one card under their h3.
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
  bool _busy = false;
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
          // C01.
          TeamField(
            label: 'Name, admission number or phone',
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _find(),
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          // C02.
          TeamOutlineButton(
            label: 'Find admission',
            icon: Icons.search_rounded,
            block: true,
            onPressed: _find,
          ),
          if (_candidates != null && _candidates!.isNotEmpty) ...[
            stage2Gap,
            TeamListCard(rows: [
              for (final c in _candidates!)
                TeamListRow(
                  title: c.name,
                  subtitle:
                      '${c.admissionNumber} · ${c.course}${c.batch.isEmpty ? '' : ' · ${c.batch}'}'
                      '${c.phoneMasked == null ? '' : ' · ${c.phoneMasked}'}',
                  onTap: () => setState(() => _picked = c),
                  // A radio in a group: read as checked or not checked
                  // (merged into the row's button).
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
          ],
          stage2Gap,
          // C03, C04.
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
          // C05: the one fade.
          TeamFadeButton(
            label: _busy ? 'Linking…' : 'Link this phone',
            icon: Icons.link_rounded,
            block: true,
            onPressed: _busy || _picked == null ? null : _link,
          ),
        ],
      ),
    );
  }

  Future<void> _find() async {
    try {
      final rows = await stage2Repository().linkCandidates(_search.text.trim());
      if (mounted) setState(() => _candidates = rows);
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Phone linked.')));
        Navigator.of(context).pop();
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// A request in a kit card: the student (Inter 15/700), the muted line,
/// then the two decisions side by side (stacked when a label would not fit
/// its half): the dark pill and the outline pill. The kit draws the first
/// as the fade (team.phone_changes C01, team.view_requests C01), but these
/// screens list many requests and README rule 1 keeps one fade per screen,
/// so every request's yes is the dark pill.
class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.title,
    required this.line,
    required this.yes,
    required this.onYes,
    required this.onNo,
  });

  final String title;
  final String line;
  final String yes;
  final VoidCallback onYes;
  final VoidCallback onNo;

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
          TeamFitText(line, style: RvmType.bodySm.copyWith(color: p.textMuted)),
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
                onPressed: onYes,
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

/// `/desk/phone-changes` — approve or refuse with a note (#56 item 4).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.phone_changes): the app bar, then each request as a kit card with
/// Approve (C01) and Refuse (C02). The note is asked in the kit dialog,
/// which owns its field (#6dfeda0). A pull reloads.
class PhoneChangesScreen extends StatefulWidget {
  const PhoneChangesScreen({super.key});
  @override
  State<PhoneChangesScreen> createState() => _PhoneChangesScreenState();
}

class _PhoneChangesScreenState extends State<PhoneChangesScreen> {
  Future<List<PhoneChangeRequest>>? _future;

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
        appBar: AppBar(title: const Text('Phone changes')),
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
                  if (rows.isEmpty) stage2Empty('No phone change requests.'),
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: RvmSpacing.s3),
                    _RequestCard(
                      title: rows[i].studentName,
                      line: '${rows[i].oldMasked ?? 'old'} → '
                          '${rows[i].newMasked ?? 'new number'}',
                      yes: 'Approve',
                      onYes: () => _decide(rows[i], true),
                      onNo: () => _decide(rows[i], false),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      );

  Future<void> _decide(PhoneChangeRequest r, bool approve) async {
    final reason = await _note(context, approve: approve);
    if (reason == null) return;
    try {
      await stage2Repository().decidePhoneChange(r.id,
          approve: approve,
          reason: reason,
          key: 'phone-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<String?> _note(BuildContext context, {required bool approve}) async {
    final out = await showTeamDialog<String>(
      context: context,
      builder: (_) => Stage2NoteDialog(
        title: approve ? 'Approve with a note' : 'Why refuse?',
        label: 'Note',
        confirmLabel: approve ? 'Approve' : 'Refuse',
      ),
    );
    return out != null && out.length >= 3 ? out : null;
  }
}

/// `/desk/views` — extra video views (#56 item 5).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.view_requests): the app bar, then each request as a kit card with
/// "Grant one" (C01) and Refuse (C02). A pull reloads.
class ViewRequestsScreen extends StatefulWidget {
  const ViewRequestsScreen({super.key});
  @override
  State<ViewRequestsScreen> createState() => _ViewRequestsScreenState();
}

class _ViewRequestsScreenState extends State<ViewRequestsScreen> {
  Future<List<ViewRequest>>? _future;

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
        appBar: AppBar(title: const Text('Extra views')),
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
                  if (rows.isEmpty) stage2Empty('No extra view requests.'),
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: RvmSpacing.s3),
                    _RequestCard(
                      title: rows[i].studentName,
                      line: '${rows[i].videoTitle} · '
                          '${rows[i].viewsUsed} views used',
                      yes: 'Grant one',
                      onYes: () => _decide(rows[i], true),
                      onNo: () => _decide(rows[i], false),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      );

  Future<void> _decide(ViewRequest r, bool grant) async {
    try {
      await stage2Repository().decideViewRequest(r.id,
          grant: grant,
          note: grant ? 'Granted from the Team app' : 'Refused in the Team app',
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

/// `/desk/fee-plan` — enter the instalment plan for an app registration.
///
/// No kit drawing (added after the inventory, plan 5.3: "needs design"):
/// the kit's parts. The app bar "Fee plan", the registrations waiting for
/// a plan as rows in one card under their h3, the three fields with their
/// labels above the boxes, the first due date as the outline pill under
/// its label (it opens the date picker), then "Save fee plan" as the one
/// fade.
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

  @override
  void initState() {
    super.initState();
    _pending = stage2Repository().feePlanPending();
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
              'Enter the admission id, total amount and instalment count.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final base = totalRupees ~/ count;
      final remainder = totalRupees % count;
      final instalments = <Map<String, dynamic>>[
        for (var i = 0; i < count; i++)
          {
            'amount': base + (i == count - 1 ? remainder : 0),
            'due_date': _iso(
                DateTime(_firstDue.year, _firstDue.month + i, _firstDue.day)),
          },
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
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.palette.bg,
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
              child: TextField(controller: _admission),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Total fee (₹)',
              child: TextField(
                  controller: _total, keyboardType: TextInputType.number),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Instalments',
              child: TextField(
                  controller: _count, keyboardType: TextInputType.number),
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
            const SizedBox(height: RvmSpacing.lg),
            TeamFadeButton(
              label: 'Save fee plan',
              block: true,
              busy: _busy,
              onPressed: _busy ? null : _save,
            ),
          ],
        ),
      );
}
