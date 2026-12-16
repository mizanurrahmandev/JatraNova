# AGENTS.md

This file provides guidance to AI coding agents (Antigravity, Claude Code, Cursor, Copilot, Codex, etc.) when working in this repository. Nothing here is tool-specific. Treat it as the boundary of your task: if something is not allowed here, ask the user instead of deciding on your own.

## Rules for agents working in this repo

**Do:**
- Follow the feature-first folder structure exactly (`lib/features/<feature>/{data,domain,presentation}`, plus `lib/core` for shared code) for any new feature or file — see Architecture below. Keep each feature's Bloc, events, states, usecases, repository interface and repository implementation inside that feature. Put new files where an equivalent existing feature already lives.
- Follow the existing data flow for every new operation: data source method (sqflite) → repository method (implements an `I`-prefixed abstract repository from the domain layer, returns `Either<Failure, T>`) → usecase (also `I`-prefixed interface + impl, `@injectable`) → bloc event/state → `result.fold(...)` in the bloc. Never call the database from a bloc, widget or usecase directly.
- Use the localization system (`AppLocalizations.of(context)!.<key>`) for every user-facing string. Add every new key to **both** `lib/l10n/intl_en.arb` and `lib/l10n/intl_bn.arb` (snake_case keys). English (`en`) is the default first-launch locale; Bangla (`bn`) is selectable and persisted.
- Use `flutter_bloc` with **Bloc only** for all feature and app-wide state. Every Bloc must have separate `<name>_bloc.dart`, `<name>_event.dart` and `<name>_state.dart` files, with `Equatable` events and states. Do not create or use Cubit anywhere in this project.
- Register new injectable classes (`@injectable` / `@singleton` / `@Injectable(as: ...)` / `@module`) and rerun build_runner instead of hand-writing DI wiring.
- Run every multi-step database change (booking, seat hold, payment, handover) inside `db.transaction(...)` so it either fully succeeds or fully rolls back.
- Keep all money as integer poisha (`*_minor INTEGER`, 100 poisha = ৳1) and all SQLite timestamps as UTC epoch milliseconds (`INTEGER`); the Domain Layer uses Dart `DateTime`. Never store money as `double` or SQLite `REAL`.
- Write or update a test when you change core logic: seat hold and expiry, booking transaction, connecting-journey query, handover transaction, refund/commission calculation (see Testing).
- Match the naming and style conventions in this file over anything written in a proposal or doc when the two disagree. The code is ground truth; if the proposal and the code disagree, ask the user.

**Don't:**
- Don't run, build or launch the app (`flutter run`, `flutter build`, emulators/devices) unless the user explicitly asks. Static analysis (`flutter analyze`) and tests (`flutter test`) are fine to run proactively to verify a change.
- Don't add any networking: no REST API, no `http`, no `dio`, no Firebase, no sockets, no remote config. This is an offline demo app; all data lives in the local sqflite database. If a feature seems to need a server, ask the user first.
- Don't use Cubit or introduce a second state-management approach (`Riverpod`, `Provider`, `GetX`, `setState`-heavy screens) for feature logic. Use Bloc for app-wide and feature state. Local `StatefulWidget` state is fine only for purely visual things (text controllers, animations, tab index).
- Don't hardcode user-visible strings, and don't use localized display strings for logic (comparisons, branching, asset/icon choice). Match on enums or stable keys instead.
- Don't branch on error message strings. Branch on the `FailureType` enum from `Failure`.
- Don't hand-edit generated files: `injection.config.dart`, `app_localizations*.dart`. Change the source (`@injectable` class or `.arb` file) and regenerate.
- Don't let one feature import another feature's `data` or `presentation` layer. A feature may depend on another feature's `domain` layer (entities, repository interfaces, usecases) through DI, or on `lib/core`. Nothing else.
- Don't write raw SQL strings with user input concatenated into them. Always use `?` placeholders and `whereArgs`.
- Don't use inline `Color(0x...)` literals or hardcoded font names. Use `AppColors` and the theme text styles.
- Don't hardcode asset path strings (`'assets/...'`) inside widgets or pages. Use `AppAssets` constants. Before using a new asset, add its path to `app_assets.dart` and verify that the file exists. Never duplicate an existing asset constant.
- Don't use repeated arbitrary `SizedBox` spacing values for standard layout gaps. Use `AppSpacing` constants or pre-built gap widgets. ScreenUtil-scaled responsive dimensions (`.h`, `.w`) are exempt when the design requires them. Check `app_spacing.dart` before adding a standard layout gap; add new reusable spacing constants there only when genuinely necessary.
- Don't add new dependencies, change dependency versions or edit `pubspec.yaml` assets/fonts without checking with the user first (see the approved list under Project).
- Don't "fix" or refactor code outside the task you were given. Don't rename, move or reformat files you were not asked to touch.

## Scope boundaries (stay inside these)

- **In scope:** the **passenger app only**, as a demo with local data. Features: splash, login, register, home, search, results (direct and connecting), bus details, seat selection, passenger details and booking summary, demo payment, e-ticket with QR, my tickets, **Ticket Flex**, **Same-Operator Connecting Journey**, notifications, settings (profile, language, Demo Operator).
- **Out of scope — do not build, stub or scaffold:** operator, admin or driver/supervisor apps or dashboards; a REST API or backend; live GPS or maps; real payments; push notifications; filters, promo codes, ratings, loyalty; forgot-password; round-trip search; any language other than Bangla and English.
- If the user asks for something that touches these items, confirm first. If a task is ambiguous, ask one short question instead of guessing.

## Project

**JatraNova** — a Flutter **passenger** app for intercity bus ticketing in Bangladesh, built as a demo with a local **sqflite** database and seeded demo data. A passenger searches a trip, picks seats, pays (demo), and gets a QR ticket. Two core innovations:

1. **Ticket Flex (internal `handover` feature)** — a passenger who cannot travel can transfer an eligible direct ticket to another passenger. The operator approves (via the local Demo Operator screen), and on completion the revenue split is calculated strictly from the Original Ticket Price: **30% bus operator, 50% ticket exchanger, 20% JatraNova platform** (integer floor rounding for operator and platform, remainder to exchanger), and the seat is not wasted.
2. **Same-Operator Connecting Journey** — when no direct trip exists, the app joins two point-to-point trips of the **same operator** at a transfer hub into one journey with **one master booking, two booking legs, one demo payment, and one Master E-Ticket per passenger**.

Because there is no backend, "operator approval" is simulated by a **Demo Operator** screen under `settings`, and "another passenger" is a second seeded demo account. All sample data (trips, fares, operators, users, bookings) is demo data and must be labelled as such in the UI.

**Approved dependencies** (anything else needs the user's OK): `flutter_bloc`, `equatable`, `get_it`, `injectable` (+ `injectable_generator`, `build_runner` as dev), `dartz`, `go_router`, `sqflite`, `path`, `intl`, `flutter_localizations` (SDK), `flutter_screenutil`, `crypto` (SHA-256 hashing), `cryptography` (AES-256-GCM authenticated encryption), `flutter_secure_storage` (Android Keystore-backed encryption key storage), `shared_preferences`, `uuid`. Dev/test: `bloc_test`, `mocktail`, `sqflite_common_ffi`, `flutter_lints`. Fonts: Inter (English) and Noto Sans Bengali (Bangla), bundled as assets. *(`qr_flutter` and PDF/export packages [`pdf`, `path_provider`, `share_plus`] are not yet in `pubspec.yaml` and remain deferred until E-Ticket QR/PDF UI implementation is approved.)*

## Commands

```bash
# Install deps
flutter pub get

# Regenerate DI (injectable) code
flutter pub run build_runner build --delete-conflicting-outputs

# Regenerate localization (also runs on pub get / build)
flutter gen-l10n

# Run (single flavor, Android first) — only when the user asks
flutter run

# Lint
flutter analyze

# Tests
flutter test
```

Entry point is `lib/main.dart`: it initializes `WidgetsFlutterBinding`, opens/seeds the database, calls `configureInjection()`, then `runApp(MyApp())`. `lib/app.dart` builds `MaterialApp.router` with the theme, the locale from settings, and the router from `AppRoute`.

## Architecture

Clean Architecture, **feature-first**. Every feature owns its three layers under `lib/features/<feature>/`. Shared code lives in `lib/core`. Dependencies point inward: `presentation → domain ← data`.

```
lib/
├─ main.dart
├─ app.dart
├─ core/
│  ├─ constants/     app_assets.dart, app_constants.dart, app_spacing.dart
│  ├─ database/      app_database.dart, db_tables.dart, migrations/, seed/seed_data.dart
│  ├─ di/            injection.dart, injection.config.dart (generated), service_module.dart
│  ├─ error/         failure.dart (Failure, FailureType)
│  ├─ localization/  locale_bloc.dart, locale_event.dart, locale_state.dart, bus_type_l10n.dart
│  ├─ route/         route_config.dart (AppRoute, RoutePath)
│  ├─ theme/         app_colors.dart, app_theme.dart, app_text_styles.dart, theme_bloc.dart
│  ├─ utils/         preferences_service.dart, session_bloc.dart, app_exit_handler.dart
│  └─ widgets/       app_card, app_primary_button, app_secondary_button, app_bottom_nav_bar,
│                    app_status_badge, confirmation_dialog, login_required_dialog,
│                    main_shell_page, profile_menu_card, loading_view, empty_view, error_view
├─ l10n/             intl_en.arb, intl_bn.arb (+ generated app_localizations*.dart)
└─ features/
   ├─ authentication/       login, register, welcome, forgot password
   ├─ booking/              Bus Details, Connection Details, Seat Selection,
   │                        Dynamic Bus Layout Engine, booking domain/data & drafts
   ├─ connecting_journey/   Same-Operator Connecting Journey (innovation 2)
   ├─ handover/             Ticket Flex (internal `handover` feature, innovation 1)
   ├─ home/                 home screen, integrated Bus Search, popular routes/buses
   ├─ onboarding/           splash, onboarding slides, language selection
   ├─ saved_passengers/     Friends & Family passenger profiles
   ├─ search/               search criteria/results (direct & connecting), pickers, filter/sort
   ├─ settings/             profile, personal info, theme/language settings, Demo Operator
   └─ tickets/              my tickets, guest ticket lookup, QR token security services
```

> **Feature ownership note:** `lib/features/booking/` owns **Bus Details**, **Connection Details**, **Seat Selection**, the **Dynamic Bus Layout Engine** (`entities/bus_layout.dart`, `data/parsers/`, `data/services/`, `domain/validators/`, `presentation/widgets/seat_layout/`), and booking domain/data integration. Do not create separate `trips/` or `seat_selection/` feature folders. Physical layout JSON blueprints live in `assets/layouts/` (`non_ac_2x2.json`, `ac_business_2x1.json`, `ac_sleeper_multi_deck.json`).

Inside every feature, follow this structure. Keep the same pattern for small and large features; do not move feature files into global `src/data`, `src/domain` or `src/presentation` folders.

```
<feature>/
├─ data/
│  ├─ datasources/              # Local sqflite data sources
│  ├─ models/                   # Hand-written fromMap/toMap models
│  └─ repositories/             # Repository implementations
│     └─ <name>_repository_impl.dart
├─ domain/
│  ├─ entities/
│  ├─ repositories/             # Abstract contracts only
│  │  └─ i_<name>_repository.dart
│  └─ usecases/
│     ├─ i_<action>_usecase.dart # Usecase contract
│     └─ <action>_usecase_impl.dart
└─ presentation/
   ├─ bloc/
   │  ├─ <name>_bloc.dart
   │  ├─ <name>_event.dart
   │  └─ <name>_state.dart
   ├─ pages/
   └─ widgets/
```

Naming and dependency rules:
- Repository contract: `I<Name>Repository` in `domain/repositories/`; implementation: `<Name>RepositoryImpl` in `data/repositories/`.
- Usecase contract: `I<Action>Usecase` in `domain/usecases/`; implementation: `<Action>UsecaseImpl` in `domain/usecases/`.
- Each Bloc has its own event and state files. Use `Bloc`, not `Cubit`.
- **Strict feature ownership:** a feature's files must stay inside that same feature. For example, Home Bloc files belong in `lib/features/home/presentation/bloc/`; Auth Bloc files belong in `lib/features/authentication/presentation/bloc/`; Seat Selection and Bus/Connection Details files belong in `lib/features/booking/`. Apply this rule to every feature (`search/`, `booking/`, `tickets/`, `saved_passengers/`, etc.).
- Do not create a central `lib/bloc/`, `lib/events/`, `lib/states/`, `lib/usecases/` or `lib/repositories/` folder for feature-specific code. Do not put Home/Auth or other feature-specific Bloc files in another feature's folder.
- A feature's data layer implements its domain repository contract. The domain layer must not import the data or presentation layer.
- Keep feature-specific files inside their owning feature. Put only genuinely shared infrastructure and reusable components in `lib/core/`.

Data flow uses `dartz`'s `Either<Failure, T>` end to end instead of throwing: the data source throws or returns raw rows → the repository catches exceptions and maps them to `Failure` → the usecase passes the result through (or adds business rules) → the bloc folds it into a state → the page renders with `BlocConsumer`/`BlocBuilder`. Entities in `domain` are plain Dart and know nothing about sqflite or Flutter. Models in `data` extend or map to entities.

### State management

- **flutter_bloc** for all feature logic. Blocs are `@injectable`. Each page that needs a bloc gets it via `BlocProvider(create: (_) => getIt<...>())`.
- App-wide state (current session user and locale) must also use Blocs only (for example, `SessionBloc` and `LocaleBloc`) provided once in `lib/app.dart`. Do not use `SessionCubit`, `LocaleCubit`, or any other Cubit. The chosen locale is persisted in `shared_preferences`.
- DI is **get_it + injectable**. `lib/core/di/injection.dart` calls the generated `getIt.init()`. `service_module.dart` (`@module`) provides external singletons: the opened `Database` (`@preResolve`) and `SharedPreferences` (`@preResolve`). After adding or changing any annotated class, rerun build_runner.

### Local database (sqflite)

- One database, opened by `AppDatabase` in `lib/core/database/app_database.dart` (singleton). Enable foreign keys in `onConfigure` (`PRAGMA foreign_keys = ON`). Create tables in `onCreate`, then seed demo data in the same transaction. Schema changes go in a new numbered file under `migrations/` and a version bump — never edit an old migration.
- Table and column names are constants in `db_tables.dart`. Don't repeat string literals for table or column names in data sources.
- Main tables (20-table unified schema): `users`, `saved_passengers`, `bus_operators`, `stops`, `routes`, `trips`, `connection_rules`, `trip_seats`, `bookings`, `booking_legs`, `booking_passengers`, `demo_payments`, `tickets`, `ticket_legs`, `ticket_qr_tokens`, `ticket_cancellations`, `ticket_exchange_requests`, `ticket_exchange_history`, `ticket_revenue_splits`, `notifications`. Primary keys are `TEXT` UUIDs. There is no `app_preferences` table (`shared_preferences` is the sole preference/session store) and no `route_stops` table (trips are strictly point-to-point).
- Data sources are the **only** place that touches `Database`. They return raw rows or models, never entities with business rules applied.
- Seed data: demo operators (`bus_operators`, with `exchange_cutoff_minutes DEFAULT 120`), normalized `stops` and point-to-point `routes` including Dhaka → Rajshahi/Sylhet/Chattogram and a connecting pair Dhaka → Rangpur → Bogura on the same operator, `trips` for the next 7 days generated relative to the first launch (with `trip_seats` generated per trip; `available_seats` is derived from `trip_seats`), two demo users (for example Rahim and Karim, `avatar_key DEFAULT 'initials'`), and `connection_rules` (`min_buffer_minutes DEFAULT 30`, `max_buffer_minutes DEFAULT 240`). Keep seed code in `core/database/seed/` only.

### Dynamic Bus Layout Engine (`Layout-1A`–`Layout-1C.7`, Decision Log Section 15)

- **JSON Layout Assets (`assets/layouts/`):** Coach blueprints are bundled under `assets/layouts/` (`non_ac_2x2.json`, `ac_business_2x1.json`, `ac_sleeper_multi_deck.json`), registered in both `AppAssets` and `pubspec.yaml`, and parsed via `BusLayoutJsonParser` into deeply immutable `BusLayout` / `DeckLayout` / `LayoutElement` domain entities. Physical layout geometry must remain strictly decoupled from live trip inventory (`trip_seats`), fares, holds, and booking ownership (`BusLayoutValidator.mapSeatsToTrip` enforces 1-to-1 `seatCode` ↔ `trip_seats.seat_number` mapping). SQLite remains at `databaseVersion = 3` (no `bus_layouts`/`trips.layout_id` schema tables; operator-managed layouts and dynamic inventory beyond the 16-seat demo model remain deferred).
- **Catalog Resolution:** `@LazySingleton(as: IBusLayoutCatalog) JsonFirstBusLayoutCatalogImpl` is the production asynchronous `IBusLayoutCatalog`. Validated layouts are cached immutably in memory and concurrent in-flight requests are deduplicated (`SeatSelectionBloc` guards async loads with `_loadGeneration`). `DemoBusLayoutCatalogImpl` is **only** the approved fallback when a registered demo coach type's bundled JSON asset is genuinely missing (`layout_asset_missing`). Malformed JSON, parser failures (`parse_*`), validation failures, and bundle unavailability must fail closed without fallback; unsupported coach types return `FailureType.notFound`.
- **Renderer Architecture:** Decks dispatch through `DeckLayoutRendererRegistry` (`grid`, `position`, `hybrid`) and elements through `LayoutElementRendererRegistry` (`'seat'`/`'sleeper'` vs decorative builders with locale-aware labels via `BookingL10nMapper`). Unknown non-bookable decorative elements render safely as non-interactive `GenericDecorElementWidget`; unsupported bookable element types fail closed (`unsupported_bookable_element` / `UnsupportedBookableElementWidget`).
- **Hybrid Layout Invariants:** `DeckRenderMode.hybrid` (`HybridDeckRenderer`) renders **Grid Base + Freeform Decorative Overlay**. Bookable elements must use grid coordinates (`bookable_element_must_be_grid`); freeform elements are decorative only; mixed or missing coordinates fail validation. Grid and overlay share the exact same `HybridDeckGeometry` (`DeckLayout.canvasSize`-anchored) and uniform coordinate transformation (`scale = renderWidth / canvasWidth`). Freeform decorative elements must never overlap bookable grid seats; preserve 2D SAT rotated OBB collision checks (`LayoutRotationGeometry`) and rotated hit-test framing (`PositionDeckRenderer`).
- **Responsive Rendering & ScreenUtil Exception:** Preserve the `Layout-1C.6` bounded-metrics architecture. Practical `48.0` logical px minimum seat sizing policy applies across renderers, subject to documented geometry-cap exceptions (`DeckResponsiveSizing.maxBookableScaleFactor = 2.5` for tiny canonical boxes and `GridDeckRenderer` `maxBoostGridWidth = 480.0` under extreme weight/aspect skew). Position and Hybrid decks cap width at `480.0` logical px on tablets (expanding only via `max(480.0, minRenderWidth)` when required for `48px` seats) and center horizontally; Grid caps skew boost at `480.0` (`68.0` base reference unit max). Never expand hitboxes into neighboring seats, preserve horizontal scrolling when a deck exceeds viewport width, and do **not** introduce an unapproved global tablet page-width policy. Seat layout tiles, deck renderers, and `SeatSelectionPage` use constraint-aware `LayoutBuilder` / `MediaQuery.sizeOf` metrics (`_SeatTileMetrics`, `DeckResponsiveSizing`, `_SeatSelectionMetrics`) rather than ScreenUtil `.w`/`.h`/`.sp`/`.r` scaling (see Conventions).

### Seat holds and booking

- A seat hold on `trip_seats` supports four statuses (`available`, `held`, `booked`, `blocked` — where `blocked` is a seat unavailable for passenger booking). Holds set `status = 'held'`, `hold_expiry` (UTC epoch ms `INTEGER`), and **exactly one** owner identity (`hold_user_id` for signed-in users OR `hold_session_id` for guests persisted via `IGuestSessionStore` in `shared_preferences`; `hold_user_id` and `hold_session_id` cannot both be populated). `available`, `booked`, and `blocked` seats have no hold owner or expiry (`available` and `blocked` also have no `booking_id`). There is no background server, so expiry is **lazy**: in the same transaction that reads or books seats, treat rows with `hold_expiry < now` as free and clear them first. The countdown timer in the UI is only visual; SQLite is the authoritative source of truth. Persistent JSON booking drafts (`BookingDraftEntity` via `IBookingDraftRepository` in `shared_preferences`, no `booking_drafts` SQLite table; passenger PII in `shared_preferences` is an accepted unencrypted demo limitation) and auth-to-guest transition (`HandleBookingAuthToGuestTransitionUsecaseImpl`, which never transfers `hold_user_id` holds to guest) are implemented in Step 2D; booking confirmation, Demo Payment, and ticket issuance remain pending.
- Booking is one transaction: re-check that every target seat is still actively `'held'` and owned by the current checkout owner (`hold_user_id` or `hold_session_id`, `hold_expiry >= now`; reject expired, `'available'`, `'booked'`, `'blocked'`, or foreign-owned seats) → create `bookings` (`booking_status`: `pending_payment`, `payment_failed`, `payment_cancelled`, `confirmed`, `cancelled`, `partially_cancelled`; `payment_status`: `pending`, `paid`, `partially_refunded_demo`, `refunded_demo`; `user_id` nullable for guests with no `guest_session_id`), `booking_legs`, and immutable `booking_passengers` (`passenger_group_index` 1..4) → record `demo_payments` attempt (`idempotency_key`; retries use a new key) → on `success`, mark seats `booked` (clearing hold fields) and create one Master E-Ticket (`tickets`) per passenger (`ticket_legs` per leg) with one active `ticket_qr_tokens` record (plus `notifications` for signed-in users). If any step fails, roll back and return `FailureType.CONFLICT` (seat taken) or `FailureType.HOLD_EXPIRED`.
- Payment is a demo adapter inside the `payment` feature. It must be labelled "Demo Payment" in the UI and must never claim real settlement.

### Innovation logic

- **Ticket Flex** (`features/handover`). One atomic `db.transaction`: check eligibility (direct `issued` ticket only [`D5`], unused, not cancelled, not expired, not previously transferred [`D7B`], within `exchange_cutoff_minutes` [default 120], operator allows Ticket Flex, no active request) → enforce **`Pending → Demo Operator Approve/Reject (Settings/Profile) → Approved → Receiver Accept/Decline`** (`D6`) → on acceptance: keep `booking_passengers` immutable, set the old ticket to `revoked_exchanged`, revoke the old `ticket_qr_tokens` row, mark old `ticket_legs` `invalidated`, and create a new `tickets` row (`holder_name`, `holder_mobile`, `holder_email` from receiver) with a pre-generated encrypted `ticket_qr_tokens` row and new `ticket_legs` → record `ticket_exchange_history` and `ticket_revenue_splits` (30% operator, 50% exchanger, 20% platform on Original Ticket Price; integer floor rounding for operator/platform, remainder to exchanger in integer poisha) → write `notifications` for both users (`D8`). Sender sees only a neutral completion summary and revenue split (never receiver's new Ticket ID or QR); receiver exclusively owns the replacement ticket, which cannot be cancelled normally or transferred again (`D7A`/`D7B`). Any failure rolls everything back. Rounding lives in one pure function (`handover_calculator.dart`) and is unit-tested.
- **Cancellation & Demo Refund (`D1`–`D4`):** Authenticated users only (`D1`), cancelling one passenger's Master E-Ticket at a time (`D3`; both legs together on connecting using Leg 1 departure, sibling passengers valid under `partially_cancelled`), blocked while a Ticket Flex request is `pending` or `approved` (`D4`), with manual `Simulate Demo Refund Completion` on Refund Status and aggregate integer-poisha `bookings.payment_status` calculation (`D2`: `completedRefundMinor == 0` → `paid`, `0 < sum < paid` → `partially_refunded_demo`, `sum == paid` with `paid > 0` → `refunded_demo`).
- **Demo Operator approval:** the Demo Operator screen in `settings` lists pending requests and lets the user Approve or Reject. It only changes `ticket_exchange_requests.status`; it is not an operator app.
- **Connecting Journey** (`features/connecting_journey`). Offer a connection only when a single query/usecase confirms **all four**: (1) both point-to-point trips belong to the same operator, (2) trip 1 ends at the hub and trip 2 starts at the same hub, (3) the wait between arrival and departure is between `min_buffer_minutes` (default 30) and `max_buffer_minutes` (default 240) from `connection_rules`, (4) both legs have enough free seats. Direct trips are always shown first. Booking creates one master booking with two `booking_legs`, one demo payment, and one Master E-Ticket per passenger (`ticket_legs` tracks independent per-leg boarding status: `pending`, `boarded`, `missed` with `missed_at`, `cancelled`, `invalidated`; missing an earlier leg does not automatically invalidate a later leg; Master ticket becomes `used` when all legs are boarded, `partially_used` when some boarded and some missed, `expired` when all legs missed). Never label a connection "guaranteed" before both legs are confirmed.

### Localization

Uses Flutter's built-in `gen-l10n` (config in `l10n.yaml`), not `easy_localization`. Sources are `lib/l10n/intl_en.arb` and `lib/l10n/intl_bn.arb`; English (`en`) is the default first-launch locale, and Bangla (`bn`) is selectable on first launch and in Settings at any time (no restart). Use `intl` for date, number and BDT (`৳`) formatting so it follows the locale; Bangla digits are an optional setting. Stops, routes and operators store both `name_bn` and `name_en`; pick the right one by locale in the repository or mapper, not in widgets. Errors map to localized text through `FailureType`, never through raw messages.

### Error handling

`Failure` and `FailureType` live in `lib/core/error/failure.dart`. Types: `DATABASE`, `NOT_FOUND`, `VALIDATION`, `CONFLICT`, `HOLD_EXPIRED`, `NOT_ELIGIBLE`, `UNAUTHORIZED`, `UNKNOWN`. Repositories catch database exceptions and return `Left(Failure)`. Pages show failures through the shared `ErrorView`, empty results through `EmptyView`, and waiting through `LoadingView`. Every screen that loads data must handle loading, empty, error and success states.

### Navigation

`go_router`-based, via an injectable singleton `AppRoute` in `lib/core/route/route_config.dart` that exposes `.router`, consumed as `MaterialApp.router(routerConfig: getIt<AppRoute>().router)`. Path constants live in the `RoutePath` class at the bottom of the same file. Pass typed objects through `GoRouterState.extra` or path/query parameters. The three primary destinations (**Home** [`/guest-home` and `/home`], **My Tickets** [`/my-tickets`], and **Profile** [`/profile`]) are hosted in a `StatefulShellRoute.indexedStack` inside `MainShellPage` (`lib/core/widgets/main_shell_page.dart`), which owns the single `Scaffold`, the presentation-only `AppBottomNavBar` (`Key('app_bottom_nav')`), and centralized Android system-back handling (`PopScope`: pop active nested branch if possible → switch non-Home tab roots back to Home → invoke `IAppExitHandler.exitApp()` at Home root). All secondary flows (auth, search/results, bus/connection details, seat selection, booking/checkout, profile subpages, notifications, connecting journey, exchange) sit on `_rootNavigatorKey` (`parentNavigatorKey`) above `MainShellPage` so the bottom navigation bar is hidden. `AppRoute.redirect` normalizes authenticated users on `/guest-home` to `/home` and redirects unauthenticated users on `_protectedRoutes` (including `/home`) to `RoutePath.login`, while `My Tickets` and `Profile` remain public at the navigation level and enforce login individually on account-dependent actions.

### Security and demo data

- Passwords are never stored in plain text: salted SHA-256 via `crypto` (demo-grade; do not describe it as production security). The logged-in user id is kept in `shared_preferences`.
- QR tokens are cryptographically secure random opaque values encrypted with AES-256-GCM before local recovery storage (`encrypted_token` and `key_version` nullable columns implemented on `ticket_qr_tokens` in Schema `v3`, while `tickets` remains unchanged; Step 2C QR security services `IQrTokenGenerator`, `IQrMasterKeyStore`, `IQrTokenCipher`, and `IQrTokenService` are implemented under `lib/features/tickets/` with fail-closed key recovery; booking confirmation, ticket issuance, QR display UI, PDF export, and physical-device Android Keystore restart verification remain pending; keys kept strictly in secure key storage via `flutter_secure_storage`, never SQLite or `shared_preferences`), paired with a SHA-256 verification hash (`token_hash` on `ticket_qr_tokens`). Never put passenger names, phone numbers, ticket numbers, database UUIDs, `token_hash`, or other personal data in a QR payload. A ticket is valid only if its active token matches an `active` QR record for an `issued` ticket in the database.
- Mark demo data and demo payment clearly in the UI. Do not present sample schedules as real inventory.

### Testing

Establish and follow this pattern: repository and data source tests use `sqflite_common_ffi` with an **in-memory** database and the real schema/seed; blocs are tested with `bloc_test` and `mocktail` (mock the usecase); pure logic (`handover_calculator`, connection checks, validators) gets plain unit tests. Priority test cases: seat hold expiry, two users choosing the same seat, booking rollback on failure, connecting query (same operator, hub, buffer limits, seats on both legs), handover happy path, ineligible ticket, duplicate handover request, and both locales rendering without missing keys.

## Conventions

- Naming: `snake_case` files and folders, `PascalCase` classes, `lowerCamelCase` members. Abstract repository and usecase interfaces are `I`-prefixed (for example `IAuthRepository`, `IBookTripUsecase`) and implemented by `<Name>Impl`. Pages end with `_page.dart`, blocs with `_bloc.dart`.
- Models are hand-written `fromMap`/`toMap` classes. There is no `json_serializable` and no generated model files. Only DI uses build_runner output.
- Colors live in `AppColors` (`lib/core/theme/app_colors.dart`) as `Color` constants from the design system: primary `#123B70`, secondary `#1976D2`, accent `#14BBA6`, `ctaNavy` `#092854`, hero gradient `#0A2E6E` → `#1976D2`, success `#22C55E`, warning `#F59E0B`, error `#EF4444`, handover accent orange, connecting-journey accent violet, plus paired Light/Dark surface, border (`lightCardBorder` `#E2E8F0` / `darkCardBorder` `#263552`), and text (`lightTextPrimary`/`Secondary`/`Muted` and `darkTextPrimary`/`Secondary`/`Muted`) tokens. Reuse a canonical entry or add one; never inline a color literal.
- Themes and typography live in `AppTheme` (`lib/core/theme/app_theme.dart`) and `AppTextStyles` (`lib/core/theme/app_text_styles.dart`). Prefer `Theme.of(context).colorScheme`, `Theme.of(context).textTheme`, and `AppTextStyles.*(context)` helpers over hardcoded styles; cards default to solid surface, crisp 1px border (`outline`), `elevation: 0`, and zero shadow.
- Asset paths live in `AppAssets` (`lib/core/constants/app_assets.dart`). Always use `AppAssets.<constant>` for image, illustration, and background references. Never hardcode asset path strings inside widgets or pages. When a new asset is added, register it in both `AppAssets` and `pubspec.yaml`.
- Standard layout spacing values live in `AppSpacing` (`lib/core/constants/app_spacing.dart`). Use `AppSpacing` constants (xs/sm/md/lg/xl/xxl/xxxl) for standard gaps between elements. Use the pre-built `SizedBox` helpers (`AppSpacing.verticalMd`, `AppSpacing.horizontalXl`, etc.) where ScreenUtil responsive scaling is not required. Preserve custom dimensions only when justified by the reference design. Do not replace intentional design-specific dimensions (image sizes, button heights, border radii, ScreenUtil `.h`/`.w` responsive values) with spacing constants.
- **ScreenUtil Exception (`Layout-1C.6`):** While `ScreenUtilInit` remains initialized at the application root for general screens, the Dynamic Bus Layout Engine and Seat Selection responsive rendering (`SeatLayoutTileWidget`, `DeckResponsiveSizing`, `GridDeckRenderer`, `PositionDeckRenderer`, `HybridDeckRenderer`, `MultiDeckBusLayoutRenderer`, and `SeatSelectionPage`) intentionally use constraint-aware `LayoutBuilder` / `MediaQuery.sizeOf` bounded metrics instead of unconditional `.w`, `.h`, `.sp`, and `.r` scaling to avoid tablet bloat and preserve `>= 48px` seat targets and `480px` deck caps. Remaining shared-widget ScreenUtil cleanup is deferred.
- UI: Light, Dark, and System theme support, card-based layouts with rounded corners, large tap targets, 3-item bottom navigation (Home, My Tickets, Profile) with Bus Search integrated on Home. Shared widgets (button, text field, card, bottom nav, modal, notification tile) are built once in `lib/core/widgets` and reused by every feature.
- Debug logging uses `dart:developer`'s `log(...)`. No `print`.
- Comments explain *why*, not *what*. Keep functions small and keep business rules in usecases or pure functions, not in widgets or data sources.
