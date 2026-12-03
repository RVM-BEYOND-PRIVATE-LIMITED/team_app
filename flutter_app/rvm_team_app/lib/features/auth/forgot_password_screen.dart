import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app_validators.dart';
import '../../bloc/forgot_password_bloc.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'auth_message.dart';

/// Code-based reset: request a code to the account's verified email or, when
/// there is none, its registered phone; then set a new password. (Never the
/// retired username+phone reset.)
///
/// rvm-ds@1 template pass (team_app #156, plan step 20; kit
/// team.forgot_password, 6 controls): the shell app bar "Reset password"
/// with its back, then the white work area in the kit's order.
///
/// - Asking for a code (C05, C06): "Enter your username, phone or email" as
///   the h2, the caption under it, the kit field, the message, "Get a code"
///   as the step's one fade (the kit's state `when-not-state-codesent`).
/// - The code sent (C01-C04): "Enter the code and choose a new password",
///   the server's note as a caption, the two kit fields, the message, then
///   "Change password" (the fade) and "Start over" (text) side by side as
///   the kit's `.hstack` draws them, stacked when one does not fit its half.
class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ForgotPasswordBloc>(),
      child: const _ForgotPasswordView(),
    );
  }
}

class _ForgotPasswordView extends StatefulWidget {
  const _ForgotPasswordView();

  @override
  State<_ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<_ForgotPasswordView> {
  final _identifier = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _identifier.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Reset password')),
      body: BlocConsumer<ForgotPasswordBloc, ForgotState>(
        listener: (context, state) {
          if (state.done) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(
                  content:
                      Text('Password changed. Sign in with the new one.')));
            context.go('/login');
          }
        },
        builder: (context, state) {
          if (state.done) return const AppLoading();
          return SingleChildScrollView(
            // `.body{padding:var(--space-5)}`.
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: state.codeSent
                    ? _confirmForm(context, state)
                    : _requestForm(context, state),
              ),
            ),
          );
        },
      ),
    );
  }

  String? _error(ForgotState state) => state.error ?? _localError;

  Widget _requestForm(BuildContext context, ForgotState state) {
    final error = _error(state);
    return _ResetColumn(
      title: 'Enter your username, phone or email',
      lead: 'We will send a 6-digit code to your verified email, or to your '
          'registered phone by SMS.',
      fields: [
        // C05.
        TeamField(
          label: 'Username, phone or email',
          child: TextField(
            controller: _identifier,
          ),
        ),
      ],
      error: error,
      // C06: the step's one fade.
      actions: TeamFadeButton(
        label: 'Get a code',
        block: true,
        busy: state.submitting,
        onPressed: () => _request(context, state),
      ),
    );
  }

  void _request(BuildContext context, ForgotState state) {
    if (state.submitting) return;
    final id = _identifier.text.trim();
    final idError = validateIdentifier(id,
        emptyMessage: 'Enter your username, phone or email.');
    if (idError != null) {
      setState(() => _localError = idError);
      return;
    }
    setState(() => _localError = null);
    FocusScope.of(context).unfocus();
    context.read<ForgotPasswordBloc>().add(ForgotRequested(id));
  }

  Widget _confirmForm(BuildContext context, ForgotState state) {
    final error = _error(state);
    return _ResetColumn(
      title: 'Enter the code and choose a new password',
      lead: state.message,
      fields: [
        // C01.
        TeamField(
          label: '6-digit code',
          child: TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6)
            ],
            // README: numbers that must line up are JetBrains Mono, on the
            // field's 22 px line so the box stays 56 high.
            style: RvmType.mono.copyWith(
                fontSize: 16,
                height: 22 / 16,
                letterSpacing: 2,
                color: context.palette.text),
          ),
        ),
        // C02.
        TeamField(
          label: 'New password (8+ characters)',
          child: TextField(
            controller: _password,
            obscureText: true,
          ),
        ),
      ],
      error: error,
      // C03 (the step's one fade) and C04.
      actions: _Pair(
        mainLabel: 'Change password',
        busy: state.submitting,
        onMain: () => _confirm(context, state),
        otherLabel: 'Start over',
        onOther: state.submitting
            ? null
            : () => context.read<ForgotPasswordBloc>().add(const ForgotReset()),
      ),
    );
  }

  void _confirm(BuildContext context, ForgotState state) {
    if (state.submitting) return;
    final code = _code.text.trim();
    final pwd = _password.text;
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _localError = 'Enter the 6-digit code.');
      return;
    }
    if (pwd.length < 8) {
      setState(() => _localError = 'Use at least 8 characters.');
      return;
    }
    setState(() => _localError = null);
    FocusScope.of(context).unfocus();
    context.read<ForgotPasswordBloc>().add(ForgotConfirmed(
          identifier: _identifier.text.trim(),
          code: code,
          newPassword: pwd,
        ));
  }
}

/// One reset step in the kit's order (team.forgot_password design.html
/// `.body`, its blocks 16 apart): the [title] as the h2, the [lead] as a
/// caption, the [fields] as the form stack (12 apart), the [error] as the
/// crimson caption, then the [actions].
class _ResetColumn extends StatelessWidget {
  const _ResetColumn({
    required this.title,
    required this.fields,
    required this.actions,
    this.lead,
    this.error,
  });

  final String title;
  final String? lead;
  final List<Widget> fields;
  final String? error;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RvmSpacing.md,
      children: [
        Semantics(
          header: true,
          child: TeamFitText(title, style: RvmType.h2.copyWith(color: p.text)),
        ),
        if (lead != null) AuthMessage(lead!, error: false),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RvmSpacing.s3,
          children: fields,
        ),
        if (error != null) AuthMessage(error!),
        actions,
      ],
    );
  }
}

/// The fade and a text button side by side (the kit's `.hstack`: equal
/// halves, 8 apart, each pill with 8 px sides) while each label fits its
/// half on one line at the user's text size; stacked otherwise (a 320 px
/// phone at large text), the fade full width with its standard sides, so a
/// label never breaks inside a word.
class _Pair extends StatelessWidget {
  const _Pair({
    required this.mainLabel,
    required this.onMain,
    required this.busy,
    required this.otherLabel,
    required this.onOther,
  });

  final String mainLabel;
  final VoidCallback onMain;
  final bool busy;
  final String otherLabel;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final half = (box.maxWidth - RvmSpacing.sm) / 2;
      final fits = [mainLabel, otherLabel].every((label) =>
          teamButtonOneLineWidth(context, label,
              horizontalPadding: teamButtonPairedPadding) <=
          half);
      TeamFadeButton main({double? horizontalPadding}) => TeamFadeButton(
            label: mainLabel,
            block: true,
            busy: busy,
            horizontalPadding: horizontalPadding,
            onPressed: onMain,
          );
      final other = TeamTextButton(label: otherLabel, onPressed: onOther);
      if (!fits) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RvmSpacing.s3,
          children: [main(), Center(child: other)],
        );
      }
      return Row(
        spacing: RvmSpacing.sm,
        children: [
          Expanded(child: main(horizontalPadding: teamButtonPairedPadding)),
          Expanded(child: Center(child: other)),
        ],
      );
    });
  }
}
