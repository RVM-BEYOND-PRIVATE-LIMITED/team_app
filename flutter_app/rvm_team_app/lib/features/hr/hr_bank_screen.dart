import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'employee_picker.dart';

/// Phase 2C, KP 3: HR reads one employee's bank details, masked to the last four and audited.
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit team.hr_bank):
/// the shell app bar "Bank details" with its back arrow, then the white work
/// area: the employee's name in the muted line (C01's subject), "Choose an
/// employee" as the screen's one fade while nobody is picked (C02), the
/// bank's label/value rows in a kit card, the masked-and-audited note, and
/// the "Choose employee" row to pick someone else (C01). A failed read is
/// the kit's error state with Retry (C03); no bank on file is the empty
/// state. All the real strings and the read handler stay.
class HrBankScreen extends StatefulWidget {
  const HrBankScreen({super.key});

  @override
  State<HrBankScreen> createState() => _HrBankScreenState();
}

class _HrBankScreenState extends State<HrBankScreen> {
  OrgCard? _employee;
  bool _loading = false;
  Failure? _failure;
  BankDetails? _bank;

  Future<void> _pick() async {
    final person = await pickEmployee(context, title: 'Bank details for…');
    if (person == null || !mounted) return;
    setState(() => _employee = person);
    await _load();
  }

  Future<void> _load() async {
    final employee = _employee;
    if (employee == null) return;
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final bank = await getIt<EssRepository>().hrEmployeeBank(employee.id);
      if (!mounted) return;
      setState(() {
        _bank = bank;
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
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Bank details')),
      body: ListView(
        // `.body{padding:var(--space-5);gap:var(--space-4)}`.
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text(
            _employee?.fullName ?? 'Pick an employee',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.md),
          _body(),
        ],
      ),
    );
  }

  Widget _body() {
    final p = context.palette;
    final employee = _employee;
    if (employee == null) {
      // C02: the screen's one fade.
      return TeamFadeButton(
        label: 'Choose an employee',
        icon: Icons.person_search,
        block: true,
        onPressed: _pick,
      );
    }
    if (_loading) return const AppLoading(label: 'Loading bank details…');
    if (_failure != null) {
      // C03.
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final bank = _bank;
    if (bank == null) {
      return const AppEmpty(
          icon: Icons.account_balance_outlined,
          message: 'No bank details saved.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TeamCard(
          tight: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamInfoRow(label: 'Bank', value: bank.bankName),
              if (bank.branchName != null)
                TeamInfoRow(label: 'Branch', value: bank.branchName!),
              TeamInfoRow(label: 'Account', value: bank.accountNumber, mono: true),
              TeamInfoRow(label: 'IFSC', value: bank.ifscCode, mono: true),
              if (bank.upiId != null)
                TeamInfoRow(label: 'UPI', value: bank.upiId!),
              if (bank.consentName != null)
                TeamInfoRow(label: 'Consent', value: bank.consentName!),
              if (bank.consentGivenAt != null)
                TeamInfoRow(
                    label: 'Consent at',
                    value: bank.consentGivenAt!
                        .toLocal()
                        .toString()
                        .split('.')
                        .first),
            ],
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        Text(
          'The account number is masked and this read is audited.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.md),
        // C01: pick someone else.
        TeamListCard(rows: [
          TeamListRow(
            icon: Icons.person_search_rounded,
            title: 'Choose employee',
            onTap: _pick,
          ),
        ]),
      ],
    );
  }
}
