# GoBarber Mobile

Flutter Customer application with an Owner login/registration entry point. The
Flutter app calls the Express API Gateway; Express forwards requests to Laravel,
which remains responsible for authentication, business rules, and database
access.

## Requirements

- Flutter stable
- Node.js 20 or newer
- Redis 6 or newer
- Chrome for Flutter Web

## Start the local stack

### 1. Laravel API

Run Laravel with the testing configuration and testing database. Do not run
migrations or seeders against production:

```powershell
cd C:\ServBay\www\servbay\barbershop
php artisan --env=testing config:clear
php artisan --env=testing serve --host=0.0.0.0 --port=8010
```

The gateway computer must be able to reach Laravel at the `LARAVEL_API_BASE_URL`
configured for Express. Keep this URL server-side; Flutter must not use it as
its API base URL.

### 2. Redis and Express API Gateway

Ensure Redis is running and reachable at the `REDIS_URL` configured in the
gateway. Redis stores encrypted, expiring links between gateway JWT sessions
and Laravel Sanctum tokens. Gateway startup fails if Redis is unavailable.

The gateway configuration file belongs in the **gateway folder**, not the
Flutter folder. Create it from the example without overwriting an existing file.
Edit `.env`, not `.env.example`; the example is only a template:

```powershell
cd C:\ServBay\www\servbay\gobarber_gateway
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
notepad .env
```

Set the connection values in that file:

```env
HOST=0.0.0.0
PORT=3000
LARAVEL_API_BASE_URL=http://127.0.0.1:8010/api
REDIS_URL=redis://127.0.0.1:6379
CORS_ORIGINS=http://10.180.145.245:8080
```

Also fill `JWT_SECRET` and `SESSION_ENCRYPTION_KEY` with **two different**
random values. Generate a value with this command, run it twice, and paste one
result into each setting:

```powershell
node -e "console.log(require('node:crypto').randomBytes(32).toString('base64'))"
```

Leave the other settings from `.env.example` unchanged unless you know they
need adjustment. Save the file, then start the gateway with `npm start` in the
gateway folder. For more details, see
[`gobarber_gateway/README.md`](../gobarber_gateway/README.md).

### 3. Flutter Web from a phone

Connect the phone and computer to the same Wi-Fi. Find the computer's Wi-Fi
IPv4 address with:

```powershell
ipconfig
```

Use the computer's Wi-Fi address (`10.180.145.245` in the `ipconfig` output
provided) as the gateway host. This address can change when reconnecting to
Wi-Fi:

```powershell
cd C:\ServBay\www\servbay\gobarber_mobile
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 --dart-define=API_BASE_URL=http://10.180.145.245:3000/api/v1
```

Open `http://10.180.145.245:8080` on the phone. Allow inbound ports `3000`
(gateway) and `8080` (Flutter Web) in Windows Firewall for the Private
network. The gateway's `CORS_ORIGINS` must contain the exact Web origin:
`http://10.180.145.245:8080`.

### Android

Use an `API_BASE_URL` reachable from the device. For a physical device on the
same Wi-Fi, use the computer's LAN IP; for an Android emulator, use the
emulator's host-loopback address.

```powershell
flutter run --dart-define=API_BASE_URL=http://10.180.145.245:3000/api/v1
```

Use HTTPS outside a controlled local development network.

## Owner authentication and token storage

Use **Profil** in the bottom navigation to open Owner login or registration.
Laravel validates Owner credentials and issues Sanctum internally; Flutter
receives only a short-lived Express JWT. Logout revokes the gateway session and
asks Laravel to revoke the associated Sanctum token.

- Android/iOS: JWT is stored with `flutter_secure_storage`.
- Flutter Web: JWT is held in memory only, not in `localStorage`. Reloading the
  page clears the session and requires login again.

Customer catalog and guest booking remain public. Booking status continues to
use its separate booking status token; it is not an Owner JWT.
