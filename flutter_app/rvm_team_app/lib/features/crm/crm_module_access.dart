import 'package:get_it/get_it.dart';

import '../../bloc/crm_module_bloc.dart';

/// The CRM module answer once, for the screens that are not under a
/// [CrmModuleBloc] provider (the shell's tab registry, Home and Me).
CrmModuleBloc? crmModuleBlocOrNull() {
  final getIt = GetIt.instance;
  return getIt.isRegistered<CrmModuleBloc>() ? getIt<CrmModuleBloc>() : null;
}

CrmModuleState? crmModuleStateOrNull() => crmModuleBlocOrNull()?.state;

/// True unless the server has said the CRM is off for this person. Before the
/// first answer (or with no graph, as in a small widget test) the entries keep
/// their old visibility; a 404 or `crm.enabled: false` hides them.
bool crmEntriesAllowed() => crmModuleStateOrNull()?.entriesAllowed ?? true;

/// Asks for the CRM tabs when the CRM opens. The first ask of a sign-in is a
/// load; later opens refresh what is known.
void requestCrmModule() {
  final bloc = crmModuleBlocOrNull();
  if (bloc == null) return;
  bloc.add(bloc.state.status == CrmModuleStatus.unknown
      ? const CrmModuleLoadRequested()
      : const CrmModuleRefreshRequested());
}
