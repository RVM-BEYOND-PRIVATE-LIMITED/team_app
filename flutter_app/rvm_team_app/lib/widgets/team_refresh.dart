import 'package:flutter_bloc/flutter_bloc.dart';

/// The longest a pull-to-refresh waits for its answer.
const teamRefreshTimeout = Duration(seconds: 20);

/// A pull-to-refresh that ends when the screen has its answer (team_app
/// #156: the indicator stays while the data is on its way, as on Home, My
/// Leads and the CRM home, instead of vanishing at once): sends [reload] to
/// [bloc], then completes on the first state that [answered] accepts, after
/// [timeout] at most, or at once when the bloc is closed.
Future<void> teamRefresh<S>(
  StateStreamable<S> bloc, {
  required void Function() reload,
  required bool Function(S state) answered,
  Duration timeout = teamRefreshTimeout,
}) async {
  final done =
      bloc.stream.firstWhere(answered).then<void>((_) {}, onError: (_) {});
  reload();
  await done.timeout(timeout, onTimeout: () {});
}
