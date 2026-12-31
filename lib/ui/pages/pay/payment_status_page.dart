import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/brand.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/money_text.dart';
import 'package:flutter_ewallet/utils/dates.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// A payment that has been approved and is about to run.
class PaymentJob {
  const PaymentJob({
    required this.amount,
    required this.from,
    required this.to,
    required this.workingLabel,
    required this.doneLabel,
    required this.run,
    this.failedLabel,
    this.note,
    this.moneyIn = false,
  });

  final double amount;
  final String from;
  final String to;

  /// "Sending to Priya" and "Sent to Priya".
  final String workingLabel;
  final String doneLabel;

  /// Title when it fails. Defaults to saying it didn't go through.
  final String? failedLabel;
  final String? note;

  /// Money arriving in the wallet is confirmed in green.
  final bool moneyIn;

  /// Moves the money and returns the transaction id. Runs again on retry, so
  /// it must reuse its idempotency key.
  final Future<int?> Function() run;
}

/// Follows a payment from "working on it" to its receipt, or to what went
/// wrong and how to recover.
class PaymentStatusPage extends StatefulWidget {
  const PaymentStatusPage(this.job, {super.key});

  final PaymentJob job;

  static Future<void> open(BuildContext context, PaymentJob job) =>
      Navigator.push(
        context,
        _StatusRoute(builder: (_) => PaymentStatusPage(job)),
      );

  @override
  State<PaymentStatusPage> createState() => _PaymentStatusPageState();
}

/// Covers the page below at once, since a PIN page may still be closing there.
class _StatusRoute extends MaterialPageRoute<void> {
  _StatusRoute({required super.builder});

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (animation.status != AnimationStatus.forward) {
      return super
          .buildTransitions(context, animation, secondaryAnimation, child);
    }
    return ColoredBox(
      color: context.colors.bg,
      child: FadeTransition(opacity: animation, child: child),
    );
  }
}

class _PaymentStatusPageState extends State<PaymentStatusPage> {
  DiscStage _stage = DiscStage.working;
  String? _error;

  /// The money may have moved even though no answer came back.
  bool _unconfirmed = false;
  String? _reference;
  DateTime _at = DateTime.now();

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      final id = await widget.job.run();
      if (!mounted) return;
      final txn = id == null ? null : WalletStore.instance.transactionById(id);
      HapticFeedback.mediumImpact();
      setState(() {
        _stage = DiscStage.success;
        _reference = txn?.reference;
        _at = txn?.at ?? DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = DiscStage.failure;
        _error = friendlyError(e);
        _unconfirmed = e is ApiException && e.unconfirmed;
      });
    }
  }

  void _retry() {
    setState(() {
      _stage = DiscStage.working;
      _error = null;
    });
    _run();
  }

  void _finish() => Navigator.popUntil(
        context,
        (route) => route.settings.name == AppRoutes.home || route.isFirst,
      );

  @override
  Widget build(BuildContext context) {
    final working = _stage == DiscStage.working;
    return PopScope(
      canPop: _stage == DiscStage.failure,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _stage == DiscStage.success) _finish();
      },
      child: Scaffold(
        body: SafeArea(
          child: ContentWidth(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding:
                          const EdgeInsets.symmetric(horizontal: Space.gutter),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: Space.xxl),
                            // The headline below says the same, in words.
                            ExcludeSemantics(
                              child: DiscProgress(
                                stage: _stage,
                                successColor: widget.job.moneyIn
                                    ? context.colors.positive
                                    : null,
                              ),
                            ),
                            const SizedBox(height: Space.xl),
                            _headline(context),
                            _details(context),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: Motion.of(context, Motion.base),
                  child: working
                      ? const SizedBox(height: 84, width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(
                              Space.gutter, Space.md, Space.gutter, Space.lg),
                          child: _actions(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _headline(BuildContext context) {
    final t = context.type;
    final c = context.colors;
    final job = widget.job;
    final (title, message) = switch (_stage) {
      DiscStage.working => (job.workingLabel, 'This takes a few seconds'),
      DiscStage.success => (job.doneLabel, null),
      DiscStage.failure => (
          job.failedLabel ??
              (_unconfirmed ? 'Not confirmed yet' : 'That didn\'t go through'),
          _error,
        ),
    };
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          if (_stage != DiscStage.failure) ...[
            MoneyText(job.amount, alignment: Alignment.center),
            const SizedBox(height: Space.xs),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: _stage == DiscStage.failure ? t.title : t.label,
          ),
          if (message != null) ...[
            const SizedBox(height: Space.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: t.body.copyWith(color: c.inkMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _details(BuildContext context) {
    final job = widget.job;
    final done = _stage == DiscStage.success;
    return AnimatedSize(
      duration: Motion.of(context, Motion.slow),
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: !done
          ? const SizedBox(width: double.infinity, height: Space.xxl)
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xxl),
              child: ReceiptCard(
                rows: [
                  ('To', job.to),
                  ('From', job.from),
                  if ((job.note ?? '').isNotEmpty) ('Note', job.note!),
                  ('Date', formatDateTime(_at)),
                ],
                reference: _reference,
              ),
            ),
    );
  }

  Widget _actions() {
    if (_stage == DiscStage.success) {
      return AppButton(label: 'Done', onPressed: _finish);
    }
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: 'Go back',
            kind: AppButtonKind.secondary,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        const SizedBox(width: Space.md),
        Expanded(child: AppButton(label: 'Try again', onPressed: _retry)),
      ],
    );
  }
}

/// Label and value pairs on one surface, with a copyable reference number.
class ReceiptCard extends StatelessWidget {
  const ReceiptCard({super.key, required this.rows, this.reference});

  final List<(String label, String value)> rows;
  final String? reference;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final reference = this.reference;
    return AppCard.rows(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: t.body.copyWith(color: context.colors.inkMuted)),
                const SizedBox(width: Space.xl),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: t.body.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        if (reference != null)
          AppRow(
            title: 'Reference number',
            subtitle: reference,
            trailing: Icon(Icons.copy_rounded,
                size: 20, color: context.colors.brandText),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: reference));
              if (context.mounted) {
                showMessage(context, 'Reference number copied');
              }
            },
          ),
      ],
    );
  }
}
