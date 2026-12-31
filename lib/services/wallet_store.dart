import 'package:flutter/foundation.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/app_user.dart';
import 'package:flutter_ewallet/models/bank.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/utils/api_config.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:http_parser/http_parser.dart';

enum LoadStatus { loading, ready, failed }

enum RecipientCheck { ok, ownAccount, invalid, notFound }

/// Accounts, transactions, cards and profile for all the screens.
class WalletStore extends ChangeNotifier {
  WalletStore._();

  static final WalletStore instance = WalletStore._();

  static const int _pageSize = 100;
  static const int _maxPages = 10;

  LoadStatus _status = LoadStatus.loading;
  String? _error;
  List<Account> _accounts = const [];
  List<SavedCard> _cards = const [];
  final Map<int, Map<String, dynamic>> _rawTxns = {};
  List<Txn> _txns = const [];
  int _pagesLoaded = 0;
  int _pagesTotal = 0;
  Future<void>? _loading;
  Future<void>? _paging;

  /// Changes on sign-out, so answers meant for the last user are dropped.
  int _epoch = 0;

  LoadStatus get status => _status;
  String? get error => _error;
  AppUser? get user => Session.instance.user;

  List<SavedCard> get cards => _cards;

  /// Newest first.
  List<Txn> get transactions => _txns;

  bool get hasMoreTransactions =>
      _pagesLoaded < _pagesTotal && _pagesLoaded < _maxPages;

  Account? get wallet {
    for (final account in _accounts) {
      if (account.isWallet) return account;
    }
    return null;
  }

  List<Account> get banks => [
        for (final a in _accounts)
          if (!a.isWallet) a
      ];

  List<Account> get accounts => _accounts;

  Account? accountByIban(String? iban) {
    for (final account in _accounts) {
      if (account.iban == iban) return account;
    }
    return null;
  }

  Txn? transactionById(int id) {
    for (final txn in _txns) {
      if (txn.id == id) return txn;
    }
    return null;
  }

  /// People the user has exchanged money with and can still pay, most recent
  /// first.
  List<Payee> get recentPeople {
    final seen = <String>{};
    return [
      for (final txn in _txns)
        if (txn.personIban != null &&
            !txn.personClosed &&
            seen.add(txn.personIban!))
          Payee(name: txn.person ?? 'E-Wallet user', iban: txn.personIban!),
    ];
  }

  /// Loads everything. Data already on screen stays there meanwhile.
  Future<void> refresh() {
    final running = _loading;
    if (running != null) return running;
    late final Future<void> run;
    run = _load().whenComplete(() {
      if (identical(_loading, run)) _loading = null;
    });
    return _loading = run;
  }

  /// Like [refresh], but never settles for a load that began before a change.
  Future<void> refreshAfterChange() async {
    await _loading;
    await refresh();
  }

  Future<void> _load() async {
    final epoch = _epoch;
    final userId = user?.id;
    if (userId == null) return;
    if (_status == LoadStatus.failed) {
      _status = LoadStatus.loading;
      notifyListeners();
    }

    try {
      final accountsRequest = _fetchAccounts(userId);
      final pageRequest = _fetchPage(userId, 0);
      final cardsRequest = _fetchCards();
      final profileRequest = _fetchProfile();
      // Both must be awaited together, or one failing leaves the other unheard.
      final results = await Future.wait<Object?>(
          [accountsRequest, pageRequest, cardsRequest, profileRequest]);
      if (epoch != _epoch) return;

      _accounts = results[0]! as List<Account>;
      final page = results[1]! as _Page;
      _rawTxns.addAll(page.items);
      _pagesTotal = page.totalPages;
      if (_pagesLoaded == 0) _pagesLoaded = 1;
      _cards = results[2] as List<SavedCard>? ?? _cards;
      final profile = results[3] as AppUser?;
      if (profile != null) Session.instance.updateUser(profile);

      _mapTransactions();
      _status = LoadStatus.ready;
      _error = null;
    } on ApiException catch (e) {
      if (epoch != _epoch) return;
      _error = e.message;
      if (_status != LoadStatus.ready) _status = LoadStatus.failed;
    } catch (_) {
      if (epoch != _epoch) return;
      _error = 'Something went wrong. Please try again.';
      if (_status != LoadStatus.ready) _status = LoadStatus.failed;
    }
    notifyListeners();
  }

  /// Loads the next page of older activity.
  Future<void> loadMoreTransactions() =>
      _paging ??= _loadNextPage().whenComplete(() => _paging = null);

  /// Loads older activity until it reaches back to [date], for the monthly
  /// totals.
  Future<void> loadTransactionsSince(DateTime date) async {
    while (
        hasMoreTransactions && (_txns.isEmpty || _txns.last.at.isAfter(date))) {
      final before = _pagesLoaded;
      await loadMoreTransactions();
      if (_pagesLoaded == before) return;
    }
  }

  Future<void> _loadNextPage() async {
    final userId = user?.id;
    if (userId == null || !hasMoreTransactions) return;
    final epoch = _epoch;
    final page = await _fetchPage(userId, _pagesLoaded);
    if (epoch != _epoch) return;
    _rawTxns.addAll(page.items);
    _pagesTotal = page.totalPages;
    _pagesLoaded++;
    _mapTransactions();
    notifyListeners();
  }

  /// Moves money and returns the transaction id. Use the same [idempotencyKey] when
  /// retrying.
  Future<int?> transfer({
    required Account from,
    required String toIban,
    required double amount,
    required String idempotencyKey,
    String? note,
  }) async {
    final text = note?.trim() ?? '';
    try {
      final response = await HttpService.post(
        '/bank-accounts/transfer',
        {
          'fromBankAccountIban': from.iban,
          'toBankAccountIban': toIban,
          'amount': double.parse(amount.toStringAsFixed(2)),
          'typeId': 1,
          'description': text.isEmpty ? 'Transfer' : text,
        },
        idempotencyKey: idempotencyKey,
      );
      await refreshAfterChange();
      final data = response['data'];
      return data is Map ? int.tryParse('${data['id']}') : null;
    } on ApiException catch (e) {
      if (e.message.toLowerCase().contains('insufficient')) {
        throw ApiException(
          'There isn\'t enough money in ${from.title} for this.',
          statusCode: e.statusCode,
        );
      }
      if (e.unconfirmed) {
        throw ApiException(
          'The answer never reached us. Try again here and you won\'t pay '
          'twice, or check Activity first.',
          statusCode: e.statusCode,
          unconfirmed: true,
        );
      }
      rethrow;
    }
  }

  /// Checks if money can be sent to [iban]. The server gives 403 for someone else's
  /// account, which is what we want here, and 404 if there is none.
  Future<RecipientCheck> checkRecipient(String iban) async {
    if (!isValidIban(iban)) return RecipientCheck.invalid;
    if (accountByIban(iban) != null) return RecipientCheck.ownAccount;
    try {
      await HttpService.get('/bank-accounts/iban/$iban');
      return RecipientCheck.ownAccount;
    } on ApiException catch (e) {
      if (e.statusCode == 403) return RecipientCheck.ok;
      if (e.statusCode == 404) return RecipientCheck.notFound;
      rethrow;
    }
  }

  /// Opens an empty practice account in the bank's name.
  Future<Account?> linkBank(Bank bank) async {
    final userId = user?.id;
    if (userId == null) return null;
    final iban = generateIban();
    await _openAccount(userId, bank.name, iban);
    await refreshAfterChange();
    return accountByIban(iban);
  }

  /// Saves a card and returns it as the list shows it.
  Future<SavedCard?> addCard({
    required String holder,
    required String number,
    required String expiry,
  }) async {
    final response = await HttpService.post('/cards', {
      'cardHolderName': holder.trim(),
      'cardNumber': number.replaceAll(RegExp(r'\D'), ''),
      'expiryDate': expiry,
    });
    await _reloadCards();
    final data = response['data'];
    final id = data is Map ? int.tryParse('${data['id']}') : null;
    return _cards.where((card) => card.id == id).firstOrNull;
  }

  Future<void> removeCard(SavedCard card) async {
    await HttpService.delete('/cards/${card.id}');
    _cards = [
      for (final c in _cards)
        if (c.id != card.id) c
    ];
    notifyListeners();
  }

  Future<void> _reloadCards() async {
    final cards = await _fetchCards();
    if (cards != null) _cards = cards;
    notifyListeners();
  }

  /// Uploads a new profile photo (PNG) and shows it everywhere.
  Future<void> setPhoto(Uint8List png) async {
    final uploaded = await HttpService.upload(
      '/images',
      bytes: png,
      filename: 'avatar.png',
      contentType: MediaType('image', 'png'),
    );
    final data = uploaded['data'];
    final filename = data is Map ? data['filename']?.toString() : null;
    if (filename == null) {
      throw ApiException('The photo didn\'t upload. Please try again.');
    }
    await HttpService.put('/users/me/profile-image', {'filename': filename});
    final profile = await _fetchProfile();
    if (profile != null) Session.instance.updateUser(profile);
    notifyListeners();
  }

  /// Called on sign-out.
  void clear() {
    _epoch++;
    _status = LoadStatus.loading;
    _error = null;
    _accounts = const [];
    _cards = const [];
    _rawTxns.clear();
    _txns = const [];
    _pagesLoaded = 0;
    _pagesTotal = 0;
    _loading = null;
    _paging = null;
    notifyListeners();
  }

  void _mapTransactions() {
    final userId = user?.id;
    if (userId == null) return;
    final walletIban = wallet?.iban;
    _txns = [
      for (final raw in _rawTxns.values)
        if (Txn.fromJson(raw, userId: userId, walletIban: walletIban)
            case final txn?)
          txn,
    ]..sort((a, b) {
        final byTime = b.at.compareTo(a.at);
        return byTime != 0 ? byTime : b.id.compareTo(a.id);
      });
  }

  Future<List<Account>> _fetchAccounts(int userId) async {
    var accounts = await _readAccounts(userId);
    if (accounts.isEmpty) {
      // First sign-in: open the wallet. It starts at ₹0; the server decides
      // balances, never the app.
      await _openAccount(userId, 'My Wallet', generateIban());
      accounts = await _readAccounts(userId);
    }
    accounts.sort((a, b) => a.id.compareTo(b.id));
    return [
      for (var i = 0; i < accounts.length; i++)
        i == 0 ? accounts[i].asWallet() : accounts[i],
    ];
  }

  Future<List<Account>> _readAccounts(int userId) async {
    final List<dynamic> data;
    try {
      final response = await HttpService.get('/bank-accounts/users/$userId');
      data = response['data'] is List ? response['data'] as List : const [];
    } on ApiException catch (e) {
      // The server answers 404 rather than an empty list.
      if (e.statusCode == 404) return [];
      rethrow;
    }
    return [
      for (final raw in data)
        if (raw is Map<String, dynamic>)
          if (Account.fromJson(raw) case final account?) account,
    ];
  }

  Future<void> _openAccount(int userId, String name, String iban) =>
      HttpService.post(
          '/bank-accounts', {'name': name, 'iban': iban, 'userId': userId});

  Future<_Page> _fetchPage(int userId, int page) async {
    try {
      final response = await HttpService.get('/transactions/users/$userId'
          '?page=$page&size=$_pageSize&sort=createdAt,desc');
      final data = response['data'];
      final content = data is Map ? data['content'] : data;
      return _Page(
        {
          if (content is List)
            for (final raw in content)
              if (raw is Map<String, dynamic>)
                if (int.tryParse('${raw['id']}') case final id?) id: raw,
        },
        data is Map ? int.tryParse('${data['totalPages']}') ?? 1 : 1,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const _Page({}, 0);
      rethrow;
    }
  }

  /// Null when cards couldn't be loaded; the rest of the app still works.
  Future<List<SavedCard>?> _fetchCards() async {
    try {
      final data = (await HttpService.get('/cards'))['data'];
      return [
        if (data is List)
          for (final raw in data)
            if (raw is Map<String, dynamic>)
              if (SavedCard.fromJson(raw) case final card?) card,
      ];
    } on ApiException catch (e) {
      return e.statusCode == 404 ? const [] : null;
    }
  }

  Future<AppUser?> _fetchProfile() async {
    final current = user;
    if (current == null) return null;
    try {
      final data = (await HttpService.get('/users/me'))['data'];
      if (data is! Map) return null;
      final path = data['profileImageUrl']?.toString() ?? '';
      return current.copyWith(
        email: data['email']?.toString(),
        photoUrl: path.isEmpty ? null : '${ApiConfig.apiHost}$path',
        hasPassword: data['hasPassword'] as bool?,
      );
    } on ApiException {
      return null;
    }
  }
}

class _Page {
  const _Page(this.items, this.totalPages);

  final Map<int, Map<String, dynamic>> items;
  final int totalPages;
}
