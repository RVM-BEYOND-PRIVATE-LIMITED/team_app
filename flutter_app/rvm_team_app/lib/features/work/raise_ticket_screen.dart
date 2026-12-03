import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

class RaiseTicketScreen extends StatefulWidget {
  const RaiseTicketScreen({super.key});

  @override
  State<RaiseTicketScreen> createState() => _RaiseTicketScreenState();
}

class _RaiseTicketScreenState extends State<RaiseTicketScreen> {
  bool _loading = true;
  bool _sending = false;
  bool _uploading = false;
  Failure? _failure;
  String? _error;
  List<FacultyAsset> _assets = const [];
  String? _assetId;
  String _problem = 'Machine down';
  String _impact = 'Class stopped';
  String? _photoPath;
  String? _photoName;
  final _what = TextEditingController();
  FacultyRepair? _sent;

  static const _problems = [
    'Machine down',
    'Tool damaged',
    'Computer or software',
    'Lab supplies',
    'Other',
  ];
  static const _impacts = ['Class stopped', 'Class running slowly', 'Not urgent'];

  static const _problemKinds = {
    'Machine down': 'machine_down',
    'Tool damaged': 'tool_damaged',
    'Computer or software': 'computer',
    'Lab supplies': 'supplies',
    'Other': 'other',
  };
  static const _impactKinds = {
    'Class stopped': 'class_stopped',
    'Class running slowly': 'class_slow',
    'Not urgent': 'not_urgent',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _what.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final reply = await facultyRepository().assets();
      if (!mounted) return;
      setState(() {
        _assets = reply.assets;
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

  FacultyAsset? get _asset {
    for (final a in _assets) {
      if (a.id == _assetId) return a;
    }
    return null;
  }

  Future<void> _pickPhoto() async {
    FilePickerResult? result;
    try {
      result = await FilePicker.platform
          .pickFiles(allowMultiple: false, withData: true);
    } catch (_) {
      setState(() => _error = 'Could not open the file picker.');
      return;
    }
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) return;
    if (bytes.length > 5 * 1024 * 1024) {
      setState(() => _error = 'The photo must be 5MB or smaller.');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final photo = await facultyRepository()
          .uploadRepairPhoto(bytes, file.name);
      if (!mounted) return;
      setState(() {
        _photoPath = photo.path;
        _photoName = file.name;
      });
    } on Failure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _send() async {
    final what = _what.text.trim();
    if (what.length < 3) {
      setState(() => _error = 'Say what happened (at least 3 characters).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final repair = await facultyRepository().createRepair(
        assetId: _assetId,
        problemKind: _problemKinds[_problem] ?? 'other',
        impact: _impactKinds[_impact] ?? 'not_urgent',
        description: what,
        photoPath: _photoPath,
      );
      if (!mounted) return;
      setState(() {
        _sent = repair;
        _sending = false;
      });
    } on Failure catch (f) {
      if (mounted) {
        setState(() {
          _error = f.message;
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: const TeamPageHeader(title: 'Raise a lab ticket'),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading assets');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    if (_sent != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_outline_rounded,
                  size: 64, color: p.text),
              const SizedBox(height: RvmSpacing.sm),
              Text('Repair raised', style: RvmType.h2.copyWith(color: p.text)),
              const SizedBox(height: RvmSpacing.xs),
              Text(
                'The Admin Manager has been told. You will see every update in Tickets, Repairs.',
                textAlign: TextAlign.center,
                style: RvmType.bodySm.copyWith(color: p.textMuted),
              ),
              const SizedBox(height: RvmSpacing.lg),
              TeamDarkButton(
                label: 'Open my tickets',
                icon: Icons.confirmation_number_outlined,
                block: true,
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/work/tickets');
                  }
                },
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Text('What is the problem?',
            style: RvmType.label.copyWith(color: p.text)),
        const SizedBox(height: RvmSpacing.xs),
        Wrap(
          spacing: RvmSpacing.sm,
          runSpacing: RvmSpacing.xs,
          children: [
            for (final problem in _problems)
              _chip(context, problem, _problem == problem,
                  () => setState(() => _problem = problem)),
          ],
        ),
        const SizedBox(height: RvmSpacing.md),
        TeamField(
          label: 'Which machine or place? (Asset Register)',
          child: DropdownButtonFormField<String>(
            initialValue: _assetId,
            isExpanded: true,
            decoration: const InputDecoration(hintText: 'Pick from the Asset Register'),
            items: [
              for (final asset in _assets)
                DropdownMenuItem(
                  value: asset.id,
                  child: Text(
                    [
                      asset.assetCode,
                      asset.label,
                      if ((asset.place ?? '').isNotEmpty) asset.place!,
                    ].whereType<String>().join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => _assetId = value),
          ),
        ),
        if (_assets.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: RvmSpacing.xs),
            child: Text(
              'No Asset Register rows are in your branch yet. You can still raise the repair without a machine.',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
          ),
        const SizedBox(height: RvmSpacing.md),
        Text('Can the class run?',
            style: RvmType.label.copyWith(color: p.text)),
        const SizedBox(height: RvmSpacing.xs),
        Wrap(
          spacing: RvmSpacing.sm,
          runSpacing: RvmSpacing.xs,
          children: [
            for (final impact in _impacts)
              _chip(context, impact, _impact == impact,
                  () => setState(() => _impact = impact)),
          ],
        ),
        const SizedBox(height: RvmSpacing.md),
        TeamField(
          label: 'What happened',
          child: TextField(
            controller: _what,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            buildCounter: TeamField.limitCounter,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                hintText: 'Alarm 1001 after warm-up, spindle stops.'),
          ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        Row(
          children: [
            Expanded(
              child: TeamOutlineButton(
                label: _photoPath == null ? 'Add a photo' : 'Photo attached',
                icon: Icons.photo_camera_outlined,
                block: true,
                busy: _uploading,
                onPressed: _uploading ? null : _pickPhoto,
              ),
            ),
          ],
        ),
        if (_photoName != null)
          Padding(
            padding: const EdgeInsets.only(top: RvmSpacing.xs),
            child: Text(_photoName!,
                style: RvmType.caption.copyWith(color: p.textMuted)),
          ),
        if (_asset != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(
            'Goes to the Admin Manager for "${_asset!.label}". '
            '"Class stopped" also alerts the Head of Operations after 4 hours.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
        ],
        const SizedBox(height: RvmSpacing.md),
        TeamFadeButton(
          label: 'Send to Admin Manager',
          icon: Icons.send_outlined,
          block: true,
          busy: _sending,
          onPressed: _sending ? null : _send,
        ),
        const SizedBox(height: RvmSpacing.sm),
        Center(
          child: TeamTextButton(
            label: 'Open my tickets',
            size: TeamButtonSize.sm,
            onPressed: () => context.push('/work/tickets'),
          ),
        ),
      ],
    );
  }

  Widget _chip(
      BuildContext context, String label, bool on, VoidCallback onTap) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? p.inverse : p.bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? p.inverse : p.border),
        ),
        child: Text(
          label,
          style: RvmType.caption.copyWith(
            color: on ? p.onInverse : p.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
