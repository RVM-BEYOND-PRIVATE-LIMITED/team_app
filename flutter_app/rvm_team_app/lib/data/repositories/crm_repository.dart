import 'package:core_network/core_network.dart';

import '../../domain/crm_models.dart';
import '../../domain/crm_performance_models.dart';
import '../../domain/quiz_models.dart';
import '../connectivity_guard.dart';
import '../datasources/crm_remote_data_source.dart';

/// The Sales CRM for the Team app (team_app #51). Every call checks that the
/// phone is online first, then returns the typed failure the data source
/// raised; a screen shows it, or maps it to the shared blocked state.
class CrmRepository with ConnectivityGuard {
  CrmRepository(
      {required CrmRemoteDataSource remote, required this.connectivity})
      : _remote = remote;

  final CrmRemoteDataSource _remote;

  @override
  final ConnectivityService connectivity;

  Future<CrmMe> me() async {
    await ensureOnline();
    return _remote.me();
  }

  Future<CrmSetup> setup() async {
    await ensureOnline();
    return _remote.setup();
  }

  /// The course names the disposition form offers (team_app #160). Prices are
  /// never read from the endpoint, let alone shown or stored.
  Future<List<String>> courseNames() async {
    await ensureOnline();
    return _remote.courseNames();
  }

  /// The person's CRM tabs (#161). A 404 means the module is off and throws
  /// `NotFoundFailure`; `CrmModuleBloc` reads that as "no entries".
  Future<CrmModule> module() async {
    await ensureOnline();
    return _remote.module();
  }

  Future<CrmHome> home() async {
    await ensureOnline();
    return _remote.home();
  }

  /// The Sales Knowledge Base (team_app #158). [opened] is sent only for the
  /// read made when the panel opens; a refresh passes the held [etag] and
  /// gets a `304` while the copy is current.
  Future<CrmKnowledgeBaseResult> knowledgeBase({
    bool opened = false,
    String? etag,
  }) async {
    await ensureOnline();
    return _remote.knowledgeBase(opened: opened, etag: etag);
  }

  /// The team's taps per Knowledge Base keyword (30 days): the most used
  /// come first on the keyword buttons.
  Future<Map<String, int>> kbKeywordUses() async {
    await ensureOnline();
    return _remote.kbKeywordUses();
  }

  /// Records a keyword button tap. Best effort: the caller ignores a failure.
  Future<void> kbKeywordUsed(String key) async {
    await ensureOnline();
    return _remote.kbKeywordUsed(key);
  }

  /// The home read without throwing; a gate refusal is a `Failure` value.
  Future<({CrmHome? data, Failure? failure})> homeSafe() async {
    try {
      await ensureOnline();
      return await _remote.homeSafe();
    } on Failure catch (failure) {
      return (data: null, failure: failure);
    } catch (_) {
      return (data: null, failure: const UnknownFailure());
    }
  }

  Future<CrmDuplicateCheck> checkLead(String phone) async {
    await ensureOnline();
    return _remote.checkLead(phone);
  }

  Future<({List<CrmInboundCall> calls, bool ivrEnabled})> inboundCalls(
      {String? date}) async {
    await ensureOnline();
    return _remote.inboundCalls(date: date);
  }

  Future<List<CrmTeamPerson>> teamState() async {
    await ensureOnline();
    return _remote.teamState();
  }

  Future<bool> setIvr(bool enabled) async {
    await ensureOnline();
    return _remote.setIvr(enabled);
  }

  Future<CrmLeadPage> searchMyLeads(Map<String, dynamic> filters,
      {String? cursor, int limit = 50}) async {
    await ensureOnline();
    return _remote.searchMyLeads(filters, cursor: cursor, limit: limit);
  }

  Future<Map<String, dynamic>> dashboard() async {
    await ensureOnline();
    return _remote.dashboard();
  }

  Future<List<CrmSavedFilter>> savedFilters() async {
    await ensureOnline();
    return _remote.savedFilters();
  }

  Future<CrmSavedFilter> saveFilter(
      String name, Map<String, dynamic> filters) async {
    await ensureOnline();
    return _remote.saveFilter(name, filters);
  }

  Future<CrmNextLead> next(
      {CrmBucket? bucket, bool? autoDial, String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.next(
        bucket: bucket, autoDial: autoDial, idempotencyKey: idempotencyKey);
  }

  Future<bool> setBreak(bool onBreak,
      {String? reason, String? idempotencyKey}) async {
    await ensureOnline();
    final reply = await _remote.setBreak(onBreak,
        reason: reason, idempotencyKey: idempotencyKey);
    return reply.onBreak;
  }

  Future<CrmLeadPage> myLeads(CrmBucket bucket,
      {String? cursor, int limit = 50}) async {
    await ensureOnline();
    return _remote.myLeads(bucket, cursor: cursor, limit: limit);
  }

  Future<CrmLeadDetail> lead(int leadId) async {
    await ensureOnline();
    return _remote.lead(leadId);
  }

  /// The lead panel's edit (`PATCH /crm/leads/:id`). A remark becomes the
  /// latest remark and a timeline row; the server refuses a lead that is not
  /// the caller's own (or in their scope).
  Future<CrmLeadDetail> updateLead(
    int leadId, {
    String? name,
    String? altPhone,
    Map<String, String>? props,
    String? remark,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.updateLead(
      leadId,
      name: name,
      altPhone: altPhone,
      props: props,
      remark: remark,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<CrmTimelinePage> timeline(int leadId,
      {String? cursor, int limit = 50}) async {
    await ensureOnline();
    return _remote.timeline(leadId, cursor: cursor, limit: limit);
  }

  Future<CrmLookupResult> lookup(String phone, {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.lookup(phone, idempotencyKey: idempotencyKey);
  }

  Future<CrmAddLeadResult> addLead({
    required String name,
    required String phone,
    required String source,
    required int campaignId,
    String? altPhone,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.addLead(
      name: name,
      phone: phone,
      source: source,
      campaignId: campaignId,
      altPhone: altPhone,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<CrmStartedCall> startCall(int leadId,
      {String origin = 'dialer', String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.startCall(leadId,
        origin: origin, idempotencyKey: idempotencyKey);
  }

  Future<String> dial(int callId) async {
    await ensureOnline();
    return _remote.dial(callId);
  }

  Future<CrmDisposeResult> dispose(int callId, CrmDispositionDraft draft,
      {bool? autoDial, String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.dispose(callId, draft,
        autoDial: autoDial, idempotencyKey: idempotencyKey);
  }

  Future<List<CrmFollowup>> followups({
    required DateTime from,
    required DateTime to,
  }) async {
    await ensureOnline();
    return _remote.followups(from: from, to: to);
  }

  Future<CrmAddLeadResult> addReference(
    int leadId, {
    required String name,
    required String phone,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.addReference(leadId,
        name: name, phone: phone, idempotencyKey: idempotencyKey);
  }

  Future<void> transferToMe(int leadId, {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.transferToMe(leadId, idempotencyKey: idempotencyKey);
  }

  /// KP, 3 Dec 2026: whom a lead can be given to (every level).
  Future<List<CrmReassignPerson>> reassignPeople() async {
    await ensureOnline();
    return _remote.reassignPeople();
  }

  /// Gives the lead to another person with a remark; true when it moved.
  Future<bool> reassign(int leadId, String toUserId, String remark,
      {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.reassign(leadId, toUserId, remark,
        idempotencyKey: idempotencyKey);
  }

  Future<List<CrmWaTemplate>> waTemplates() async {
    await ensureOnline();
    return _remote.waTemplates();
  }

  Future<void> sendWhatsapp(int leadId,
      {required int templateId, String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.sendWhatsapp(leadId,
        templateId: templateId, idempotencyKey: idempotencyKey);
  }

  // ── sales quiz (#152) ───────────────────────────────────────────────────
  Future<QuizCurrent> quizCurrent() async {
    await ensureOnline();
    return _remote.quizCurrent();
  }

  Future<({QuizCurrent? data, Failure? failure})> quizCurrentSafe() async {
    try {
      await ensureOnline();
      return await _remote.quizCurrentSafe();
    } on Failure catch (failure) {
      return (data: null, failure: failure);
    } catch (_) {
      return (data: null, failure: const UnknownFailure());
    }
  }

  Future<QuizOpened> quizOpen(int roundId, {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.quizOpen(roundId, idempotencyKey: idempotencyKey);
  }

  Future<QuizAnswerResult> quizAnswer(int roundId, int choice,
      {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.quizAnswer(roundId, choice, idempotencyKey: idempotencyKey);
  }

  Future<QuizMe> quizMe() async {
    await ensureOnline();
    return _remote.quizMe();
  }

  Future<QuizResults> quizResults({
    required String from,
    required String to,
    String? userId,
  }) async {
    await ensureOnline();
    return _remote.quizResults(from: from, to: to, userId: userId);
  }

  // ── performance (#159, #162, #163, #164) ────────────────────────────────
  Future<CrmPerformanceMe> performanceMe({required String period}) async {
    await ensureOnline();
    return _remote.performanceMe(period: period);
  }

  Future<CrmPerformanceLeaderboard> performanceLeaderboard(
      {required String period}) async {
    await ensureOnline();
    return _remote.performanceLeaderboard(period: period);
  }

  Future<CrmMySchedule> mySchedule({int days = 7}) async {
    await ensureOnline();
    return _remote.mySchedule(days: days);
  }

  Future<CrmPerfSettings> performanceSettings() async {
    await ensureOnline();
    return _remote.performanceSettings();
  }

  Future<CrmPerformanceTeam> performanceTeam({
    String? from,
    String? to,
    String? branchId,
    String? verdict,
    String? topic,
    bool opened = false,
  }) async {
    await ensureOnline();
    return _remote.performanceTeam(
      from: from,
      to: to,
      branchId: branchId,
      verdict: verdict,
      topic: topic,
      opened: opened,
    );
  }

  Future<CrmPerfPersonDetail> performancePerson(
    String employeeId, {
    String? from,
    String? to,
    bool opened = false,
  }) async {
    await ensureOnline();
    return _remote.performancePerson(employeeId,
        from: from, to: to, opened: opened);
  }

  Future<CrmOneOnOneWeek> oneOnOnes({String? week}) async {
    await ensureOnline();
    return _remote.oneOnOnes(week: week);
  }

  Future<CrmOneOnOneDetail> oneOnOne(int id, {bool opened = false}) async {
    await ensureOnline();
    return _remote.oneOnOne(id, opened: opened);
  }

  Future<CrmOneOnOneDetail> oneOnOneStart(int id,
      {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.oneOnOneStart(id, idempotencyKey: idempotencyKey);
  }

  Future<void> oneOnOneClose(
    int id, {
    required String status,
    String? reason,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.oneOnOneClose(id,
        status: status, reason: reason, idempotencyKey: idempotencyKey);
  }

  Future<void> oneOnOneMove(
    int id, {
    required DateTime at,
    required String reason,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.oneOnOneMove(id,
        at: at, reason: reason, idempotencyKey: idempotencyKey);
  }

  Future<void> oneOnOneItem(
    int id, {
    required int qNo,
    double? score,
    bool skipped = false,
    String? remark,
    String? reason,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.oneOnOneItem(id,
        qNo: qNo,
        score: score,
        skipped: skipped,
        remark: remark,
        reason: reason,
        idempotencyKey: idempotencyKey);
  }

  Future<void> oneOnOneRedraw(int id, int qNo,
      {String? idempotencyKey}) async {
    await ensureOnline();
    return _remote.oneOnOneRedraw(id, qNo, idempotencyKey: idempotencyKey);
  }

  Future<void> oneOnOneFinish(
    int id, {
    required List<String> topics,
    String? remark,
    List<String> actionItems = const [],
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.oneOnOneFinish(id,
        topics: topics,
        remark: remark,
        actionItems: actionItems,
        idempotencyKey: idempotencyKey);
  }

  Future<List<CrmPerfRosterPerson>> performanceRoster() async {
    await ensureOnline();
    return _remote.performanceRoster();
  }

  Future<CrmSkillTestSummary> startSkillTest({
    required String employeeId,
    required String mode,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.startSkillTest(
        employeeId: employeeId, mode: mode, idempotencyKey: idempotencyKey);
  }

  Future<List<CrmSkillTestSummary>> skillTests() async {
    await ensureOnline();
    return _remote.skillTests();
  }

  Future<CrmSkillTestDetail> skillTest(int id, {bool opened = false}) async {
    await ensureOnline();
    return _remote.skillTest(id, opened: opened);
  }

  Future<void> skillTestItem(
    int id, {
    required int qNo,
    double? score,
    bool skipped = false,
    String? remark,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.skillTestItem(id,
        qNo: qNo,
        score: score,
        skipped: skipped,
        remark: remark,
        idempotencyKey: idempotencyKey);
  }

  Future<void> skillTestFinish(
    int id, {
    String? remark,
    String? idempotencyKey,
  }) async {
    await ensureOnline();
    return _remote.skillTestFinish(id,
        remark: remark, idempotencyKey: idempotencyKey);
  }

  Future<CrmTrainingMatrix> trainingMatrix({
    String? branchId,
    String? topic,
    bool needsOnly = false,
  }) async {
    await ensureOnline();
    return _remote.trainingMatrix(
        branchId: branchId, topic: topic, needsOnly: needsOnly);
  }

  Future<List<CrmTrainingSession>> trainingSessions({
    String? from,
    String? to,
    String? topic,
    String? status,
  }) async {
    await ensureOnline();
    return _remote.trainingSessions(
        from: from, to: to, topic: topic, status: status);
  }
}
