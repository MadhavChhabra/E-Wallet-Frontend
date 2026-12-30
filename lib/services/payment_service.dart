import 'dart:async';

import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/razorpay/razorpay_checkout.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';

/// The user closed the payment sheet. Not an error worth alarming them about.
class PaymentCancelled implements Exception {
  const PaymentCancelled();
}

/// Adds money to the wallet through Razorpay.
class PaymentService {
  PaymentService._();

  /// Opens Razorpay for [amount] and returns the wallet transaction's id once
  /// the server has verified the payment and credited the wallet.
  ///
  /// [method] opens Razorpay on that option, such as "card" or "upi".
  static Future<int?> addMoney({
    required double amount,
    required Account wallet,
    String? method,
  }) async {
    final order = await _createOrder(amount, wallet);
    final result = await _checkout(order, method);
    return _verify(result);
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
      throw ApiException('The payment couldn’t be started. Please try again.');
    } on ApiException catch (e) {
      if (e.statusCode == 503) {
        throw ApiException(
          'UPI and card payments aren’t switched on for this server. '
          'You can still add money from a linked bank account.',
          statusCode: 503,
        );
      }
      rethrow;
    }
  }

  static Future<RazorpayResult> _checkout(
    Map<String, dynamic> order,
    String? method,
  ) async {
    final done = Completer<RazorpayResult>();
    final checkout = RazorpayCheckout();
    try {
      checkout.open(
        RazorpayOptions(
          keyId: '${order['keyId']}',
          orderId: '${order['orderId']}',
          amountInPaise: int.tryParse('${order['amountInPaise']}') ?? 0,
          currency: '${order['currency'] ?? 'INR'}',
          method: method,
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

  static Future<int?> _verify(RazorpayResult result) async {
    try {
      final response = await HttpService.post('/payments/razorpay/verify', {
        'razorpayOrderId': result.orderId,
        'razorpayPaymentId': result.paymentId,
        'razorpaySignature': result.signature,
      });
      await WalletStore.instance.refreshAfterChange();
      final data = response['data'];
      return data is Map
          ? int.tryParse('${data['walletTransactionId']}')
          : null;
    } on ApiException catch (e) {
      if (!e.unconfirmed) rethrow;
      // Paid, but the answer got lost. Razorpay also tells the server itself.
      throw ApiException(
        'Your payment went through, but we haven’t confirmed it yet. '
        'Check Activity in a minute before paying again.',
        unconfirmed: true,
      );
    }
  }
}
