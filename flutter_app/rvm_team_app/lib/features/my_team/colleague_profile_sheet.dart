import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/badge_kit.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';

/// A colleague's profile sheet (no kit drawing: the kit's parts, "needs
/// design"; rvm-ds@1 pass, team_app #156 plan step 21): the tonal refresh
/// button, the colleague (photo, name, role, branch, notice), then their
/// badges, Details, About, Work experience and Praise received as kit cards
/// with h3 titles; grey blocks while it loads. A pull reloads it.
Future<void> showColleagueProfile(BuildContext context, OrgCard person) {
  return showTeamSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ColleagueProfileSheet(person: person),
  );
}

class _ColleagueProfileSheet extends StatefulWidget {
  const _ColleagueProfileSheet({required this.person});
  final OrgCard person;

  @override
  State<_ColleagueProfileSheet> createState() => _ColleagueProfileSheetState();
}

class _ColleagueProfileSheetState extends State<_ColleagueProfileSheet> {
  bool _loading = true;
  Failure? _failure;
  ColleagueProfile? _profile;
  PraisePage? _praise;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final repo = getIt<EssRepository>();
    ColleagueProfile? profile;
    PraisePage? praise;
    Failure? failure;
    try {
      profile = await repo.colleagueProfile(widget.person.id);
    } on Failure catch (f) {
      failure = f;
    }
    try {
      praise = await repo.myPraise(employeeId: widget.person.id);
    } on Failure catch (f) {
      failure ??= f;
    }
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _praise = praise;
      _failure = profile == null && praise == null ? failure : null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final person = _profile?.person ?? widget.person;
    final photoUrl = _profile?.photoUrl ?? widget.person.photoUrl;
    final badges = _profile?.badges ?? const <EarnedBadge>[];
    final badgeCount = badges.fold<int>(0, (sum, badge) => sum + badge.count);
    final praise = _praise?.praise ?? const <WallPost>[];
    final height = MediaQuery.of(context).size.height * 0.9;
    return SizedBox(
      height: height,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
              RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.lg),
          children: [
            // The kit's tonal icon button (`.iconbtn.tonal`, 48 round).
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Refresh profile',
                onPressed: _load,
                style: IconButton.styleFrom(
                  backgroundColor: p.surface,
                  foregroundColor: p.text,
                  minimumSize: const Size.square(RvmSize.tapMin),
                ),
                icon: const Icon(Icons.refresh_rounded, size: RvmSize.iconMd),
              ),
            ),
            _Header(
              person: person,
              photoUrl: photoUrl,
              badgeCount: badgeCount,
            ),
            const SizedBox(height: RvmSpacing.lg),
            if (_loading)
              // Grey blocks while the profile loads, never a spinner.
              const AppLoading(label: 'Loading the profile')
            else ...[
              if (_failure != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: RvmSpacing.md),
                  child: Text(
                    _failure!.message,
                    style: RvmType.bodySm.copyWith(color: p.danger),
                  ),
                ),
              if (badges.isNotEmpty) ...[
                EarnedBadgesCard(badges: badges),
                const SizedBox(height: RvmSpacing.md),
              ],
              _DetailsCard(profile: _profile, person: person),
              const SizedBox(height: RvmSpacing.md),
              _AboutCard(profile: _profile),
              const SizedBox(height: RvmSpacing.md),
              _ExperienceCard(
                  entries:
                      _profile?.workExperience ?? const <WorkExperience>[]),
              if (praise.isNotEmpty) ...[
                const SizedBox(height: RvmSpacing.md),
                _PraiseCard(posts: praise),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// The colleague at the top of the sheet, on the white sheet (no kit
/// drawing: the kit's parts, "needs design"): the photo or initials (88,
/// the earned-badges ring when they have badges), the name as the h2, the
/// job role and department in the muted body-sm, the branch with its pin,
/// and "Notice period" with the yellow outline (a warning).
class _Header extends StatelessWidget {
  const _Header({
    required this.person,
    required this.photoUrl,
    required this.badgeCount,
  });

  final OrgCard person;
  final String? photoUrl;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final subtitle = [
      person.designation,
      person.department?.name,
    ].where((s) => s != null && s.isNotEmpty).join(' · ');
    final muted = RvmType.bodySm.copyWith(color: p.textMuted);
    return Column(
      children: [
        EarnedBadgeFrame(
          badgeCount: badgeCount,
          child: TeamAvatar(
            name: person.fullName,
            photoUrl: photoUrl,
            photoCacheKey: person.photoCacheKey,
            size: 88,
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamFitText(person.fullName,
            textAlign: TextAlign.center,
            style: RvmType.h2.copyWith(color: p.text)),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.xs),
          TeamFitText(subtitle, textAlign: TextAlign.center, style: muted),
        ],
        if (person.branch?.name != null) ...[
          const SizedBox(height: RvmSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.location_on_outlined,
                  size: RvmSize.iconSm, color: p.textMuted),
              const SizedBox(width: RvmSpacing.xs),
              Flexible(child: TeamFitText(person.branch!.name, style: muted)),
            ],
          ),
        ],
        if (person.noticePeriod) ...[
          const SizedBox(height: RvmSpacing.sm),
          const TeamPill(label: 'Notice period', tone: TeamPillTone.warning),
        ],
      ],
    );
  }
}

/// A card of the sheet: its [title] as the h3, then [children] (kit card:
/// radius 18, soft grey, no border).
class _SheetCard extends StatelessWidget {
  const _SheetCard({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child:
                TeamFitText(title, style: RvmType.h3.copyWith(color: p.text)),
          ),
          const SizedBox(height: RvmSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

/// One detail: the icon in the muted colour, the label in the muted
/// caption over the value in the body 700 (stacked, so a long label or
/// value wraps at large text instead of squeezing the other).
class _DetailRow extends StatelessWidget {
  const _DetailRow(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: RvmSize.iconSm, color: p.textMuted),
            ),
            const SizedBox(width: RvmSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TeamFitText(label,
                      style: RvmType.caption.copyWith(color: p.textMuted)),
                  TeamFitText(value,
                      style: RvmType.bodySm.copyWith(
                          fontWeight: FontWeight.w700, color: p.text)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.profile, required this.person});
  final ColleagueProfile? profile;
  final OrgCard person;

  @override
  Widget build(BuildContext context) {
    final anniversary = profile?.anniversaryDate;
    final rows = <(IconData, String, String)>[
      (
        Icons.work_history_outlined,
        'Date of joining',
        profile?.dateOfJoining != null
            ? _prettyDay(profile!.dateOfJoining!)
            : 'Not recorded',
      ),
      (
        Icons.celebration_outlined,
        'Work anniversary',
        profile?.dateOfJoining != null
            ? _anniversaryText(profile!.dateOfJoining!)
            : 'Not recorded',
      ),
      (
        Icons.cake_outlined,
        'Date of birth',
        profile?.dateOfBirth != null
            ? _prettyDay(profile!.dateOfBirth!)
            : 'Not recorded',
      ),
      (
        Icons.bloodtype_outlined,
        'Blood group',
        profile?.bloodGroup?.isNotEmpty == true
            ? profile!.bloodGroup!
            : 'Not set',
      ),
      (
        Icons.celebration_outlined,
        'Anniversary',
        anniversary != null && anniversary.isNotEmpty
            ? _prettyDay(anniversary)
            : 'Not set',
      ),
      (
        Icons.badge_outlined,
        'Employee code',
        person.employeeCode ?? 'Not recorded',
      ),
      (
        Icons.account_tree_outlined,
        'Department',
        person.department?.name ?? 'Not recorded',
      ),
      (
        Icons.location_city_outlined,
        'Branch',
        person.branch?.name ?? 'Not recorded',
      ),
      (
        Icons.alternate_email_rounded,
        'Email',
        person.email ?? 'Not shared',
      ),
      (
        person.phone != null ? Icons.phone_outlined : Icons.lock_outline,
        'Phone',
        person.phone ?? 'Visible to managers/HR only',
      ),
      (
        Icons.work_outline_rounded,
        'Status',
        person.employmentStatus?.replaceAll('_', ' ') ?? 'Not recorded',
      ),
    ];
    return _SheetCard(
      title: 'Details',
      children: [
        for (final (icon, label, value) in rows)
          _DetailRow(icon: icon, label: label, value: value),
      ],
    );
  }
}

String _anniversaryText(String joining) {
  final date = DateTime.tryParse(joining);
  if (date == null) return _prettyDay(joining);
  final now = DateTime.now();
  var years = now.year - date.year;
  final thisYear = DateTime(now.year, date.month, date.day);
  if (thisYear.isAfter(now)) years -= 1;
  final at = _prettyDay(joining);
  return years > 0 ? '$at · $years year${years == 1 ? '' : 's'}' : at;
}

String _experienceDates(WorkExperience entry) {
  final from = _monthYear(entry.fromDate);
  if (entry.isCurrent) return '$from – Present';
  if (entry.toDate == null) return from;
  return '$from – ${_monthYear(entry.toDate!)}';
}

String _monthYear(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${months[date.month - 1]} ${date.year}';
}

String _prettyDay(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({required this.profile});
  final ColleagueProfile? profile;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final about = profile?.about?.trim();
    final likes = profile?.likes?.trim();
    final dislikes = profile?.dislikes?.trim();
    final anniversary = profile?.anniversaryDate;
    final empty = about == null || about.isEmpty;
    return _SheetCard(
      title: 'About',
      children: [
        Text(
          empty ? 'Not added yet.' : about,
          style: RvmType.body.copyWith(color: empty ? p.textMuted : p.text),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _DetailRow(
            icon: Icons.thumb_up_outlined,
            label: 'Likes',
            value: likes == null || likes.isEmpty ? 'Not added' : likes),
        _DetailRow(
            icon: Icons.thumb_down_outlined,
            label: 'Dislikes',
            value:
                dislikes == null || dislikes.isEmpty ? 'Not added' : dislikes),
        _DetailRow(
            icon: Icons.bloodtype_outlined,
            label: 'Blood group',
            value: profile?.bloodGroup?.isNotEmpty == true
                ? profile!.bloodGroup!
                : 'Not set'),
        _DetailRow(
            icon: Icons.celebration_outlined,
            label: 'Anniversary',
            value: anniversary != null && anniversary.isNotEmpty
                ? _prettyDay(anniversary)
                : 'Not set'),
      ],
    );
  }
}

class _ExperienceCard extends StatelessWidget {
  const _ExperienceCard({required this.entries});
  final List<WorkExperience> entries;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final muted = RvmType.bodySm.copyWith(color: p.textMuted);
    return _SheetCard(
      title: 'Work experience',
      children: [
        if (entries.isEmpty)
          Text('No work experience added yet.', style: muted),
        for (final entry in entries) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The timeline dot, in the text colour (a graphic: the orange
              // is 2.5:1 on the grey card, under the 3:1 a mark needs).
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 7),
                decoration:
                    BoxDecoration(color: p.text, shape: BoxShape.circle),
              ),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.company,
                        style: RvmType.body.copyWith(
                            fontWeight: FontWeight.w700, color: p.text)),
                    Text(entry.roleTitle,
                        style: RvmType.bodySm.copyWith(color: p.text)),
                    Text(_experienceDates(entry),
                        style: RvmType.caption.copyWith(color: p.textMuted)),
                    if (entry.location != null && entry.location!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(entry.location!, style: muted),
                      ),
                    if (entry.description != null &&
                        entry.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(entry.description!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (entry != entries.last)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
              child: Divider(height: 1, color: p.border),
            ),
        ],
      ],
    );
  }
}

class _PraiseCard extends StatelessWidget {
  const _PraiseCard({required this.posts});
  final List<WallPost> posts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _SheetCard(
      title: 'Praise received',
      children: [
        for (final post in posts.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.emoji_events_outlined,
                    size: RvmSize.iconSm, color: p.text),
                const SizedBox(width: RvmSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${post.badgeLabel ?? 'Praise'} · ${post.author?.fullName ?? 'A colleague'}',
                          style: RvmType.bodySm.copyWith(
                              fontWeight: FontWeight.w700, color: p.text)),
                      if (post.body != null && post.body!.isNotEmpty)
                        Text(post.body!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
