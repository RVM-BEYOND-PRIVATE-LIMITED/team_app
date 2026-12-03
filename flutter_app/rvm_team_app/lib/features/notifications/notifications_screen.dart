import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../push/push_service.dart' show notificationRowRoute;
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/notifications_bloc.dart';

/// D6/D8: the notifications Inbox, unread count and category opt-outs.
/// Backend: `/api/ess/notifications` (Phase 1D).
///
/// rvm-ds@1 template pass (team_app #156, plan step 25; kit
/// team.notifications, 4 controls): the shell header with Settings and Mark
/// all read (C01, C02), then the white work area: the rows in one kit card
/// (C04), each opening the screen it is about and marked read on the way,
/// the unread ones with the orange tint behind their icon. The loading
/// blocks (C03), the error with Retry and the empty state are the kit's. No
/// fade: the screen has no single main action. A pull waits for the answer.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<NotificationsBloc>()..add(const NotificationsLoadRequested()),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsBloc, NotificationsState>(
      builder: (context, state) {
        final p = context.palette;
        return TeamScaffold(
          title: 'Notifications',
          actions: [
            Builder(
              builder: (context) => TeamHeaderAction(
                icon: Icons.tune_rounded,
                tooltip: 'Settings',
                onPressed: () => _openSettings(context),
              ),
            ),
            Builder(
              builder: (context) => TeamHeaderAction(
                icon: Icons.done_all_rounded,
                tooltip: 'Mark all read',
                onPressed: state.unread == 0
                    ? null
                    : () => context
                        .read<NotificationsBloc>()
                        .add(const NotificationsReadAllRequested()),
              ),
            ),
          ],
          body: Column(
            children: [
              // The kit keeps the summary in the work area under the app
              // bar, not in the bar itself.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, 0),
                child: Text(
                  state.unread > 0
                      ? '${state.unread} unread'
                      : 'You are all caught up',
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
              ),
              Expanded(child: _body(context, state)),
            ],
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, NotificationsState state) {
    final page = state.page;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && page == null)) {
      return const AppLoading(label: 'Loading notifications');
    }
    if (state.status == LoadStatus.failure && page == null) {
      return AppError(
        message: state.failure?.message ?? 'Could not load notifications.',
        onRetry: () => context
            .read<NotificationsBloc>()
            .add(const NotificationsRefreshed()),
      );
    }
    if (page == null || page.notifications.isEmpty) {
      return const AppEmpty(
          icon: Icons.notifications_none, message: 'No notifications yet.');
    }
    final bloc = context.read<NotificationsBloc>();
    return RefreshIndicator(
      onRefresh: () => teamRefresh(bloc,
          reload: () => bloc.add(const NotificationsRefreshed()),
          answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // `.body{padding:var(--space-5)}`.
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamListCard(rows: [
            for (final n in page.notifications) _NotificationRow(notification: n),
          ]),
        ],
      ),
    );
  }

  void _openSettings(BuildContext context) {
    context.push('/notifications/settings');
  }
}

/// One notification (team.notifications C04), a kit row: the category's
/// icon in its box (the orange tint while the row is unread), the title
/// (bold while unread), the body and when, then the chevron when the row
/// opens a screen. A tap marks an unread row read and opens its route; a
/// read row with no route stays untappable, as before.
class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification});
  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final route =
        notificationRowRoute(notification.category, notification.data);
    final unread = notification.unread;
    // The time sits at the row's end. At the largest text sizes it no longer
    // fits beside the chevron, so it comes off and the row keeps its title,
    // body and chevron; the same value is still in the notification itself.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 2.0;
    final time = notification.createdAt == null || largeText
        ? null
        : Text(_when(notification.createdAt!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RvmType.caption.copyWith(color: p.textMuted));
    final chevron = route == null
        ? null
        : Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted);
    final trailing = time == null && chevron == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (time != null) time,
              if (chevron != null) ...[
                if (time != null) const SizedBox(width: RvmSpacing.xs),
                chevron,
              ],
            ],
          );
    return TeamListRow(
      onTap: unread || route != null ? () => _open(context, route) : null,
      leading: TeamIconBadge(
        icon: _icon(notification.category),
        background: unread ? p.primaryTint : null,
      ),
      title: notification.title,
      titleStyle: unread ? null : const TextStyle(fontWeight: FontWeight.w500),
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(notification.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: RvmType.bodySm.copyWith(color: p.textMuted)),
      ),
      trailing: trailing,
    );
  }

  void _open(BuildContext context, String? route) {
    if (notification.unread) {
      context
          .read<NotificationsBloc>()
          .add(NotificationReadRequested(notification.id));
    }
    if (route != null) context.push(route);
  }

  static IconData _icon(String category) => switch (category) {
        'approvals' => Icons.fact_check_outlined,
        'decisions' => Icons.task_alt,
        'priority_tasks' => Icons.flag_outlined,
        'mentions' => Icons.alternate_email,
        'replies' => Icons.reply,
        'praise' => Icons.emoji_events_outlined,
        'announcements' => Icons.campaign_outlined,
        'acknowledgements' => Icons.mark_email_read_outlined,
        'polls' => Icons.poll_outlined,
        'helpdesk' => Icons.support_agent,
        'crm_callback' => Icons.phone_callback_outlined,
        'crm_call' => Icons.phone_in_talk_outlined,
        'crm_lead_assigned' => Icons.person_add_alt_outlined,
        'crm_followup' => Icons.event_repeat_outlined,
        'crm_alert' => Icons.campaign_outlined,
        'crm_one_on_one' => Icons.event_repeat_outlined,
        'crm_training' => Icons.school_outlined,
        _ => Icons.notifications_none,
      };

  static String _when(DateTime at) {
    final local = at.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${local.day}/${local.month}';
  }
}

/// `/notifications/settings` — the category opt-outs. A full page (not a
/// bottom sheet), so a small phone with many categories scrolls instead of
/// overflowing.
///
/// No kit drawing of this screen: it takes the kit and is flagged "needs
/// design" (build plan 5.3). The shell header, the quiet hours as an
/// information notice and the categories as kit rows with the theme's
/// switches; the real settings and handlers are unchanged.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<NotificationsBloc>()..add(const NotificationsLoadRequested()),
      child: const _NotificationSettingsView(),
    );
  }
}

class _NotificationSettingsView extends StatelessWidget {
  const _NotificationSettingsView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsBloc, NotificationsState>(
      builder: (context, state) {
        final settings = state.settings;
        final p = context.palette;
        return TeamScaffold(
          title: 'Notification settings',
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, 0),
                child: Text('Choose what reaches this phone',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ),
              Expanded(
                child: settings == null
                    ? const AppLoading(label: 'Loading settings')
                    : ListView(
                        // `.body{padding:var(--space-5)}`.
                        padding: const EdgeInsets.all(RvmSpacing.s5),
                        children: [
                          TeamNotice(
                            icon: Icons.bedtime_outlined,
                            tone: TeamPillTone.info,
                            title: 'Quiet hours',
                            text:
                                '${settings.quietFrom ?? '21:00'}–${settings.quietTo ?? '08:00'} IST',
                          ),
                          const SizedBox(height: RvmSpacing.lg),
                          TeamSectionHeader(title: 'Categories'),
                          const SizedBox(height: RvmSpacing.s3),
                          TeamListCard(rows: [
                            for (final c in settings.categories)
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: c.enabled,
                                onChanged: state.savingSettings
                                    ? null
                                    : (v) => context
                                        .read<NotificationsBloc>()
                                        .add(NotificationSettingToggled(
                                            category: c.category, enabled: v)),
                                title: Text(c.label),
                              ),
                          ]),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
