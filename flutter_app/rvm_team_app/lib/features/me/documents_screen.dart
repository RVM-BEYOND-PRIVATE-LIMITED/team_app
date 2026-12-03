import 'dart:convert';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';

/// Phase 2C, E4: my documents — upload by type, and HR's verification status.
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit
/// team.documents): the dark header with Refresh (C01), "Upload" as the
/// screen's one orange fade (C05; busy while it uploads, C04), the missing
/// mandatory documents as the kit's warning notice, and each document as a
/// soft card with its status pill and an outline "Open" (C03). The real
/// strings, data and handlers are unchanged.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  bool _loading = true;
  bool _uploading = false;
  Failure? _failure;
  DocumentPage? _page;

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
    try {
      final page = await getIt<EssRepository>().myDocuments();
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

  Future<void> _upload(DocumentType type) async {
    FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(withData: true);
    } catch (_) {
      _snack('Could not open the file picker.');
      return;
    }
    final file = result?.files.single;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return;
    final contentType = _contentType(file.extension);
    if (contentType == null) {
      _snack('Use a JPG, PNG, WebP or PDF.');
      return;
    }
    setState(() => _uploading = true);
    try {
      await getIt<EssRepository>().uploadDocument(
        docType: type.slug,
        fileName: file.name,
        contentType: contentType,
        base64: base64Encode(bytes),
      );
      await _load();
      _snack('${type.name} uploaded.');
    } on Failure catch (f) {
      _snack(f.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _open(EssDocument document) async {
    try {
      final url = await getIt<EssRepository>().documentFileUrl(document.id);
      if (url == null || url.isEmpty || !mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      await Clipboard.setData(ClipboardData(text: url));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Secure link copied (valid for 5 minutes).')));
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  static String? _contentType(String? ext) => switch (ext?.toLowerCase()) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'pdf' => 'application/pdf',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TeamPageHeader(
            title: 'Documents',
            subtitle: const Text('Upload and track verification'),
            actions: [
              TeamHeaderAction(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onPressed: _load)
            ],
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _page == null) {
      return const AppLoading(label: 'Loading your documents');
    }
    if (_failure != null && _page == null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final page = _page!;
    final held = page.documents.map((d) => d.docType).toSet();
    final missing = page.types
        .where((t) => t.isMandatory && !held.contains(t.slug))
        .toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamFadeButton(
            label: 'Upload',
            icon: Icons.upload_file,
            block: true,
            busy: _uploading,
            onPressed: _uploading ? null : _pickType,
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.md),
            TeamNotice(
              icon: Icons.priority_high_rounded,
              tone: TeamPillTone.warning,
              title: 'Still needed',
              text: missing.map((t) => t.name).join(', '),
            ),
          ],
          const SizedBox(height: RvmSpacing.md),
          if (page.documents.isEmpty)
            const AppEmpty(
                icon: Icons.folder_open, message: 'No documents uploaded yet.')
          else
            for (final d in page.documents) ...[
              _DocumentCard(
                document: d,
                title: page.types
                        .where((t) => t.slug == d.docType)
                        .map((t) => t.name)
                        .firstOrNull ??
                    d.docType,
                onOpen: () => _open(d),
              ),
              const SizedBox(height: RvmSpacing.md),
            ],
        ],
      ),
    );
  }

  Future<void> _pickType() async {
    final types = _page?.types ?? const <DocumentType>[];
    if (types.isEmpty) return;
    final type = await showTeamSheet<DocumentType>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(
                title: 'Upload',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamListCard(
                rows: [
                  for (final t in types)
                    TeamListRow(
                      title: t.name,
                      subtitle: t.isMandatory ? 'Mandatory' : null,
                      onTap: () => Navigator.of(sheetContext).pop(t),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (type != null) await _upload(type);
  }
}

/// One uploaded document: its type, the file (and any rejection), its status
/// pill, and the outline "Open" that copies the secure link.
class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.document,
    required this.title,
    required this.onOpen,
  });

  final EssDocument document;
  final String title;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final details = [document.fileName, document.rejectionReason]
        .where((s) => s != null && s.isNotEmpty)
        .join(' · ');
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TeamIconBadge(icon: Icons.description_outlined, color: p.text),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TeamFitText(title,
                        style: RvmType.body
                            .copyWith(fontWeight: FontWeight.w700, color: p.text)),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(details,
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    ],
                    const SizedBox(height: RvmSpacing.sm),
                    TeamPill(
                      label: _statusLabel(document.status),
                      tone: _statusTone(document.status),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeamOutlineButton(
              label: 'Open',
              icon: Icons.open_in_new,
              size: TeamButtonSize.md,
              onPressed: onOpen,
            ),
          ),
        ],
      ),
    );
  }

  static String _statusLabel(String status) => switch (status) {
        'verified' => 'Verified',
        'rejected' => 'Rejected',
        _ => 'Pending',
      };

  /// Verified is the good news (the yellow fill), rejected the crimson tint,
  /// and pending the warning (dark words, a yellow outline).
  static TeamPillTone _statusTone(String status) => switch (status) {
        'verified' => TeamPillTone.success,
        'rejected' => TeamPillTone.danger,
        _ => TeamPillTone.warning,
      };
}
