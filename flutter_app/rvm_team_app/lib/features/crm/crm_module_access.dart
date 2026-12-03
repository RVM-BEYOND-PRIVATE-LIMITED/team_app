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

/// True only after `/crm/module` has answered that the CRM is open. Before the
/// first answer (or with no graph, as in a small widget test) the entries are
/// hidden, so a role that may not use the CRM never sees them on the way.
bool crmEntriesAllowed() => crmModuleStateOrNull()?.entriesAllowed ?? false;

/// Whether the caller may take a lead for themselves (`self_transfer`, Team
/// Leader and above). A caller gets 403 `CRM_LEVEL_REQUIRED` from the server,
/// so the app hides the control. Until the answer is known the control stays
/// hidden too.
bool crmCanSelfTransfer() {
  final me = crmMeOrNull();
  if (me != null) return me.can('self_transfer');
  final level = crmModuleStateOrNull()?.module?.level;
  // Unknown stays hidden: a control the server may refuse must not flash
  // before `/crm/me` answers.
  return level != null && level != 'counsellor';
}

/// Whether the caller may see and change leads beyond their own (`reallot`,
/// Team Leader and above). A caller's scope is their own leads only.
bool crmCanReallot() {
  final me = crmMeOrNull();
  if (me != null) return me.can('reallot');
  final level = crmModuleStateOrNull()?.module?.level;
  // Unknown stays hidden, as above.
  return level != null && level != 'counsellor';
}

/// Whether the caller may edit this lead. A caller may change only their own;
/// a Team Leader and above may change a lead in their scope. Until the owner
/// and the caller are known, the edit stays hidden (the server would answer
/// `403 CRM_NOT_YOUR_LEAD`).
bool crmMayEditLead(CrmLeadSummary lead) {
  if (crmCanReallot()) return true;
  final me = crmMeOrNull();
  final owner = lead.ownerId;
  // Until `/crm/me` names the caller, and unless the lead names an owner, the
  // edit stays hidden. A looked-up lead can be viewed and called, never edited.
  if (me == null || owner == null) return false;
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
