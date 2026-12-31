import 'package:flutter/material.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Short answers about the wallet, payments and the PIN.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const List<(String, List<(String, String)>)> _groups = [
    (
      'Your money',
      [
        (
          'What\'s the difference between the wallet and a bank account?',
          'The wallet is money kept in the app, ready to spend, send and '
              'receive. A bank account stays separate: move money in or out '
              'of it when you choose, or pay straight from it.',
        ),
        (
          'How do I add money?',
          'Tap Add money, enter an amount, and pay by UPI, card or net '
              'banking on Razorpay, or use a linked bank account.',
        ),
        (
          'Are the bank accounts real?',
          'No. Linking a bank opens a practice account in its name that '
              'starts at ₹0. No real bank is contacted. Move money to it from '
              'your wallet to give it a balance.',
        ),
      ],
    ),
    (
      'Payments',
      [
        (
          'How do I pay a friend?',
          'Tap Send and enter their account number, or scan the code on '
              'their Receive screen.',
        ),
        (
          'How do I test a payment?',
          'Nothing here uses real money. Save a test card and pay with it: '
              'any CVV works, and so does any 4-digit OTP. If a bank page '
              'opens instead, choose Success or Failure.',
        ),
        (
          'Why save a card?',
          'So adding money takes only the CVV. We keep the last four digits, '
              'never the full number or the CVV.',
        ),
      ],
    ),
    (
      'Security',
      [
        (
          'What is the PIN for?',
          'It approves payments and shows bank balances on this device. After '
              'five wrong tries you wait 30 seconds. If you forget it, sign '
              'out and back in to choose a new one. A demo can\'t be opened '
              'again after signing out, so start a new one instead.',
        ),
        (
          'How do I delete my account?',
          'Open your profile and tap Delete account. Your details, photo and '
              'saved cards are erased. Payments you made stay in the other '
              'person\'s history, without your name.',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return FormPage(
      title: 'Help',
      children: [
        for (final (heading, questions) in _groups) ...[
          SectionHeader(heading),
          AppCard.rows(
            children: [
              for (final (question, answer) in questions)
                _Question(question: question, answer: answer),
            ],
          ),
          const SizedBox(height: Space.xl),
        ],
      ],
    );
  }
}

class _Question extends StatefulWidget {
  const _Question({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = Motion.of(context, Motion.base);
    return ExpansionTile(
      // The card already draws the hairlines.
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: Space.lg),
      childrenPadding:
          const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      expansionAnimationStyle: AnimationStyle(
        duration: duration,
        curve: Motion.curve,
      ),
      onExpansionChanged: (open) => setState(() => _open = open),
      title: Text(widget.question, style: context.type.label),
      trailing: AnimatedRotation(
        turns: _open ? 0.5 : 0,
        duration: duration,
        curve: Motion.curve,
        child: Icon(Icons.expand_more_rounded, color: c.inkMuted),
      ),
      children: [
        Text(
          widget.answer,
          style: context.type.body.copyWith(color: c.inkMuted),
        ),
      ],
    );
  }
}
