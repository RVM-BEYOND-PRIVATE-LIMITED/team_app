import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_validators.dart';
import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';

/// Phase 2C, KP 3: my bank details, saved with explicit consent. Only I see the full number.
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit
/// team.bank_details): the dark header with the back button and the
/// encrypted pill, then either the saved details as one soft grey card with
/// "Edit Bank Details" as the screen's one fade, or the form stack of kit
/// fields with "Save Bank Details" (C10) and Cancel (C11).
class BankDetailsScreen extends StatefulWidget {
  const BankDetailsScreen({super.key});

  @override
  State<BankDetailsScreen> createState() => _BankDetailsScreenState();
}

class _BankDetailsScreenState extends State<BankDetailsScreen> {
  final _bank = TextEditingController();
  final _branch = TextEditingController();
  final _account = TextEditingController();
  final _ifsc = TextEditingController();
  final _upi = TextEditingController();
  final _consentName = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _editing = false;
  bool _showAccount = false;
  Failure? _failure;
  BankDetails? _existing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bank.dispose();
    _branch.dispose();
    _account.dispose();
    _ifsc.dispose();
    _upi.dispose();
    _consentName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bank = await getIt<EssRepository>().myBankDetails();
      if (!mounted) return;
      setState(() {
        _existing = bank;
        _seed(bank);
        _editing = bank == null;
        _failure = null;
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

  void _seed(BankDetails? bank) {
    _bank.text = bank?.bankName ?? '';
    _branch.text = bank?.branchName ?? '';
    _account.text = bank?.accountNumber ?? '';
    _ifsc.text = bank?.ifscCode ?? '';
    _upi.text = bank?.upiId ?? '';
    _consentName.text = bank?.consentName ?? '';
  }

  void _startEditing() => setState(() {
        _seed(_existing);
        _showAccount = false;
        _editing = true;
      });

  void _cancelEditing() => setState(() {
        _seed(_existing);
        _showAccount = false;
        _editing = false;
      });

  Future<void> _save() async {
    final bankName = _bank.text.trim();
    final account = _account.text.replaceAll(' ', '').trim();
    final ifsc = _ifsc.text.trim().toUpperCase();
    final upi = _upi.text.trim();
    final consent = _consentName.text.trim();
    if (bankName.length < 2) {
      _snack('Enter your bank name.');
      return;
    }
    if (!isValidAccountNumber(account)) {
      _snack('Account number is 9 to 18 digits, no letters.');
      return;
    }
    if (!isValidIfsc(ifsc)) {
      _snack('IFSC looks like SBIN0010490: 4 letters, a 0, then 6 characters.');
      return;
    }
    if (upi.isNotEmpty && !isValidUpi(upi)) {
      _snack('UPI ID looks like yourname@bank.');
      return;
    }
    if (consent.isEmpty) {
      _snack('Type your full name to consent.');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await getIt<EssRepository>().saveBankDetails(
        bankName: bankName,
        branchName: _branch.text.trim().isEmpty ? null : _branch.text.trim(),
        accountNumber: account,
        ifscCode: ifsc,
        upiId: _upi.text.trim().isEmpty ? null : _upi.text.trim(),
        consentName: consent,
      );
      if (!mounted) return;
      setState(() {
        _existing = saved;
        _seed(saved);
        _showAccount = false;
        _editing = false;
      });
      _snack('Bank details saved.');
    } on Failure catch (f) {
      _snack(f.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TeamPageHeader(
            title: 'Bank Details',
            leading: TeamHeaderBack(
                onPressed: () => Navigator.of(context).maybePop()),
            actions: const [
              TeamPill(
                  label: 'AES-256 Encrypted',
                  tone: TeamPillTone.onDark,
                  icon: Icons.lock_rounded)
            ],
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const AppLoading(label: 'Loading your bank details');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    return _editing ? _editView() : _readOnlyView();
  }

  Widget _readOnlyView() {
    final p = context.palette;
    final bank = _existing;
    if (bank == null) return _editView();
    final account = bank.accountNumber.replaceAll(' ', '');
    final masked = account.length <= 4
        ? account
        : '•••• ${account.substring(account.length - 4)}';
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Text('Saved securely for direct deposit payroll',
            style: RvmType.caption.copyWith(color: context.palette.textMuted)),
        const SizedBox(height: RvmSpacing.md),
        TeamCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TeamIconBadge(
                    icon: Icons.account_balance_rounded,
                    color: p.text,
                  ),
                  const SizedBox(width: RvmSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(bank.bankName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: RvmType.body.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: p.text)),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.verified_rounded,
                                size: 15, color: p.textMuted),
                          ],
                        ),
                        Text(bank.branchName ?? 'Branch not set',
                            style: RvmType.bodySm.copyWith(color: p.textMuted)),
                      ],
                    ),
                  ),
                  if (bank.consentGivenAt != null) ...[
                    const SizedBox(width: RvmSpacing.sm),
                    const TeamPill(
                        label: 'Primary',
                        tone: TeamPillTone.success,
                        dense: true),
                  ],
                ],
              ),
              Divider(height: RvmSpacing.lg, color: p.border),
              _ReadOnlyField(
                label: 'Account number',
                value: _showAccount ? account : masked,
                trailing: IconButton(
                  tooltip: _showAccount
                      ? 'Hide account number'
                      : 'Show account number',
                  onPressed: () => setState(() => _showAccount = !_showAccount),
                  icon: Icon(
                      _showAccount
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18),
                  color: p.textMuted,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              _ReadOnlyField(label: 'IFSC code', value: bank.ifscCode),
              if (bank.upiId != null && bank.upiId!.isNotEmpty)
                _ReadOnlyField(label: 'UPI ID', value: bank.upiId!),
              if (bank.consentName != null && bank.consentName!.isNotEmpty)
                _ReadOnlyField(
                    label: 'Consent given by', value: bank.consentName!),
            ],
          ),
        ),
        const SizedBox(height: RvmSpacing.md),
        TeamPrimaryButton(
          label: 'Edit Bank Details',
          icon: Icons.edit_outlined,
          onPressed: _startEditing,
        ),
      ],
    );
  }

  Widget _editView() {
    final p = context.palette;
    final account = _account.text.replaceAll(' ', '');
    final valid = isValidAccountNumber(account);
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Text('Saved securely for direct deposit payroll',
            style: RvmType.caption.copyWith(color: context.palette.textMuted)),
        const SizedBox(height: RvmSpacing.md),
        TeamField(
          label: 'Bank name',
          child: TextField(
            controller: _bank,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'State Bank of India'),
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamField(
          label: 'Branch',
          child: TextField(
            controller: _branch,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Faridabad Main Branch',
              helperText: 'Optional',
            ),
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamField(
          label: 'Account number',
          child: TextField(
            controller: _account,
            keyboardType: TextInputType.number,
            obscureText: !_showAccount,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              helperText: valid ? 'Valid format' : null,
              suffixIcon: IconButton(
                tooltip: _showAccount
                    ? 'Hide account number'
                    : 'Show account number',
                onPressed: () => setState(() => _showAccount = !_showAccount),
                icon: Icon(
                    _showAccount
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18),
                color: p.textMuted,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamField(
          label: 'IFSC code',
          child: TextField(
            controller: _ifsc,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [UpperCaseTextFormatter()],
            decoration: const InputDecoration(hintText: 'SBIN0010490'),
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamField(
          label: 'UPI ID',
          child: TextField(
            controller: _upi,
            decoration: const InputDecoration(
              hintText: '8946991002@ybl',
              helperText: 'Reimbursements',
            ),
          ),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamField(
          label: 'Type full name to consent',
          child: TextField(
            controller: _consentName,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Your full name'),
          ),
        ),
        const SizedBox(height: RvmSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 15, color: p.textMuted),
            const SizedBox(width: RvmSpacing.sm),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: RvmType.caption.copyWith(color: p.textMuted),
                  children: [
                    const TextSpan(text: 'I authorize '),
                    TextSpan(
                      text: 'Team RVM',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, color: p.text),
                    ),
                    const TextSpan(
                      text:
                          ' to securely store and use these bank details for payroll and statutory disbursements under banking compliance standards.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: RvmSpacing.lg),
        TeamPrimaryButton(
          label: 'Save Bank Details',
          icon: Icons.arrow_forward_rounded,
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
        if (_existing != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          Center(
            child: TeamTextButton(
              label: 'Cancel',
              onPressed: _saving ? null : _cancelEditing,
            ),
          ),
        ],
      ],
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(),
                    style: RvmType.caption.copyWith(color: p.textMuted)),
                const SizedBox(height: 3),
                Text(value,
                    style: RvmType.bodySm.copyWith(
                      color: p.text,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
          TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}
