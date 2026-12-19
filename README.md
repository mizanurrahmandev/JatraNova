# 🚌 JatraNova — Smart Offline Bus Ticketing App

**JatraNova** is a Flutter-based offline bus ticketing application designed to simplify the passenger journey through a modern, user-friendly, and locally managed booking experience.

The application demonstrates a complete digital bus ticketing workflow, including seat selection, passenger management, demo payment, electronic tickets, QR-based ticket verification, ticket cancellation, Ticket Flex, Transit journeys, and journey tracking.

> **Project Type:** Academic / Portfolio Project  
> **Platform:** Android  
> **Development Approach:** Offline-first  
> **Status:** Feature implementation completed; physical-device verification and release preparation remain.

---

## ✨ Key Features

### 🏠 Passenger Experience
- Modern and responsive user interface.
- Light, Dark, and System theme support.
- English and Bangla language support.
- Guest browsing and booking experience.
- Centralized navigation for Home, My Tickets, and Profile.

### 🎫 Bus Booking
- Search available bus journeys.
- View bus and journey information.
- Interactive seat selection.
- Passenger information management.
- Optional Booking Review screen.
- Demo payment workflow.
- Automatic electronic ticket generation.

### 🔄 Ticket Flex
Ticket Flex demonstrates a controlled ticket transfer workflow between registered users.

- Create Ticket Flex requests.
- Demo Operator approval or rejection.
- Receiver acceptance or decline.
- Automatic replacement ticket generation.
- Revenue distribution:
  - 30% — Operator
  - 50% — Exchanger
  - 20% — Platform

### 🔀 Transit Journey
Transit allows passengers to complete a journey through two connected bus legs.

- Same-operator journey connections.
- Transfer hub compatibility validation.
- Transfer waiting-time validation.
- Combined booking and payment.
- Independent progress tracking for each leg.
- Unified Master E-Ticket.

### 📍 Journey Tracking
- Offline simulated journey tracking.
- Visual journey progress map.
- Journey stage timeline.
- Estimated arrival information.
- Simulated delay support.
- Separate progress for Transit legs.
- Local journey notifications for authenticated passengers.

**Note:** Journey Tracking is a local simulation, not a real-time GPS tracking system.

### 🎟️ E-Ticket & Security
- QR-based E-Ticket display.
- Ticket details and booking history.
- Ticket cancellation and demo refund calculation.
- Screenshot protection on the E-Ticket screen for supported Android capture mechanisms.
- Session-aware access control.
- Guest ticket lookup with verification.

---

## 🛠️ Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform UI framework |
| Dart | Application programming language |
| BLoC | State management |
| Clean Architecture | Application architecture |
| GetIt / Injectable | Dependency injection |
| GoRouter | Navigation and route management |
| SQLite (sqflite) | Local database |
| SharedPreferences | Local preference and deduplication storage |
| CustomPainter | Offline schematic journey map |
| MethodChannel | Android native integrations |
| Git & GitHub | Version control |

---

## 🏗️ Architecture

JatraNova follows a **Feature-First Clean Architecture** approach.

The project separates business logic, data handling, and presentation responsibilities.

```text
lib/
├── core/
│   ├── database/
│   ├── di/
│   ├── routing/
│   ├── theme/
│   ├── localization/
│   ├── widgets/
│   └── services/
│
├── features/
│   ├── authentication/
│   ├── home/
│   ├── search/
│   ├── booking/
│   ├── tickets/
│   ├── ticket_flex/
│   ├── transit/
│   ├── journey_tracking/
│   ├── notifications/
│   └── profile/
│
└── main.dart
```

Each feature maintains separation between:

- **Presentation:** Pages, widgets, BLoC, events, and states.
- **Domain:** Entities, repositories, and use cases.
- **Data:** Models, local data sources, and repository implementations.

---

## 🔄 Booking Workflow

```text
Home
  ↓
Search Results
  ↓
Bus Details (Optional)
  ↓
Seat Selection
  ↓
Passenger Details
  ↓
Booking Review (Optional)
  ↓
Demo Payment
  ↓
Booking Confirmation
  ↓
Master E-Ticket + QR
```

The booking flow supports both registered and guest passengers, subject to the application's access rules.

---

## 🔐 Security & Data Management

- Local SQLite database.
- No remote backend dependency.
- Session-aware feature access.
- Guest and authenticated user separation.
- Ownership validation for sensitive ticket actions.
- Transaction-based booking and ticket operations.
- Five-minute seat reservation hold.
- Encrypted QR token storage.
- Android E-Ticket screenshot protection.

---

## 🧪 Testing & Quality Assurance

The project uses multiple testing approaches:

- Unit testing
- Widget testing
- BLoC testing
- Repository and data-layer testing
- SQLite integration testing
- Route and navigation testing
- Session-isolation testing
- Security and eligibility validation

**Latest reported verification:**

| Check | Result |
|---|---|
| Automated Flutter tests | 982 passed |
| Flutter Analyze | No issues reported |
| Debug APK build | Successful |
| Physical-device verification | Pending |

*These results reflect the latest implementation report, not an independent verification of the repository.*

---

## 🚀 Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or VS Code
- Android Emulator or physical Android device

### Installation

**1. Clone the repository**

```bash
git clone https://github.com/YOUR_USERNAME/jatranova.git
```

**2. Navigate to the project directory**

```bash
cd jatranova
```

**3. Install dependencies**

```bash
flutter pub get
```

**4. Run the application**

```bash
flutter run
```

**5. Run automated tests**

```bash
flutter test -j 2
```

**6. Build a debug APK**

```bash
flutter build apk --debug
```

---

## ⚠️ Project Limitations

JatraNova is an offline-first academic and portfolio project.

- No live backend or cloud synchronization.
- No real payment gateway integration.
- No real-time GPS tracking.
- Ticket Flex uses a simulated operator workflow.
- Notifications are locally generated.
- Android-specific screenshot protection does not prevent every possible external capture method.

All booking, payment, refund, and operator workflows are intended for demonstration purposes.

---

## 🎯 Project Goals

The main goals of JatraNova are to:

- Demonstrate practical Flutter application development.
- Apply BLoC and Clean Architecture in a real-world-style project.
- Implement reliable local database transactions.
- Build complex booking and ticket-management workflows.
- Explore session isolation and application security.
- Deliver a polished and accessible passenger experience.

---

## 👨‍💻 Developer

**Md Mizanur Rahman**

Flutter Developer | Computer Technology Student

- GitHub: https://github.com/mizanurrahmandev
- Portfolio: https://mizanurrahmandev.github.io/mizanur-rahman-portfolio/

---

## 📄 License

This project is developed for academic and portfolio purposes.

---

<p align="center">
  <b>JatraNova — Your Journey, Connected.</b>
  <br/>
  Made with Flutter 💙
</p>
