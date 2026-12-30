# E-Wallet — Flutter App

A digital wallet for Android and the web, built on the
[E-Wallet backend](https://github.com/MadhavChhabra/E-Wallet-Backend).

**Live demo:** [madhavchhabra.github.io/E-Wallet-Frontend](https://madhavchhabra.github.io/E-Wallet-Frontend/).
Choose "Just looking? Try the demo" for a ready-made account. Razorpay runs in
test mode, so no real money moves.

## What it does

- **Wallet:** the money you spend, send and receive in the app. Every new wallet
  starts at ₹0.
- **Bank accounts:** kept separate from the wallet. Linking one opens a practice
  account in the bank's name; money moves in and out of the wallet, and seeing a
  bank balance takes the PIN.
- **Add money:** UPI, card or net banking through Razorpay, or a linked bank.
- **Send and receive:** by account number, by QR code, or to someone paid before.
- **Insights:** money in and out by month, and who gets paid the most.
- **Payment PIN:** six digits, stored hashed on the device, locked for 30 seconds
  after five wrong tries.
- Light and dark mode follow the system.

## Tech

| Concern | Choice |
|---------|--------|
| Framework | Flutter (Dart 3) |
| State | `ChangeNotifier` (`WalletStore`) with `ListenableBuilder` |
| Secure storage | flutter_secure_storage |
| Auth | JWT access and refresh tokens |
| Payments | Razorpay Checkout (native SDK on Android, Checkout JS on web) |

## How it fits together

```mermaid
flowchart LR
    UI["Pages and widgets"] --> STORE["WalletStore<br/>accounts, cards, activity"]
    STORE --> HTTP["HttpService"]
    UI -->|"approve"| PIN["PinService"]
    UI --> PAY["PaymentService"] --> HTTP
    PAY -->|"Checkout"| RZP[("Razorpay")]
    HTTP --> SESSION["Session<br/>tokens in secure storage"]
    HTTP -->|"REST + JWT"| API[("E-Wallet backend")]
```

- **Renewing a session:** when a token has expired, `HttpService` renews it once
  and every waiting request shares the result. The backend rotates refresh
  tokens, so two renewals at the same time would sign the user out.
- **No double payments:** each payment keeps one `Idempotency-Key` for as long as
  its details stay the same, so "Try again" after a lost connection cannot charge
  twice.
- **Wallet or bank:** the backend has one kind of account. The app treats the
  user's first account as the wallet and the rest as banks.

## Configuration

The backend base URL and Razorpay key are injected at run/build time:

```bash
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:8080 \
  --dart-define=RAZORPAY_KEY_ID=rzp_test_xxxxxxxxxxxxxx
```

| Define | Default | Notes |
|--------|---------|-------|
| `API_BASE_URL` | `http://10.0.2.2:8080` | `10.0.2.2` = host machine from the Android emulator. Use `http://localhost:8080` for web/desktop, or your LAN IP for a physical device. **Use HTTPS in production.** |
| `RAZORPAY_KEY_ID` | _empty_ | Public test key id. The server also returns the key id in the order response, so this is only a fallback. |

## Running

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

Make sure the backend is running and reachable at `API_BASE_URL`.

### Tests

```bash
flutter test
```

`test/layout_test.dart` opens every screen at six sizes, from 320×568 to a tablet,
with normal and enlarged text, and fails on any overflow.

### Sign in with Google

Hidden unless the app is built with `--dart-define=GOOGLE_SIGN_IN=true`, along with
`GOOGLE_CLIENT_ID` and `GOOGLE_SERVER_CLIENT_ID` from Google Cloud. The backend
needs `GOOGLE_OAUTH_ENABLED=true` and the server client id as `GOOGLE_CLIENT_ID`.

## Live web demo (free, no download)

The app also builds for **Flutter Web** and deploys to **GitHub Pages** for a
clickable demo link — testers walk through the whole app in a browser, no APK.

- **One-click demo:** the welcome screen's demo button calls `POST /auth/demo`, so a
  visitor lands on an account with balances and history, with no sign-up.
- **Cross-platform Razorpay:** adding money works on web too, via Razorpay's
  **Checkout JS** (`web/index.html` loads `checkout.js`); mobile keeps the native
  SDK. The switch is a conditional import in `lib/services/razorpay/`.
- **On the web,** the screen-lock unlock is skipped, and scanning a code needs the
  browser's camera permission.
- **Deploy:** the `Deploy Web Demo (GitHub Pages)` workflow builds with the right
  `--base-href` and publishes to Pages. **Required:** set repo **Variable**
  `API_BASE_URL` to your deployed backend HTTPS URL (default for Pages:
  `https://springpay.duckdns.org`).
  Optionally set `RAZORPAY_KEY_ID` (public test key) under Settings → Secrets and
  variables → Actions → Variables. The workflow writes `web/api-config.json` so the
  web app loads the backend URL at runtime. Enable Pages (Settings → Pages → Source:
  GitHub Actions).
- The demo needs the backend reachable over **HTTPS** with the Pages origin in
  `APP_CORS_ALLOWED_ORIGINS` (e.g. `https://madhavchhabra.github.io`) — see the
  backend `DEPLOYMENT.md`.

Build locally: `flutter build web --dart-define=API_BASE_URL=https://your-backend`.

## Adding money with Razorpay

1. Home → **Add money** → enter an amount.
2. The app asks the backend to create an order (`POST /payments/razorpay/order`).
3. The Razorpay Checkout sheet opens (test mode — use Razorpay's
   [test cards](https://razorpay.com/docs/payments/payments/test-card-details/)).
4. On success, the signed result is sent to the backend
   (`POST /payments/razorpay/verify`), which verifies the signature server-side
   and credits the wallet. No real money moves.

Enable Razorpay on the backend with `RAZORPAY_ENABLED=true` and test keys.

## Project structure

```
lib/
├── models/       # Account, Bank, Txn, SavedCard, AppUser
├── services/     # HTTP, session, PIN, wallet data, payments
├── ui/pages/     # Screens, grouped by feature
├── ui/widgets/   # Shared components
└── utils/        # Theme, money, dates, account numbers, insights
```
