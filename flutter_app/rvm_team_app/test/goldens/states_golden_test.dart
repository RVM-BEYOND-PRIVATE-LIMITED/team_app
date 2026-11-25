// team_app #156, build plan step 10: the kit's state blocks (components.html
// `state` loading, empty and error), the skeleton variants for lists and
// cards, the blocked screen and the offline bar, in the #156 matrix
// (golden_matrix.dart). The skeleton is drawn 500 ms into its first breath
// (golden_matrix's fixed frames), part way down its pulse: every block at
// the same opacity, about 0.69. Sample words are the app's real ones.

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/widgets/blocked_state.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'golden_matrix.dart';

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

void main() {
  late _MockConnectivityBloc offline;
  setUpAll(() {
    offline = _MockConnectivityBloc();
    when(() => offline.state)
        .thenReturn(const ConnectivityState(online: false));
  });

  goldenMatrix('states', (context) {
    return [
      caption(context, 'offline bar (on the shell)'),
      BlocProvider<ConnectivityBloc>.value(
        value: offline,
        child: const OfflineBanner(),
      ),
      caption(context, 'loading: a screen body (AppLoading)'),
      const SizedBox(height: 360, child: AppLoading()),
      caption(context, 'loading: a list (TeamSkeletonList)'),
      const TeamSkeletonList(rows: 3),
      caption(context, 'loading: cards (TeamSkeletonCards)'),
      const TeamSkeletonCards(),
      caption(context, 'empty (AppEmpty)'),
      const AppEmpty(message: 'No tasks right now.'),
      caption(context, 'error (AppError)'),
      AppError(message: 'Could not load your inbox.', onRetry: () {}),
      caption(context, 'blocked (BlockedState)'),
      BlockedState(
        reason: BlockedReason.rateLimited,
        actionLabel: 'Try again',
        onAction: () {},
      ),
    ];
  });
}
