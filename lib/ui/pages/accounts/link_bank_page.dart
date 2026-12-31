import 'package:flutter/material.dart';
import 'package:flutter_ewallet/models/bank.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Choose a bank to link. Returns the new `Account`.
class LinkBankPage extends StatefulWidget {
  const LinkBankPage({super.key});

  @override
  State<LinkBankPage> createState() => _LinkBankPageState();
}

class _LinkBankPageState extends State<LinkBankPage> {
  String _query = '';
  Bank? _linking;

  Future<void> _link(Bank bank) async {
    if (_linking != null) return;
    final ok = await confirmAction(
      context,
      title: 'Link ${bank.name}?',
      message: 'This is a demo, so we\'ll open a practice account in the '
          'bank\'s name, starting at ₹0. No real bank is contacted.',
      confirmLabel: 'Link account',
    );
    if (!ok || !mounted) return;

    setState(() => _linking = bank);
    try {
      final account = await WalletStore.instance.linkBank(bank);
      if (!mounted) return;
      showMessage(context, '${bank.name} linked');
      Navigator.pop(context, account);
    } catch (e) {
      if (!mounted) return;
      setState(() => _linking = null);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final linked = {
      for (final account in WalletStore.instance.banks) account.bank?.name,
    };
    final query = _query.trim().toLowerCase();
    final banks = [
      for (final bank in Bank.all)
        if (bank.name.toLowerCase().contains(query) ||
            bank.initials.toLowerCase().startsWith(query))
          bank,
    ];

    return FormPage(
      title: 'Link a bank account',
      children: [
        Semantics(
          label: 'Search',
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            style: context.type.label,
            decoration: const InputDecoration(
              hintText: 'Search banks',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
        ),
        const SizedBox(height: Space.lg),
        if (banks.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No bank by that name',
              message: 'Check the spelling, or try a shorter search.',
            ),
          )
        else
          AppCard.rows(
            children: [
              for (final bank in banks)
                _row(bank, isLinked: linked.contains(bank.name)),
            ],
          ),
      ],
    );
  }

  Widget _row(Bank bank, {required bool isLinked}) => AppRow(
        leading: BankTile(initials: bank.initials, color: bank.color),
        title: bank.name,
        trailing: _linking == bank
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : isLinked
                ? Text('Linked', style: context.type.caption)
                : null,
        onTap: isLinked || _linking != null ? null : () => _link(bank),
      );
}
