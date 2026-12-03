import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'colleague_profile_sheet.dart';

/// E2/E8: colleague search by name or employee code. Email to everyone; phone where the rule
/// allows it (HR, or a manager above the person) — the server already applied the rule.
///
/// rvm-ds@1 template pass (team_app #156, plan step 25; kit
/// team.directory, 3 controls): the shell header with the back button, the
/// white work area with the search field (C01) and the people as kit rows in
/// one card (C03: the photo or initials, the name, the job role, the notice
/// mark), each opening the colleague's sheet. The loading blocks, the error
/// with Retry (C02) and the empty state are the kit's. No fade. The search
/// still waits 350 ms after the last letter.
class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  Failure? _failure;
  List<OrgCard> _people = const [];
  bool _truncated = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce =
        Timer(const Duration(milliseconds: 350), () => _search(value.trim()));
  }

  Future<void> _search(String q) async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final page = await getIt<EssRepository>().directory(query: q);
      if (!mounted) return;
      setState(() {
        _people = page.people;
        _truncated = page.truncated;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The words, the field and the results scroll together: with the
    // keyboard up and text x3 (the subtitle alone wraps to three lines) a
    // fixed header over the results would overflow a 320 x 568 phone.
    return TeamScaffold(
      title: 'Directory',
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: RvmSpacing.s5),
        children: [
          Padding(
            // `.body` sides; 16 above the words and the field, 12 under.
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, RvmSpacing.s3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Search a colleague by name or code',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
                const SizedBox(height: RvmSpacing.s3),
                TextField(
                  controller: _query,
                  autofocus: true,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Name or employee code',
                  ),
                ),
              ],
            ),
          ),
          ..._results(p),
        ],
      ),
    );
  }

  List<Widget> _results(RvmPalette p) {
    if (_loading && _people.isEmpty) {
      return const [AppLoading(label: 'Searching the directory')];
    }
    if (_failure != null && _people.isEmpty) {
      return [
        AppError(
            message: _failure!.message,
            onRetry: () => _search(_query.text.trim()))
      ];
    }
    if (_people.isEmpty) {
      return const [
        AppEmpty(
            icon: Icons.person_search_outlined,
            message: 'No colleagues matched.'),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.s5),
        child: TeamListCard(rows: [
          for (final c in _people)
            TeamListRow(
              onTap: () => showColleagueProfile(context, c),
              leading: TeamAvatar(
                  name: c.fullName,
                  photoUrl: c.photoUrl,
                  photoCacheKey: c.photoCacheKey,
                  size: 40),
              title: c.fullName,
              subtitle: c.designation ?? 'Job role not recorded',
              trailing: c.noticePeriod
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.info_outline, color: p.warning),
                      const SizedBox(width: RvmSpacing.xs),
                      Icon(Icons.chevron_right_rounded,
                          size: 18, color: p.textMuted),
                    ])
                  : null,
            ),
        ]),
      ),
      if (_truncated) ...[
        const SizedBox(height: RvmSpacing.s3),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.s5),
          child: Text('Showing the first 50 — narrow your search.',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
        ),
      ],
    ];
  }
}
