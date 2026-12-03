import 'package:core_network/core_network.dart';
import 'package:flutter/material.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// A marketing-only social screen. The role comes from `/social/me`; an
/// editor (or a tagged person) gets a clear notice instead of a marketing
/// screen, even on a deep link or a notification. The server still refuses
/// every marketing route.
class SocialMarketingGate extends StatefulWidget {
  const SocialMarketingGate({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  State<SocialMarketingGate> createState() => _SocialMarketingGateState();
}

class _SocialMarketingGateState extends State<SocialMarketingGate> {
  Future<SocialMe>? _future;

  @override
  void initState() {
    super.initState();
    _future = stage2Repository().socialMe();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SocialMe>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return TeamScaffold(
            title: widget.title,
            body: const AppLoading(label: 'Checking social access…'),
          );
        }
        if (snapshot.hasError) {
          return TeamScaffold(
            title: widget.title,
            body: stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: () => setState(
                    () => _future = stage2Repository().socialMe())),
          );
        }
        if (snapshot.data?.role != 'marketing') {
          return TeamScaffold(
            title: widget.title,
            body: stage2Empty('This screen is for marketing.'),
          );
        }
        return widget.child;
      },
    );
  }
}
