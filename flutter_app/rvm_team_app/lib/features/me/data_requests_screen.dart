import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app_feedback.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'bloc/data_requests_bloc.dart';

/// A8: the employee's own requests to correct or delete their data, with HR's
/// answer. (Google Play's data-deletion requirement.)
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit
/// team.data_requests): the dark app bar with Refresh (C01), "New request" as
/// the screen's one orange fade (C02), each request as a soft card with its
/// status pill and HR's answer, and the form as a kit sheet (C03). The real
/// strings, data and handlers are unchanged; the kit's routing and approval
/// lines have no data here, so they are not drawn.
class DataRequestsScreen extends StatelessWidget {
  const DataRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<DataRequestsBloc>()..add(const DataRequestsLoadRequested()),
      child: const _DataRequestsView(),
    );
  }
}

class _DataRequestsView extends StatelessWidget {
  const _DataRequestsView();

  void _refresh(BuildContext context) => context
      .read<DataRequestsBloc>()
      .add(const DataRequestsRefreshed());

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Data requests',
      actions: [
        TeamHeaderAction(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: () => _refresh(context),
        ),
      ],
      body: BlocConsumer<DataRequestsBloc, DataRequestsState>(
        listenWhen: (a, b) =>
            a.createdNonce != b.createdNonce ||
            a.submitFailure != b.submitFailure,
        listener: (context, state) {
          if (state.submitFailure != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  SnackBar(content: Text(state.submitFailure!.message)));
          } else if (state.createdNonce > 0) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  const SnackBar(content: Text('Request sent to HR.')));
          }
        },
        builder: (context, state) {
          switch (state.status) {
            case LoadStatus.initial:
            case LoadStatus.loading:
              if (state.requests.isEmpty) {
                return const AppLoading(label: 'Loading your data requests');
              }
              return _list(context, state.requests);
            case LoadStatus.failure:
              if (state.requests.isEmpty) {
                return AppError(
                  message:
                      state.failure?.message ?? 'Could not load your requests.',
                  onRetry: () => _refresh(context),
                );
              }
              return _list(context, state.requests);
            case LoadStatus.empty:
              return _empty(context);
            case LoadStatus.success:
              return _list(context, state.requests);
          }
        },
      ),
    );
  }

  Widget _newRequestButton(BuildContext context) => TeamFadeButton(
        label: 'New request',
        icon: Icons.add_rounded,
        block: true,
        onPressed: () => _openSheet(context),
      );

  Widget _empty(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5, 0),
            child: _newRequestButton(context),
          ),
          const Expanded(
            child: AppEmpty(
              icon: Icons.privacy_tip_outlined,
              message:
                  'No requests yet.\nRaise one to correct or delete your data.',
            ),
          ),
        ],
      );

  Widget _list(BuildContext context, List<EssDataRequest> requests) {
    return RefreshIndicator(
      onRefresh: () async {
        _refresh(context);
      },
      child: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          _newRequestButton(context),
          const SizedBox(height: RvmSpacing.md),
          for (final request in requests) ...[
            _RequestCard(request: request),
            const SizedBox(height: RvmSpacing.md),
          ],
        ],
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    final bloc = context.read<DataRequestsBloc>();
    await showTeamSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const _NewRequestSheet()),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request});
  final EssDataRequest request;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: TeamFitText(request.kindLabel,
                      style: RvmType.h3.copyWith(color: p.text)),
                ),
              ]),
              TeamPill(
                label: _statusLabel(request.status),
                tone: _statusTone(request.status),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(request.details, style: RvmType.body.copyWith(color: p.text)),
          if (request.resolutionNote != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Container(
              padding: const EdgeInsets.all(RvmSpacing.sm),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(RvmRadius.sm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('HR: ${request.resolutionNote}',
                      style: RvmType.bodySm.copyWith(color: p.text)),
                  if (request.resolvedByName != null)
                    Text('— ${request.resolvedByName}',
                        style: RvmType.caption.copyWith(color: p.textMuted)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _statusLabel(String status) => switch (status) {
        'done' => 'Done',
        'rejected' => 'Rejected',
        _ => 'Open',
      };

  /// Good news is the yellow fill, bad is the crimson tint, and an open
  /// request is the warning (dark words, a yellow outline).
  static TeamPillTone _statusTone(String status) => switch (status) {
        'done' => TeamPillTone.success,
        'rejected' => TeamPillTone.danger,
        _ => TeamPillTone.warning,
      };
}

class _NewRequestSheet extends StatefulWidget {
  const _NewRequestSheet();

  @override
  State<_NewRequestSheet> createState() => _NewRequestSheetState();
}

/// The sheet's controller belongs to it and is let go only once it is gone,
/// not when it answers (the #156 review's disposed-controller bug, commit
/// 6dfeda0).
class _NewRequestSheetState extends State<_NewRequestSheet> {
  final _details = TextEditingController();
  String _kind = 'correct';

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final submitting =
        context.select<DataRequestsBloc, bool>((b) => b.state.submitting);
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: RvmSpacing.s5,
        right: RvmSpacing.s5,
        top: RvmSpacing.sm,
        bottom: MediaQuery.of(context).viewInsets.bottom + RvmSpacing.s5,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamSheetHeader(
            title: 'New data request',
            icon: Icons.privacy_tip_outlined,
            onClose: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamSegmentedTabs(
            labels: const ['Correct', 'Delete'],
            selectedIndex: _kind == 'delete' ? 1 : 0,
            expand: true,
            onChanged: (i) =>
                setState(() => _kind = i == 0 ? 'correct' : 'delete'),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'What should HR change or delete?',
            child: TextField(
              controller: _details,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              decoration: const InputDecoration(),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          TeamFadeButton(
            label: 'Send to HR',
            block: true,
            busy: submitting,
            onPressed: submitting ? null : _submit,
          ),
        ],
      ),
    );
  }

  void _submit() {
    final details = _details.text.trim();
    if (details.length < 5) {
      showAppMessage('Please describe your request (at least 5 characters).');
      return;
    }
    context
        .read<DataRequestsBloc>()
        .add(DataRequestCreateRequested(kind: _kind, details: details));
    Navigator.of(context).pop();
  }
}
