import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app_feedback.dart';
import '../../domain/ess_models.dart';
import '../../widgets/team_kit.dart';
import 'bloc/helpdesk_bloc.dart';

Future<void> showRaiseTicketSheet(BuildContext context) {
  final bloc = context.read<HelpdeskBloc>();
  return showTeamSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        BlocProvider.value(value: bloc, child: const _RaiseTicketSheet()),
  );
}

/// "Raise a ticket" (no kit drawing of the sheet: the kit's parts, "needs
/// design"; team_app #156, plan step 28): the title as the sheet's h3,
/// then the kit's form stack, each field with its label above the 56 px
/// box (Category as the kit's dropdown with its chevron, Subject, "What
/// happened?" as the text area; their limits shown only near them), the
/// note on the other flows in the muted caption, "Raise anonymously" as a
/// kit row with its switch, and "Send to the team" as the dark pill (the
/// Helpdesk screen's fade is "Raise a ticket", under the sheet). It
/// scrolls with the keyboard up.
class _RaiseTicketSheet extends StatefulWidget {
  const _RaiseTicketSheet();

  @override
  State<_RaiseTicketSheet> createState() => _RaiseTicketSheetState();
}

class _RaiseTicketSheetState extends State<_RaiseTicketSheet> {
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String? _category;
  bool _anonymous = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  void _submit(List<HelpdeskCategory> categories) {
    final slug = _category;
    final category = categories.where((c) => c.id == slug).firstOrNull;
    if (category == null) {
      _snack('Choose a category.');
      return;
    }
    if (!category.isTicket) {
      _snack(
          'That category uses another flow: ${category.flow ?? 'not a ticket'}.');
      return;
    }
    if (_subject.text.trim().length < 3) {
      _snack('Give a subject (at least 3 characters).');
      return;
    }
    if (_body.text.trim().length < 3) {
      _snack('Describe the issue (at least 3 characters).');
      return;
    }
    context.read<HelpdeskBloc>().add(HelpdeskTicketRaised(
          category: category.slug ?? '',
          subject: _subject.text.trim(),
          body: _body.text.trim(),
          anonymous: _anonymous,
        ));
    Navigator.of(context).pop();
  }

  void _snack(String message) => showAppMessage(message);

  @override
  Widget build(BuildContext context) {
    final categories = context.select<HelpdeskBloc, List<HelpdeskCategory>>(
        (b) => b.state.categories);
    final submitting =
        context.select<HelpdeskBloc, bool>((b) => b.state.submitting);
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        left: RvmSpacing.s5,
        right: RvmSpacing.s5,
        top: RvmSpacing.sm,
        bottom: MediaQuery.of(context).viewInsets.bottom + RvmSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeamSheetHeader(title: 'Raise a ticket'),
            const SizedBox(height: RvmSpacing.md),
            TeamField(
              label: 'Category',
              child: DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                icon: TeamField.dropdownIcon,
                decoration: TeamField.dropdownDecoration,
                items: [
                  for (final c in categories)
                    if (c.isTicket)
                      DropdownMenuItem(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _category = v),
              ),
            ),
            if (categories.any((c) => !c.isTicket))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                    'Leave, attendance fixes and assets use their own flows.',
                    style: RvmType.caption.copyWith(color: p.textMuted)),
              ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Subject',
              child: TextField(
                controller: _subject,
                maxLength: 200,
                buildCounter: TeamField.limitCounter,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'What happened?',
              child: TextField(
                controller: _body,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                buildCounter: TeamField.limitCounter,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamListCard(rows: [
              TeamListRow(
                title: 'Raise anonymously',
                subtitle: 'Only HR will see who raised it.',
                onTap: () => setState(() => _anonymous = !_anonymous),
                trailing: Switch(
                  value: _anonymous,
                  onChanged: (v) => setState(() => _anonymous = v),
                ),
              ),
            ]),
            const SizedBox(height: RvmSpacing.md),
            TeamDarkButton(
              label: 'Send to the team',
              block: true,
              busy: submitting,
              onPressed: submitting ? null : () => _submit(categories),
            ),
          ],
        ),
      ),
    );
  }
}
