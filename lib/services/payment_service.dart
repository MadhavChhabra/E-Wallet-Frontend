import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/razorpay/razorpay_checkout.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';

/// The user closed the payment sheet. Not an error worth alarming them about.
class PaymentCancelled implements Exception {
  const PaymentCancelled();
}

/// Adds money to the wallet through Razorpay, in two steps: [pay] takes the
/// money, then [confirm] has the server check it and credit the wallet.
class PaymentService {
  PaymentService._();

  @visibleForTesting
  static RazorpayCheckout Function() newCheckout = RazorpayCheckout.new;

  /// Opens Razorpay for [amount]. With a [card] only the CVV is needed.
  /// Throws [PaymentCancelled] if it gets closed.
  static Future<RazorpayResult> pay({
    required double amount,
    required Account wallet,
    SavedCard? card,
  }) async =>
      _checkout(await _createOrder(amount, wallet), card);

  /// Credits the wallet for a finished payment and returns the transaction's
  /// id. Safe to repeat: the server credits each payment once.
  static Future<int?> confirm(RazorpayResult paid) async {
    try {
      final response = await HttpService.post('/payments/razorpay/verify', {
        'razorpayOrderId': paid.orderId,
        'razorpayPaymentId': paid.paymentId,
        'razorpaySignature': paid.signature,
      });
      await WalletStore.instance.refreshAfterChange();
      final data = response['data'];
      return data is Map
          ? int.tryParse('${data['walletTransactionId']}')
          : null;
    } on ApiException catch (e) {
      throw ApiException(
        'Razorpay has your payment, but it hasn\'t reached your wallet yet. '
        'Try again. You won\'t be charged twice.',
        statusCode: e.statusCode,
        unconfirmed: true,
      );
    }
  }

  static Future<Map<String, dynamic>> _createOrder(
    double amount,
    Account wallet,
  ) async {
    try {
      final response = await HttpService.post('/payments/razorpay/order', {
        'amount': double.parse(amount.toStringAsFixed(2)),
        'toBankAccountIban': wallet.iban,
      });
      final data = response['data'];
      if (data is Map<String, dynamic>) return data;
      throw ApiException('The payment couldn\'t be started. Please try again.');
    } on ApiException catch (e) {
      if (e.statusCode == 503) {
        throw ApiException(
          'UPI and card payments aren\'t switched on for this server. '
          'You can still add money from a linked bank account.',
          statusCode: 503,
        );
      }
      rethrow;
    }
  }

  static Future<RazorpayResult> _checkout(
    Map<String, dynamic> order,
    SavedCard? card,
  ) async {
    final user = WalletStore.instance.user;
    final done = Completer<RazorpayResult>();
    final checkout = newCheckout();
    try {
      checkout.open(
        RazorpayOptions(
          keyId: '${order['keyId']}',
          orderId: '${order['orderId']}',
          amountInPaise: int.tryParse('${order['amountInPaise']}') ?? 0,
          currency: '${order['currency'] ?? 'INR'}',
          payerName: user?.displayName,
          payerEmail: user?.email,
          card: card,
        ),
        onSuccess: (result) {
          if (!done.isCompleted) done.complete(result);
        },
        onError: (failure) {
          if (done.isCompleted) return;
          done.completeError(failure.cancelled
              ? const PaymentCancelled()
              : ApiException(failure.message));
        },
      );
      return await done.future;
    } finally {
      checkout.dispose();
    }
  }
}
