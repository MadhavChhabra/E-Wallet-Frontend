import 'dart:convert';

import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const String walletIban = 'DE09000000000000000001';
const String bankIban = 'DE79000000000000000002';
const String friendIban = 'DE52000000000000000003';

/// An in-memory stand-in for the server, with long names and large amounts to
/// push layouts to their limits.
class FakeApi {
  FakeApi({
    this.empty = false,
    this.hasPassword = true,
    this.friendClosed = false,
    this.pages = 1,
  });

  /// How many pages of activity there are. All of them are recent.
  final int pages;

  /// The friend has deleted their account.
  final bool friendClosed;

  /// Google and demo users have none.
  final bool hasPassword;
  static const String password = 'secret123';

  /// A brand-new user: an empty wallet and nothing else.
  final bool empty;

  final List<http.Request> requests = [];

  /// Fails this many transfers with a lost connection before one succeeds.
  int transfersToDrop = 0;

  /// The same, for confirming Razorpay payments.
  int confirmationsToDrop = 0;

  late final List<Map<String, Object?>> cards = [
    if (!empty)
      for (final (i, (brand, last4)) in const [
        ('Visa', '1007'),
        ('Mastercard', '1006'),
        // What the server calls a RuPay card.
        ('Discover', '1005'),
        // Not one of Razorpay's Indian test cards, so it can't pay.
        ('Visa', '1111'),
      ].indexed)
        card(i + 1, brand, last4),
  ];

  static Map<String, Object?> card(int id, String brand, String last4) => {
        'id': id,
        'cardHolderName': 'Venkatanarasimharaju Krishnamoorthy',
        'maskedNumber': '**** **** **** $last4',
        'last4': last4,
        'brand': brand,
        'expiryDate': '12/90',
      };

  /// Access tokens the server has stopped accepting.
  final Set<String> rejectedTokens = {};
  int renewals = 0;

  static String token(String id) {
    String part(Object json) =>
        base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    return '${part({'alg': 'none'})}.${part({'exp': 4102444800, 'id': id})}.x';
  }

  static const Map<String, Object?> _me = {
    'id': 1,
    'username': 'venkatanarasimharaju',
    'firstName': 'Venkatanarasimharaju',
    'lastName': 'Krishnamoorthy',
  };

  static const Map<String, Object?> _friend = {
    'id': 2,
    'username': 'priya',
    'firstName': 'Priyadarshini',
    'lastName': 'Balasubramanian',
  };

  static Map<String, Object?> party(String iban, String name, Map owner) =>
      {'id': 9, 'iban': iban, 'name': name, 'user': owner};

  static final Map<String, Object?> _wallet =
      party(walletIban, 'My Wallet', _me);
  static final Map<String, Object?> _bank =
      party(bankIban, 'State Bank Of India', _me);
  late final Map<String, Object?> _other =
      party(friendIban, 'My Wallet', {..._friend, 'closed': friendClosed});

  static Map<String, Object?> txn(
    int id,
    Map<String, Object?> from,
    Map<String, Object?> to,
    num amount, {
    String description = 'Transfer',
    String? at,
  }) =>
      {
        'id': id,
        'amount': amount,
        'description': description,
        'createdAt': at ?? '15-06-2024 08:53:00',
        'referenceNumber': '0b0f7a52-8a3c-4b7e-9a51-3a2c5d6e7f8$id',
        'status': 'SUCCESS',
        'fromBankAccount': from,
        'toBankAccount': to,
        'type': {'id': 1, 'name': 'Transfer'},
      };

  List<Map<String, Object?>> get transactions {
    final now = DateTime.now().toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    final today = '${two(now.day)}-${two(now.month)}-${now.year} 00:00:01';
    return [
      txn(9, _wallet, _other, 9999999.99,
          description: 'Rent for the flat on the corner of the road',
          at: today),
      txn(8, _wallet, _bank, 1250000, at: today),
      txn(7, _bank, _wallet, 500, at: today),
      txn(6, _other, _wallet, 42.5, description: 'Lunch', at: today),
      txn(5, _wallet, _other, 300, at: today),
      txn(4, _wallet, _wallet, 300, description: 'Demo withdrawal'),
      txn(3, _wallet, _wallet, 2000, description: 'Wallet top-up via Razorpay'),
      txn(2, _bank, _bank, 8000, description: 'Initial balance'),
      txn(1, _wallet, _wallet, 1250, description: 'Initial balance'),
    ];
  }

  http.Response _ok(Object? data, [int status = 200]) => http.Response(
        jsonEncode({'message': 'Success', 'data': data}),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  Future<http.Response> _answer(http.Request request) async {
    requests.add(request);
    final path = request.url.path.replaceFirst('/api/v1', '');
    final sent = request.headers['Authorization'] ?? '';

    if (path == '/auth/refresh-token') {
      renewals++;
      return _ok(
          {'token': token('new$renewals'), 'refreshToken': 'r$renewals'});
    }
    if (rejectedTokens.any(sent.endsWith)) return http.Response('', 401);

    switch ('${request.method} $path') {
      case 'GET /bank-accounts/users/1':
        return _ok([
          if (!empty)
            {
              'id': 12,
              'iban': bankIban,
              'name': 'State Bank Of India',
              'balance': 9999999.99,
            },
          {
            'id': 11,
            'iban': walletIban,
            'name': 'My Wallet',
            'balance': empty ? 0 : 1234567.89,
          },
        ]);
      case 'GET /transactions/users/1':
        final page = int.parse(request.url.queryParameters['page'] ?? '0');
        return _ok({
          'content': [
            if (!empty)
              // Only the last page reaches back past the recent ones.
              for (final txn
                  in page + 1 < pages ? transactions.take(5) : transactions)
                {...txn, 'id': 100 * page + (txn['id'] as int)}
          ],
          'totalPages': empty ? 0 : pages,
        });
      case 'GET /cards':
        return _ok(cards);
      case 'POST /cards':
        final number =
            (jsonDecode(request.body) as Map)['cardNumber'] as String;
        cards.add(card(9, 'Visa', number.substring(number.length - 4)));
        return _ok({'id': 9}, 201);
      case 'POST /payments/razorpay/order':
        return _ok({
          'orderId': 'order_1',
          'keyId': 'rzp_test_1',
          'amountInPaise': 50000,
          'currency': 'INR',
        });
      case 'POST /payments/razorpay/verify':
        if (confirmationsToDrop > 0) {
          confirmationsToDrop--;
          throw http.ClientException('Connection closed');
        }
        return _ok({'walletTransactionId': 1});
      case 'GET /users/me':
        return _ok({
          'email': 'venkatanarasimharaju@example.com',
          'hasPassword': hasPassword,
        });
      case 'DELETE /users/me':
        final sent = jsonDecode(request.body) as Map;
        return hasPassword && sent['password'] != password
            ? http.Response('{"message":"Password is incorrect"}', 400)
            : http.Response('', 204);
      case 'GET /bank-accounts/iban/$friendIban':
        return http.Response('{"message":"Access denied"}', 403);
      case 'POST /bank-accounts/transfer':
        if (transfersToDrop > 0) {
          transfersToDrop--;
          throw http.ClientException('Connection closed');
        }
        return _ok({'id': 9}, 201);
      case 'DELETE /cards/1':
        return http.Response('', 204);
    }
    return http.Response('{"message":"Not found"}', 404);
  }

  /// Signs in as the fake user and points the app at this server.
  Future<void> signIn({Map<String, String> storage = const {}}) async {
    FlutterSecureStorage.setMockInitialValues({});
    HttpService.client = MockClient(_answer);
    await Session.instance.start({
      ..._me,
      'token': token('first'),
      'refreshToken': 'r0',
    });
    for (final entry in storage.entries) {
      await Session.storage.write(key: entry.key, value: entry.value);
    }
    WalletStore.instance.clear();
  }

  List<http.Request> sentTo(String path) => [
        for (final r in requests)
          if (r.url.path.endsWith(path)) r
      ];
}
