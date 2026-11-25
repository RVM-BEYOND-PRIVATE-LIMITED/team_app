import 'dart:convert';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../app_feedback.dart';
import '../../data/repositories/ess_repository.dart';
import 'package:file_picker/file_picker.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../hr/employee_picker.dart';
import 'wall_widgets.dart' show WallTextDialog;

/// F5/F7/F8: HR's Wall desk — the reports queue, the sender's announcements with their counts, and
/// the moderation log. Backend: `/api/ess/wall/hr/*` and `/wall/announcements`.
///
/// rvm-ds@1 template pass (team_app #156, plan step 25; kit
/// team.wall_moderation, 8 controls): the shell header with Refresh (C01),
/// then the white work area in sections, each title the kit's h3: the open
/// reports as kit cards (C03 "Hide content", C04 "Keep", C05 "Unhide
/// content"), the announcements as kit rows with Counts (C06) and Edit /
/// Delete (C07), and the log as rows. The loading blocks, the error with
/// Retry (C02) and the empty lines are the kit's. "Announcement" is the
/// screen's one fade (C08); a screen with several reports cannot fade each
/// "Hide content", so those are the dark pill (build plan rule 1, as
/// Approvals). A pull waits for the three answers.
class WallModerationScreen extends StatefulWidget {
  const WallModerationScreen({super.key});

  @override
  State<WallModerationScreen> createState() => _WallModerationScreenState();
}

class _WallModerationScreenState extends State<WallModerationScreen> {
  bool _loading = true;
  Failure? _failure;
  List<WallReport> _reports = const [];
  List<WallAnnouncement> _announcements = const [];
  List<ModerationEntry> _log = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final repo = getIt<EssRepository>();
    List<WallReport> reports = const [];
    List<WallAnnouncement> announcements = const [];
    List<ModerationEntry> log = const [];
    Failure? reportsFailure;

    // The three reads serve different roles: a moderator reads the reports, an
    // announcer reads their announcements, and HR reads the log. A refusal of
    // one section must not blank the whole desk (a CEO may announce without
    // moderating; an HR Executive may do neither and reaches no link to it).
    try {
      reports = await repo.wallReports();
    } on Failure catch (f) {
      reportsFailure = f;
    } catch (_) {
      reportsFailure = const UnknownFailure('Could not load the Wall desk.');
    }
    try {
      announcements = await repo.hrAnnouncements();
    } on Failure {
      // Not an announcer; the reports or the log may still work.
    } catch (_) {
      // Ignore: the reports or the log may still work.
    }
    try {
      log = await repo.moderationLog();
    } on Failure {
      // Not a moderator; ignore.
    } catch (_) {
      // Ignore.
    }
    if (!mounted) return;
    if (reportsFailure != null && announcements.isEmpty && log.isEmpty) {
      setState(() {
        _failure = reportsFailure;
        _loading = false;
      });
      return;
    }
    setState(() {
      _reports = reports;
      _announcements = announcements;
      _log = log;
      _failure = null;
      _loading = false;
    });
  }

  Future<void> _resolve(WallReport report, bool hidden) async {
    // The dialog owns its field (WallTextDialog): the controller made here
    // before was left undisposed.
    final note = await showTeamDialog<String>(
      context: context,
      builder: (_) => WallTextDialog(
        title: hidden ? 'Hide this content' : 'Keep this content',
        confirmLabel: hidden ? 'Hide' : 'Keep',
        hint: 'Note (optional)',
        minLines: 2,
        maxLines: 3,
      ),
    );
    if (note == null || !mounted) return;
    try {
      await getIt<EssRepository>()
          .resolveReport(report.id, hidden: hidden, note: note);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _counts(WallAnnouncement a) async {
    try {
      final counts = await getIt<EssRepository>().announcementCounts(a.id);
      if (!mounted) return;
      showTeamDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(a.title),
          content: Text(
              counts.entries.map((e) => '${e.key}: ${e.value}').join('\n')),
          actions: [
            TeamTextButton(
                label: 'Close',
                size: TeamButtonSize.sm,
                onPressed: () => Navigator.pop(dialogContext)),
          ],
        ),
      );
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _unhide(WallReport report) async {
    try {
      final repo = getIt<EssRepository>();
      if (report.target == 'comment' && report.commentId != null) {
        await repo.unhideComment(report.commentId!);
      } else if (report.postId != null) {
        await repo.unhidePost(report.postId!);
      }
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _editAnnouncement(WallAnnouncement a) async {
    final saved = await showTeamDialog<_AnnouncementEdit>(
      context: context,
      builder: (_) => _AnnouncementEditDialog(announcement: a),
    );
    if (saved == null || !mounted) return;
    try {
      await getIt<EssRepository>().editAnnouncement(a.id,
          title: saved.title, body: saved.body);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _deleteAnnouncement(WallAnnouncement a) async {
    final ok = await showTeamDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this announcement?'),
        content: const Text('This cannot be undone.'),
        actions: [
          // It cannot be undone: the crimson fade (TeamDialogActions).
          TeamDialogActions(
            confirmLabel: 'Delete',
            destructive: true,
            onCancel: () => Navigator.pop(dialogContext, false),
            onConfirm: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await getIt<EssRepository>().deleteAnnouncement(a.id);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _compose() async {
    final created = await showTeamDialog<bool>(
        context: context, builder: (_) => const _AnnouncementComposer());
    if (created == true) await _load();
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Wall desk',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded, tooltip: 'Refresh', onPressed: _load)
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, 0),
            child: Text('Reports, announcements and the log',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ),
          Expanded(child: _body()),
        ],
      ),
      // C08, the screen's one fade: composing an announcement.
      floatingActionButton: TeamFadeButton(
        label: 'Announcement',
        icon: Icons.campaign_outlined,
        size: TeamButtonSize.md,
        onPressed: _compose,
      ),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading the Wall desk');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // `.body{padding:var(--space-5)}`, and room under the last row for
        // the floating Announcement.
        padding: const EdgeInsets.fromLTRB(
            RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5, 96),
        children: [
          TeamSectionHeader(title: 'Open reports (${_reports.length})'),
          const SizedBox(height: RvmSpacing.s3),
          if (_reports.isEmpty)
            _EmptyLine('No open reports.')
          else
            for (final r in _reports) ...[
              _ReportCard(
                report: r,
                onHide: () => _resolve(r, true),
                onKeep: () => _resolve(r, false),
                onUnhide: () => _unhide(r),
              ),
              const SizedBox(height: RvmSpacing.s3),
            ],
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'My announcements'),
          const SizedBox(height: RvmSpacing.s3),
          if (_announcements.isEmpty)
            _EmptyLine('No announcements yet.')
          else
            TeamListCard(rows: [
              for (final a in _announcements)
                TeamListRow(
                  title: a.title,
                  subtitle: a.needsAck ? 'Needs acknowledgement' : 'Read-only',
                  leading: TeamIconBadge(
                    icon: a.pinned
                        ? Icons.push_pin_outlined
                        : Icons.campaign_outlined,
                    background: a.needsAck ? p.primaryTint : null,
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    TeamTextButton(
                        label: 'Counts',
                        size: TeamButtonSize.sm,
                        onPressed: () => _counts(a)),
                    PopupMenuButton<String>(
                      tooltip: 'Announcement actions',
                      icon: Icon(Icons.more_vert,
                          size: RvmSize.iconMd, color: p.text),
                      style: IconButton.styleFrom(
                          minimumSize: const Size.square(RvmSize.tapMin)),
                      onSelected: (v) {
                        if (v == 'edit') _editAnnouncement(a);
                        if (v == 'delete') _deleteAnnouncement(a);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ]),
                ),
            ]),
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Moderation log'),
          const SizedBox(height: RvmSpacing.s3),
          if (_log.isEmpty)
            _EmptyLine('Nothing logged.')
          else
            TeamListCard(rows: [
              for (final e in _log.take(20))
                TeamListRow(
                  leading: const TeamIconBadge(icon: Icons.history_rounded),
                  title:
                      e.action.replaceAll('.', ' · ').replaceAll('_', ' '),
                  subtitle: [
                    e.actorName,
                    e.at?.toLocal().toString().split('.').first
                  ].whereType<String>().join(' · '),
                ),
            ]),
        ],
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: RvmType.bodySm
          .copyWith(color: context.palette.textMuted));
}

/// One open report (team.wall_moderation C03-C05): the target and reason,
/// the reported words and who reported it, then Hide content (the dark pill)
/// over Keep (the outline), side by side while the words fit and stacked at
/// large text, and Unhide content as the text button.
class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.onHide,
    required this.onKeep,
    required this.onUnhide,
  });
  final WallReport report;
  final VoidCallback onHide;
  final VoidCallback onKeep;
  final VoidCallback onUnhide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${report.target} · ${report.reason}',
              style: RvmType.body.copyWith(
                  fontWeight: FontWeight.w700, color: p.text)),
          if (report.targetPreview != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text('“${report.targetPreview}”',
                style: RvmType.bodySm.copyWith(color: p.text)),
          ],
          if (report.detail != null && report.detail!.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text(report.detail!,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          const SizedBox(height: RvmSpacing.xs),
          Text('by ${report.reporter?.fullName ?? 'someone'}',
              style: RvmType.caption.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.s3),
          TeamButtonPair(
            labels: const [
              (label: 'Hide content', icon: null),
              (label: 'Keep', icon: null),
            ],
            size: TeamButtonSize.md,
            builder: (paired) => [
              TeamDarkButton(
                label: 'Hide content',
                size: TeamButtonSize.md,
                block: true,
                horizontalPadding:
                    paired ? teamButtonPairedPadding : null,
                onPressed: onHide,
              ),
              TeamOutlineButton(
                label: 'Keep',
                size: TeamButtonSize.md,
                block: true,
                horizontalPadding:
                    paired ? teamButtonPairedPadding : null,
                onPressed: onKeep,
              ),
            ],
          ),
          if (report.targetHidden)
            Align(
              alignment: Alignment.centerRight,
              child: TeamTextButton(
                  label: 'Unhide content',
                  size: TeamButtonSize.sm,
                  onPressed: onUnhide),
            ),
        ],
      ),
    );
  }
}

/// The result of [_AnnouncementEditDialog]: the trimmed title and message.
typedef _AnnouncementEdit = ({String title, String body});

/// Editing an announcement (team.wall_moderation C07). It owns its two
/// fields and lets them go only once it is gone (the #6dfeda0 pattern): the
/// controllers made before opening were never disposed, and disposing them
/// right after the dialog answered would break its closing fade, which still
/// draws the fields. The look is the kit's parts (no kit drawing of a
/// dialog, "needs design").
class _AnnouncementEditDialog extends StatefulWidget {
  const _AnnouncementEditDialog({required this.announcement});
  final WallAnnouncement announcement;

  @override
  State<_AnnouncementEditDialog> createState() => _AnnouncementEditDialogState();
}

class _AnnouncementEditDialogState extends State<_AnnouncementEditDialog> {
  late final _title = TextEditingController(text: widget.announcement.title);
  late final _body = TextEditingController(text: widget.announcement.body);

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.pop<_AnnouncementEdit>(context,
        (title: _title.text.trim(), body: _body.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit announcement'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _title,
                maxLength: 200,
                buildCounter: TeamField.limitCounter,
                decoration: const InputDecoration(labelText: 'Title')),
            TextField(
                controller: _body,
                minLines: 3,
                maxLines: 8,
                maxLength: 5000,
                buildCounter: TeamField.limitCounter,
                decoration: const InputDecoration(labelText: 'Message')),
          ],
        ),
      ),
      actions: [
        TeamDialogActions(confirmLabel: 'Save', onConfirm: _save),
      ],
    );
  }
}

class _AnnouncementComposer extends StatefulWidget {
  const _AnnouncementComposer();

  @override
  State<_AnnouncementComposer> createState() => _AnnouncementComposerState();
}

class _AnnouncementComposerState extends State<_AnnouncementComposer> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _needsAck = false;
  bool _pinned = false;
  bool _everyone = true;
  bool _saving = false;
  final List<OrgCard> _people = [];
  final List<Map<String, dynamic>> _attachments = [];
  DateTime _closes = DateTime.now().add(const Duration(days: 7));
  DateTime? _publishAt;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickClose() async {
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: _closes,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _closes = picked);
  }

  Future<void> _pickPublish() async {
    final date = await showRvmDatePicker(
      context: context,
      initialDate: _publishAt ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_publishAt ?? DateTime.now()));
    if (time == null) return;
    setState(() => _publishAt =
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _addPeople() async {
    final person = await pickEmployee(context, title: 'Send to…');
    if (person == null || !mounted) return;
    if (_people.any((p) => p.id == person.id)) return;
    setState(() => _people.add(person));
  }

  Future<void> _attach() async {
    if (_attachments.length >= 5) return;
    FilePickerResult? result;
    try {
      result = await FilePicker.platform
          .pickFiles(allowMultiple: true, withData: true);
    } catch (_) {
      showAppMessage('Could not open the file picker.');
      return;
    }
    if (result == null) return;
    for (final file in result.files) {
      if (_attachments.length >= 5) break;
      final bytes = file.bytes;
      final type = switch (file.extension?.toLowerCase()) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'pdf' => 'application/pdf',
        _ => null,
      };
      if (bytes == null || type == null || bytes.length > 1024 * 1024) continue;
      setState(() => _attachments.add({
            'data_base64': base64Encode(bytes),
            'content_type': type,
            'name': file.name,
          }));
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().length < 3 || _body.text.trim().length < 3) return;
    if (!_everyone && _people.isEmpty) return;
    setState(() => _saving = true);
    try {
      await getIt<EssRepository>().createAnnouncement(
        title: _title.text.trim(),
        body: _body.text.trim(),
        needsAck: _needsAck,
        closesOn: _needsAck ? _isoDay(_closes) : null,
        pinned: _pinned,
        employeeIds: _everyone ? null : _people.map((p) => p.id).toList(),
        attachments: _attachments.isEmpty ? null : _attachments,
        publishAt: _publishAt?.toUtc().toIso8601String(),
      );
      if (mounted) Navigator.pop(context, true);
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(f.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New announcement'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
                controller: _title,
                maxLength: 200,
                buildCounter: TeamField.limitCounter,
                decoration: const InputDecoration(labelText: 'Title')),
            TextField(
                controller: _body,
                minLines: 3,
                maxLines: 8,
                maxLength: 5000,
                buildCounter: TeamField.limitCounter,
                decoration: const InputDecoration(labelText: 'Message')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _everyone,
              onChanged: (v) => setState(() => _everyone = v),
              title: const Text('Send to everyone'),
            ),
            if (!_everyone) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in _people)
                    InputChip(
                        label: Text(p.fullName),
                        onDeleted: () => setState(() => _people.remove(p))),
                  ActionChip(
                      avatar: const Icon(Icons.person_add_alt, size: 16),
                      label: const Text('Add people'),
                      onPressed: _addPeople),
                ],
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _needsAck,
              onChanged: (v) => setState(() => _needsAck = v),
              title: const Text('Needs acknowledgement'),
            ),
            if (_needsAck)
              OutlinedButton.icon(
                  onPressed: _pickClose,
                  icon: const Icon(Icons.event),
                  label: Text('Closes: ${_isoDay(_closes)}')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _pinned,
              onChanged: (v) => setState(() => _pinned = v),
              title: const Text('Pin to the top'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _publishAt != null,
              onChanged: (v) => setState(() => _publishAt =
                  v ? DateTime.now().add(const Duration(minutes: 5)) : null),
              title: const Text('Publish later'),
              subtitle: _publishAt == null
                  ? null
                  : Text(_publishAt!.toLocal().toString().split('.').first),
            ),
            if (_publishAt != null)
              OutlinedButton.icon(
                  onPressed: _pickPublish,
                  icon: const Icon(Icons.schedule),
                  label: const Text('Change time')),
            Row(
              children: [
                TextButton.icon(
                    onPressed: _attach,
                    icon: const Icon(Icons.attach_file, size: 18),
                    label: const Text('Attach')),
              ],
            ),
            if (_attachments.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _attachments.length; i++)
                    InputChip(
                      label:
                          Text(_attachments[i]['name']?.toString() ?? 'File'),
                      onDeleted: () => setState(() => _attachments.removeAt(i)),
                    ),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Publish',
          busy: _saving,
          onConfirm: _saving ? null : _save,
        ),
      ],
    );
  }
}
