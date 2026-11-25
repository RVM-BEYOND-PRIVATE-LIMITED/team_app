import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'employee_picker.dart';

/// E4/E5: HR's document desk — pick an employee, verify or reject their pending documents.
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit
/// team.hr_documents): the shell app bar "Documents desk" with its back
/// arrow, the employee's name in the muted line, "Choose an employee" as the
/// screen's one fade while nobody is picked (C02), each document as a kit
/// card (the type as the h3, the status as a pill, the file name, the
/// rejection reason, then Open as the text button (C04), Verify as the dark
/// pill (C05) while it is pending, Reject (C06) and Delete (C07) as the
/// crimson outline), then "Refresh" and "Choose employee" as rows (C01). A
/// failed read is the kit's error state with Retry (C03); none on file, the
/// empty state. The reject dialog owns its field (the #6dfeda0 pattern).
class HrDocumentsScreen extends StatefulWidget {
  const HrDocumentsScreen({super.key});

  @override
  State<HrDocumentsScreen> createState() => _HrDocumentsScreenState();
}

class _HrDocumentsScreenState extends State<HrDocumentsScreen> {
  OrgCard? _employee;
  bool _loading = false;
  Failure? _failure;
  DocumentPage? _page;

  Future<void> _pick() async {
    final person = await pickEmployee(context, title: 'Documents for…');
    if (person == null || !mounted) return;
    setState(() => _employee = person);
    await _load();
  }

  Future<void> _load() async {
    final employee = _employee;
    if (employee == null) return;
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final page =
          await getIt<EssRepository>().hrEmployeeDocuments(employee.id);
      if (!mounted) return;
      setState(() {
        _page = page;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  Future<void> _verify(EssDocument d) async {
    try {
      await getIt<EssRepository>().verifyDocument(_employee!.id, d.id);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _reject(EssDocument d) async {
    final reason = await showTeamDialog<String>(
      context: context,
      builder: (_) => const _RejectDocumentDialog(),
    );
    if (reason == null || reason.length < 3 || !mounted) return;
    try {
      await getIt<EssRepository>().rejectDocument(_employee!.id, d.id, reason);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _open(EssDocument d) async {
    try {
      final url =
          await getIt<EssRepository>().hrDocumentFileUrl(_employee!.id, d.id);
      if (url == null || url.isEmpty || !mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      await Clipboard.setData(ClipboardData(text: url));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('Secure link copied (5 minutes).')));
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _delete(EssDocument d) async {
    try {
      await getIt<EssRepository>().deleteDocument(_employee!.id, d.id);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Documents desk')),
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text(
            _employee?.fullName ?? 'Pick an employee',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.md),
          _body(),
        ],
      ),
    );
  }

  Widget _body() {
    if (_employee == null) {
      // C02: the screen's one fade.
      return TeamFadeButton(
        label: 'Choose an employee',
        icon: Icons.person_search,
        block: true,
        onPressed: _pick,
      );
    }
    if (_loading && _page == null) {
      return const AppLoading(label: 'Loading documents…');
    }
    if (_failure != null && _page == null) {
      // C03.
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final page = _page;
    if (page == null || page.documents.isEmpty) {
      return const AppEmpty(
          icon: Icons.folder_open, message: 'No documents uploaded.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in page.documents) ...[
          _DocumentCard(
            document: d,
            name: page.types
                    .where((t) => t.slug == d.docType)
                    .map((t) => t.name)
                    .firstOrNull ??
                d.docType,
            onOpen: () => _open(d),
            onVerify: () => _verify(d),
            onReject: () => _reject(d),
            onDelete: () => _delete(d),
          ),
          const SizedBox(height: RvmSpacing.s3),
        ],
        TeamListCard(rows: [
          TeamListRow(
            icon: Icons.refresh_rounded,
            title: 'Refresh',
            onTap: _load,
          ),
          TeamListRow(
            icon: Icons.person_search_rounded,
            title: 'Choose employee',
            onTap: _pick,
          ),
        ]),
      ],
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.document,
    required this.name,
    required this.onOpen,
    required this.onVerify,
    required this.onReject,
    required this.onDelete,
  });

  final EssDocument document;
  final String name;
  final VoidCallback onOpen;
  final VoidCallback onVerify;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = document;
    final tone = switch (d.status) {
      'verified' => TeamPillTone.success,
      'rejected' => TeamPillTone.danger,
      _ => TeamPillTone.warning,
    };
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText(name, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeamPill(label: d.status, tone: tone),
          ),
          const SizedBox(height: RvmSpacing.xs),
          Text(d.fileName, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (d.rejectionReason != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text('Reason: ${d.rejectionReason}',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          const SizedBox(height: RvmSpacing.s3),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              // C04.
              TeamTextButton(
                label: 'Open',
                icon: Icons.open_in_new,
                size: TeamButtonSize.sm,
                onPressed: onOpen,
              ),
              if (d.status == 'pending') ...[
                // C05.
                TeamDarkButton(
                  label: 'Verify',
                  size: TeamButtonSize.md,
                  onPressed: onVerify,
                ),
                // C06.
                TeamDangerOutlineButton(
                  label: 'Reject',
                  size: TeamButtonSize.md,
                  onPressed: onReject,
                ),
              ],
              // C07.
              TeamDangerOutlineButton(
                label: 'Delete',
                size: TeamButtonSize.md,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The rejection reason. Its field lives here, in its own StatefulWidget, so
/// the closing dialog's transition never draws a disposed controller
/// (team_app #156 review of 6dfeda0). It gives back the trimmed reason, or
/// nothing on Cancel.
class _RejectDocumentDialog extends StatefulWidget {
  const _RejectDocumentDialog();

  @override
  State<_RejectDocumentDialog> createState() => _RejectDocumentDialogState();
}

class _RejectDocumentDialogState extends State<_RejectDocumentDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject document'),
      content: TextField(
        controller: _reason,
        minLines: 2,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Reason'),
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Reject',
          destructive: true,
          onConfirm: () => Navigator.pop(context, _reason.text.trim()),
        ),
      ],
    );
  }
}
