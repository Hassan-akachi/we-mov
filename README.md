# 🚌 WeMov – Transport Reservation & Seat Booking

**WeMov** is a full-stack booking app: passengers search trips, pick seats on a live seat map and book. Admins manage vehicles, routes, schedules and reservations.
It is a **Flutter** Android app talking to a **Spring Boot** REST API secured with **JWT**, deployed on Render with a PostgreSQL database.

### 📥 [Download the Android APK](https://drive.google.com/file/d/1JFIrv4gtQ89k1usutfvaq8fu_xOgdFaY/view?usp=sharing)

> **Installing:** open the APK on an Android phone and allow "Install unknown apps" when asked.
> **First launch:** the free server sleeps when idle, so the app may show *"Waking up server…"* for up to a minute.
> **Trying it as a passenger:** on the login screen tap **Sign Up**, fill in any details, then pick **Bus → Lagos → Ibadan**.

---

## 📸 Screenshots

| Waking the server | Login | Choose transport |
|:---:|:---:|:---:|
| <img src="docs/screenshots/01-splash-waking-server.png" width="220"> | <img src="docs/screenshots/02-login.png" width="220"> | <img src="docs/screenshots/03-choose-transport.png" width="220"> |

| Search | Results | Seat plan (red = booked) |
|:---:|:---:|:---:|
| <img src="docs/screenshots/04-search.png" width="220"> | <img src="docs/screenshots/05-search-results.png" width="220"> | <img src="docs/screenshots/06-seat-plan.png" width="220"> |

| Confirm booking | Admin menu | Admin: reservations |
|:---:|:---:|:---:|
| <img src="docs/screenshots/07-confirm-booking.png" width="220"> | <img src="docs/screenshots/08-admin-menu.png" width="220"> | <img src="docs/screenshots/10-reservations.png" width="220"> |

---

## 🎯 Features

**Passengers**
* Choose a transport type (bus, car, boat, airplane, train) and search by cities and date
* Live seat map showing booked and available seats
* Booking with price breakdown (ticket price, discount, processing fee)

**Admins** (JWT login)
* Add vehicles, routes and schedules
* View all reservations and search them by mobile number

**Backend**
* Server-side pricing and seat checks: a seat can't be double-booked, even by simultaneous requests (row lock on the schedule)
* Customer contact details are only visible to admins; the public seat map gets seat numbers only
* Stateless JWT authentication, BCrypt-hashed passwords, consistent JSON errors with real HTTP status codes

---

## 🏗️ Architecture

```
Flutter app (Android)
      │  HTTPS / JSON
      ▼
Spring Boot REST API  ── JWT security
      │  Spring Data JPA
      ▼
PostgreSQL (production, Aiven)  /  MySQL (local development)
```

| | Technologies |
|---|---|
| **Backend** | Java 21, Spring Boot 4, Spring Security, JWT (jjwt), Spring Data JPA / Hibernate, Maven |
| **Database** | PostgreSQL in production, MySQL locally (detected from the connection URL) |
| **Mobile** | Flutter / Dart, Provider, `http`, `shared_preferences` |
| **Deployment** | Docker, Render (free web service), Aiven PostgreSQL; Docker Compose + Caddy for a self-hosted VPS |

---

## 📡 API overview

| Method | Endpoint | Access |
|---|---|---|
| POST | `/api/auth/login` | public |
| GET | `/api/bus/all`, `/api/route/all`, `/api/schedule/all` | public |
| GET | `/api/route/query?cityFrom=&cityTo=&transportType=` | public |
| GET | `/api/schedule/getBusScheduleByRouteName?routeName=` | public |
| GET | `/api/reservation/booked-seats?scheduleId=&departureDate=` | public |
| POST | `/api/reservation/add` | public |
| POST | `/api/bus/add`, `/api/route/add`, `/api/schedule/add` | admin |
| GET | `/api/reservation/all`, `/api/reservation/mobile/{mobile}` | admin |

The full reference is in the [technical guide](TECHNICAL_GUIDE.md#25-api-reference).

---

## 🚀 Running it yourself

**Backend** (needs Java 21 and MySQL running locally):
```bash
cd we-mov-backend
ADMIN_PASSWORD=choose-one ./mvnw spring-boot:run
```

**App** (point it at your backend when building):
```bash
cd we_mov_mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/
```

**Deploying:** see the [technical guide](TECHNICAL_GUIDE.md#3-deploying-the-backend) for free hosting on Render + Aiven, or Docker Compose with HTTPS on your own server.

---

## 🗺️ Possible improvements

* Online payment and QR-code tickets
* Cancellation and refunds
* Passenger accounts with booking history
* Web dashboard for admins

---

## 👨‍💻 Author

**Hassan Sorunke**: Computer Science

## 📄 License

This project is for educational and portfolio purposes.
