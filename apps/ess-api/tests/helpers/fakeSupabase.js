const crypto = require('crypto');

/**
 * An in-memory stand-in for the supabase-js client, so the tests run the real store
 * (src/lib/store.js) against plain arrays and never reach a database.
 *
 * It answers the query shapes the store uses the way PostgREST does where the store depends on
 * it:
 *   - reads: from().select(columns) with .eq(), .neq(), .in(), .is(), .not(column, 'is', null),
 *     .gte(), .gt(), .lte(), .lt(), .order(), .limit() and .abortSignal(), awaited as a list or
 *     through .maybeSingle() or .single();
 *   - writes: .insert(rows), .upsert(rows, { onConflict }), .update(patch) and .delete(), with the
 *     same filters, returning rows only when .select(columns) follows, as PostgREST does;
 *   - .rpc() for the functions team_app's migrations create, and the BEFORE INSERT triggers they
 *     put on hr_ess_sessions and hr_ess_data_requests (TRIGGERS);
 *   - an unknown table is PGRST205, an unknown function PGRST202; an unknown column selected,
 *     filtered or ordered on is 42703, and an unknown column written is PGRST204;
 *   - a second row on a primary or unique key is 23505, checked against KEYS and UNIQUE below, and
 *     a row breaking one of CHECKS is 23514;
 *   - two rows for maybeSingle(), or anything but one for single(), is PGRST116;
 *   - select('*') throws, because the store must always name its columns.
 * Timestamps of team_app's own tables come back in PostgREST's spelling (+00:00, not Z), so code
 * that compares them as strings fails here as it would in production.
 *
 * Inserted rows get the defaults db/migrations gives the hr_ess_* tables, timed by `now`.
 *
 * `outage` simulates the database being away: 'error' (supabase-js returns an error, as it does
 * when fetch fails), 'throw' (the call itself rejects) or 'hang' (no answer until aborted).
 * `failWhen(record)` does the same for chosen requests only, returning 'error' or 'throw'.
 * Every request is recorded in `queries`.
 */

/**
 * The columns each table has. Scheduler tables: its migrations at c28b9ca, not every column,
 * but enough that a whitelist naming a wrong one fails here as it would in production, and that
 * the password and token hashes are present to prove they are never read. hr_ess_* tables:
 * db/migrations, all of them. Keep this in step with both (docs/04-build-plan.md, Risks).
 */
const SCHEMA = {
  users: ['id', 'username', 'phone_number', 'password_hash', 'role', 'faculty_id', 'created_at', 'location_id',
    'email', 'email_verified_at', 'photo_path', 'two_factor_enabled', 'password_changed_at'],
  hr_employees: ['id', 'employee_code', 'full_name', 'designation', 'department_id', 'branch_id', 'manager_id',
    'email', 'phone', 'additional_phones', 'date_of_joining', 'date_of_exit', 'employment_status', 'performance_tag', 'seniority',
    'is_archived', 'archived_at', 'archive_reason', 'user_id', 'photo_path', 'geofence_exempt', 'created_at', 'updated_at',
    // 20260830000001:29 and the Scheduler's own setPhoto update
    'photo_updated_at', 'photo_updated_by', 'updated_by',
    // 20261022000000:87-93 and 20261024000000 (the shift a day is judged by)
    'shift_id', 'saturday_shift_id', 'sunday_shift_id', 'week_off_days'],
  // 20260826000001:463-483 (the Timeline reads employees' events; values are never selected)
  hr_activity_events: ['id', 'event_type', 'entity_type', 'entity_id', 'entity_label', 'actor_user_id', 'actor_name',
    'actor_role', 'before', 'after', 'changed_keys', 'metadata', 'note', 'occurred_at'],
  hr_branches: ['id', 'name', 'is_active', 'latitude', 'longitude', 'geofence_radius_m', 'office_ips', 'created_at', 'updated_at'],
  // The legacy teaching record, read only to identify an attendance-only faculty member.
  faculty: ['id', 'email', 'name', 'location_id', 'is_active'],
  hr_departments: ['id', 'name', 'is_active', 'source', 'created_at', 'updated_at'],
  hr_shifts: ['id', 'name', 'start_time', 'end_time', 'grace_minutes', 'is_active'],
  hr_holidays: ['id', 'day', 'name', 'branch_id'],
  hr_attendance_accounts: ['id', 'employee_id', 'status', 'password_hash', 'password_set_at', 'sessions_valid_from',
    'failed_attempts', 'locked_until', 'last_login_at', 'created_at', 'updated_at'],
  locations: ['id', 'name'],
  // The Scheduler's teaching tables, read only (H7): batches, substitutions, enrollments,
  // attendance marks, holds and the remarks due (public_schema_backup.sql:1465-1490, 1706-1797,
  // 2155-2162).
  batches: ['id', 'name', 'faculty_id', 'start_date', 'end_date', 'start_time', 'end_time',
    'days_of_week', 'schedule', 'location_id', 'status'],
  faculty_substitutions: ['id', 'batch_id', 'original_faculty_id', 'substitute_faculty_id',
    'start_date', 'end_date', 'notes'],
  batch_students: ['batch_id', 'student_id', 'joined_at'],
  student_attendance: ['batch_id', 'student_id', 'date', 'is_present', 'absent_reason', 'follow_up_comment',
    'remarks_updated_by', 'remarks_updated_at'],
  hold_periods: ['student_id', 'hold_start', 'hold_end', 'hold_category', 'hold_remarks', 'applied_by'],
  pending_alerts: ['id', 'batch_id', 'student_id', 'date', 'alert_type', 'is_resolved', 'resolved_at', 'resolved_by', 'location_id'],
  students: ['id', 'name', 'admission_number', 'is_on_hold', 'hold_applied_at', 'is_suspended', 'is_banned'],
  // The join marker the Scheduler cross-checks: a roster link alone is not a join
  // (utils/attendanceEligibility.js:55-89).
  admissions: ['student_id', 'joined'],
  // 20261020000000_hr_attendance_punch.sql:77-90
  hr_attendance_devices: ['id', 'employee_id', 'token_hash', 'user_agent', 'bound_ip', 'status', 'bound_at', 'last_seen_at',
    'revoked_at', 'revoked_by', 'revoked_by_name', 'revoke_reason'],
  // 20261015000004:13-28, 20261020000000:62-66, 20261022000000:106-123
  hr_staff_attendance: ['id', 'employee_id', 'branch_id', 'day', 'status', 'leave_type', 'note', 'marked_by', 'marked_by_name',
    'marked_at', 'updated_at', 'source', 'first_in', 'last_out', 'worked_minutes', 'shift_id', 'shift_start', 'shift_end',
    'grace_minutes', 'late_minutes', 'early_exit_minutes', 'late_count', 'late_half_day', 'late_excused',
    'late_excused_by_name', 'late_excused_reason', 'late_excused_at'],
  // 20261022000000:151-160
  hr_attendance_remarks: ['id', 'employee_id', 'day', 'remarks', 'updated_by', 'updated_by_name', 'updated_at'],
  // 20261023000000:12-19
  hr_attendance_employee_remarks: ['id', 'employee_id', 'day', 'remarks', 'updated_at'],
  // 20261231000190:92-110 (CL covers, HRMS plan Upgrade 1): read only through hr_cl_cover_rows
  hr_cl_adjustments: ['id', 'employee_id', 'month', 'day', 'units', 'kind', 'state', 'origin', 'reason',
    'decided_by_user_id', 'decided_by_name', 'decided_by_role', 'decided_at', 'created_at', 'updated_at'],
  // team_app's own, db/migrations: 20261101000000_hr_ess_sessions.sql
  hr_ess_sessions: ['id', 'family_id', 'employee_id', 'login_kind', 'user_id', 'location_name', 'method', 'signed_in_at',
    'install_id', 'device_label', 'refresh_hash', 'password_fingerprint', 'created_at', 'last_used_at', 'expires_at',
    'replaced_by', 'revoked_at', 'revoked_reason'],
  // and 20261105000000 to 20261105000003
  hr_ess_audit: ['id', 'at', 'actor_user_id', 'actor_employee_id', 'actor_name', 'action', 'target_employee_id', 'details'],
  hr_ess_data_requests: ['id', 'employee_id', 'kind', 'details', 'status', 'created_at', 'resolved_at', 'resolved_by_user_id',
    'resolved_by_name', 'resolution_note'],
  hr_ess_personal_details: ['employee_id', 'date_of_birth', 'blood_group', 'address_line1', 'address_line2', 'city', 'state',
    'pincode', 'emergency_name', 'emergency_relation', 'emergency_phone', 'updated_at', 'updated_by_user_id', 'updated_by_name'],
  hr_ess_mock_location_reports: ['id', 'employee_id', 'branch_id', 'reported_at', 'client_at', 'kind', 'latitude', 'longitude',
    'accuracy_m', 'provider', 'app_version', 'install_id'],
  // db/migrations: 20261106000000_hr_ess_request_limits.sql
  hr_ess_request_limits: ['type', 'limit_count', 'limit_minutes', 'updated_at', 'updated_by_user_id', 'updated_by_name'],
  // 20261106000001_hr_ess_attendance_requests.sql; minutes from 20261111000001 (Phase 2D, C3)
  hr_ess_attendance_requests: ['id', 'employee_id', 'type', 'status', 'day', 'reason', 'place', 'fix_in', 'fix_out',
    'minutes', 'day_before', 'day_written_at', 'decided_by_employee_id', 'decided_by_user_id', 'decided_by_name',
    'decided_at', 'decision_note', 'cancelled_by_user_id', 'cancelled_by_name', 'cancelled_at', 'cancel_reason',
    'created_at', 'updated_at'],
  hr_ess_attendance_request_history: ['id', 'request_id', 'at', 'actor_employee_id', 'actor_user_id', 'actor_name',
    'action', 'note', 'details'],
  // 20261106000002_hr_ess_leave_requests.sql, plus the range/half-day columns of
  // 20261114000001 (end_day, portion, day_count, working_days, days_before).
  hr_ess_leave_requests: ['id', 'employee_id', 'type', 'status', 'day', 'end_day', 'portion', 'day_count',
    'working_days', 'days_before', 'requires_final_approval', 'stage', 'admin_manager_employee_id',
    'admin_manager_name', 'is_teaching', 'final_approver_employee_id', 'final_approver_name',
    'substitute_faculty_id', 'substitute_faculty_name', 'class_timing',
    'manager_approved_by_employee_id', 'manager_approved_by_name', 'manager_remark', 'manager_approved_at',
    'reason', 'day_before', 'day_written_at', 'decided_by_employee_id', 'decided_by_user_id', 'decided_by_name',
    'decided_at', 'decision_note', 'cancelled_by_user_id', 'cancelled_by_name', 'cancelled_at', 'cancel_reason',
    'created_at', 'updated_at'],
  hr_ess_leave_approvers: ['branch_id', 'employee_id', 'configured_by_user_id', 'configured_by_name', 'updated_at'],
  hr_ess_leave_final_approvers: ['branch_id', 'employee_id', 'configured_by_user_id', 'configured_by_name', 'updated_at'],
  hr_ess_leave_request_history: ['id', 'request_id', 'at', 'actor_employee_id', 'actor_user_id', 'actor_name',
    'action', 'note', 'details'],
  // 20261113000001_hr_ess_wfh_allowances.sql (KP, 22 Oct): HR's per-employee WFH allowance.
  hr_ess_wfh_allowances: ['employee_id', 'is_enabled', 'monthly_limit_days', 'note', 'set_by_user_id',
    'set_by_name', 'created_at', 'updated_at'],
  // 20261106000003_hr_ess_request_archives.sql
  hr_ess_request_archives: ['id', 'family', 'request_id', 'employee_id', 'archived_at'],
  // 20261111000002_hr_ess_approval_escalations.sql (Phase 2D, D4)
  hr_ess_approval_escalations: ['id', 'family', 'request_id', 'from_employee_id', 'to_employee_id', 'reason', 'escalated_at'],
  // 20261107000000_hr_ess_push_devices.sql
  hr_ess_push_devices: ['id', 'employee_id', 'token', 'platform', 'device_label', 'install_id', 'created_at', 'updated_at', 'last_seen_at', 'revoked_at'],
  // 20261107000001_hr_ess_notifications.sql
  hr_ess_notifications: ['id', 'employee_id', 'category', 'title', 'body', 'data', 'read_at', 'pushed_at', 'push_mode', 'push_attempts', 'push_error', 'priority', 'created_at', 'dedupe_key'],
  // 20261231100000_hr_ess_push_reliability.sql (team_app #92)
  hr_ess_worker_runs: ['worker', 'last_started_at', 'last_finished_at', 'last_ok', 'last_counts', 'runs', 'failures', 'updated_at'],
  hr_ess_notification_settings: ['employee_id', 'disabled_categories', 'updated_at'],
  // 20261108000001_hr_ess_wall_posts.sql
  hr_ess_wall_posts: ['id', 'employee_id', 'kind', 'scope', 'branch_id', 'body', 'attachments', 'mentions', 'badge',
    'occasion', 'about_employee_id', 'poll_multiple', 'poll_anonymous', 'poll_closes_on', 'options_locked_at', 'poll_closed_at',
    'reaction_counts', 'comment_count', 'edited_at', 'created_at', 'updated_at', 'hidden_at', 'hidden_by_user_id',
    'hidden_by_name', 'hide_reason', 'deleted_at'],
  hr_ess_wall_comments: ['id', 'post_id', 'employee_id', 'parent_id', 'body', 'mentions', 'reaction_counts', 'reply_count',
    'edited_at', 'created_at', 'updated_at', 'hidden_at', 'hidden_by_user_id', 'hidden_by_name', 'hide_reason', 'deleted_at'],
  hr_ess_wall_poll_options: ['id', 'post_id', 'option_key', 'label', 'position', 'created_at'],
  hr_ess_wall_poll_votes: ['id', 'post_id', 'option_id', 'voter_employee_id', 'voted_at'],
  hr_ess_wall_reactions: ['id', 'post_id', 'comment_id', 'employee_id', 'reaction', 'created_at'],
  hr_ess_wall_mentions: ['id', 'post_id', 'comment_id', 'mentioned_id', 'mentioned_by_id', 'created_at'],
  hr_ess_wall_wishes: ['id', 'post_id', 'about_id', 'wisher_id', 'occasion', 'year', 'created_at'],
  // 20261108000002_hr_ess_wall_reports.sql
  hr_ess_wall_reports: ['id', 'reporter_id', 'post_id', 'comment_id', 'reason', 'detail', 'status', 'resolved_by_user_id',
    'resolved_by_name', 'resolved_at', 'resolution_note', 'created_at'],
  hr_ess_celebration_optouts: ['employee_id', 'hidden', 'updated_at'],
  // 20261108000003_hr_ess_announcements.sql
  hr_ess_announcements: ['id', 'employee_id', 'title', 'body', 'attachments', 'audience', 'publish_at', 'published_at',
    'needs_ack', 'closes_on', 'pinned', 'read_count', 'ack_count', 'reminded_at', 'created_at', 'updated_at', 'edited_at',
    'deleted_at'],
  hr_ess_announcement_audience: ['id', 'announcement_id', 'employee_id', 'added_at'],
  hr_ess_announcement_reads: ['id', 'announcement_id', 'employee_id', 'read_at', 'ack_at'],
  // 20261109000001_hr_ess_helpdesk.sql (Phase 2B)
  hr_ess_helpdesk_categories: ['id', 'slug', 'name', 'is_ticket', 'flow', 'queue_roles', 'confidential', 'allows_hold',
    'priority', 'first_response_hours', 'resolution_hours', 'is_active', 'created_at', 'updated_at'],
  hr_ess_helpdesk_tickets: ['id', 'ref', 'created_by', 'category_id', 'priority', 'subject', 'body', 'attachments',
    'anonymous', 'branch_id', 'status', 'assignee_id', 'claimed_at', 'assigned_by_employee_id', 'assigned_by_name',
    'assigned_at', 'first_response_at', 'first_response_due_at',
    'resolution_due_at', 'resolved_at', 'closed_at', 'closed_by_employee_id', 'closing_reason', 'rating', 'reopened_at',
    'escalation_level', 'created_at', 'updated_at'],
  hr_ess_helpdesk_messages: ['id', 'ticket_id', 'employee_id', 'kind', 'body', 'event', 'details', 'created_at'],
  // 20261110000004_hr_ess_helpdesk_assignment.sql (Phase 2C, KP 5)
  hr_ess_helpdesk_assignments: ['id', 'ticket_id', 'from_employee_id', 'to_employee_id', 'assigned_by_user_id',
    'assigned_by_name', 'note', 'created_at'],
  // 20261112000001_hr_ess_infra_links.sql (Phase 2D, G6)
  hr_ess_infra_links: ['id', 'ticket_id', 'infra_ticket_id', 'state', 'reason', 'last_synced_at', 'created_at'],
  // The Scheduler's Admin Manager register (20260804000003:113-130), the mirror's target.
  infra_tickets: ['id', 'ticket_no', 'location_id', 'raised_on', 'audit_type', 'issue', 'owner', 'deadline',
    'status', 'closed_on', 'escalated', 'escalated_at', 'raised_by', 'created_at'],
  // 20261110000001_hr_ess_documents.sql (Phase 2C, KP 1, KP 2)
  hr_ess_document_types: ['slug', 'name', 'is_mandatory', 'sort', 'created_at'],
  hr_ess_documents: ['id', 'employee_id', 'doc_type', 'file_name', 'storage_path', 'content_type', 'size_bytes',
    'remark', 'status', 'verified_by_user_id', 'verified_by_name', 'verified_at', 'rejection_reason', 'created_at',
    'updated_at'],
  // 20261110000002_hr_ess_change_requests.sql (Phase 2C, E3)
  hr_ess_change_requests: ['id', 'employee_id', 'field', 'old_value', 'new_value', 'reason', 'status',
    'decided_by_user_id', 'decided_by_name', 'decided_at', 'decision_note', 'created_at', 'updated_at'],
  // 20261110000003_hr_ess_bank_details.sql (Phase 2C, KP 3)
  hr_ess_bank_details: ['employee_id', 'bank_name', 'branch_name', 'account_number', 'ifsc_code', 'upi_id',
    'consent_given_at', 'consent_name', 'updated_by_user_id', 'updated_by_name', 'created_at', 'updated_at'],
  // 20261115000001_hr_ess_profile_and_experience.sql (issue #31)
  hr_ess_work_experience: ['id', 'employee_id', 'company', 'role_title', 'from_date', 'to_date', 'is_current',
    'location', 'description', 'is_visible', 'created_at', 'updated_at'],
  hr_ess_profile_details: ['employee_id', 'about', 'likes', 'dislikes', 'anniversary_date', 'updated_at',
    'updated_by_user_id'],
  // 20261211000000_hr_ess_job_runs.sql (team_app #49, F-51)
  hr_ess_job_runs: ['job', 'period_key', 'started_at', 'finished_at', 'status'],
  // 20261231200000_hr_ess_feedback.sql (#151)
  hr_ess_feedback: ['id', 'employee_id', 'kind', 'message', 'screen', 'app_version', 'build_number', 'platform',
    'os_version', 'device_model', 'screenshot_path', 'screenshot_content_type', 'screenshot_bytes', 'created_at'],
  // The Scheduler's priority tasks, read for push only (20260814000001:30-53)
  priority_tasks: ['id', 'location_id', 'task_date', 'title', 'notes', 'priority', 'due_date', 'assigned_to', 'assigned_by',
    'assigned_by_name', 'assigned_by_role', 'status', 'progress_note', 'completed_by', 'completed_at', 'cancelled_by',
    'cancelled_at', 'cancel_reason', 'created_at', 'updated_at'],
  // 20261020000000_hr_attendance_punch.sql (the log hr_attendance_apply_override writes)
  hr_attendance_overrides: ['id', 'employee_id', 'day', 'before', 'after', 'reason', 'overridden_by', 'overridden_by_name', 'overridden_at'],
};

/** The unique keys the stand-in enforces besides the primary key (KEYS), as the migrations declare them. */
const UNIQUE = {
  hr_ess_sessions: [
    { name: 'hr_ess_sessions_refresh_hash_key', columns: ['refresh_hash'] },
    // One live row per family (the partial unique index).
    { name: 'hr_ess_sessions_live_family_key', columns: ['family_id'], where: (row) => row.revoked_at == null },
    // One trade per Scheduler sign-in: a family's first row, by person, kind and sign-in time.
    { name: 'hr_ess_sessions_sign_in_key', columns: ['employee_id', 'login_kind', 'signed_in_at'], where: (row) => row.id === row.family_id },
  ],
  hr_ess_request_archives: [
    { name: 'hr_ess_request_archives_family_request_id_employee_id_key', columns: ['family', 'request_id', 'employee_id'] },
  ],
  // D4: one escalation per person per request (20261111000002).
  hr_ess_approval_escalations: [
    { name: 'hr_ess_approval_escalations_family_request_id_to_employee_id_key',
      columns: ['family', 'request_id', 'to_employee_id'] },
  ],
  hr_ess_push_devices: [
    { name: 'hr_ess_push_devices_token_key', columns: ['token'] },
  ],
  // team_app #95: one row per person per writer key (the partial unique index, 20261231100000).
  hr_ess_notifications: [
    { name: 'hr_ess_notifications_dedupe_uq', columns: ['employee_id', 'dedupe_key'], where: (row) => row.dedupe_key != null },
  ],
  // F2, F4, F5, F6, F7: the partial unique indexes, as db/migrations/20261108000001-3 declare them.
  hr_ess_wall_poll_options: [
    { name: 'hr_ess_wall_poll_options_post_key', columns: ['post_id', 'option_key'] },
    { name: 'hr_ess_wall_poll_options_post_position', columns: ['post_id', 'position'] },
  ],
  hr_ess_wall_poll_votes: [
    { name: 'hr_ess_wall_poll_votes_option_key', columns: ['option_id', 'voter_employee_id'] },
  ],
  hr_ess_wall_reactions: [
    { name: 'hr_ess_wall_reactions_post_key', columns: ['post_id', 'employee_id'], where: (row) => row.post_id != null },
    { name: 'hr_ess_wall_reactions_comment_key', columns: ['comment_id', 'employee_id'], where: (row) => row.comment_id != null },
  ],
  hr_ess_wall_mentions: [
    { name: 'hr_ess_wall_mentions_post_key', columns: ['post_id', 'mentioned_id'], where: (row) => row.post_id != null },
    { name: 'hr_ess_wall_mentions_comment_key', columns: ['comment_id', 'mentioned_id'], where: (row) => row.comment_id != null },
  ],
  hr_ess_wall_wishes: [
    { name: 'hr_ess_wall_wishes_key', columns: ['about_id', 'wisher_id', 'occasion', 'year'] },
  ],
  hr_ess_wall_reports: [
    { name: 'hr_ess_wall_reports_post_key', columns: ['post_id', 'reporter_id'], where: (row) => row.post_id != null },
    { name: 'hr_ess_wall_reports_comment_key', columns: ['comment_id', 'reporter_id'], where: (row) => row.comment_id != null },
  ],
  hr_ess_announcement_audience: [
    { name: 'hr_ess_announcement_audience_key', columns: ['announcement_id', 'employee_id'] },
  ],
  hr_ess_announcement_reads: [
    { name: 'hr_ess_announcement_reads_key', columns: ['announcement_id', 'employee_id'] },
  ],
  // G2: the ticket refs are unique, from the sequence the migration declares.
  hr_ess_helpdesk_tickets: [
    { name: 'hr_ess_helpdesk_tickets_ref_key', columns: ['ref'] },
  ],
  // E3: one open ask per field per person (the partial unique index, 20261110000002).
  hr_ess_change_requests: [
    { name: 'hr_ess_change_requests_open_field_key', columns: ['employee_id', 'field'], where: (row) => row.status === 'open' },
  ],
  // H1: one mark per student per batch per day; the Scheduler's own key, which the upsert uses.
  student_attendance: [
    { name: 'student_attendance_batch_id_student_id_date_key', columns: ['batch_id', 'student_id', 'date'] },
  ],
  // G6: one link per helpdesk ticket and one per register row (both unique in migration 27).
  hr_ess_infra_links: [
    { name: 'hr_ess_infra_links_ticket_id_key', columns: ['ticket_id'] },
    { name: 'hr_ess_infra_links_infra_ticket_id_key', columns: ['infra_ticket_id'] },
  ],
};

/**
 * The table CHECKs a route relies on the database for, by name, as the migrations declare them:
 * each answers whether a row as written keeps the rule.
 */
const CHECKS = {
  // The notification lane (20261211000001): a priority of the two, and only the CRM call
  // categories may be urgent.
  hr_ess_notifications: {
    hr_ess_notifications_priority_chk: (r) => ['normal', 'urgent'].includes(r.priority ?? 'normal'),
    hr_ess_notifications_urgent_category_chk: (r) => (r.priority ?? 'normal') !== 'urgent'
      || ['crm_callback', 'crm_call'].includes(r.category),
  },
  hr_ess_personal_details: {
    hr_ess_personal_details_emergency_chk: (r) => ((r.emergency_name ?? null) === null) === ((r.emergency_phone ?? null) === null)
      && ((r.emergency_relation ?? null) === null || (r.emergency_name ?? null) !== null),
  },
  // The Wall's own shape rules (db/migrations/20261108000001-3), as the routes rely on them.
  hr_ess_wall_posts: {
    hr_ess_wall_posts_scope_chk: (r) => (r.scope === 'org' && (r.branch_id ?? null) === null)
      || (r.scope === 'branch' && (r.branch_id ?? null) !== null),
    hr_ess_wall_posts_shape_chk: (r) => {
      const badge = r.badge ?? null;
      const occasion = r.occasion ?? null;
      const about = r.about_employee_id ?? null;
      const closes = r.poll_closes_on ?? null;
      if (r.kind === 'post') return badge === null && occasion === null && about === null && closes === null;
      if (r.kind === 'praise') return badge !== null && occasion === null && about !== null;
      if (r.kind === 'wish') return badge === null && occasion !== null && about !== null;
      if (r.kind === 'poll') return badge === null && occasion === null && about === null && closes !== null;
      return false;
    },
    hr_ess_wall_posts_about_chk: (r) => (r.about_employee_id ?? null) === null || r.about_employee_id !== r.employee_id,
  },
  hr_ess_wall_reactions: {
    hr_ess_wall_reactions_target_chk: (r) => ((r.post_id ?? null) === null) !== ((r.comment_id ?? null) === null),
  },
  hr_ess_wall_reports: {
    hr_ess_wall_reports_target_chk: (r) => ((r.post_id ?? null) === null) !== ((r.comment_id ?? null) === null),
  },
  hr_ess_announcements: {
    hr_ess_announcements_ack_chk: (r) => (r.needs_ack === true) === ((r.closes_on ?? null) !== null),
  },
  // The Helpdesk's shape rules (db/migrations/20261109000001), as the routes rely on them.
  hr_ess_helpdesk_categories: {
    hr_ess_helpdesk_categories_priority_chk: (r) => ['low', 'medium', 'high', 'urgent'].includes(r.priority),
    // Widened with `internal_committee` by 20261110000005 (KP 6): POSH routes to the committee.
    hr_ess_helpdesk_categories_roles_chk: (r) => (r.queue_roles || []).every((x) => [
      'ceo', 'super_admin', 'hoo', 'hod', 'hod_placement', 'admin_manager', 'admin',
      'accounts_admin', 'hr', 'hr_executive', 'faculty', 'internal_committee',
    ].includes(x)),
    hr_ess_helpdesk_categories_flow_chk: (r) => (r.is_ticket === true && (r.flow ?? null) === null)
      || (r.is_ticket === false && (r.flow ?? null) !== null),
  },
  hr_ess_helpdesk_tickets: {
    hr_ess_helpdesk_tickets_status_chk: (r) => ['open', 'in_progress', 'on_hold', 'resolved', 'closed', 'withdrawn'].includes(r.status),
    hr_ess_helpdesk_tickets_priority_chk: (r) => ['low', 'medium', 'high', 'urgent'].includes(r.priority),
    hr_ess_helpdesk_tickets_state_chk: (r) => {
      const closed = r.status === 'closed';
      const hasClose = (r.closed_at ?? null) !== null && (r.closing_reason ?? null) !== null;
      const rating = r.rating ?? null;
      return (closed === hasClose)
        && ((r.status === 'resolved') === ((r.resolved_at ?? null) !== null))
        && (rating === null || r.status === 'closed')
        && ((r.assignee_id ?? null) === null || (r.claimed_at ?? null) !== null);
    },
  },
  hr_ess_helpdesk_messages: {
    hr_ess_helpdesk_messages_kind_chk: (r) => ['comment', 'event'].includes(r.kind),
    hr_ess_helpdesk_messages_shape_chk: (r) => (r.kind === 'comment' && (r.body ?? null) !== null && (r.event ?? null) === null)
      || (r.kind === 'event' && (r.body ?? null) === null && (r.event ?? null) !== null),
  },
  // My Documents' shape rules (db/migrations/20261110000001), as the routes rely on them.
  hr_ess_documents: {
    hr_ess_documents_status_chk: (r) => ['pending', 'verified', 'rejected'].includes(r.status),
    hr_ess_documents_review_chk: (r) => (r.status === 'verified') === ((r.verified_at ?? null) !== null)
      && (r.status === 'rejected') === ((r.rejection_reason ?? null) !== null),
    hr_ess_documents_others_remark_chk: (r) => r.doc_type !== 'others' || (r.remark ?? null) !== null,
  },
  // The change requests' fields and states (20261110000002).
  hr_ess_change_requests: {
    hr_ess_change_requests_field_chk: (r) => ['date_of_birth', 'address', 'legal_name'].includes(r.field),
    hr_ess_change_requests_status_chk: (r) => ['open', 'approved', 'rejected'].includes(r.status),
    hr_ess_change_requests_decided_chk: (r) => (r.status === 'open') === ((r.decided_at ?? null) === null),
  },
  // The bank details' RBI shapes (20261110000003): the IFSC and the account number.
  hr_ess_bank_details: {
    hr_ess_bank_details_account_chk: (r) => /^[0-9]{8,18}$/.test(r.account_number ?? ''),
    hr_ess_bank_details_ifsc_chk: (r) => /^[A-Z]{4}0[A-Z0-9]{6}$/.test(r.ifsc_code ?? ''),
  },
  // Issue #31's own shapes (20261115000001).
  hr_ess_work_experience: {
    hr_ess_work_experience_dates_chk: (r) => (r.to_date ?? null) === null || r.to_date >= r.from_date,
    hr_ess_work_experience_current_chk: (r) => r.is_current !== true || (r.to_date ?? null) === null,
  },
  // D4: the two families an escalation may sit on (20261111000002).
  hr_ess_approval_escalations: {
    hr_ess_approval_escalations_family_chk: (r) => ['attendance', 'leave'].includes(r.family),
  },
  // F-51: how a run may end (20261211000000).
  hr_ess_job_runs: {
    hr_ess_job_runs_status_chk: (r) => ['running', 'done', 'failed'].includes(r.status),
  },
};

/** The first CHECK of CHECKS this row breaks, as Postgres words it, or null. */
function brokenCheck(table, row) {
  const name = Object.entries(CHECKS[table] || {}).find(([, keeps]) => !keeps(row))?.[0];
  return name ? { code: '23514', message: `new row for relation "${table}" violates check constraint "${name}"` } : null;
}

/** hr_ess_password_fingerprint: SHA-256, in hex, of the stored password hash. */
const passwordFingerprint = (hash) => (hash == null ? null : crypto.createHash('sha256').update(String(hash), 'utf8').digest('hex'));

/**
 * The BEFORE INSERT triggers of team_app's migrations, doing what their SQL does
 * (tests/migration.test.js runs the SQL itself). Each may change the row, or answer the error
 * Postgres would.
 */
const TRIGGERS = {
  // hr_ess_sessions_bind_password: a family's first portal row takes the password's fingerprint.
  hr_ess_sessions(fake, row) {
    if (row.login_kind === 'portal' && row.id === row.family_id) {
      const user = fake.rows('users').find((u) => u.id === row.user_id);
      row.password_fingerprint = user ? passwordFingerprint(user.password_hash) : null;
    }
    return null;
  },
  // hr_ess_data_requests_open_limit: at most five open requests each. The stand-in runs one
  // statement at a time, as the advisory lock makes Postgres do for one employee.
  hr_ess_data_requests(fake, row) {
    if (row.status !== 'open') return null;
    const open = fake.rows('hr_ess_data_requests').filter((r) => r.employee_id === row.employee_id && r.status === 'open').length;
    return open >= 5
      ? { code: '23514', message: `hr_ess_data_requests_open_limit: ${row.employee_id} already has 5 open requests` }
      : null;
  },
  // hr_ess_attendance_requests_filed / hr_ess_leave_requests_filed: the 'filed' history row, as
  // the SQL triggers write it.
  hr_ess_attendance_requests(fake, row) {
    return filedHistory(fake, 'hr_ess_attendance_request_history', row);
  },
  hr_ess_leave_requests(fake, row) {
    if (row.end_day == null) row.end_day = row.day;
    if (row.portion == null) row.portion = 'full';
    if (row.day_count == null) row.day_count = row.portion === 'full' ? 1 : 0.5;
    if (row.working_days == null) row.working_days = [row.day];
    return filedHistory(fake, 'hr_ess_leave_request_history', row);
  },
  // The ticket ref, from hr_ess_helpdesk_ticket_ref_seq (20261109000001): the column default
  // 'HD-' + four digits. The stand-in has no sequence, so it takes one past the highest ref the
  // table holds.
  hr_ess_helpdesk_tickets(fake, row) {
    if (row.ref != null) return null;
    const top = fake.rows('hr_ess_helpdesk_tickets')
      .map((r) => Number.parseInt(String(r.ref || '').replace(/^HD-/, ''), 10) || 0)
      .reduce((a, b) => Math.max(a, b), 0);
    row.ref = `HD-${String(top + 1).padStart(4, '0')}`;
    return null;
  },
};

/** The 'filed' history row both request-table triggers write. */
function filedHistory(fake, historyTable, row) {
  const employee = fake.rows('hr_employees').find((e) => e.id === row.employee_id);
  fake.rows(historyTable).push({
    id: crypto.randomUUID(),
    request_id: row.id,
    at: row.created_at,
    actor_employee_id: row.employee_id,
    actor_user_id: null,
    actor_name: employee ? employee.full_name : null,
    action: 'filed',
    note: null,
    details: {
      type: row.type, day: row.day, end_day: row.end_day,
      portion: row.portion, day_count: row.day_count,
    },
  });
  return null;
}

/** timestamptz columns of team_app's own tables, answered in PostgREST's spelling. */
const TIMESTAMPS = {
  hr_ess_sessions: new Set(['signed_in_at', 'created_at', 'last_used_at', 'expires_at', 'revoked_at']),
};

/** The primary key of each table, where it is not `id`. */
const KEYS = {
  hr_ess_personal_details: ['employee_id'],
  // One row per person: its primary key is the person (20261110000003).
  hr_ess_bank_details: ['employee_id'],
  // The types' slug is their key (20261110000001).
  hr_ess_document_types: ['slug'],
  // The celebration opt-out's person key already reads through here.
  hr_ess_celebration_optouts: ['employee_id'],
  // WFH's allowance is keyed by the employee (20261113000001).
  hr_ess_wfh_allowances: ['employee_id'],
  // Issue #31's social fields: one row per employee (20261115000001).
  hr_ess_profile_details: ['employee_id'],
  // F-51: one run per job per period is the table's primary key (20261211000000).
  hr_ess_job_runs: ['job', 'period_key'],
  // team_app #92: one run record per push loop (20261231100000).
  hr_ess_worker_runs: ['worker'],
};

/** What the database fills in on insert: the hr_ess_* DEFAULTs in db/migrations. */
const DEFAULTS = {
  hr_ess_audit: (at) => ({ at, details: {} }),
  hr_ess_data_requests: (at) => ({ status: 'open', created_at: at }),
  hr_ess_personal_details: (at) => ({ updated_at: at }),
  hr_ess_mock_location_reports: (at) => ({ reported_at: at }),
  hr_ess_request_limits: (at) => ({ updated_at: at }),
  hr_ess_attendance_requests: (at) => ({ status: 'pending', created_at: at, updated_at: at }),
  // D4: the escalation timestamp (20261111000002).
  hr_ess_approval_escalations: (at) => ({ escalated_at: at }),
  hr_ess_leave_requests: (at) => ({ status: 'pending', created_at: at, updated_at: at }),
  hr_ess_leave_approvers: (at) => ({ updated_at: at }),
  hr_ess_leave_final_approvers: (at) => ({ updated_at: at }),
  // WFH's allowance (20261113000001): enabled unless HR says otherwise.
  hr_ess_wfh_allowances: (at) => ({ is_enabled: true, note: null, created_at: at, updated_at: at }),
  hr_ess_attendance_request_history: (at) => ({ at, details: {} }),
  hr_ess_leave_request_history: (at) => ({ at, details: {} }),
  hr_ess_request_archives: (at) => ({ archived_at: at }),
  hr_ess_push_devices: (at) => ({ platform: 'android', created_at: at, updated_at: at, last_seen_at: at }),
  hr_ess_notifications: (at) => ({ data: {}, push_attempts: 0, priority: 'normal', created_at: at }),
  hr_ess_notification_settings: (at) => ({ disabled_categories: [], updated_at: at }),
  hr_attendance_overrides: (at) => ({ overridden_at: at }),
  // db/migrations/20261108000001_hr_ess_wall_posts.sql and the two after it.
  hr_ess_wall_posts: (at) => ({
    kind: 'post', scope: 'org', attachments: [], mentions: [], reaction_counts: {}, comment_count: 0,
    poll_multiple: false, poll_anonymous: false, created_at: at, updated_at: at,
  }),
  hr_ess_wall_comments: (at) => ({ mentions: [], reaction_counts: {}, reply_count: 0, created_at: at, updated_at: at }),
  hr_ess_wall_poll_options: (at) => ({ created_at: at }),
  hr_ess_wall_poll_votes: (at) => ({ voted_at: at }),
  hr_ess_wall_reactions: (at) => ({ created_at: at }),
  hr_ess_wall_mentions: (at) => ({ created_at: at }),
  hr_ess_wall_wishes: (at) => ({ created_at: at }),
  hr_ess_wall_reports: (at) => ({ status: 'open', created_at: at }),
  hr_ess_celebration_optouts: (at) => ({ hidden: true, updated_at: at }),
  hr_ess_announcements: (at) => ({ attachments: [], audience: { all: true }, publish_at: at, published_at: null,
    needs_ack: false, pinned: false, read_count: 0, ack_count: 0, created_at: at, updated_at: at }),
  hr_ess_announcement_audience: (at) => ({ added_at: at }),
  hr_ess_announcement_reads: (at) => ({ read_at: at }),
  // db/migrations/20261109000001_hr_ess_helpdesk.sql (Phase 2B).
  hr_ess_helpdesk_categories: (at) => ({ is_ticket: true, queue_roles: [], confidential: false, allows_hold: false,
    priority: 'medium', is_active: true, created_at: at, updated_at: at }),
  hr_ess_helpdesk_tickets: (at) => ({ attachments: [], anonymous: false, status: 'open', escalation_level: 0,
    created_at: at, updated_at: at }),
  hr_ess_helpdesk_messages: (at) => ({ kind: 'comment', details: {}, created_at: at }),
  // db/migrations/20261110000001 to 20261110000004 (Phase 2C).
  hr_ess_document_types: (at) => ({ is_mandatory: false, sort: 0, created_at: at }),
  hr_ess_documents: (at) => ({ status: 'pending', created_at: at, updated_at: at }),
  hr_ess_change_requests: (at) => ({ status: 'open', created_at: at, updated_at: at }),
  hr_ess_bank_details: (at) => ({ branch_name: null, upi_id: null, created_at: at, updated_at: at }),
  hr_ess_helpdesk_assignments: (at) => ({ note: null, created_at: at }),
  // G6 (20261112000001) and the Scheduler's register.
  hr_ess_infra_links: (at) => ({ created_at: at }),
  infra_tickets: (at) => ({ status: 'open', escalated: false, created_at: at }),
  // Issue #31 (20261115000001): a past, visible role unless the caller says otherwise.
  hr_ess_work_experience: (at) => ({ is_current: false, is_visible: true, created_at: at, updated_at: at }),
  hr_ess_profile_details: (at) => ({ updated_at: at }),
  // F-51: the row starts running, timed by the database (20261211000000).
  hr_ess_job_runs: (at) => ({ started_at: at, finished_at: null, status: 'running' }),
  // #151 (20261231200000).
  hr_ess_feedback: (at) => ({ created_at: at }),
};

const clone = (value) => (value === undefined ? undefined : JSON.parse(JSON.stringify(value)));

/** Timestamps compare as instants whatever their offset, as Postgres compares timestamptz. */
const TIMESTAMP_RE = /^\d{4}-\d{2}-\d{2}T/;
function compare(a, b) {
  if (typeof a === 'string' && typeof b === 'string' && TIMESTAMP_RE.test(a) && TIMESTAMP_RE.test(b)) {
    return Date.parse(a) - Date.parse(b);
  }
  if (typeof a === 'number' && typeof b === 'number') return a - b;
  const [x, y] = [String(a), String(b)];
  return x < y ? -1 : x > y ? 1 : 0;
}

const TESTS = {
  eq: (v, x) => v === x,
  neq: (v, x) => v !== x,
  is: (v, x) => v === x,
  'not.is': (v, x) => v !== x,
  in: (v, xs) => xs.includes(v),
  gte: (v, x) => v !== null && compare(v, x) >= 0,
  gt: (v, x) => v !== null && compare(v, x) > 0,
  lte: (v, x) => v !== null && compare(v, x) <= 0,
  lt: (v, x) => v !== null && compare(v, x) < 0,
};

const missingTable = (table) => ({ data: null, error: { code: 'PGRST205', message: `Could not find the table 'public.${table}' in the schema cache` } });

/** 2026-10-16T06:30:00.000Z -> 2026-10-16T06:30:00+00:00, as PostgREST writes a timestamptz. */
function postgrestTime(value) {
  if (typeof value !== 'string' || Number.isNaN(Date.parse(value))) return value;
  const iso = new Date(value).toISOString();
  return `${iso.slice(0, 19)}${iso.slice(19, 23) === '.000' ? '' : iso.slice(19, 23)}+00:00`;
}

const missingColumn = (table, column) => ({ data: null, error: { code: '42703', message: `column ${table}.${column} does not exist` } });
const duplicate = (key) => ({ data: null, error: { code: '23505', message: `duplicate key value violates unique constraint "${key}"` } });

const primaryKey = (table) => KEYS[table] || ['id'];

/**
 * The first key `candidate` would break among `rows` (itself excepted), or null: the primary key
 * (KEYS, `id` by default), then the table's UNIQUE keys.
 */
function brokenKey(table, rows, candidate) {
  const keys = [{ name: `${table}_pkey`, columns: primaryKey(table) }, ...(UNIQUE[table] || [])];
  for (const key of keys) {
    if (key.where && !key.where(candidate)) continue;
    const value = key.columns.map((c) => candidate[c] ?? null);
    if (value.some((v) => v === null)) continue;
    const clash = rows.some((row) => row !== candidate
      && (!key.where || key.where(row))
      && key.columns.every((c, i) => (row[c] ?? null) === value[i]));
    if (clash) return key.name;
  }
  return null;
}

class Query {
  constructor(fake, table) {
    this.fake = fake;
    this.table = table;
    this.op = 'select';
    this.columns = null;
    this.returning = null;
    this.values = null;
    this.onConflict = null;
    this.conditions = [];
    this.orders = [];
    this.max = null;
    this.expect = null;
    this.signal = null;
  }

  select(columns) {
    if (typeof columns !== 'string' || columns.includes('*')) {
      throw new Error(`select(${JSON.stringify(columns)}) on ${this.table}: the store must name its columns`);
    }
    const list = columns.split(',').map((c) => c.trim()).filter(Boolean);
    if (this.op === 'select') this.columns = list;
    else this.returning = list;
    return this;
  }

  insert(rows) {
    this.op = 'insert';
    this.values = clone(Array.isArray(rows) ? rows : [rows]);
    return this;
  }

  upsert(rows, { onConflict } = {}) {
    this.op = 'upsert';
    this.values = clone(Array.isArray(rows) ? rows : [rows]);
    this.onConflict = onConflict ? onConflict.split(',').map((c) => c.trim()) : null;
    return this;
  }

  update(patch) {
    this.op = 'update';
    this.values = [clone(patch)];
    return this;
  }

  delete(value) {
    // PostgREST's DELETE, as the Wall uses it: the filters choose the rows, and
    // .select(columns) afterwards answers them.
    if (value !== undefined) throw new Error(`delete(${JSON.stringify(value)}) on ${this.table}: the ESS sends no body`);
    this.op = 'delete';
    return this;
  }

  where(test, column, value) {
    this.conditions.push([test, column, value]);
    return this;
  }

  eq(column, value) { return this.where('eq', column, value); }
  neq(column, value) { return this.where('neq', column, value); }
  is(column, value) { return this.where('is', column, value); }
  in(column, values) { return this.where('in', column, [...values]); }
  gte(column, value) { return this.where('gte', column, value); }
  gt(column, value) { return this.where('gt', column, value); }
  lte(column, value) { return this.where('lte', column, value); }
  lt(column, value) { return this.where('lt', column, value); }

  not(column, operator, value) {
    if (operator !== 'is') throw new Error(`not(${column}, ${operator}): only "is" is supported here`);
    return this.where('not.is', column, value);
  }

  order(column, { ascending = true } = {}) {
    this.orders.push([column, ascending]);
    return this;
  }

  limit(n) {
    this.max = n;
    return this;
  }

  abortSignal(signal) {
    this.signal = signal;
    return this;
  }

  maybeSingle() {
    this.expect = 'maybe';
    return this;
  }

  single() {
    this.expect = 'one';
    return this;
  }

  then(onFulfilled, onRejected) {
    return this.run().then(onFulfilled, onRejected);
  }

  matches(row) {
    return this.conditions.every(([test, column, value]) => TESTS[test](row[column] ?? null, value));
  }

  project(rows, columns) {
    const times = TIMESTAMPS[this.table];
    return rows.map((row) => Object.fromEntries(columns.map((c) => {
      const value = row[c] === undefined ? null : clone(row[c]);
      return [c, times && times.has(c) ? postgrestTime(value) : value];
    })));
  }

  async run() {
    const { fake } = this;
    const record = {
      op: this.op,
      table: this.table,
      columns: this.op === 'select' ? this.columns : (this.returning || []),
      // [column, value] for an equality filter and [column, value, operator] for the others, the
      // shape the older tests read; every condition, with its test first, in `conditions`.
      filters: this.conditions.map(([t, c, v]) => (t === 'eq' ? [c, v] : [c, v, t])),
      conditions: this.conditions,
      values: clone(this.values),
      single: this.expect !== null,
      limit: this.max,
      aborted: false,
    };
    fake.queries.push(record);

    const failure = fake.outage || (fake.failWhen && fake.failWhen(record));
    if (failure === 'throw') throw new TypeError('fetch failed');
    if (failure === 'error') return { data: null, error: { code: '', message: 'TypeError: fetch failed', details: '', hint: '' } };
    if (failure === 'hang') {
      return new Promise((resolve) => {
        if (!this.signal) return;
        const abort = () => {
          record.aborted = true;
          resolve({ data: null, error: { code: '20', message: 'AbortError: This operation was aborted' } });
        };
        // Like fetch: a signal that is already aborted ends the request at once.
        if (this.signal.aborted) abort();
        else this.signal.addEventListener('abort', abort, { once: true });
      });
    }

    const known = fake.schema.get(this.table);
    if (!known) return missingTable(this.table);
    const read = [...(this.columns || []), ...(this.returning || []), ...this.conditions.map(([, c]) => c), ...this.orders.map(([c]) => c)];
    for (const column of read) {
      if (!known.has(column)) return missingColumn(this.table, column);
    }
    for (const value of this.values || []) {
      for (const column of Object.keys(value)) {
        if (!known.has(column)) return { data: null, error: { code: 'PGRST204', message: `Could not find the '${column}' column of '${this.table}' in the schema cache` } };
      }
    }

    const rows = fake.rows(this.table);
    let out;
    if (this.op === 'select') {
      out = rows.filter((row) => this.matches(row));
      for (const [column, ascending] of [...this.orders].reverse()) {
        out = [...out].sort((a, b) => {
          const [x, y] = [a[column] ?? null, b[column] ?? null];
          // PostgREST's defaults: nulls last going up, first going down.
          if (x === null || y === null) return x === y ? 0 : (x === null ? 1 : -1) * (ascending ? 1 : -1);
          return ascending ? compare(x, y) : compare(y, x);
        });
      }
      if (this.max !== null) out = out.slice(0, this.max);
      out = this.project(out, this.columns);
    } else {
      const result = this.write(rows);
      if (result.error) return result;
      out = this.returning ? this.project(result.rows, this.returning) : null;
    }

    if (this.expect && out) {
      if (out.length > 1 || (this.expect === 'one' && out.length === 0)) {
        return { data: null, error: { code: 'PGRST116', message: 'JSON object requested, multiple (or no) rows returned' } };
      }
      return { data: out[0] || null, error: null };
    }
    return { data: out, error: null };
  }

  /** One statement, all or nothing, as Postgres runs it: a broken key leaves the table as it was. */
  write(rows) {
    const { fake, table } = this;
    const key = primaryKey(table);
    const at = fake.now().toISOString();
    const sameKey = (a, b, columns) => columns.every((c) => (a[c] ?? null) === (b[c] ?? null));

    if (this.op === 'delete') {
      const gone = rows.filter((row) => this.matches(row));
      for (const row of gone) rows.splice(rows.indexOf(row), 1);
      return { rows: gone.map((row) => clone(row)) };
    }

    if (this.op === 'update') {
      const changed = rows.filter((row) => this.matches(row));
      const before = changed.map((row) => clone(row));
      for (const row of changed) Object.assign(row, clone(this.values[0]));
      const broken = changed.map((row) => brokenKey(table, rows, row)).find(Boolean);
      if (broken) {
        changed.forEach((row, i) => { Object.keys(row).forEach((k) => delete row[k]); Object.assign(row, before[i]); });
        return duplicate(broken);
      }
      return { rows: changed };
    }

    const written = [];
    const added = [];
    const undo = [];
    /** Undoes the statement's earlier rows and answers `result`, an error as PostgREST gives it. */
    const fail = (result) => {
      for (const row of added) rows.splice(rows.indexOf(row), 1);
      for (const [row, was] of undo) { Object.keys(row).forEach((k) => delete row[k]); Object.assign(row, was); }
      return result;
    };
    for (const value of this.values) {
      const conflictOn = this.op === 'upsert' ? (this.onConflict || key) : null;
      const existing = conflictOn ? rows.find((row) => sameKey(row, value, conflictOn)) : null;
      if (existing) {
        // PostgREST's merge-duplicates: only the columns sent are written.
        undo.push([existing, clone(existing)]);
        Object.assign(existing, clone(value));
        const checked = brokenCheck(table, existing);
        if (checked) return fail({ data: null, error: checked });
        const broken = brokenKey(table, rows, existing);
        if (broken) return fail(duplicate(broken));
        written.push(existing);
        continue;
      }
      const row = {
        ...(key.includes('id') ? { id: crypto.randomUUID() } : {}),
        ...(DEFAULTS[table] ? DEFAULTS[table](at) : {}),
        ...clone(value),
      };
      const refused = TRIGGERS[table] ? TRIGGERS[table](fake, row) : null;
      if (refused) return fail({ data: null, error: refused });
      const checked = brokenCheck(table, row);
      if (checked) return fail({ data: null, error: checked });
      const broken = brokenKey(table, [...rows, row], row);
      if (broken) return fail(duplicate(broken));
      rows.push(row);
      added.push(row);
      written.push(row);
    }
    return { rows: written };
  }
}

/**
 * The functions db/migrations/20261101000000_hr_ess_sessions.sql creates, doing what their SQL
 * does (tests/migration.test.js runs the SQL itself on a real Postgres). Each answers as PostgREST
 * would: a RETURNS TABLE function a list of rows, a RETURNS integer one a number.
 */
/** The IST calendar day of an instant, as time.js works it out. */
const istDayOf = (instant) => new Date(Date.parse(instant) + 330 * 60000).toISOString().slice(0, 10);

/** The instant of an IST wall-clock time on a day, as the functions' (day + time) AT TIME ZONE does. */
const istTimeOn = (day, hhmm) => new Date(`${day}T${hhmm}:00+05:30`).toISOString();

const monthStartOf = (day) => `${day.slice(0, 7)}-01`;

const monthBefore = (day) => {
  const [y, m] = day.slice(0, 7).split('-').map(Number);
  return new Date(Date.UTC(y, m - 2, 1)).toISOString().slice(0, 10);
};

/** hr_ess_leave_working_days: week offs, holidays and days already marked off are skipped. */
function leaveWorkingDays(fake, employeeId, from, to) {
  const employee = fake.rows('hr_employees').find((e) => e.id === employeeId);
  if (!employee) return [];
  const weekOff = Array.isArray(employee.week_off_days) ? employee.week_off_days : [0];
  const holidays = fake.rows('hr_holidays') || [];
  const attendance = fake.rows('hr_staff_attendance');
  const out = [];
  for (let t = Date.parse(`${from}T00:00:00Z`); t <= Date.parse(`${to}T00:00:00Z`); t += 86400000) {
    const day = new Date(t).toISOString().slice(0, 10);
    if (weekOff.includes(new Date(t).getUTCDay())) continue;
    if (holidays.some((h) => h.day === day && (h.branch_id == null || h.branch_id === employee.branch_id))) continue;
    if (attendance.some((a) => a.employee_id === employeeId && a.day === day
      && ['week_off', 'holiday'].includes(a.status))) continue;
    out.push(day);
  }
  return out;
}

/**
 * hr_cl_cover_rows (the Scheduler's 20261231000190): the month's CL covers, each with `counted` --
 * applied, the day still cut by the same amount (hr_cl_cut_day: a half day ½, an absent day 1, with
 * no leave on it) and no pending or approved leave request on the day (hr_cl_day_requested).
 */
function clCoverRows(fake, month, employeeIds = null) {
  const attendance = fake.rows('hr_staff_attendance');
  const requests = fake.rows('hr_ess_leave_requests');
  const cutOf = (employeeId, day) => {
    const a = attendance.find((x) => x.employee_id === employeeId && x.day === day
      && x.leave_type == null && ['half_day', 'absent'].includes(x.status));
    if (!a) return null;
    if (a.status === 'absent') return { units: 1, kind: 'absent' };
    return { units: 0.5, kind: a.late_half_day === true ? 'late_half_day' : 'short_hours' };
  };
  const requested = (employeeId, day) => requests.some((r) => r.employee_id === employeeId
    && ['pending', 'approved'].includes(r.status) && r.day <= day && day <= (r.end_day || r.day));
  return fake.rows('hr_cl_adjustments')
    .filter((c) => String(c.month).slice(0, 7) === month && (!employeeIds || employeeIds.includes(c.employee_id)))
    .map((c) => {
      const cut = cutOf(c.employee_id, c.day);
      const isRequested = requested(c.employee_id, c.day);
      return {
        ...c,
        cut_units: cut ? cut.units : null,
        cut_kind: cut ? cut.kind : null,
        requested: isRequested,
        counted: c.state === 'applied' && cut != null && cut.units === Number(c.units) && !isRequested,
      };
    })
    .sort((a, b) => (a.employee_id === b.employee_id ? a.day.localeCompare(b.day) : a.employee_id.localeCompare(b.employee_id)));
}

/** The CL the month's standing covers use (hr_cl_covers_counted); none before 20261231000190. */
const clCovered = (fake, employeeId, month) => (fake.schema.has('hr_cl_adjustments')
  ? clCoverRows(fake, month, [employeeId]).filter((c) => c.counted).reduce((sum, c) => sum + Number(c.units), 0)
  : 0);

/** One history row, as the functions and the triggers write them. */
function pushHistory(fake, table, { requestId, at, action, note = null, details = {}, employeeId = null, userId = null, name = null }) {
  fake.rows(table).push({
    id: crypto.randomUUID(), request_id: requestId, at, actor_employee_id: employeeId, actor_user_id: userId,
    actor_name: name, action, note, details,
  });
}

/**
 * hr_attendance_apply_override, as this stand-in sees it: the same upsert and log the Scheduler's
 * own function writes (db/test/scheduler-snapshot.sql copies it, and tests/migration.test.js runs
 * the SQL). Answers { row, before } or { error } for the one refusal the Scheduler's index holds:
 * a second CL in a month (uq_hr_staff_attendance_one_cl_a_month).
 */
function fakeApplyOverride(fake, a) {
  const rows = fake.rows('hr_staff_attendance');
  const existing = rows.find((r) => r.employee_id === a.employee_id && r.day === a.day);
  const before = existing ? clone(existing) : null;
  if (a.leave_type === 'cl' && ['leave', 'half_day'].includes(a.status)) {
    const unit = a.status === 'leave' ? 1 : 0.5;
    const limitRow = fake.rows('hr_ess_request_limits').find((r) => r.type === 'leave_cl');
    const limit = limitRow ? limitRow.limit_count : 1;
    const used = rows.filter((r) => r !== existing && r.employee_id === a.employee_id
      && (r.day || '').slice(0, 7) === a.day.slice(0, 7) && r.leave_type === 'cl'
      && ['leave', 'half_day'].includes(r.status))
      .reduce((sum, r) => sum + (r.status === 'leave' ? 1 : 0.5), 0);
    if (limit != null && used + unit > limit) {
      return { error: { code: '23505', message: 'hr_staff_attendance_one_cl_a_month: this month\'s CL allowance is used' } };
    }
  }
  const at = fake.now().toISOString();
  const row = existing || {
    id: crypto.randomUUID(), employee_id: a.employee_id, day: a.day, branch_id: null,
    late_half_day: false, late_excused: false,
  };
  Object.assign(row, {
    branch_id: existing ? existing.branch_id : (a.branch_id ?? null),
    status: a.status, leave_type: a.leave_type ?? null, note: a.reason ?? null, source: 'override',
    first_in: a.first_in ?? null, last_out: a.last_out ?? null, worked_minutes: a.worked_minutes ?? null,
    marked_by: a.by ?? null, marked_by_name: a.by_name ?? null, marked_at: at, updated_at: at,
  });
  if (!existing) rows.push(row);
  fake.rows('hr_attendance_overrides').push({
    id: crypto.randomUUID(), employee_id: a.employee_id, day: a.day, before, after: clone(row),
    reason: a.reason ?? null, overridden_by: a.by ?? null, overridden_by_name: a.by_name ?? null, overridden_at: at,
  });
  return { row, before };
}

/**
 * The reach-back window and the cut-off both decide functions re-check: null when the decision
 * may go on, the outcome to answer otherwise. The 5th itself is open (the default while
 * decision 6 is open; src/policy/requests.js). The future-day rule is the approve path's own:
 * a rejection never writes anything.
 */
function windowOutcome(day, today) {
  const boundary = monthStartOf(today);
  if (day < boundary) {
    if (day < monthBefore(today)) return 'too_old';
    if (Number(today.slice(8, 10)) > 5) return 'cutoff';
  }
  return null;
}

const FUNCTIONS = {
  /*
   * The Scheduler's fee-hold function (#178), read by class marking. Fixtures: fee_hold_modes [{ batch_id, mode }]
   * and fee_hold_students [{ student_id }]. No fixture: mode off, nobody held. Calls are kept in fee_hold_calls, so
   * a test can tell a counted read (the save) from an uncounted one (the roster flag).
   */
  /*
   * The Scheduler's Team-app security functions (#175), read at sign-in. Fixtures: team_security_on
   * [{ employee_id }] (the switch is open for them) and team_device_answers [{ employee_id, install_id, status }]
   * (no row: 'first'). Calls to team_device_check are kept in team_device_checks.
   */
  team_security_on: {
    table: 'hr_ess_sessions',
    run(fake, { p_employee }) {
      return { data: (fake.tables.team_security_on || []).some((r) => r.employee_id === p_employee), error: null };
    },
  },
  team_device_check: {
    table: 'hr_ess_sessions',
    run(fake, { p_employee, p_install, p_user_agent }) {
      (fake.tables.team_device_checks = fake.tables.team_device_checks || []).push({ employee_id: p_employee, install_id: p_install, label: p_user_agent ?? null });
      const hit = (fake.tables.team_device_answers || []).find((r) => r.employee_id === p_employee && r.install_id === p_install);
      return { data: hit ? hit.status : 'first', error: null };
    },
  },
  lms_fee_hold_attendance: {
    table: 'student_attendance',
    run(fake, { p_student_ids, p_batch, p_count }) {
      (fake.tables.fee_hold_calls = fake.tables.fee_hold_calls || []).push({ batch_id: p_batch, count: p_count === true });
      const mode = ((fake.tables.fee_hold_modes || []).find((m) => m.batch_id === p_batch) || {}).mode || 'off';
      const heldSet = new Set((fake.tables.fee_hold_students || []).map((h) => h.student_id));
      return { data: { mode, held: mode === 'off' ? [] : (p_student_ids || []).filter((id) => heldSet.has(id)) }, error: null };
    },
  },
  hr_ess_session_rotate: {
    table: 'hr_ess_sessions',
    run(fake, { p_session_id, p_new_id, p_refresh_hash, p_now, p_expires_at }) {
      const rows = fake.rows('hr_ess_sessions');
      const old = rows.find((r) => r.id === p_session_id);
      if (!old || old.revoked_at != null || !(Date.parse(old.expires_at) > Date.parse(p_now))) return { data: [], error: null };
      const next = {
        id: p_new_id, family_id: old.family_id, employee_id: old.employee_id, login_kind: old.login_kind, user_id: old.user_id,
        location_name: old.location_name, method: old.method, signed_in_at: old.signed_in_at, install_id: old.install_id,
        device_label: old.device_label, refresh_hash: p_refresh_hash, password_fingerprint: old.password_fingerprint ?? null,
        created_at: p_now, last_used_at: p_now, expires_at: p_expires_at, replaced_by: null, revoked_at: null, revoked_reason: null,
      };
      // One transaction: a clash leaves the old row as it was.
      const retired = { ...old, revoked_at: p_now, revoked_reason: 'rotated', replaced_by: p_new_id, last_used_at: p_now };
      const key = brokenKey('hr_ess_sessions', [...rows.filter((r) => r !== old), retired, next], next);
      if (key) return duplicate(key);
      Object.assign(old, retired);
      rows.push(next);
      return {
        data: [{ new_session_id: next.id, session_family_id: next.family_id, new_expires_at: postgrestTime(next.expires_at) }],
        error: null,
      };
    },
  },
  hr_ess_session_password_current: {
    table: 'hr_ess_sessions',
    run(fake, { p_session_id }) {
      const session = fake.rows('hr_ess_sessions').find((r) => r.id === p_session_id && r.login_kind === 'portal');
      const user = session ? fake.rows('users').find((u) => u.id === session.user_id) : null;
      if (!session || !user) return { data: null, error: null };
      return { data: (session.password_fingerprint ?? null) === passwordFingerprint(user.password_hash), error: null };
    },
  },
  hr_ess_session_revoke: {
    table: 'hr_ess_sessions',
    run(fake, { p_family_id, p_reason, p_now, p_employee_id }) {
      // 'superseded' arrives with 20261231000017; a test of the database before it fails the call itself.
      if (!['signed_out', 'reuse', 'password_changed', 'login_off', 'left', 'unlinked', 'expired', 'superseded'].includes(p_reason)) {
        return { data: null, error: { code: 'P0001', message: `hr_ess_session_revoke: ${p_reason} is not a reason to end a sign-in` } };
      }
      let n = 0;
      for (const row of fake.rows('hr_ess_sessions')) {
        if (row.family_id !== p_family_id || row.revoked_at != null) continue;
        if (p_employee_id != null && row.employee_id !== p_employee_id) continue;
        Object.assign(row, { revoked_at: p_now, revoked_reason: p_reason });
        n += 1;
      }
      return { data: n, error: null };
    },
  },

  /* ── the request functions (db/migrations/20261106000004_hr_ess_request_functions.sql) ── */

  hr_ess_leave_working_days: {
    table: 'hr_ess_leave_requests',
    run(fake, { p_employee_id, p_from, p_to }) {
      return { data: leaveWorkingDays(fake, p_employee_id, p_from, p_to), error: null };
    },
  },

  hr_ess_leave_cl_units: {
    table: 'hr_ess_leave_requests',
    run(fake, { p_employee_id, p_month }) {
      const month = String(p_month).slice(0, 7);
      const units = fake.rows('hr_staff_attendance')
        .filter((d) => d.employee_id === p_employee_id && d.leave_type === 'cl'
          && ['leave', 'half_day'].includes(d.status) && String(d.day).slice(0, 7) === month)
        .reduce((sum, d) => sum + (d.status === 'leave' ? 1 : 0.5), 0);
      // The Scheduler's 20261231000190 restates it: the covers that stand are CL used too.
      return { data: units + clCovered(fake, p_employee_id, month), error: null };
    },
  },

  /*
   * The Scheduler's CL covers (20261231000190, HRMS plan Upgrade 1), read by the balances. Fixture:
   * hr_cl_adjustments rows; `counted` is worked out from the register and the leave requests, as the
   * function does. dropTable('hr_cl_adjustments') is the database before that migration.
   */
  hr_cl_cover_rows: {
    table: 'hr_cl_adjustments',
    run(fake, { p_month, p_employee_ids }) {
      return { data: clCoverRows(fake, String(p_month).slice(0, 7), p_employee_ids || null), error: null };
    },
  },

  hr_ess_leave_cl_limit: {
    table: 'hr_ess_leave_requests',
    run(fake) {
      const row = fake.rows('hr_ess_request_limits').find((r) => r.type === 'leave_cl');
      return { data: row ? row.limit_count : 1, error: null };
    },
  },

  hr_ess_withdraw_attendance_request: {
    table: 'hr_ess_attendance_requests',
    run(fake, { p_request_id, p_employee_id, p_now }) {
      const r = fake.rows('hr_ess_attendance_requests').find((x) => x.id === p_request_id);
      if (!r || r.employee_id !== p_employee_id) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'pending') return { data: { outcome: 'not_pending', request: clone(r) }, error: null };
      Object.assign(r, { status: 'withdrawn', updated_at: p_now });
      const employee = fake.rows('hr_employees').find((e) => e.id === r.employee_id);
      pushHistory(fake, 'hr_ess_attendance_request_history', {
        requestId: r.id, at: p_now, action: 'withdrawn', employeeId: r.employee_id,
        name: employee ? employee.full_name : null, details: { type: r.type, day: r.day },
      });
      return { data: { outcome: 'withdrawn', request: clone(r) }, error: null };
    },
  },

  hr_ess_withdraw_leave_request: {
    table: 'hr_ess_leave_requests',
    run(fake, { p_request_id, p_employee_id, p_now }) {
      const r = fake.rows('hr_ess_leave_requests').find((x) => x.id === p_request_id);
      if (!r || r.employee_id !== p_employee_id) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'pending') return { data: { outcome: 'not_pending', request: clone(r) }, error: null };
      Object.assign(r, { status: 'withdrawn', updated_at: p_now });
      const employee = fake.rows('hr_employees').find((e) => e.id === r.employee_id);
      pushHistory(fake, 'hr_ess_leave_request_history', {
        requestId: r.id, at: p_now, action: 'withdrawn', employeeId: r.employee_id,
        name: employee ? employee.full_name : null, details: { type: r.type, day: r.day },
      });
      return { data: { outcome: 'withdrawn', request: clone(r) }, error: null };
    },
  },

  hr_ess_decide_attendance_request: {
    table: 'hr_ess_attendance_requests',
    run(fake, args) {
      const { p_request_id, p_decider_employee_id, p_decider_user_id, p_decider_name, p_approve, p_note, p_now, p_half_day_minutes } = args;
      const rows = fake.rows('hr_ess_attendance_requests');
      const r = rows.find((x) => x.id === p_request_id);
      if (!r) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'pending') return { data: { outcome: 'not_pending', request: clone(r) }, error: null };
      const today = istDayOf(p_now);
      const blocked = windowOutcome(r.day, today);
      if (blocked) return { data: { outcome: blocked }, error: null };
      const note = (p_note || '').trim();
      if (!p_approve) {
        if (note.length < 3) return { data: { outcome: 'note_required' }, error: null };
        Object.assign(r, {
          status: 'rejected', decided_by_employee_id: p_decider_employee_id ?? null,
          decided_by_user_id: p_decider_user_id ?? null, decided_by_name: p_decider_name,
          decided_at: p_now, decision_note: note, updated_at: p_now,
        });
        pushHistory(fake, 'hr_ess_attendance_request_history', {
          requestId: r.id, at: p_now, action: 'rejected', note, employeeId: p_decider_employee_id ?? null,
          userId: p_decider_user_id ?? null, name: p_decider_name, details: { type: r.type, day: r.day },
        });
        return { data: { outcome: 'rejected', request: clone(r) }, error: null };
      }
      // Only an approval carries the future-day rule: a rejection writes nothing.
      if (r.type !== 'on_duty' && r.day > today) return { data: { outcome: 'future' }, error: null };

      const days = fake.rows('hr_staff_attendance');
      let written = false;
      // A short leave is decided exactly as an excuse-late is (20261111000001, C3).
      if (r.type === 'excuse_late' || r.type === 'short_leave') {
        const dayRow = days.find((a) => a.employee_id === r.employee_id && a.day === r.day);
        if (!dayRow || (dayRow.late_minutes == null && !dayRow.late_excused)) {
          return { data: { outcome: 'not_late' }, error: null };
        }
        r.day_before = clone(dayRow);
        Object.assign(dayRow, {
          late_excused: true, late_excused_by_name: p_decider_name,
          late_excused_reason: note || r.reason, late_excused_at: p_now, updated_at: p_now,
        });
        written = true;
      } else if (r.type === 'fix_a_day') {
        const dayRow = days.find((a) => a.employee_id === r.employee_id && a.day === r.day);
        if (dayRow && ['leave', 'week_off', 'holiday'].includes(dayRow.status)) {
          return { data: { outcome: 'day_off' }, error: null };
        }
        const inTs = r.fix_in ? istTimeOn(r.day, r.fix_in) : (dayRow ? dayRow.first_in : null);
        const outTs = r.fix_out ? istTimeOn(r.day, r.fix_out) : (dayRow ? dayRow.last_out : null);
        if (!inTs || !outTs || Date.parse(outTs) <= Date.parse(inTs)) {
          return { data: { outcome: 'times_incomplete' }, error: null };
        }
        const worked = Math.floor((Date.parse(outTs) - Date.parse(inTs)) / 60000);
        const status = worked >= p_half_day_minutes ? 'present' : 'half_day';
        const applied = fakeApplyOverride(fake, {
          employee_id: r.employee_id, day: r.day, branch_id: dayRow ? dayRow.branch_id : null,
          status, leave_type: null, first_in: inTs, last_out: outTs, worked_minutes: worked,
          reason: `Fix a day: ${r.reason}`, by: p_decider_user_id ?? null, by_name: p_decider_name,
        });
        if (applied.error) return { data: null, error: applied.error };
        r.day_before = applied.before;
        written = true;
      } else if (r.day <= today) { // on_duty, on the day or later: write it now
        const dayRow = days.find((a) => a.employee_id === r.employee_id && a.day === r.day);
        const employee = fake.rows('hr_employees').find((e) => e.id === r.employee_id);
        const applied = fakeApplyOverride(fake, {
          employee_id: r.employee_id, day: r.day,
          branch_id: dayRow ? dayRow.branch_id : (employee ? employee.branch_id ?? null : null),
          status: 'present', leave_type: null,
          // The times the day already records are kept, as the controller's own merge does.
          first_in: dayRow ? dayRow.first_in ?? null : null,
          last_out: dayRow ? dayRow.last_out ?? null : null,
          worked_minutes: dayRow ? dayRow.worked_minutes ?? null : null,
          reason: `On duty: ${r.place}`, by: p_decider_user_id ?? null, by_name: p_decider_name,
        });
        if (applied.error) return { data: null, error: applied.error };
        r.day_before = applied.before;
        written = true;
      }
      if (written) r.day_written_at = p_now;

      Object.assign(r, {
        status: 'approved', decided_by_employee_id: p_decider_employee_id ?? null,
        decided_by_user_id: p_decider_user_id ?? null, decided_by_name: p_decider_name,
        decided_at: p_now, decision_note: note || null, updated_at: p_now,
      });
      pushHistory(fake, 'hr_ess_attendance_request_history', {
        requestId: r.id, at: p_now, action: 'approved', note: note || null, employeeId: p_decider_employee_id ?? null,
        userId: p_decider_user_id ?? null, name: p_decider_name,
        details: { type: r.type, day: r.day, day_written: written },
      });
      return { data: { outcome: 'approved', request: clone(r), day_written: written }, error: null };
    },
  },

  hr_ess_leave_admin_decide: {
    table: 'hr_ess_leave_requests',
    run(fake, args) {
      const {
        p_request_id, p_decider_employee_id, p_decider_user_id, p_decider_name, p_approve, p_note,
        p_substitute_faculty_id, p_substitute_faculty_name, p_class_timing, p_now,
      } = args;
      const r = fake.rows('hr_ess_leave_requests').find((x) => x.id === p_request_id);
      if (!r) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'pending' || r.stage !== 'manager') {
        return { data: { outcome: 'not_pending' }, error: null };
      }
      const requester = fake.rows('hr_employees').find((e) => e.id === r.employee_id);
      const branch = requester ? requester.branch_id : null;
      let allowed = false;
      if (r.admin_manager_employee_id) {
        allowed = r.admin_manager_employee_id === p_decider_employee_id;
      } else {
        const decider = fake.rows('hr_employees').find((e) => e.id === p_decider_employee_id && !e.is_archived);
        const account = decider && fake.rows('users').find((u) => u.id === decider.user_id);
        const hasAdmin = fake.rows('hr_employees').some((e) => {
          if (e.branch_id !== branch || e.is_archived || e.id === r.employee_id) return false;
          const u = fake.rows('users').find((x) => x.id === e.user_id);
          return u && u.role === 'admin_manager';
        });
        if (account && account.role === 'admin_manager' && decider.branch_id === branch) allowed = true;
        if (account && account.role === 'hr' && !hasAdmin) allowed = true;
      }
      if (!allowed) return { data: { outcome: 'not_authorized' }, error: null };

      const note = (p_note || '').trim();
      if (!p_approve) {
        if (note.length < 3) return { data: { outcome: 'note_required' }, error: null };
        Object.assign(r, {
          status: 'rejected', decided_by_employee_id: p_decider_employee_id,
          decided_by_user_id: p_decider_user_id ?? null, decided_by_name: p_decider_name,
          decided_at: p_now, decision_note: note,
          manager_approved_by_employee_id: p_decider_employee_id,
          manager_approved_by_name: p_decider_name, manager_remark: note,
          manager_approved_at: p_now, updated_at: p_now,
        });
        pushHistory(fake, 'hr_ess_leave_request_history', {
          requestId: r.id, at: p_now, action: 'rejected', note,
          employeeId: p_decider_employee_id, userId: p_decider_user_id ?? null, name: p_decider_name,
          details: { type: r.type, day: r.day, stage: 'admin_manager' },
        });
        return { data: { outcome: 'rejected', request: clone(r) }, error: null };
      }

      const timing = (p_class_timing || '').trim();
      if (r.is_teaching && (!p_substitute_faculty_id || !timing)) {
        return { data: { outcome: 'coverage_required' }, error: null };
      }

      Object.assign(r, {
        stage: 'final',
        manager_approved_by_employee_id: p_decider_employee_id,
        manager_approved_by_name: p_decider_name,
        manager_remark: note || null,
        manager_approved_at: p_now,
        substitute_faculty_id: p_substitute_faculty_id ?? null,
        substitute_faculty_name: (p_substitute_faculty_name || '').trim() || null,
        class_timing: timing || null,
        updated_at: p_now,
      });
      pushHistory(fake, 'hr_ess_leave_request_history', {
        requestId: r.id, at: p_now, action: 'manager_approved', note: note || null,
        employeeId: p_decider_employee_id, userId: p_decider_user_id ?? null, name: p_decider_name,
        details: {
          type: r.type, day: r.day, end_day: r.end_day, portion: r.portion, day_count: r.day_count,
          stage: 'final', substitute_faculty_id: r.substitute_faculty_id,
          substitute_faculty_name: r.substitute_faculty_name, class_timing: r.class_timing,
        },
      });
      return { data: { outcome: 'advanced', request: clone(r), stage: 'final' }, error: null };
    },
  },

  hr_ess_decide_leave_request: {
    table: 'hr_ess_leave_requests',
    run(fake, args) {
      const { p_request_id, p_decider_employee_id, p_decider_user_id, p_decider_name, p_approve, p_note, p_now } = args;
      const r = fake.rows('hr_ess_leave_requests').find((x) => x.id === p_request_id);
      if (!r) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'pending') return { data: { outcome: 'not_pending', request: clone(r) }, error: null };
      const today = istDayOf(p_now);
      const blocked = windowOutcome(r.day, today);
      if (blocked) return { data: { outcome: blocked }, error: null };
      const note = (p_note || '').trim();
      if (!p_approve) {
        if (note.length < 3) return { data: { outcome: 'note_required' }, error: null };
        Object.assign(r, {
          status: 'rejected', decided_by_employee_id: p_decider_employee_id ?? null,
          decided_by_user_id: p_decider_user_id ?? null, decided_by_name: p_decider_name,
          decided_at: p_now, decision_note: note, updated_at: p_now,
        });
        pushHistory(fake, 'hr_ess_leave_request_history', {
          requestId: r.id, at: p_now, action: 'rejected', note, employeeId: p_decider_employee_id ?? null,
          userId: p_decider_user_id ?? null, name: p_decider_name, details: { type: r.type, day: r.day },
        });
        return { data: { outcome: 'rejected', request: clone(r) }, error: null };
      }
      // WFH: the allowance is the limit, re-read at decision time (KP, 22 Oct). Missing or
      // disabled refuses; the month's OTHER approved WFH days count against the limit.
      if (r.type === 'wfh') {
        const allowance = fake.rows('hr_ess_wfh_allowances').find((a) => a.employee_id === r.employee_id);
        if (!allowance || allowance.is_enabled !== true) return { data: { outcome: 'wfh_not_allowed' }, error: null };
        const taken = fake.rows('hr_ess_leave_requests').filter((x) => x.id !== r.id && x.employee_id === r.employee_id
          && x.type === 'wfh' && x.status === 'approved' && (x.day || '').slice(0, 7) === r.day.slice(0, 7)).length;
        if (taken >= allowance.monthly_limit_days) return { data: { outcome: 'wfh_limit' }, error: null };
      }

      const isWfh = r.type === 'wfh';
      const from = r.day;
      const to = r.end_day && r.end_day >= r.day ? r.end_day : r.day;
      const daysToWrite = isWfh ? [from] : leaveWorkingDays(fake, r.employee_id, from, to);
      if (!daysToWrite.length) return { data: { outcome: 'no_working_days' }, error: null };
      const portion = r.portion || 'full';
      if (portion !== 'full' && daysToWrite.length !== 1) {
        return { data: { outcome: 'invalid_range' }, error: null };
      }
      const units = isWfh ? 1 : (portion === 'full' ? daysToWrite.length : 0.5);

      if (r.type === 'cl') {
        const month = from.slice(0, 7);
        const written = fake.rows('hr_staff_attendance')
          .filter((d) => d.employee_id === r.employee_id && d.leave_type === 'cl'
            && ['leave', 'half_day'].includes(d.status)
            && (d.day || '').slice(0, 7) === month && !daysToWrite.includes(d.day))
          .reduce((sum, d) => sum + (d.status === 'leave' ? 1 : 0.5), 0);
        // After 20261231000190 the month's standing CL covers count too (hr_ess_leave_cl_units).
        // A cover on this request's own days does not: the request is on them.
        const covered = clCovered(fake, r.employee_id, month);
        const limitRow = fake.rows('hr_ess_request_limits').find((x) => x.type === 'leave_cl');
        const limit = limitRow ? limitRow.limit_count : 1;
        if (limit != null && written + covered + units > limit) {
          return { data: { outcome: 'cl_limit' }, error: null };
        }
      }

      const daysBefore = {};
      const employee = fake.rows('hr_employees').find((e) => e.id === r.employee_id);
      for (const day of daysToWrite) {
        const dayRow = fake.rows('hr_staff_attendance').find((a) => a.employee_id === r.employee_id && a.day === day);
        const status = isWfh ? 'present' : (portion === 'full' ? 'leave' : 'half_day');
        const noteText = isWfh
          ? `Work from home: ${r.reason}`
          : portion === 'full' ? r.reason
            : `${r.reason} (${portion === 'first_half' ? 'first half' : 'second half'})`;
        const applied = fakeApplyOverride(fake, {
          employee_id: r.employee_id, day,
          branch_id: dayRow ? dayRow.branch_id : (employee ? employee.branch_id ?? null : null),
          status, leave_type: isWfh ? null : r.type,
          // Whatever times the day records are kept, as the controller's own merge does.
          first_in: dayRow ? dayRow.first_in ?? null : null,
          last_out: dayRow ? dayRow.last_out ?? null : null,
          worked_minutes: dayRow ? dayRow.worked_minutes ?? null : null,
          reason: noteText, by: p_decider_user_id ?? null, by_name: p_decider_name,
        });
        if (applied.error) return { data: null, error: applied.error };
        daysBefore[day] = applied.before;
      }
      r.day_before = daysBefore[daysToWrite[0]] ?? null;
      r.days_before = daysBefore;
      r.working_days = daysToWrite;
      r.day_count = units;
      r.day_written_at = p_now;
      Object.assign(r, {
        status: 'approved', decided_by_employee_id: p_decider_employee_id ?? null,
        decided_by_user_id: p_decider_user_id ?? null, decided_by_name: p_decider_name,
        decided_at: p_now, decision_note: note || null, updated_at: p_now,
      });
      pushHistory(fake, 'hr_ess_leave_request_history', {
        requestId: r.id, at: p_now, action: 'approved', note: note || null, employeeId: p_decider_employee_id ?? null,
        userId: p_decider_user_id ?? null, name: p_decider_name,
        details: { type: r.type, day: r.day, end_day: r.end_day, portion: r.portion, day_count: units, days_written: daysToWrite },
      });
      return { data: { outcome: 'approved', request: clone(r), day_written: true, days_written: daysToWrite }, error: null };
    },
  },

  hr_ess_cancel_attendance_request: {
    table: 'hr_ess_attendance_requests',
    run(fake, { p_request_id, p_by_employee_id, p_by_user_id, p_by_name, p_reason, p_now }) {
      const r = fake.rows('hr_ess_attendance_requests').find((x) => x.id === p_request_id);
      if (!r) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'approved') return { data: { outcome: 'not_approved', request: clone(r) }, error: null };
      const days = fake.rows('hr_staff_attendance');
      const dayRow = days.find((a) => a.employee_id === r.employee_id && a.day === r.day);
      // A short leave is cancelled exactly as an excuse-late is (20261111000001, C3).
      if (r.type === 'excuse_late' || r.type === 'short_leave') {
        if (dayRow && r.day_before) {
          Object.assign(dayRow, {
            late_excused: r.day_before.late_excused ?? false,
            late_excused_by_name: r.day_before.late_excused_by_name ?? null,
            late_excused_reason: r.day_before.late_excused_reason ?? null,
            late_excused_at: r.day_before.late_excused_at ?? null,
            updated_at: p_now,
          });
        }
      } else if (dayRow) {
        if (!r.day_before) {
          days.splice(days.indexOf(dayRow), 1);
        } else {
          const b = r.day_before;
          Object.assign(dayRow, {
            status: b.status, leave_type: b.leave_type ?? null, note: b.note ?? null, source: b.source ?? null,
            first_in: b.first_in ?? null, last_out: b.last_out ?? null, worked_minutes: b.worked_minutes ?? null,
            marked_by: b.marked_by ?? null, marked_by_name: b.marked_by_name ?? null, marked_at: b.marked_at ?? null,
            updated_at: p_now,
          });
        }
      }
      Object.assign(r, {
        status: 'cancelled', cancelled_by_user_id: p_by_user_id ?? null, cancelled_by_name: p_by_name,
        cancelled_at: p_now, cancel_reason: (p_reason || '').trim(), updated_at: p_now,
      });
      pushHistory(fake, 'hr_ess_attendance_request_history', {
        requestId: r.id, at: p_now, action: 'cancelled', note: (p_reason || '').trim(),
        employeeId: p_by_employee_id ?? null, userId: p_by_user_id ?? null, name: p_by_name,
        details: { type: r.type, day: r.day, day_restored: true },
      });
      return { data: { outcome: 'cancelled', request: clone(r), day_restored: true }, error: null };
    },
  },

  hr_ess_cancel_leave_request: {
    table: 'hr_ess_leave_requests',
    run(fake, { p_request_id, p_by_employee_id, p_by_user_id, p_by_name, p_reason, p_now }) {
      const r = fake.rows('hr_ess_leave_requests').find((x) => x.id === p_request_id);
      if (!r) return { data: { outcome: 'not_found' }, error: null };
      if (r.status !== 'approved') return { data: { outcome: 'not_approved', request: clone(r) }, error: null };
      const days = fake.rows('hr_staff_attendance');
      const restore = (day, before) => {
        const dayRow = days.find((a) => a.employee_id === r.employee_id && a.day === day);
        if (!dayRow) return;
        if (!before) {
          if (dayRow.first_in == null && dayRow.last_out == null) {
            days.splice(days.indexOf(dayRow), 1);
          } else {
            Object.assign(dayRow, {
              status: (dayRow.worked_minutes ?? 0) >= 240 ? 'present' : 'half_day',
              leave_type: null, note: null, source: 'self_punch', updated_at: p_now,
            });
          }
        } else {
          Object.assign(dayRow, {
            status: before.status, leave_type: before.leave_type ?? null, note: before.note ?? null, source: before.source ?? null,
            first_in: before.first_in ?? null, last_out: before.last_out ?? null, worked_minutes: before.worked_minutes ?? null,
            marked_by: before.marked_by ?? null, marked_by_name: before.marked_by_name ?? null, marked_at: before.marked_at ?? null,
            updated_at: p_now,
          });
        }
      };
      if (r.days_before && Object.keys(r.days_before).length) {
        for (const [day, before] of Object.entries(r.days_before)) restore(day, before);
      } else {
        restore(r.day, r.day_before ?? null);
      }
      Object.assign(r, {
        status: 'cancelled', cancelled_by_user_id: p_by_user_id ?? null, cancelled_by_name: p_by_name,
        cancelled_at: p_now, cancel_reason: (p_reason || '').trim(), updated_at: p_now,
      });
      pushHistory(fake, 'hr_ess_leave_request_history', {
        requestId: r.id, at: p_now, action: 'cancelled', note: (p_reason || '').trim(),
        employeeId: p_by_employee_id ?? null, userId: p_by_user_id ?? null, name: p_by_name,
        details: { type: r.type, day: r.day, end_day: r.end_day, portion: r.portion, day_count: r.day_count, day_restored: true },
      });
      return { data: { outcome: 'cancelled', request: clone(r), day_restored: true }, error: null };
    },
  },

  hr_ess_on_duty_apply: {
    table: 'hr_ess_attendance_requests',
    run(fake, { p_day, p_now }) {
      const days = fake.rows('hr_staff_attendance');
      const due = fake.rows('hr_ess_attendance_requests').filter((x) => x.type === 'on_duty' && x.status === 'approved'
        && x.day === p_day && !days.some((a) => a.employee_id === x.employee_id && a.day === x.day));
      let applied = 0;
      const failed = [];
      const employees = [];
      for (const r of due) {
        const employee = fake.rows('hr_employees').find((e) => e.id === r.employee_id);
        const out = fakeApplyOverride(fake, {
          employee_id: r.employee_id, day: r.day, branch_id: employee ? employee.branch_id ?? null : null,
          status: 'present', leave_type: null, first_in: null, last_out: null, worked_minutes: null,
          reason: `On duty: ${r.place}`, by: r.decided_by_user_id ?? null,
          by_name: r.decided_by_name ?? 'Team RVM (on duty)',
        });
        if (out.error) {
          failed.push({ request_id: r.id, employee_id: r.employee_id, error: out.error.message });
          continue;
        }
        Object.assign(r, { day_before: null, day_written_at: p_now, updated_at: p_now });
        applied += 1;
        employees.push(r.employee_id);
      }
      return { data: { applied, failed, employees }, error: null };
    },
  },

  // Issue #31: PUT /me/work-experience replaces the list in one transaction
  // (20261115000001). The stand-in does the delete and the inserts together, as the SQL function
  // does, and answers the rows in the order they were sent.
  hr_ess_replace_work_experience: {
    table: 'hr_ess_work_experience',
    run(fake, { p_employee_id, p_entries }) {
      const rows = fake.rows('hr_ess_work_experience');
      for (let i = rows.length - 1; i >= 0; i -= 1) {
        if (rows[i].employee_id === p_employee_id) rows.splice(i, 1);
      }
      const at = fake.now().toISOString();
      const out = [];
      for (const entry of p_entries || []) {
        const row = {
          id: crypto.randomUUID(),
          employee_id: p_employee_id,
          is_current: false,
          is_visible: true,
          created_at: at,
          updated_at: at,
          ...entry,
        };
        const checked = brokenCheck('hr_ess_work_experience', row);
        if (checked) return { data: null, error: checked };
        rows.push(row);
        out.push(clone(row));
      }
      return { data: out, error: null };
    },
  },

  // The Scheduler's own hr_attendance_recompute (20261022000000:197-286), which the decide
  // route and the job call after a decision that wrote a day. The stand-in does not re-count late
  // marks: the SQL test runs the real functions, and no endpoint test asserts the recomputed
  // numbers. It answers 0, as a run that changed nothing.
  hr_attendance_recompute: {
    table: 'hr_staff_attendance',
    run() {
      return { data: 0, error: null };
    },
  },
};

class RpcCall {
  constructor(fake, fn, args) {
    this.fake = fake;
    this.fn = fn;
    this.args = args;
  }

  then(onFulfilled, onRejected) {
    return this.run().then(onFulfilled, onRejected);
  }

  async run() {
    const { fake, fn, args } = this;
    const definition = FUNCTIONS[fn];
    const record = { table: definition ? definition.table : null, op: 'rpc', fn, args: clone(args || {}), columns: [], filters: [] };
    fake.queries.push(record);
    const failure = fake.outage || (fake.failWhen && fake.failWhen(record));
    if (failure === 'throw') throw new TypeError('fetch failed');
    if (failure === 'error' || failure === 'hang') return { data: null, error: { code: '', message: 'TypeError: fetch failed', details: '', hint: '' } };
    // A function arrives with its table in one migration, so a missing table means no function.
    if (!definition || !fake.schema.has(definition.table)) {
      return { data: null, error: { code: 'PGRST202', message: `Could not find the function public.${fn} in the schema cache` } };
    }
    return definition.run(fake, clone(args || {}));
  }
}

/**
 * @param {Record<string, object[]>} tables  rows by table name; copied, so the caller's fixture is not changed
 * @param {{ now?: () => Date }} [options]   the database's clock, for its DEFAULT now() columns
 */
function createFakeSupabase(tables = {}, { now = () => new Date() } = {}) {
  const fake = {
    tables: clone(tables),
    schema: new Map(Object.entries(SCHEMA).map(([t, cols]) => [t, new Set(cols)])),
    queries: [],
    storageCalls: [],
    outage: null,
    failWhen: null,
    now,
    /** Supabase Storage, as the ESS uses it: signed links, uploads, removals; nothing leaves. */
    storage: {
      from(bucket) {
        return {
          createSignedUrl: async (path, expiresIn) => ({
            data: { signedUrl: `https://storage.test/${bucket}/${path}?token=test-signed&expires=${expiresIn}` },
            error: null,
          }),
          // #141: many links in one call, the way storage-js answers createSignedUrls.
          createSignedUrls: async (paths, expiresIn) => {
            fake.storageCalls.push({ op: 'signMany', bucket, count: (paths || []).length });
            return {
              data: (paths || []).map((path) => ({ path, signedUrl: `https://storage.test/${bucket}/${path}?token=test-signed&expires=${expiresIn}`, error: null })),
              error: null,
            };
          },
          // The bytes an inline photo needs. The fixtures' paths have no real file; a JPEG header
          // and footer are enough for the tests to prove the shape and the content type.
          download: async (path) => {
            fake.storageCalls.push({ op: 'download', bucket, path });
            if (!path || String(path).includes('missing')) return { data: null, error: { message: 'not found' } };
            return { data: new Blob([Buffer.from([0xff, 0xd8, 0xff, 0xd9])], { type: 'image/jpeg' }), error: null };
          },
          upload: async (path, buffer, options) => {
            fake.storageCalls.push({ op: 'upload', bucket, path, size: buffer.length, options });
            return { data: { path }, error: null };
          },
          remove: async (paths) => {
            fake.storageCalls.push({ op: 'remove', bucket, paths });
            return { data: [], error: null };
          },
        };
      },
    },
    from(table) {
      return new Query(fake, table);
    },
    rpc(fn, args) {
      return new RpcCall(fake, fn, args);
    },
    /** As if the migration that creates this table has not been applied. */
    dropTable(table) {
      fake.schema.delete(table);
    },
    /** As if the migration that adds this column has not been applied. */
    dropColumn(table, column) {
      const known = fake.schema.get(table);
      if (known) known.delete(column);
    },
    rows(table) {
      if (!fake.tables[table]) fake.tables[table] = [];
      if (table === 'hr_ess_leave_requests') {
        // A row written before 20261114000001 (or a fixture that predates it) is a single full day.
        for (const r of fake.tables[table]) {
          if (r.end_day == null) r.end_day = r.day;
          if (r.portion == null) r.portion = 'full';
          if (r.day_count == null) r.day_count = r.portion === 'full' ? 1 : 0.5;
          if (r.working_days == null) r.working_days = [r.day];
          if (r.requires_final_approval == null) r.requires_final_approval = false;
          if (r.stage == null) r.stage = 'manager';
          if (r.manager_remark === undefined) r.manager_remark = null;
        }
      }
      return fake.tables[table];
    },
    /** The writes made, oldest first: { op, table, values, conditions }. */
    writes() {
      return fake.queries.filter((q) => q.op !== 'select');
    },
  };
  return fake;
}

module.exports = { createFakeSupabase, SCHEMA, UNIQUE, postgrestTime, passwordFingerprint };
