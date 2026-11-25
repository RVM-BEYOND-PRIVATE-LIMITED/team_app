import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';

/// Phase 2C, E7: the digital staff ID card with its signed verification link.
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit team.id_card): the
/// dark header, the flat shell card, then the verification link with "Share"
/// as the screen's one orange fade (C03) and "Copy link" as the outline pill
/// (C02); the states come from the kit (C01). The real strings, data and
/// handlers are unchanged.
class IdCardScreen extends StatefulWidget {
  const IdCardScreen({super.key});

  @override
  State<IdCardScreen> createState() => _IdCardScreenState();
}

class _IdCardScreenState extends State<IdCardScreen> {
  bool _loading = true;
  Failure? _failure;
  IdCard? _card;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final card = await getIt<EssRepository>().myIdCard();
      if (!mounted) return;
      setState(() {
        _card = card;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failure = const UnknownFailure('Could not load your ID card.');
        _loading = false;
      });
    }
  }

  Future<void> _share(BuildContext context) async {
    final link = _verifyLink;
    if (link == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Share.share(
        'Verify my RVM CAD employment: $link',
        subject: 'RVM CAD employee verification',
      );
    } catch (_) {
      // A device without a share target still gets the link.
      await Clipboard.setData(ClipboardData(text: link));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Link copied — sharing is not available here.')));
    }
  }

  /// The server answers the card with a path (`/api/ess/id-card/verify/...`);
  /// a share or copy the holder sends to somebody must be the full URL.
  String? get _verifyLink {
    final raw = _card?.verifyUrl;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    final origin = Uri.parse(getIt<ApiEnvironment>().essBaseUrl).origin;
    return '$origin$raw';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TeamPageHeader(
              title: 'ID card', subtitle: Text('Your employee card')),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading your ID card');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final card = _card!;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Card(
          child: Container(
            padding: const EdgeInsets.all(RvmSpacing.lg),
            // The flat shell (rvm-ds@1: no gradient on the dark band).
            decoration: BoxDecoration(
              color: p.shell,
              borderRadius: BorderRadius.circular(RvmRadii.lg),
            ),
            child: Column(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    // SafePhoto: a dead Supabase photo host shows the initial
                    // instead of throwing from the image pipeline (issue13/22).
                    child: SafePhoto(
                      url: card.photoUrl ?? '',
                      width: 80,
                      height: 80,
                      fallback: Container(
                        color: p.onShell,
                        alignment: Alignment.center,
                        child: Text(
                          card.fullName.isEmpty
                              ? '?'
                              : card.fullName.substring(0, 1).toUpperCase(),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: p.shell),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: RvmSpacing.md),
                TeamFitText(card.fullName,
                    textAlign: TextAlign.center,
                    style: RvmType.h3.copyWith(
                        color: p.onShell, fontWeight: FontWeight.w700)),                if (card.designation != null)
                  Text(card.designation!,
                      style: RvmType.bodySm.copyWith(color: p.shellMuted)),
                if (card.employeeCode != null) ...[
                  const SizedBox(height: 4),
                  Text('Employee ${card.employeeCode}',
                      style: RvmType.bodySm.copyWith(color: p.shellMuted)),
                ],
                const SizedBox(height: 8),
                Text(
                    [card.departmentName, card.branchName]
                        .where((s) => s != null && s.isNotEmpty)
                        .join(' · '),
                    textAlign: TextAlign.center,
                    style: RvmType.bodySm.copyWith(color: p.shellMuted)),
                const SizedBox(height: 8),
                Text('ACTIVE EMPLOYEE',
                    style: RvmType.label.copyWith(
                        color: p.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1)),
              ],
            ),
          ),
        ),
        if (_verifyLink != null) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamFitText('Verification link',
                    style: RvmType.h3.copyWith(color: p.text)),
                const SizedBox(height: 6),
                SelectableText(_verifyLink!,
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
                const SizedBox(height: RvmSpacing.s3),
                TeamButtonPair(
                  labels: const [
                    (label: 'Copy link', icon: Icons.copy),
                    (label: 'Share', icon: Icons.share_outlined),
                  ],
                  builder: (paired) => [
                    TeamOutlineButton(
                      label: 'Copy link',
                      icon: Icons.copy,
                      block: true,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: () => _copy(context),
                    ),
                    TeamFadeButton(
                      label: 'Share',
                      icon: Icons.share_outlined,
                      block: true,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: () => _share(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: RvmSpacing.md),
        Text(
            'The link proves employment without a sign-in and expires in 90 days.',
            style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }

  Future<void> _copy(BuildContext context) async {
    final link = _verifyLink;
    if (link == null) return;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: link));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Link copied.')));
  }
}
