# WeMov: technical guide

How to run, test, deploy and build the WeMov backend and mobile app. Written December 2026.

```
we-mov/
├── we-mov-backend/      Spring Boot 4 REST API (Java 21, MySQL, JWT)
├── we_mov_mobile/       Flutter app (Android APK)
├── api-request/         .http files for trying the API from IntelliJ
├── docker-compose.yml   MySQL + backend for a server
└── .env.example         Settings for docker-compose (copy to .env)
```

---

## 1. Requirements

| Tool | Version used | Needed for |
|---|---|---|
| JDK | 21 | backend |
| Maven | wrapper included (`./mvnw`) | backend |
| MySQL | 8.x | backend database |
| Flutter | 3.41 (Dart ^3.9) | mobile app |
| Android SDK | API 36 | building the APK |
| Docker (optional) | any recent | server deployment |

---

## 2. Backend

### 2.1 How it is built

| Layer | Package | What it does |
|---|---|---|
| Controllers | `controller/` | REST endpoints under `/api/...` |
| Services | `services/`, `services/impl/` | Business rules (duplicate schedules, reusing an existing customer) |
| Repositories | `repository/` | Spring Data JPA queries |
| Entities | `entities/` | Tables: `users`, `bus`, `bus_route`, `bus_schedule`, `customer`, `bus_reservation` |
| Security | `security/` | JWT creation and validation, filter, `SecurityConfig` rules |
| Config | `config/AdminUserSeeder` | Creates the admin login on startup |
| Errors | `exceptions/` | `ReservationApiException` → JSON `ErrorDetails` |

Hibernate creates and updates the tables itself (`ddl-auto=update`), so there are no SQL scripts to run.

Data model:

```
Bus ──┐
      ├──< BusSchedule >──< Reservation >── Customer
BusRoute ┘
AppUsers (admin logins, password stored BCrypt-hashed)
TransportType: BUS | CAR | BOAT | AIRPLANE | TRAIN
```

### 2.2 Configuration

Each setting in `src/main/resources/application.properties` can be overridden with an environment variable. The defaults work on your laptop.

| Env variable | Default | Purpose |
|---|---|---|
| `PORT` | `8080` | HTTP port |
| `DB_URL` | `jdbc:mysql://localhost:3306/we_mov_db?createDatabaseIfNotExist=true` | Database (created automatically) |
| `DB_USERNAME` / `DB_PASSWORD` | `example_user` / `password` | MySQL login |
| `JWT_SECRET` | a dev key | Base64 key, at least 32 bytes. **Change it in production:** `openssl rand -base64 32` |
| `JWT_EXPIRATION_MS` | `7200000` (2 h) | How long a login lasts |
| `ADMIN_USERNAME` | `admin` | Admin login to create |
| `ADMIN_PASSWORD` | *(empty: skipped)* | When set, creates the admin user on startup if it doesn't exist yet |
| `SHOW_SQL` | `false` | Log SQL statements |

> **The admin login:** the app has no sign-up endpoint. Admins are rows in the `users` table. Start the backend once with `ADMIN_PASSWORD` set to create one. Changing the variable later does **not** change the password of an existing user.

### 2.3 Run locally

```bash
cd we-mov-backend
```

```bash
ADMIN_PASSWORD=admin123 ./mvnw spring-boot:run
```

Or build the jar and run it:

```bash
./mvnw package && ADMIN_PASSWORD=admin123 java -jar target/we-mov-backend-0.0.1-SNAPSHOT.jar
```

### 2.4 Tests

```bash
./mvnw test
```

The only automated test, `contextLoads`, starts the whole app, so MySQL must be running. The endpoints were checked by hand with curl (section 2.6).

### 2.5 API reference

Base URL: `http://<host>:8080/api`

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/auth/login` | public | Body `{"userName","password"}` → `{accessToken, expirationDuration, ...}` |
| POST | `/bus/add` | **Bearer token** | Body: `busName, busNumber (unique), busType, totalSeat, transportType` |
| GET | `/bus/all` | public | |
| POST | `/route/add` | **Bearer token** | Body: `routeName, cityFrom, cityTo, distanceInKm, transportType` |
| GET | `/route/all` | public | |
| GET | `/route/routeName?routeName=` | public | |
| GET | `/route/query?cityFrom=&cityTo=&transportType=` | public | 400 if no route matches |
| POST | `/schedule/add` | **Bearer token** | Body: `bus:{busId}, busRoute:{routeId}, departureTime, ticketPrice, discount, processingFee`. Returns a 400 error if the same bus, route and time already exist |
| GET | `/schedule/all` | public | |
| GET | `/schedule/getBusScheduleByRouteName?routeName=` | public | |
| POST | `/reservation/add` | public | Body: `customer:{customerName,mobile,email}, busSchedule:{scheduleId}, departureDate, totalSeatBooked, seatNumbers, reservationStatus, totalPrice, timestamp`. Reuses an existing customer with the same mobile or email |
| GET | `/reservation/all` | public | |
| GET | `/reservation/query?scheduleId=&departureDate=` | public | Used to show booked seats |
| GET | `/reservation/mobile/{mobile}` | public | |
| GET | `/reservation/email/{email}` | public | |

Send the token as `Authorization: Bearer <accessToken>`. Errors come back as `{"errorCode","errorMessage","devErrorMessage","timestamp"}`.

### 2.6 Smoke test with curl

```bash
B=http://localhost:8080/api
TOKEN=$(curl -s -X POST $B/auth/login -H 'Content-Type: application/json' -d '{"userName":"admin","password":"admin123"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["accessToken"])')
curl -s -X POST $B/bus/add -H 'Content-Type: application/json' -H "Authorization: Bearer $TOKEN" -d '{"busName":"Test Bus","busNumber":"TB001","busType":"AC","totalSeat":40,"transportType":"BUS"}'
curl -s "$B/bus/all"
```

The IntelliJ HTTP-client files in `api-request/` cover the other endpoints.

---

## 3. Deploying the backend

You need a server the phones can reach: a VPS with a public IP (DigitalOcean, Hetzner, AWS Lightsail, etc.) or a PaaS that supports Docker and MySQL.

### Option A: Docker Compose on a VPS (recommended)

```bash
git clone <your repo> && cd we-mov
```

```bash
cp .env.example .env && nano .env
```

```bash
docker compose up -d --build
```

```bash
docker compose logs -f backend
```

This starts MySQL, with its data in the `db_data` volume, and the backend on port 8080. The first start creates the admin user from `ADMIN_PASSWORD`. Open port 8080 in the server firewall.

### Option B: plain jar on a server

Install Java 21 and MySQL. Copy `target/we-mov-backend-0.0.1-SNAPSHOT.jar` to the server and run it with the environment variables from 2.2. Keep it running with a systemd unit:

```ini
# /etc/systemd/system/wemov.service
[Unit]
Description=WeMov backend
After=network.target mysql.service

[Service]
User=wemov
Environment=DB_URL=jdbc:mysql://localhost:3306/we_mov_db?createDatabaseIfNotExist=true
Environment=DB_USERNAME=wemov
Environment=DB_PASSWORD=...
Environment=JWT_SECRET=...
Environment=ADMIN_PASSWORD=...
ExecStart=/usr/bin/java -jar /opt/wemov/app.jar
Restart=always

[Install]
WantedBy=multi-user.target
```

### HTTPS (recommended before real use)

The app currently talks plain HTTP: the manifest allows cleartext traffic. For real users, put Nginx or Caddy in front with a domain and a free Let's Encrypt certificate. Then build the APK with an `https://` URL. You can also remove `android:usesCleartextTraffic="true"` from `AndroidManifest.xml`.

---

## 4. Mobile app

### 4.1 How it is built

| Folder | What it holds |
|---|---|
| `lib/main.dart` | App entry, theme, named routes |
| `lib/providers/app_data_provider.dart` | `ChangeNotifier` (Provider) holding state; calls the data source |
| `lib/datasource/app_data_source.dart` | **Real HTTP calls to the backend** (`baseUrl` set here) |
| `lib/datasource/dummy_data_source.dart`, `temp_db.dart` | Offline dummy data (not used) |
| `lib/pages/` | Screens: splash → select transport → search → results → seat plan → booking confirmation; admin: login, add bus/route/schedule, reservations |
| `lib/models/` | JSON models |
| `lib/utils/` | Constants (route names), helpers (token storage in `shared_preferences`) |

User flow: pick a transport type, search From/To/date, pick a schedule, choose seats, confirm the booking. Admins open the drawer and choose **Admin Login**. After logging in they can add vehicles, routes and schedules and view reservations.

### 4.2 Pointing the app at the backend

The backend URL is set **when you build**, not in the code:

```dart
const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080/api/')
```

| Where the backend runs | `API_BASE_URL` |
|---|---|
| Your laptop, app on the Android emulator | (default) `http://10.0.2.2:8080/api/` |
| Your laptop, app on a real phone on the same Wi‑Fi | `http://<laptop LAN IP>:8080/api/` (find it with `hostname -I`) |
| Deployed server | `http://<server IP or domain>:8080/api/` or `https://api.yourdomain.com/api/` |

Keep the trailing `/api/`.

### 4.3 Run in development

```bash
cd we_mov_mobile && flutter pub get
```

```bash
flutter run
```

```bash
flutter analyze
```

### 4.4 Build the release APK

```bash
flutter build apk --release --dart-define=API_BASE_URL=http://YOUR_SERVER:8080/api/
```

Output: `build/app/outputs/flutter-apk/app-release.apk`. Upload this file to Google Drive. On the phone, open it and allow "Install unknown apps".

To build smaller APKs, one per CPU type, use `flutter build apk --release --split-per-abi --dart-define=...`. Most phones need `app-arm64-v8a-release.apk`.

**Rebuild the APK whenever the server address changes**: the URL is built into the app.

### 4.5 Signing (before sharing widely or publishing)

The release build is signed with the Android **debug key** (`android/app/build.gradle.kts`). It installs fine from Drive. Two limits: the Play Store won't accept it, and an update built on another machine won't install over it. To sign with your own key:

```bash
keytool -genkey -v -keystore ~/wemov-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias wemov
```

Then add a `release` signing config in `android/app/build.gradle.kts`, reading the passwords from `android/key.properties`. Keep that file and the `.jks` out of git and back them up: losing the key means you can't update the app. See <https://docs.flutter.dev/deployment/android#sign-the-app>.

Also worth changing before publishing: `applicationId`/`namespace` is still `com.example.we_mov_mobile`.

---

## 5. Changes made in December 2026

| Change | Why |
|---|---|
| `application.properties` reads env variables, DB auto-created, SQL logging off by default | Deployable without editing code; the first run failed on "Unknown database" |
| Added `AdminUserSeeder` | There was no way to create the admin login except writing a BCrypt hash into MySQL by hand |
| Added `Dockerfile`, `docker-compose.yml`, `.env.example`, `.gitignore` (`.env`) | Server deployment |
| App: `baseUrl` from `--dart-define=API_BASE_URL` (was hardcoded `10.2.2.20`, likely a typo for `10.0.2.2`) | Point the APK at any server |
| App: reservation search by mobile now calls `reservation/mobile/{m}` (was `reservation/all/{m}`, which returned 401) | The "search by mobile" feature was broken |
| App: `INTERNET` permission and `usesCleartextTraffic` added to the main manifest | Release APKs had no network access at all (the permission was only in the debug manifest) |
| App label "WeMov" instead of `we_mov_mobile` | |
| Launcher icons renamed `.png` → `.jpg` | They are JPEG files; the release build failed with "AAPT: file failed to compile" |

## 6. Known issues and ideas

- **Seats can be double-booked.** `reservation/add` doesn't check that the seats are still free; only the app's seat map prevents it.
- **Any reservation can be read without logging in**: `/reservation/all`, `/reservation/mobile/...` and `/reservation/email/...` are public, and they return customers' phone numbers and emails. Restrict `/reservation/all` to admins before going live.
- A bad or expired token on a public GET throws from the JWT filter instead of being ignored.
- The error handler returns 401 for every unexpected error (`GlobalExceptionHandler.handleGlobalException`), and 400 for `ReservationApiException` even when it carries 409.
- `flutter analyze` shows about 170 lint warnings: unused imports, `print` calls and deprecated APIs. None are errors.
- `getAllSchedules` and `getRouteByRouteName` in `app_data_source.dart` are not implemented (not used by any screen).
