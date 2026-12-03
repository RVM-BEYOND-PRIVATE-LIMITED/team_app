// team_app #156, build plan step 7: the rvm-ds@1 buttons (components.html
// `button`), every kind and size, on the work area and on the shell, in the
// #156 matrix (golden_matrix.dart). The labels are the kit's own samples.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'golden_matrix.dart';

void main() {
  goldenMatrix('buttons', (context) {
    void go() {}
    return [
      caption(context, 'fade xl, block'),
      TeamFadeButton(
          label: 'Start calling',
          icon: Icons.call_rounded,
          size: TeamButtonSize.xl,
          block: true,
          onPressed: go),
      caption(context, 'fade lg, md (TeamPrimaryButton is the fade)'),
      TeamPrimaryButton(label: 'Send code', onPressed: go),
      const SizedBox(height: RvmSpacing.sm),
      Center(
        child: TeamFadeButton(
            label: 'Upload proof',
            icon: Icons.upload_rounded,
            size: TeamButtonSize.md,
            onPressed: go),
      ),
      caption(context, 'fade with glow (punch in)'),
      TeamFadeButton(
          label: 'Punch In',
          icon: Icons.fingerprint_rounded,
          block: true,
          glow: true,
          onPressed: go),
      caption(context, 'dark lg, dark sm'),
      TeamDarkButton(
          label: 'Punch out',
          icon: Icons.logout_rounded,
          block: true,
          onPressed: go),
      const SizedBox(height: RvmSpacing.sm),
      Center(
          child: TeamDarkButton(
              label: 'Open', size: TeamButtonSize.sm, onPressed: go)),
      caption(context, 'outline lg, md, sm'),
      TeamOutlineButton(
          label: 'Take a break',
          icon: Icons.free_breakfast_outlined,
          block: true,
          onPressed: go),
      const SizedBox(height: RvmSpacing.sm),
      Wrap(spacing: RvmSpacing.sm, runSpacing: RvmSpacing.sm, children: [
        TeamOutlineButton(
            label: 'Add reference', size: TeamButtonSize.md, onPressed: go),
        TeamOutlineButton(label: 'All', size: TeamButtonSize.sm, onPressed: go),
      ]),
      caption(context, 'whatsapp md'),
      Center(
        child: TeamWhatsAppButton(
            label: 'WhatsApp',
            icon: Icons.chat_rounded,
            size: TeamButtonSize.md,
            onPressed: go),
      ),
      caption(context, 'danger lg, danger outline lg'),
      TeamDangerButton(label: 'Delete request', block: true, onPressed: go),
      const SizedBox(height: RvmSpacing.sm),
      TeamDangerOutlineButton(
          label: 'Ask to delete my account',
          icon: Icons.delete_outline_rounded,
          block: true,
          onPressed: go),
      caption(context, 'text, text sm'),
      // Inline buttons wrap when they do not fit (text x3).
      Wrap(children: [
        TeamTextButton(label: 'View logs', onPressed: go),
        TeamTextButton(
            label: 'History', size: TeamButtonSize.sm, onPressed: go),
      ]),
      caption(context, 'disabled, busy'),
      const TeamFadeButton(label: 'Send code', block: true),
      const SizedBox(height: RvmSpacing.sm),
      TeamPrimaryButton(label: 'Save', busy: true, onPressed: go),
      caption(context, 'TeamPrimaryButton with a colour: inverse, a flat grey'),
      TeamPrimaryButton(
          label: 'Punch Out Now',
          icon: Icons.add_rounded,
          color: context.palette.inverse,
          onPressed: go),
      const SizedBox(height: RvmSpacing.sm),
      TeamPrimaryButton(
          label: 'Punch unavailable',
          icon: Icons.info_outline_rounded,
          color: context.palette.muted,
          onPressed: go),
      caption(
          context, 'on the shell: fade, dark, outline, danger outline, text'),
      _OnShell(children: [
        TeamFadeButton(
            label: 'Start calling',
            icon: Icons.call_rounded,
            size: TeamButtonSize.xl,
            block: true,
            onPressed: go),
        const SizedBox(height: RvmSpacing.sm),
        Row(children: [
          Expanded(
            child: TeamDarkButton(
                label: 'Open',
                size: TeamButtonSize.md,
                block: true,
                onPressed: go),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Expanded(
            child: TeamOutlineButton(
                label: 'Finish form',
                size: TeamButtonSize.md,
                block: true,
                onPressed: go),
          ),
        ]),
        const SizedBox(height: RvmSpacing.sm),
        TeamDangerOutlineButton(
            label: 'Sign out', size: TeamButtonSize.md, onPressed: go),
        TeamTextButton(label: 'View logs', onPressed: go),
      ]),
    ];
  });
}

/// A piece of the shell (the summary block's look) with the on-shell themes.
class _OnShell extends StatelessWidget {
  const _OnShell({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => TeamOnShell(
        child: Container(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          decoration: BoxDecoration(
            color: context.palette.shell,
            borderRadius: BorderRadius.circular(RvmRadius.summary),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
}
