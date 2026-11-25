import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../theme/theme_cubit.dart';
import '../../theme/theme_preference.dart';
import '../../widgets/team_kit.dart';

/// RVM's dialog rule: a sheet closes only with its own control, never by
/// tapping outside or dragging.
Future<void> showAppearanceSheet(BuildContext context) {
  final cubit = context.read<ThemeCubit>();
  return showTeamSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: const AppearanceSheet(),
    ),
  );
}

/// The Appearance sheet (rvm-ds@1, team_app #156; no kit drawing, "needs
/// design"): the sheet header with its close button, the three choices as
/// the kit's check rows in a tight card (components.html `list` check-rows:
/// the words on the left, the round check on the right, 1 px border between
/// rows), the notes in muted body-sm, and "Done" as the dark pill. It
/// scrolls when it does not fit (a small phone, large text).
class AppearanceSheet extends StatelessWidget {
  const AppearanceSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ThemeCubit>().state;
    final p = context.palette;
    final note =
        Theme.of(context).textTheme.bodyMedium?.copyWith(color: p.textMuted);
    return PopScope(
      canPop: false,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(
                title: 'Appearance',
                onClose: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamCard(
                tight: true,
                child: RadioGroup<ThemeChoice>(
                  groupValue: state.open ? state.choice : ThemeChoice.light,
                  onChanged: (choice) {
                    if (choice != null) {
                      context.read<ThemeCubit>().select(choice);
                    }
                  },
                  child: Column(
                    children: [
                      for (final choice in ThemeChoice.values)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            border: choice == ThemeChoice.values.last
                                ? null
                                : Border(bottom: BorderSide(color: p.border)),
                          ),
                          child: RadioListTile<ThemeChoice>(
                            value: choice,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Text(
                              choice.label,
                              style: RvmType.body.copyWith(
                                  fontWeight: FontWeight.w700, color: p.text),
                            ),
                            subtitle: Text(choice.subtitle, style: note),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (!state.open)
                Padding(
                  padding: const EdgeInsets.only(top: RvmSpacing.s3),
                  child: Text(
                    'Custom appearance is not open for your account yet.',
                    style: note,
                  ),
                ),
              if (state.pendingSave)
                Padding(
                  padding: const EdgeInsets.only(top: RvmSpacing.s3),
                  child: Text(
                    'Your choice is kept on this phone and will be saved '
                    'when the connection is back.',
                    style: note,
                  ),
                ),
              const SizedBox(height: RvmSpacing.lg),
              TeamDarkButton(
                label: 'Done',
                block: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
