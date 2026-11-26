import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../widgets/states.dart';

/// The Performance, Training and Skill test screens are #163's. The hub can
/// already show their entries when `/crm/module` lists the tab (#161), so the
/// routes exist now and #163 replaces these quiet placeholders. No data is
/// invented and no request is made.
class _CrmNextScreen extends StatelessWidget {
  const _CrmNextScreen({
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: Text(title)),
      body: AppEmpty(message: message, icon: icon),
    );
  }
}

class CrmPerformanceScreen extends StatelessWidget {
  const CrmPerformanceScreen({super.key});

  @override
  Widget build(BuildContext context) => const _CrmNextScreen(
        title: 'Performance',
        message: 'Performance is not available in this build yet.',
        icon: Icons.insights_outlined,
      );
}

class CrmTrainingScreen extends StatelessWidget {
  const CrmTrainingScreen({super.key});

  @override
  Widget build(BuildContext context) => const _CrmNextScreen(
        title: 'Training',
        message: 'Training is not available in this build yet.',
        icon: Icons.school_outlined,
      );
}

class CrmSkillTestsScreen extends StatelessWidget {
  const CrmSkillTestsScreen({super.key});

  @override
  Widget build(BuildContext context) => const _CrmNextScreen(
        title: 'Skill tests',
        message: 'Skill tests are not available in this build yet.',
        icon: Icons.fact_check_outlined,
      );
}
