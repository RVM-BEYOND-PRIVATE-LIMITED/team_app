import 'package:core_network/core_network.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/crm_models.dart';

// ── events ──────────────────────────────────────────────────────────────
sealed class CrmModuleEvent {
  const CrmModuleEvent();
}

/// Ask for the CRM tab list: after sign-in, or when the CRM opens.
class CrmModuleLoadRequested extends CrmModuleEvent {
  const CrmModuleLoadRequested();
}

/// Ask again: the app has come back to the foreground, or the CRM reopened.
/// Does nothing before the first ask of this sign-in.
class CrmModuleRefreshRequested extends CrmModuleEvent {
  const CrmModuleRefreshRequested();
}

/// Signed out, or the session ended: the CRM entries are not decided, and an
/// answer still on its way for the old session is dropped.
class CrmModuleCleared extends CrmModuleEvent {
  const CrmModuleCleared();
}

// ── state ───────────────────────────────────────────────────────────────
enum CrmModuleStatus {
  /// Not asked in this session. The CRM entries keep their old visibility.
  unknown,

  /// A request is on its way. What was known stays until it answers.
  loading,

  /// Asked. [CrmModuleState.module] is the last answer, or null when the
  /// module is off.
  ready,
}

class CrmModuleState extends Equatable {
  const CrmModuleState({
    this.status = CrmModuleStatus.unknown,
    this.module,
    this.off = false,
    this.me,
  });

  final CrmModuleStatus status;
  final CrmModule? module;

  /// A 404 from `/crm/module`: the module is off for this person. Hide the
  /// CRM entries; show no error.
  final bool off;

  /// The caller in the CRM (`GET /crm/me`), asked once the module answers
  /// that it is open. Its `capabilities` and `user_id` let the screens show
  /// only what the server will allow (the CRM remains the authority). Null
  /// while unknown or where the request could not be made.
  final CrmMe? me;

  /// True only after `/crm/module` has answered `crm.enabled: true`. Unknown,
  /// loading, a 200 with `crm.enabled` false, or a 404 hides the entries, so a
  /// role that may not use the CRM never sees it while the answer is on its
  /// way. A failed refresh keeps the last answer (the bloc keeps `module`).
  bool get entriesAllowed => !off && module?.enabled == true;

  List<String> get tabs => module?.tabs ?? const [];

  @override
  List<Object?> get props => [status, module, off, me];
}

// ── bloc ────────────────────────────────────────────────────────────────

/// The CRM's own tabs from `GET /api/crm/module` (team_app #161). Kept once in
/// the app graph so the shell's CRM tab and the CRM hub read the same answer.
///
/// The server decides: the app never reads `CrmMe.level` for access. A 404
/// means the module is off ([CrmModuleState.off]) and hides the entries with
/// no error. Any other failed ask keeps the last answer, so a brief network
/// loss never removes a screen that is already on show.
///
/// Once the module is open, [loadMe] asks `/crm/me` for the caller's
/// capabilities and id. Screens read those to hide a control the server would
/// refuse (Transfer to me for a caller, an edit on somebody else's lead); the
/// server still checks every request.
class CrmModuleBloc extends Bloc<CrmModuleEvent, CrmModuleState> {
  CrmModuleBloc(this._load, {Future<CrmMe> Function()? loadMe})
      : _loadMe = loadMe,
        super(const CrmModuleState()) {
    on<CrmModuleLoadRequested>((_, emit) => _ask(emit));
    on<CrmModuleRefreshRequested>((_, emit) async {
      if (state.status == CrmModuleStatus.unknown) return;
      await _ask(emit);
    });
    on<CrmModuleCleared>((_, emit) {
      _session++;
      _asking = false;
      emit(const CrmModuleState());
    });
  }

  final Future<CrmModule> Function() _load;

  /// The caller's CRM capabilities, asked after an open module answer.
  final Future<CrmMe> Function()? _loadMe;

  /// Bumped on every sign-out, so an answer for an earlier session is dropped.
  int _session = 0;
  bool _asking = false;

  Future<void> _ask(Emitter<CrmModuleState> emit) async {
    if (_asking) return;
    _asking = true;
    final session = _session;
    final previous = state;
    emit(CrmModuleState(
      status: CrmModuleStatus.loading,
      module: previous.module,
      off: previous.off,
      me: previous.me,
    ));
    CrmModule? answer;
    var off = false;
    try {
      answer = await _load();
    } on NotFoundFailure {
      // The module is off. A 404 from this route is the documented answer,
      // not an error to show.
      off = true;
    } catch (_) {
      answer = null;
    }
    if (session != _session) return;
    _asking = false;
    if (answer != null) {
      CrmMe? me;
      if (answer.enabled && _loadMe != null) {
        try {
          me = await _loadMe();
          if (session != _session) return;
        } catch (_) {
          // The capabilities are a courtesy for the screens; the server still
          // decides every request. Keep the last answer.
          me = previous.me;
        }
      }
      emit(CrmModuleState(
        status: CrmModuleStatus.ready,
        module: answer,
        me: answer.enabled ? me : null,
      ));
      return;
    }
    if (off) {
      emit(const CrmModuleState(status: CrmModuleStatus.ready, off: true));
      return;
    }
    emit(previous);
  }
}
