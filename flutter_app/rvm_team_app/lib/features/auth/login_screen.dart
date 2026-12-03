import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app_validators.dart';
import '../../auth/team_branches.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'auth_message.dart';

/// Sign-in (`/login`).
///
/// rvm-ds@1 template pass (team_app #156, plan step 20; kit team.login, 12
/// controls): the shell app bar with the rvm logo (components.html
/// `app-bar` root-with-logo; sign-in is a root, so no back), then the white
/// work area (`.body`: 20 round the edge, 16 between blocks) in the kit's
/// order. Each step shows one form, its h2 and muted line, the kit fields
/// (the label above a 56 high, radius 16 box), the message as a caption,
/// and its one main action as the screen's one fade (README rule 1; the kit
/// gives the fade to the first main action shown: C02 and C06 in their
/// states, so C10 "Sign in" on the plain form), the other actions as text
/// buttons:
///
/// - two-step sign-in (C01-C04): "Check your email", Sign-in code, Verify
///   and sign in, Resend code, Use a different account;
/// - the attendance code (C05-C07): "Enter the code", Sign-in code, Verify
///   and sign in, Back;
/// - the form (C08-C12): "Sign in to Team RVM", User ID / phone / email,
///   Password (with its show / hide), Sign in, Forgot password?, Send me a
///   sign-in code instead, then "RVM Beyond Pvt Ltd" as the last caption.
///
/// The strings, the checks and the handlers are the ones the screen had.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _attCode = TextEditingController();
  final _codeFormKey = GlobalKey<FormState>();
  bool _obscure = true;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _attCode.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<TeamAuthBloc>().add(TeamLoginSubmitted(
          username: _username.text.trim(),
          password: _password.text,
          // The branch picker was removed from sign-in (KP, 29 Oct). The
          // Scheduler still expects a branch name, but it resolves the account
          // from the identifier and password, including when the named branch
          // is not the person's own; the token carries their real branch id.
          locationName: teamBranches.first,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The app bar is the shell, so the status bar over it takes the shell's
    // light icons from the theme (AppBarTheme.systemOverlayStyle).
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        // components.html app-bar root-with-logo: the 60 px logo in the
        // primary orange (7.09:1 on the shell), 16 from the edge. Its
        // clear space, its own height (15), holds on every side of the
        // 56 px bar.
        title: const RvmLogo(width: RvmLogo.compact),
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: SafeArea(
              top: false,
              child: BlocBuilder<TeamAuthBloc, TeamAuthState>(
                builder: (context, state) => SingleChildScrollView(
                  // `.body{padding:var(--space-5)}`.
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: _content(context, state),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, TeamAuthState state) {
    if (state.twoFactor != null) {
      return _TwoFactorStep(challenge: state.twoFactor!, state: state);
    }
    if (state.attendanceCode != null) {
      return _attendanceCodeStep(context, state);
    }
    return _form(context, state);
  }

  Widget _attendanceCodeStep(BuildContext context, TeamAuthState state) {
    final code = state.attendanceCode!;
    return Form(
      key: _codeFormKey,
      child: _AuthColumn(
        title: 'Enter the code',
        lead: 'We sent a 6-digit code to ${code.sentTo ?? 'you'} by '
            '${code.channel ?? 'SMS'}. It is valid for ${code.ttlMinutes} '
            'minutes.',
        fields: [
          // C05.
          _CodeField(
            controller: _attCode,
            onSubmitted: () => _submitCode(code.challengeId),
          ),
        ],
        message: state.errorMessage,
        actions: [
          // C06: the step's one main action, the fade.
          TeamFadeButton(
            label: 'Verify and sign in',
            block: true,
            busy: state.submitting,
            onPressed: () => _submitCode(code.challengeId),
          ),
          // C07.
          Center(
            child: TeamTextButton(
              label: 'Back',
              onPressed: state.submitting
                  ? null
                  : () => context
                      .read<TeamAuthBloc>()
                      .add(const TeamAttendanceBack()),
            ),
          ),
        ],
      ),
    );
  }

  void _requestCode() {
    final identifier = _username.text.trim();
    final idError = validateIdentifier(identifier,
        emptyMessage:
            'Enter your User ID, phone, email or employee code first.');
    if (idError != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(idError)));
      return;
    }
    FocusScope.of(context).unfocus();
    context.read<TeamAuthBloc>().add(TeamAttendanceCodeRequested(identifier));
  }

  void _submitCode(String challengeId) {
    if (!(_codeFormKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<TeamAuthBloc>().add(TeamAttendanceCodeSubmitted(
        challengeId: challengeId, code: _attCode.text.replaceAll(' ', '')));
  }

  Widget _form(BuildContext context, TeamAuthState state) {
    final p = context.palette;
    return Form(
      key: _formKey,
      child: _AuthColumn(
        title: 'Sign in to Team RVM',
        lead: 'One sign-in for everyone. Use your User ID, registered phone, '
            'email or employee code and your password.',
        fields: [
          // C08.
          TeamField(
            label: 'User ID / phone / email',
            child: TextFormField(
              controller: _username,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              validator: (v) => validateIdentifier(v ?? '',
                  emptyMessage: 'Enter your User ID, phone or email'),
            ),
          ),
          // C09, with its show / hide.
          TeamField(
            label: 'Password',
            child: TextFormField(
              controller: _password,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Enter your password' : null,
            ),
          ),
        ],
        message: state.errorMessage,
        actions: [
          // C10: the screen's one fade.
          TeamFadeButton(
            label: 'Sign in',
            block: true,
            busy: state.submitting,
            onPressed: _submit,
          ),
          // C11.
          Center(
            child: TeamTextButton(
              label: 'Forgot password?',
              onPressed: () => context.push('/forgot'),
            ),
          ),
          // C12.
          Center(
            child: TeamTextButton(
              label: 'Send me a sign-in code instead',
              onPressed: state.submitting ? null : _requestCode,
            ),
          ),
        ],
        // The company line, the body's last caption (KP, 26 Oct).
        footer: Text(
          'RVM Beyond Pvt Ltd',
          textAlign: TextAlign.center,
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ),
    );
  }
}

/// One sign-in step in the kit's order (team.login design.html `.body`):
/// the [title] as the h2 and the [lead] as a muted body line, the [fields]
/// as the form stack (`.stack`, 12 apart), the [message] as a caption, the
/// [actions] as the button stack (12 apart), then an optional [footer]; the
/// body's blocks are 16 apart (`.body{gap:var(--space-4)}`).
class _AuthColumn extends StatelessWidget {
  const _AuthColumn({
    required this.title,
    required this.lead,
    required this.fields,
    required this.actions,
    this.message,
    this.footer,
  });

  final String title;
  final String lead;
  final List<Widget> fields;
  final String? message;
  final List<Widget> actions;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget stack(List<Widget> children) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RvmSpacing.s3,
          children: children,
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RvmSpacing.md,
      children: [
        Semantics(
          header: true,
          child: TeamFitText(title, style: RvmType.h2.copyWith(color: p.text)),
        ),
        Text(lead, style: RvmType.body.copyWith(color: p.textMuted)),
        stack(fields),
        if (message != null) AuthMessage(message!),
        stack(actions),
        if (footer != null) footer!,
      ],
    );
  }
}

/// The 6-digit sign-in code (C01, C05): the kit field "Sign-in code", the
/// digits in JetBrains Mono (README: numbers that must line up), centred
/// and spaced, on the field's 22 px line so the box stays 56 high.
class _CodeField extends StatelessWidget {
  const _CodeField({
    required this.controller,
    required this.onSubmitted,
    this.autofillHints,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamField(
      label: 'Sign-in code',
      child: TextFormField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: autofillHints,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6)
        ],
        textAlign: TextAlign.center,
        style: RvmType.mono.copyWith(
            fontSize: 20, height: 22 / 20, letterSpacing: 8, color: p.text),
        onFieldSubmitted: (_) => onSubmitted(),
        validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
            ? null
            : 'Enter the 6-digit code',
      ),
    );
  }
}

class _TwoFactorStep extends StatefulWidget {
  const _TwoFactorStep({required this.challenge, required this.state});
  final TeamTwoFactorChallenge challenge;
  final TeamAuthState state;

  @override
  State<_TwoFactorStep> createState() => _TwoFactorStepState();
}

class _TwoFactorStepState extends State<_TwoFactorStep> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _verify() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<TeamAuthBloc>().add(TeamTwoFactorSubmitted(_code.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final challenge = widget.challenge;
    return Form(
      key: _formKey,
      child: _AuthColumn(
        title: 'Check your email',
        lead: 'Two-step sign-in is on for this account. Enter the 6-digit '
            'code sent to ${challenge.sentTo ?? 'your email'}.',
        fields: [
          // C01.
          _CodeField(
            controller: _code,
            onSubmitted: _verify,
            autofillHints: const [AutofillHints.oneTimeCode],
          ),
        ],
        message: state.errorMessage,
        actions: [
          // C02: the step's one main action, the fade.
          TeamFadeButton(
            label: 'Verify and sign in',
            block: true,
            busy: state.submitting,
            onPressed: _verify,
          ),
          // C03.
          Center(
            child: TeamTextButton(
              label: 'Resend code',
              onPressed: state.submitting
                  ? null
                  : () => context
                      .read<TeamAuthBloc>()
                      .add(const TeamTwoFactorResendRequested()),
            ),
          ),
          // C04.
          Center(
            child: TeamTextButton(
              label: 'Use a different account',
              onPressed: state.submitting
                  ? null
                  : () => context
                      .read<TeamAuthBloc>()
                      .add(const TeamTwoFactorCancelled()),
            ),
          ),
        ],
      ),
    );
  }
}
