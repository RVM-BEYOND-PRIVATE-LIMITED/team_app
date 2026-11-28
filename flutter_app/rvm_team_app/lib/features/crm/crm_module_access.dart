import 'package:get_it/get_it.dart';

import '../../bloc/crm_module_bloc.dart';
import '../../domain/crm_models.dart';

/// The CRM module answer once, for the screens that are not under a
/// [CrmModuleBloc] provider (the shell's tab registry, Home and Me).
CrmModuleBloc? crmModuleBlocOrNull() {
  final getIt = GetIt.instance;
  return getIt.isRegistered<CrmModuleBloc>() ? getIt<CrmModuleBloc>() : null;
}

CrmModuleState? crmModuleStateOrNull() => crmModuleBlocOrNull()?.state;

/// The caller in the CRM, once `/crm/me` has answered.
CrmMe? crmMeOrNull() => crmModuleStateOrNull()?.me;

/// True unless the server has said the CRM is off for this person. Before the
/// first answer (or with no graph, as in a small widget test) the entries keep
/// their old visibility; a 404 or `crm.enabled: false` hides them.
bool crmEntriesAllowed() => crmModuleStateOrNull()?.entriesAllowed ?? true;

/// Whether the caller may take a lead for themselves (`self_transfer`, Team
/// Leader and above). A caller gets 403 `CRM_LEVEL_REQUIRED` from the server,
/// so the app hides the control. Until the answer is known the server decides,
/// as before.
bool crmCanSelfTransfer() {
  final me = crmMeOrNull();
  if (me != null) return me.can('self_transfer');
  final level = crmModuleStateOrNull()?.module?.level;
  if (level == null) return true;
  return level != 'counsellor';
}

/// Whether the caller may see and change leads beyond their own (`reallot`,
/// Team Leader and above). A caller's scope is their own leads only.
bool crmCanReallot() {
  final me = crmMeOrNull();
  if (me != null) return me.can('reallot');
  final level = crmModuleStateOrNull()?.module?.level;
  if (level == null) return true;
  return level != 'counsellor';
}

/// Whether the caller may edit this lead. A caller may change only their own;
/// a Team Leader and above may change a lead in their scope. Until the owner
/// is known the server decides (it answers `403 CRM_NOT_YOUR_LEAD`).
bool crmMayEditLead(CrmLeadSummary lead) {
  if (crmCanReallot()) return true;
  final me = crmMeOrNull();
  final owner = lead.ownerId;
  if (me == null || owner == null) return true;
  return owner == me.userId;
}

/// Asks for the CRM tabs when the CRM opens. The first ask of a sign-in is a
/// load; later opens refresh what is known.
void requestCrmModule() {
  final bloc = crmModuleBlocOrNull();
  if (bloc == null) return;
  bloc.add(bloc.state.status == CrmModuleStatus.unknown
      ? const CrmModuleLoadRequested()
      : const CrmModuleRefreshRequested());
}
