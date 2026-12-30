import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/picker_sheet.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Shows the user's payment code and account number so someone can pay them.
class ReceivePage extends StatefulWidget {
  const ReceivePage({super.key, this.account});

  /// The account to be paid into. Defaults to the wallet.
  final Account? account;

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> {
  static const String _title = 'Receive money';

  /// Scanners need dark modules on white, whatever the app's theme.
  static const Color _paper = Color(0xffFFFFFF);
  static const Color _print = Color(0xff14163A);

  /// Height and width taken by everything around the code, at normal text size.
  static const double _heightAround = 330;
  static const double _widthAround = 2 * (Space.gutter + Space.lg + Space.lg);

  late String? _iban = widget.account?.iban;

  double _codeSize(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final height = screen.height -
        MediaQuery.paddingOf(context).vertical -
        kToolbarHeight -
        _heightAround;
    final width = min(screen.width, Space.maxContentWidth) - _widthAround;
    return min(height, width).clamp(150, 260).toDouble();
  }

  Future<void> _pick(Account current) async {
    final chosen = await pickAccount(
      context,
      title: 'Receive into',
      accounts: WalletStore.instance.accounts,
      selected: current,
      offerLink: false,
    );
    if (chosen != null && mounted) setState(() => _iban = chosen.iban);
  }

  Future<void> _copy(Account account) async {
    await Clipboard.setData(ClipboardData(text: account.iban));
    if (mounted) showMessage(context, 'Account number copied');
  }

  @override
  Widget build(BuildContext context) {
    final store = WalletStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final account = store.accountByIban(_iban) ?? store.wallet;
        if (account == null) {
          return store.status == LoadStatus.failed
              ? FormPage(
                  title: _title,
                  children: [
                    ErrorState(
                      message: store.error ??
                          'Something went wrong. Please try again.',
                      onRetry: store.refresh,
                    ),
                  ],
                )
              : _placeholder(context);
        }
        return _page(context, account);
      },
    );
  }

  Widget _page(BuildContext context, Account account) {
    final t = context.type;
    final name = WalletStore.instance.user?.displayName ?? '';
    final canSwitch = WalletStore.instance.accounts.length > 1;

    return FormPage(
      title: _title,
      action: AppButton(
        label: 'Copy account number',
        icon: Icons.copy_rounded,
        onPressed: () => _copy(account),
      ),
      children: [
        AppCard(
          child: Column(
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.heading,
              ),
              Text(
                'Scan to pay me',
                textAlign: TextAlign.center,
                style: t.caption,
              ),
              const SizedBox(height: Space.md),
              Container(
                padding: const EdgeInsets.all(Space.lg),
                decoration: BoxDecoration(
                  color: _paper,
                  borderRadius: BorderRadius.circular(Corner.control),
                ),
                child: QrImageView(
                  data: PaymentCode.encode(iban: account.iban, name: name),
                  size: _codeSize(context),
                  padding: EdgeInsets.zero,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: _print,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: _print,
                  ),
                  semanticsLabel: 'QR code for $name',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.md),
        AppCard(
          padding: EdgeInsets.zero,
          child: AppRow(
            leading: AccountTile(account),
            title:
                account.isWallet ? 'Into your wallet' : 'Into ${account.title}',
            subtitle: groupIban(account.iban),
            onTap: canSwitch ? () => _pick(account) : null,
          ),
        ),
      ],
    );
  }

  Widget _placeholder(BuildContext context) {
    final size = _codeSize(context) + 2 * Space.lg;
    return FormPage(
      title: _title,
      action: const AppButton(
        label: 'Copy account number',
        icon: Icons.copy_rounded,
        onPressed: null,
      ),
      children: [
        AppCard(
          child: Column(
            children: [
              const Skeleton(width: 140, height: 18),
              const SizedBox(height: Space.sm),
              const Skeleton(width: 96, height: 11),
              const SizedBox(height: Space.md),
              Skeleton(width: size, height: size, radius: Corner.control),
            ],
          ),
        ),
        const SizedBox(height: Space.md),
        const AppCard(padding: EdgeInsets.zero, child: SkeletonRow()),
      ],
    );
  }
}
