# E-Wallet App

A digital wallet app made with Flutter. It works on Android and in the browser.

Try it here: https://madhavchhabra.github.io/E-Wallet-Frontend/ (tap "Just looking? Try the demo", no sign up needed). Razorpay is in test mode so no real money moves.

The API is in [E-Wallet-Backend](https://github.com/MadhavChhabra/E-Wallet-Backend).

## What you can do

- Add money with UPI, card, net banking or a linked bank
- Send money by scanning a QR code, typing an account number or picking someone you've paid before
- Link bank accounts and move money in and out of the wallet
- See what came in and went out each month
- Approve payments with a 6 digit PIN
- Light and dark mode

The banks are only for practice, they don't connect to real ones.

## Run it

You need Flutter 3.24 and the backend running.

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

`10.0.2.2` is how the Android emulator reaches your computer. On a real phone use your computer's IP address instead.

For Chrome use a fixed port, and start the backend with `APP_CORS_ALLOWED_ORIGINS=http://localhost:3000`:

```bash
flutter run -d chrome --web-port 3000 --dart-define=API_BASE_URL=http://localhost:8080
```

For tests run `flutter test`. One of them opens every screen in different sizes and fails if anything overflows.

## Deploy

Pushing to `main` puts the web version on GitHub Pages. It reads these from the repo variables (Settings > Secrets and variables > Actions > Variables):

| Variable | For |
|---|---|
| `API_BASE_URL` | Where the backend is, has to be https |
| `RAZORPAY_KEY_ID` | Razorpay test key |
| `GOOGLE_CLIENT_ID` | Google sign in |

## Google sign in

The button stays hidden until there's a client id.

1. In Google Cloud Console make an OAuth client of type "Web application" and add `https://madhavchhabra.github.io` and `http://localhost` as allowed origins
2. On the backend set `GOOGLE_OAUTH_ENABLED=true` and `GOOGLE_CLIENT_ID`
3. Set the same id as `GOOGLE_CLIENT_ID` in the repo variables and run the Pages workflow again
4. For Android also make an "Android" client for `com.example.flutter_ewallet` with your SHA-1, then build with `--dart-define=GOOGLE_CLIENT_ID=<web client id>`
