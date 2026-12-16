# JatraNova --- Technical Requirements Specification

**Passenger Mobile Application · Local Demo · Version 1.1 · 24 November
2026**

## 1\. Purpose and Authority

This document defines technical implementation requirements for
JatraNova Passenger App. The updated **Project Flow** is the product
behaviour source; the separate **Database Design** file defines the
proposed SQLite schema. Do not modify the AGENTS/Agent Role file as part
of this document.

## 2\. Scope

### Included

* Passenger mobile app only.
* Flutter/Dart, offline-first local demo.
* SQLite through `sqflite`.
* BLoC only; feature-first Clean Architecture.
* English and Bangla localization; English default on first launch.
* Guest and signed-in flows.
* Home-integrated Bus Search (with separate Search Results screen), direct booking, same-operator two-leg connecting
booking.
* Local demo payment, E-Ticket QR and Download Ticket.
* Guest Ticket Lookup (Ticket Number + Mobile Number); signed-in My Tickets.
* Saved Friends/Family profiles for signed-in multi-passenger booking.
* Ticket Flex demo, local notifications, Profile & app preferences (Light/Dark/System theme, English/Bangla language).
* Simulated journey progress from local data.

### Excluded

* Operator/admin/driver apps.
* Backend/API/Firebase/cloud database.
* Real payment gateway, money transfer or refund.
* OTP, SMS/email verification or real recovery service.
* Push notifications, live GPS or dispatch integration.
* Real operator approval or settlement.
* Unapproved features outside the Project Flow.

## 3\. Approved Technology Direction

\---

Concern                             Requirement

\---

Framework/language                  Flutter / Dart

State management                    `flutter\_bloc` with `Bloc`; no
Cubit

Equality                            `equatable`

Architecture                        Feature-first Clean Architecture

Database                            `sqflite` + `path`

DI                                  `get\_it`;
`injectable`/`build\_runner` where
approved

Result handling                     `dartz` where already adopted

Navigation                          Choose `go\_router` or Navigator and
use consistently

Localization                        `flutter\_localizations` + `intl`

Responsive UI                       `flutter\_screenutil`

QR                                  `qr\_flutter` *(deferred to E-Ticket UI phase; not yet in `pubspec.yaml`)*

IDs                                 `uuid`

Preferences & Checkout Draft        `shared\_preferences` for non-sensitive preferences, session pointers, AND persistent Booking Draft JSON + Guest Session ID (`Phase 2.4C Decision 1`, unencrypted demo limitation for draft PII; never store passwords/hashes or encryption keys)

Security & Encrypted QR Tokens      `crypto` (`3.0.8`, `SHA-256` verification digest); **`cryptography`** (`^2.9.0`, `AES-256-GCM`) and **`flutter\_secure\_storage`** (`^11.2.0`, secure key storage with `AndroidOptions(resetOnError: false, migrateWithBackup: false)`) installed in `pubspec.yaml` (`Phase 2.4C Decision 6`, Step 2A; `android:allowBackup="false"` in `AndroidManifest.xml` per `Decision 7`; `AGENTS.md` aligned); SQLite **Schema `v3`** (`migration_v3.dart`, nullable `encrypted_token` and `key_version` on `ticket_qr_tokens`) **implemented** in Step 2B; Step 2C QR security services (`IQrTokenGenerator`, `IQrMasterKeyStore`, `IQrTokenCipher`, `IQrTokenService`) **implemented** in `lib/features/tickets/` and verified via unit + in-memory SQLite + mock secure-storage tests. **Booking confirmation, ticket issuance (`ticket_qr_tokens` row persistence), QR display UI, PDF export, and physical-device Android Keystore restart verification remain pending.**

Tests                               `flutter\_test`, `bloc\_test`,
`mocktail`, `sqflite\_common\_ffi`

## Lints                               `flutter\_lints`

Do not add packages outside the approved dependency list without
explaining the need and obtaining approval. A PDF/export dependency for
Download Ticket requires approval if not already approved. Check package
compatibility with the installed Flutter/Dart SDK; do not hardcode
arbitrary versions.

## 4\. Mandatory Feature-First Folder Ownership

Feature-specific files must stay inside their own feature. Do not create
global feature-specific folders such as `lib/bloc/`, `lib/events/`,
`lib/states/`, `lib/usecases/`, or `lib/repositories/`.

``` text
lib/
  core/
    constants/
    database/
    di/
    error/
    localization/
    route/
    theme/
    utils/
    widgets/
  l10n/
    intl_en.arb, intl_bn.arb (+ generated app_localizations*.dart)
  features/
    authentication/
    booking/          # Owns Bus Details, Connection Details, Seat Selection,
                      # Dynamic Bus Layout Engine & booking domain/data/drafts
      data/datasources/
      data/models/
      data/parsers/
      data/repositories/
      data/services/
      domain/entities/
      domain/repositories/
      domain/services/
      domain/usecases/
      domain/validators/
      presentation/bloc/
      presentation/pages/
      presentation/widgets/
    connecting_journey/
    handover/
    home/
    onboarding/
    saved_passengers/
    search/
    settings/
    tickets/
```

*(Bundled physical coach layout JSON blueprints live under `assets/layouts/` and are registered in `AppAssets` and `pubspec.yaml`.)*

Each feature owns its BLoC, Event, State, pages, widgets, use cases,
repository interface/implementation, models and data sources. `core/` is
only for shared infrastructure and genuinely reusable components.

### Naming

* Interface: `IAuthRepository`
* Implementation: `AuthRepositoryImpl`
* Use case interface: `ILoginUsecase`
* Implementation: `LoginUsecaseImpl`
* Separate BLoC files: `<feature>\_bloc.dart`, `<feature>\_event.dart`,
`<feature>\_state.dart`
* Use `Equatable` for events/states where appropriate.
* Use `Bloc` classes only; never introduce Cubit.

## 5\. Startup and Session

### First launch

1. Initialize Flutter and dependency injection.
2. Initialize/migrate SQLite and safely seed reference demo data.
3. Read local preferences.
4. Show Splash.
5. Show Onboarding and Language Selection only if
`onboarding\_completed` is false.
6. English is selected by default; Bangla remains selectable.
7. Show Welcome Choice: Login, Create Account or Continue as Guest.
8. Persist onboarding completion and selected language.

### Second and later launches

* Open Home directly; do not automatically show Onboarding, Language
Selection or Welcome Choice again.
* Restore a valid local signed-in session and show signed-in Home.
* Without a signed-in session, show Guest Home directly.
* Apply saved language automatically.
* Keep Login/Create Account accessible through account actions and
protected-feature prompts.

## 6\. Authentication and Access

* Authentication is local demo behaviour only.
* Never store plaintext passwords.
* Do not silently convert a guest into a registered user.
* Protected features show Login Required with Login and Create
Account.
* Preserve search/booking context when prompting login for an
account-only feature.
* Do not force login during an otherwise permitted guest ticket
purchase.

## 7\. Permission Matrix and Navigation Architecture

### Bottom Navigation & Home-Integrated Search

* Bottom Navigation contains exactly **three** items for both Guest and signed-in users: **Home**, **My Tickets**, and **Profile**.
* **Search** is removed from Bottom Navigation and there is no separate Search landing screen; the Bus Search form (Origin, Destination, Journey Date, Passenger Count, Search Buses action) is integrated into the **Home Screen** using the existing `SearchBloc` and data sources without duplication.
* Location selection may use an existing dedicated selection screen, modal, or bottom sheet; **Search Results** remains a separate screen.
* Home retains Popular Routes, Popular Buses, Available Seats, Connecting Journey, and Ticket Flex content.
* **My Tickets** and **Profile** are **public routes** at the navigation level (never replace `Profile` with `Login` for guests). Account-dependent actions inside them enforce authentication individually and preserve guest app preferences across login and logout.

Capability                                         Guest   Signed-in

\---

Home-integrated search, results and bus details      Yes         Yes
Seat selection                                       Yes         Yes
Buy ticket with demo payment                         Yes         Yes
Enter passenger details manually                     Yes         Yes
Purchase confirmation                                Yes         Yes
My Tickets navigation & Guest Ticket Lookup (Ticket Number + Mobile Number) Yes Yes
Signed-in My Tickets list/history                     No         Yes
Profile navigation & app preferences (Theme, Language, Notification Preferences, Help, About, Legal, Login/Register) Yes Yes
Personal Information, Saved Passengers & Account Management No   Yes
Ticket Flex actions                                 No         Yes
Ticket Cancellation (authenticated owner only, `D1`) No         Yes
Account notification inbox                           No         Yes
Other account-only actions                Login required         Yes

Guest Ticket Lookup must require **both** trimmed Ticket Number and normalized Bangladesh Mobile Number (`AuthInputNormalizer`) matching the same ticket record, must return only that valid matching ticket's details, E-Ticket, and QR Code, must never expose another passenger's ticket by Ticket Number alone, must never reveal whether a ticket exists when lookup fails, and must never expose a browsable ticket list or history.

## 8\. Booking and Passenger Rules (`BK-01`–`BK-05`)

* **Implementation Status (`Phase 2.4` & `Layout-1A`–`Layout-1C.7`):** Booking decisions `BK-01`–`BK-05`, Phase 2.4C Checkout/Payment/QR decisions (**Decisions 1–8**), and Dynamic Bus Layout Engine decisions (**`BLE-01`–`BLE-11`** in `JatraNova_Decision_Log.md` Section 15) are **approved**. Phase 2.4A Step 1 (Trip Details, Connection Details, and Transactional Seat Hold Domain & Data layers), Phase 2.4B Step 1 (Bus Details, Connection Details, initial Seat Selection BLoC/UI, and Home/Search/Route integration), **`Layout-1A` through `Layout-1C.7`** (Dynamic Bus Layout Engine domain schema, JSON parser/assets, registries, JSON-first catalog, Grid/Position/Hybrid/Multi-Deck renderers, `Layout-1C.6` responsive sizing, and `Layout-1C.7` integration verification), Phase 2.4C Step 2A (security dependencies + `android:allowBackup="false"` + `AGENTS.md` alignment), Phase 2.4C Step 2B (SQLite Schema `v3` adding nullable `encrypted_token` and `key_version` to `ticket_qr_tokens`, leaving `tickets` unmodified), Phase 2.4C Step 2C (QR token security services under `lib/features/tickets/`), and Phase 2.4C Step 2D (persistent Guest Session ID via `IGuestSessionStore` + `BookingHoldOwnerProviderImpl`, JSON `SharedPreferences` Booking Draft persistence via `IBookingDraftRepository`, atomic SQLite hold-validated draft restoration via `IRestoreBookingDraftUsecase`, and Auth-to-Guest transition foundation via `IHandleBookingAuthToGuestTransitionUsecase`) are **implemented**. Passenger Information UI, Booking Review UI, Demo Payment UI/transaction, Booking Confirmation UI & atomic ticket issuance, E-Ticket Viewer/QR/PDF UI, and physical-device Keystore restart verification remain **pending**.

### Dynamic Bus Layout Engine (`Layout-1A`–`Layout-1C.7`, `JatraNova_Decision_Log.md` Section 15)

* **Completed Milestones (`BLE-01`–`BLE-11`):**
  1. **Layout-1A:** Versioned immutable domain models (`BusLayout`, `DeckLayout`, `GridDeckConfig`, `LayoutCanvasSize`, `LayoutElement`, `LayoutRendererKind`, `DeckRenderMode`).
  2. **Layout-1B:** Versioned JSON schema (`schema_version = 1`), handwritten type-safe `BusLayoutJsonParser`, validation integration (`BusLayoutValidator`), `BundledLayoutAssetLoader`, and bundled physical assets (`assets/layouts/non_ac_2x2.json`, `ac_business_2x1.json`, `ac_sleeper_multi_deck.json`).
  3. **Layout-1C.1:** Compile-time `DeckLayoutRendererRegistry` and `LayoutElementRendererRegistry`, locale-aware `BookingL10nMapper` resolution, and non-mutating `deckOrder` sorting in `MultiDeckBusLayoutRenderer`.
  4. **Layout-1C.2:** JSON-first asynchronous `IBusLayoutCatalog` (`JsonFirstBusLayoutCatalogImpl`) with DI wiring and monotonic `_loadGeneration` guard in `SeatSelectionBloc`.
  5. **Layout-1C.3:** Weighted columns (`columnWeights`), `rowGap`/`columnGap`, `cellAspectRatio` (`width / height`), and `rowSpan`/`colSpan` validation + rendering in `BusLayoutValidator` and `GridDeckRenderer`.
  6. **Layout-1C.4:** Shared rotated-rectangle geometry (`LayoutRotationGeometry`), rotated canvas/OBB validation, rotated hit-test framing in `PositionDeckRenderer`, and `LayoutVisualOrientation` support (`standard`, `forward`, `vertical`, `horizontal`).
  7. **Layout-1C.5:** Composite `HybridDeckRenderer` (`Grid Base + Freeform Decorative Overlay`) and `DeckRenderMode.hybrid` registration with deterministic coordinate classification (`classifyHybridElement`).
  8. **Layout-1C.5.2:** Pure-Dart `HybridDeckGeometry` (`DeckLayout.canvasSize`-anchored tracks and uniform `renderWidth / canvasWidth` transform) shared between `BusLayoutValidator` and `HybridDeckRenderer`, plus SAT OBB cross-layer collision validation.
  9. **Layout-1C.6 (Steps 1–3):** Constraint-aware tile metrics (`_SeatTileMetrics`), `TextPainter`-bounded labels, `DeckResponsiveSizing` (`480px` Position/Hybrid cap, `48px` seat target, horizontal centering), and `_SeatSelectionMetrics` bounded `SeatSelectionPage` chrome.
  10. **Layout-1C.7 (Step 1):** End-to-end integration and BLoC regression verification (`booking_flow_integration_test.dart`, `seat_selection_bloc_test.dart`) covering direct `ac_business` 2+1 JSON resolution, `ThemeMode.system`, EN/BN, connecting hold resumption, fail-closed `ErrorView` + Retry recovery, and per-leg active deck index preservation.
* **JSON-First Catalog Specification (`BLE-02`–`BLE-04`):** `IBusLayoutCatalog` resolves coach layouts asynchronously via `JsonFirstBusLayoutCatalogImpl`, reading bundled JSON assets under `assets/layouts/` as the primary source, caching validated `BusLayout` objects immutably in memory, and deduplicating concurrent in-flight requests. Fallback to `DemoBusLayoutCatalogImpl` is permitted **only** when a registered demo coach type has a genuinely missing asset (`layout_asset_missing`, never cached as JSON). Malformed JSON, parser failures, validation errors, and bundle unavailability fail closed without fallback, and unsupported coach types return `FailureType.notFound`. Physical layout definitions remain strictly decoupled from live SQLite trip inventory.
* **Renderer and Validation Specification (`BLE-05`–`BLE-09`):**
  * `GridDeckRenderer` supports `columnWeights` (normalized against `maxWeight`), `rowGap`/`columnGap`, `cellAspectRatio`, and `rowSpan`/`colSpan`, with `BusLayoutValidator` enforcing bounds and full-span cell occupancy.
  * `PositionDeckRenderer` supports rotated elements (`LayoutRotationGeometry` rotated AABB bounds, 2D SAT OBB overlap checks, `OverflowBox` + `Transform.rotate` hit-test framing) and visual orientations (`standard`, `forward`, `vertical`, `horizontal`).
  * `MultiDeckBusLayoutRenderer` orders decks by `deckOrder` and renders localized deck tabs via `DeckLayoutRendererRegistry`.
  * `HybridDeckRenderer` implements `Grid Base + Freeform Decorative Overlay` inside a single `HybridDeckGeometry` canvas-anchored coordinate space (`scale = renderWidth / canvasWidth`), rejecting ambiguous or missing coordinates and freeform bookable elements (`bookable_element_must_be_grid`), and validating cross-layer SAT OBB non-overlap between bookable grid seats and non-empty freeform decorative elements.
  * `BookingL10nMapper` resolves localized deck/element labels (`localizedNames`/`localizedLabels` with `AppLocalizations` fallback); unknown non-bookable decorative elements render safely via non-interactive `GenericDecorElementWidget`, whereas unsupported bookable elements fail closed (`unsupported_bookable_element` / `UnsupportedBookableElementWidget`).
* **Database and Inventory Boundaries (`BLE-11`):** SQLite remains at `databaseVersion = 3` with the existing 20-table design. No `bus_layouts`, `deck_layouts`, or `layout_elements` tables and no `trips.layout_id` column exist (`v4+` layout schema, operator-managed dynamic layouts, backend layout management, and inventory beyond the seeded 16-seat model remain **deferred / out of scope**). Live seat availability, holds, and booking ownership remain SQLite-authoritative in `trip_seats`; physical JSON `seatCode` values map 1-to-1 to `trip_seats.seat_number` via `BusLayoutValidator.mapSeatsToTrip`, preserving all existing seat hold and booking rules unchanged.

### Seat Count & Infants (`BK-01`)

* `PassengerBreakdown.seatCount` includes **adults + children only** (range `1..4`, max `4` seat-occupying passengers).
* Infants (`infantsRequireSeat = false`) remain separately represented in Search (`PassengerBreakdown.infants`) and Booking summaries, do not occupy seats, do not receive Passenger Forms or E-Tickets, and do not create `booking_passengers` rows.
* Home Search displays seat-occupying passenger count separately from accompanying infant count; Booking passenger form count and selected seat count must always remain consistent.

### Signed-in (`BK-02`)

* Prefill Passenger 1 (`passenger_group_index = 1`) from the signed-in user's profile (`IGetUserByIdUsecase` + `UserEntity`: `fullName`, `mobile`, optional `email`) with **all three fields read-only** during booking (`saved_passenger_id = NULL`).
* Do not duplicate account-holder information as a Saved Passenger (`SP-03`).
* One account holder is one passenger by default.
* Each additional seat (`2..seatCount`) requires a separate saved Friend/Family passenger profile (`saved_passengers` via `IGetSavedPassengersUsecase`); never select the same saved passenger for multiple seats in one booking.
* Each seat maps to exactly one passenger and that passenger's own details.
* `booking_passengers` stores independent booking-time snapshots (`passenger_name`, `passenger_mobile`, `passenger_email`) with `saved_passenger_id` (`ON DELETE SET NULL`), so later Edit Profile updates or Saved Passenger edits/deletions never modify previously created bookings or tickets.

### Saved Passengers (`features/saved_passengers/`, `SP-01`–`SP-07`)

* **Implementation Status (`Phase 2.3`):** Database `v2` migration (`migration_v2.dart`), Saved Passengers Domain & Data layers (`features/saved_passengers/{domain,data}` + DI), Saved Passengers BLoC (`SavedPassengersBloc`), Saved Passengers UI (`SavedPassengersPage`, `AddSavedPassengerPage`, `EditSavedPassengerPage`), English/Bangla localization keys, and Profile navigation integration are **implemented**; Booking integration remains **planned** for a subsequent phase.
* Saved Passengers are Friends/Family profiles owned by an
authenticated account; they are never login accounts.
* Only authenticated users can create, view, edit, or delete their own
saved passengers. Every `SELECT`, `UPDATE`, and `DELETE` must enforce
`user_id` ownership; guests receive `LoginRequiredDialog` or login
redirect.
* **Name rules (`SP-01`):** `full_name` is required (trimmed).
`display_name` is optional in the UI; when left blank, derive it from
the trimmed `full_name` while keeping SQLite `display_name` `NOT NULL`.
Custom `display_name` values are preserved separately from `full_name`.
* **Mobile & email validation (`SP-02`, `SP-03`):** Normalize
Bangladesh mobile numbers and optional emails via `AuthInputNormalizer`
before checking or persisting. Enforce in domain/repository (not UI-only)
that: (a) a user cannot save two passengers with the same canonical
mobile number (`FailureType.conflict` with localized message), and
(b) a signed-in user cannot save their own account `users.mobile`
canonical number as a Saved Passenger (validation/conflict failure).
* **Relationship (`SP-05`):** Optional relationship field uses localized
selectable options backed by stable keys (`parent`, `spouse`, `friend`,
`child`, `sibling`, `other`)—never store localized labels in SQLite.
`other` does not require an additional free-text input unless approved by
a future decision.
* **No cap (`SP-06`):** Do not impose an arbitrary limit on the number of
saved passengers per user in UI, BLoC, repository, or SQLite.
* **Seed policy (`SP-07`):** Do not pre-seed `saved_passengers` records
for `user_rahim`, `user_karim`, or other demo accounts; fresh installs
must show the genuine empty state.

### Guest, Mid-Checkout Session Expiry & Booking Drafts (`BK-03`–`BK-05`, `Phase 2.4C Decisions 1–4`)

* Guest can purchase without login or account creation and must never see or access Saved Passengers.
* Guest enters details manually for each seat-occupying passenger (`adults + children`, max `4`); every passenger requires a separate Full Name and valid canonical Bangladesh mobile number (`AuthInputNormalizer`), plus optional Email.
* Multiple passengers within the same Guest Booking **may share** the same canonical Bangladesh mobile number (`BK-03`); do not enforce cross-passenger mobile uniqueness or database uniqueness constraints on guest passenger mobiles.
* Every guest passenger still receives a separate seat, independent `booking_passengers` snapshot, Master E-Ticket (`holder_mobile`), and opaque encrypted QR token.
* After successful demo payment, show ticket(s) and unique Ticket Number(s); explain Guest Ticket Lookup in My Tickets (Ticket Number + Mobile Number).
* **Mid-Checkout Session Expiry / Logout (Decision 2 — Switch to Guest):** If an authenticated user logs out or their session expires during checkout, do **not** convert `hold_user_id` holds directly into `hold_session_id` holds. Attempt to release the authenticated holds (falling back safely if release fails, since SQLite lazy expiry reclaims stale holds after 5 minutes); create or restore the persistent Guest Session ID; preserve journey and entered passenger draft info; clear previous seat selections; and require fresh seat selection and new guest-owned holds before confirmation (`bookings.user_id = NULL`).

### Seat Holds, Persistent Booking Drafts & Demo Payment (`BK-04`, `BK-05`, `Phase 2.4C Decisions 1, 3, 4`)

* Selected seats receive a 5-minute (`300,000 ms`) hold persisted in `trip_seats` (`hold_user_id` for signed-in OR `hold_session_id` for guests, never both) using lazy expiry (`hold_expiry < nowUtcMs`). SQLite is the authoritative source of truth for availability, ownership, and expiry.
* Navigating backward within Booking steps preserves the remaining countdown from `hold_expiry` without resetting the 5-minute timer (`BK-04`); Connecting Journey holds cover both legs consistently.
* **Persistent Booking Draft (`Decision 1` — `SharedPreferences` JSON):** Persist the Booking Draft as JSON (journey type, trip IDs, passenger breakdown, selected seats, passenger info) and persist the Guest Session ID in `shared_preferences` so active guest holds remain recognizable after app restart. On restoration, validate owner and every hold against SQLite; expired/invalid holds preserve passenger info while blocking reuse and requiring new seat selection. Clear draft data after successful confirmation or explicit checkout abandonment. **Demo Limitation:** `shared_preferences` is unencrypted storage (passenger PII at rest is a demo limitation; never store encryption keys or cryptographic secrets in `shared_preferences`).
* **Demo Payment UI (`Decision 3`):** Support `Mobile Banking`, `Card`, and `Demo Cash`, an explicit `Demo Simulation Outcome` selector (`Success` [default], `Failed`, `Cancelled`), and `Confirm Demo Payment` + `Cancel Payment` actions. Enforce `idempotency_key` + fingerprint validation (`booking_id`, `amount_minor`, `method`, `booking_type`, `user_id`); prevent duplicate `success` payments; never issue tickets on `failed` or `cancelled`.
* **Atomic 10-Step Confirmation Transaction (`Decision 4`):** Never create a confirmed `bookings` or `demo_payments` record merely because a draft exists. On `Success`, execute one atomic `db.transaction`: (1) revalidate active seat holds & caller ownership (only currently `'held'` seats owned by this caller; never `'available'`, expired, or foreign seats), (2) create `bookings`, (3) create `booking_legs`, (4) create `booking_passengers` snapshots, (5) persist `demo_payments` (`success`), (6) mark `trip_seats` `'booked'`, (7) create `tickets`, (8) create `ticket_legs` (2 legs for connecting), (9) create encrypted `ticket_qr_tokens`, and (10) create `notifications` (authenticated users only). Roll back entirely if any step fails. DB ticket/QR records are created at confirmation; E-Ticket Viewer, QR display UI, and PDF download belong to a subsequent UI phase (passenger-side QR scanning is not required).

### Connecting journey

* One Master Booking (`bookings`) and exactly two Booking Legs (`booking_legs`).
* Trips are strictly point-to-point (one origin and one destination; no intermediate stops and no `route_stops` table).
* Apply same-operator, transfer point and approved buffer rules (`min_buffer_minutes DEFAULT 30`, `max_buffer_minutes DEFAULT 240`).
* Collect passenger identity once (`passenger_group_index` 1..4) and map that passenger to the appropriate seat on both legs.
* Issue one Master E-Ticket (`tickets`) per passenger mapped to both legs through `ticket_legs` (no `passenger_assignment_id`), with one active opaque QR token per passenger Master E-Ticket.
* Maintain independent per-leg `boarding_status` in `ticket_legs` (with `missed_at` UTC epoch ms when missed); missing an earlier leg does not automatically invalidate a later leg.
* Master ticket status transitions: all legs boarded → `used`; some boarded and some missed → `partially_used`; all legs missed → `expired`.
* One combined review and one demo payment.
* Keep each leg's trip, seat, departure and arrival details distinct.

## 9\. Ticket, QR and Download (`Phase 2.4C Decisions 5 & 8`)

* Generate a unique Ticket Number per passenger ticket.
* **Encrypted QR Raw Token Architecture (`Decision 5`):** Generate a cryptographically secure random opaque token; persist its `SHA-256` digest in `token_hash` for verification; encrypt the raw token using authenticated encryption (`AES-256-GCM`) with encryption keys kept strictly in secure key storage (never in SQLite or `shared_preferences`). Recover the exact same raw token after app restart without silently generating replacement tokens if key lookup or decryption fails.
* **SQLite Schema `v3` & Step 2C Security Services (`Decisions 5 & 8`, Implemented):** Nullable `encrypted_token TEXT NULL` and `key_version INTEGER NULL` columns are active on `ticket_qr_tokens` via `migration_v3.dart` (`token_hash` remains on `ticket_qr_tokens`; `tickets` was not modified), keeping legacy hash-only rows `NULL` without placeholder tokens. `IQrTokenGenerator` (32-byte `Random.secure()`, 43-char unpadded URL-safe Base64, lowercase 64-hex `SHA-256`), `IQrTokenCipher` (`AesGcm.with256bits()`, 12-byte nonce, 16-byte MAC, AAD `jatranova.qr.v1|ticket:<ticketId>|key:<keyVersion>`), `IQrMasterKeyStore` (`flutter_secure_storage` with `AndroidOptions(resetOnError: false, migrateWithBackup: false)`, fail-closed missing-key/dependency checks), and `IQrTokenService` (`generateAndEncrypt`, `recoverAndVerify`) are implemented in `lib/features/tickets/`. Booking confirmation, atomic ticket/QR DB persistence, QR display UI, PDF export, and physical-device restart verification remain **pending**.
* QR payload encodes only the opaque raw token — **never** passenger name, mobile number, ticket number, database UUID, or `token_hash`. Local encryption does not provide cross-device or backend verification.
* Display relevant passenger, route, leg, seat, schedule, booking reference and ticket status.
* Provide a visible **Download Ticket** action *(future UI phase)*.
* Downloaded file must contain both QR code and ticket details; no QR-only download as the sole option.
* Keep download local to the device.
* Obtain approval before adding an unapproved PDF/export package.
* Ticket Flex must revoke the old QR and issue a new encrypted token atomically.

## 10\. Ticket Flex

* User-facing label: **Ticket Flex** (SQLite table: `ticket_exchange_requests`; internal feature folder: `features/handover/`; `handover_requests` is retired).
* Available only for eligible direct `issued` tickets in Phase 2.6; Connecting Journey tickets are excluded (`PD-B02`, `Phase 2.6 D5`).
* Enforce the two-step workflow (`Phase 2.6 D6`): **`Pending → Demo Operator Approve/Reject (Settings/Profile) → Approved → Receiver Accept/Decline`**. Receiver actions happen after switching to the receiver account (`Q-06`), with all `SessionBloc`-scoped caches cleared on account switching and all Ticket Flex / Demo Operator routes guarded behind authenticated route protection.
* Preserve eligibility, request, approval, receiver response and completion rules from Project Flow, with `bus_operators.exchange_cutoff_minutes DEFAULT 120`.
* Preserve original passenger snapshots in `booking_passengers`; store current holder info (`holder_name`, `holder_mobile`, `holder_email`) on `tickets`; mark transferred old ticket `revoked_exchanged`.
* Execute Ticket Flex transfer and QR replacement in one transaction (pre-generating AES-256-GCM QR payloads outside `db.transaction` so key storage never queries SQLite under a write lock).
* Sender sees only a neutral completion summary and revenue split (never the receiver's new Ticket ID, QR token, or QR image). Revoked ticket lookup displays a neutral Ticket Flex revocation notice rather than `"Not Found"` (`Phase 2.6 D7A`).
* Receiver exclusively owns and accesses the replacement ticket, E-Ticket, QR, and PDF; a transferred replacement ticket cannot be cancelled via normal cancellation and cannot be transferred again via Ticket Flex (`Phase 2.6 D7B`).
* Revenue split is based on Original Ticket Price: Operator 30%, Exchanger 50%, JatraNova 20% (integer poisha, floor rounding for operator and platform, remainder to exchanger).
* Store the split locally in `ticket_revenue_splits` for demo only; never imply real settlement or real operator approval.
* Include a minimal authenticated **Notifications Inbox** backed by SQLite `notifications` (read + mark-read + deep-link to Ticket Flex requests; no push notifications) alongside **Incoming Ticket Flex Requests** (`Phase 2.6 D8`).

## 11\. BLoC and Clean Architecture

* Widgets must not execute SQL or contain business rules.
* BLoC receives events, invokes feature-owned use cases and emits
immutable states.
* Use cases validate business rules and coordinate repositories.
* Repository interfaces live in feature domain; implementations live
in feature data.
* Data sources own SQL and model mapping.
* Keep feature-specific BLoC/Event/State within the feature.
* Provide explicit loading, success, empty and failure states where
relevant.

## 12\. Persistence and Database

* SQLite (`sqflite`, not Drift) is the source of truth for local business records, following the approved 20-table schema in `JatraNova_Database_Design.md` and `JatraNova_Decision_Log.md`.
* Use versioned schema and sequential migrations; enable `PRAGMA foreign_keys = ON` on every connection. `databaseVersion = 3` is currently **active** (`migration_v1.dart`, `migration_v2.dart` adding `uidx_saved_passengers_user_mobile`, and **implemented** `migration_v3.dart` adding nullable `encrypted_token` and `key_version` to `ticket_qr_tokens` while leaving `tickets` and existing `token_hash` data untouched), and Step 2C QR token security services are **implemented** (`IQrTokenService` does not insert DB rows directly). Booking confirmation, atomic ticket/QR persistence, E-Ticket QR UI, PDF export, and physical-device Keystore restart verification remain **pending**.
* Store all monetary values as integer poisha (`*_minor INTEGER`, 100 poisha = ৳1) and all SQLite timestamps as UTC epoch milliseconds (`INTEGER`); the Domain Layer uses Dart `DateTime`.
* Use parameterized queries and `db.transaction` for seat holds, booking confirmation, demo payment, per-leg validation, cancellation (`D1`–`D4`), demo refund completion (`D2`), and Ticket Flex (`D5`–`D7B`).
* `bookings.booking_status` (`pending_payment`, `payment_failed`, `payment_cancelled`, `confirmed`, `cancelled`, `partially_cancelled`) and `bookings.payment_status` (`pending`, `paid`, `partially_refunded_demo`, `refunded_demo`) remain separate from `demo_payments.status` (`pending`, `success`, `failed`, `cancelled`) and `ticket_cancellations.refund_status` (`refund_pending_demo`, `refund_completed_demo`, `no_refund_applicable`). Pending refunds stay on `ticket_cancellations` (`D2`), and `bookings.payment_status` compares aggregate integer-poisha `completedRefundMinor` against `originalPaidMinor` (`0` → `paid`; `0 < sum < paid` → `partially_refunded_demo`; `sum == paid` with `originalPaidMinor > 0` → `refunded_demo`).
* Cancellation (`D1`, `D3`, `D4`) is signed-in only, cancels one passenger's Master E-Ticket at a time (without a bulk `Cancel All` CTA in Phase 2.6), cancels both legs (`leg_order` 1 & 2) together on connecting tickets using Leg 1 departure time while leaving sibling passengers valid under `partially_cancelled`, and blocks cancellation while an active `pending` or `approved` Ticket Flex request exists. Manual **`Simulate Demo Refund Completion`** on the Refund Status screen moves `'refund_pending_demo'` → `'refund_completed_demo'`.
* Never reseed over user-created bookings, tickets, saved passengers or preferences.
* `shared_preferences` stores preferences (`onboarding_completed`, `selected_language`, `bangla_numerals_enabled`), demo session pointers (`session_user_id`, `remember_me`), and persistent Booking Draft JSON + Guest Session ID (`Phase 2.4C Decision 1`, unencrypted demo limitation); **never** store passwords, credential hashes, encryption keys, or cryptographic secrets in `shared_preferences` or SQLite; do not create an `app_preferences` SQLite table. `android:allowBackup="false"` (`Decision 7`) is configured in `AndroidManifest.xml`, and the app must not rely on OS backup or cross-device recovery for local drafts/DB/QR keys.

## 13\. Localization and UI

* Use `flutter_screenutil` for responsive UI dimension scaling on general screens. Initialize `ScreenUtilInit` at the application root and use `.w`, `.h`, `.sp` and `.r` consistently for appropriate dimensions, spacing, typography and radii outside the Dynamic Bus Layout Engine exception below.
* **Dynamic Bus Layout Engine Responsive Rendering Exception (`Layout-1C.6`, `BLE-10`):**
  * `SeatLayoutTileWidget` (`_SeatTileMetrics` via `LayoutBuilder`), `DeckResponsiveSizing`, `GridDeckRenderer`, `PositionDeckRenderer`, `HybridDeckRenderer`, `MultiDeckBusLayoutRenderer`, and `SeatSelectionPage` (`_SeatSelectionMetrics` via `MediaQuery.sizeOf`) use constraint-aware and bounded metrics rather than unconditional `.w`/`.h`/`.sp`/`.r` viewport scaling to prevent tablet inflation while preserving `ScreenUtilInit` elsewhere. Remaining shared-widget ScreenUtil cleanup and any global tablet page-width policy remain **deferred**.
  * **Practical `48.0` Logical-px Seat Sizing & Documented Exceptions:** `DeckResponsiveSizing.minBookableSeatDimension` (`48.0`) and `GridDeckRenderer` (`minBookableTarget = 48.0`) size bookable seats toward `>= 48.0` logical px without expanding hitboxes into neighbors, subject to two explicit caps: (a) `DeckResponsiveSizing.maxBookableScaleFactor = 2.5` for tiny canonical boxes in Position/Hybrid decks, and (b) `GridDeckRenderer` `maxBoostGridWidth = 480.0` under extreme column-weight or aspect-ratio skew.
  * **`480.0` Logical-px Tablet Cap, Centering & Scrolling:** `PositionDeckRenderer` and `HybridDeckRenderer` cap rendered deck width at `DeckResponsiveSizing.maxDeckContentWidth` (`480.0`, expanding via `max(480.0, minRenderWidth)` only when needed for `48px` seats) while maintaining uniform `renderWidth / canvasWidth` scaling; `GridDeckRenderer` keeps base unit width capped at `68.0` (or up to `480.0` total grid width when boosted for skew). Narrowed decks center horizontally on wide viewports, and decks exceeding available width scroll horizontally inside `SingleChildScrollView`.
  * **Long Seat Labels:** `SeatLayoutTileWidget` measures labels with `TextPainter` down to `_SeatTileMetrics.minReadableFontSize` (`9.5` logical px) and truncates with single-line `TextOverflow.ellipsis`, preserving full seat identifiers in `Semantics` and `Tooltip`.
  * Verified across the 7-viewport responsive test matrix (`320×640` through `1080×2340`), Light/Dark/System themes, and English/Bangla locales in `responsive_deck_renderers_test.dart` and `responsive_audit_test.dart`.
* Confirm the design reference dimensions from the approved UI design; if they are not specified, ask for approval instead of assuming a design size.
* Use Flutter adaptive layout tools such as `LayoutBuilder`, `MediaQuery` and `SafeArea` where needed; ScreenUtil does not replace adaptive layout decisions. Verify layouts on compact, standard and large screens, with English and Bangla text, larger system text settings and keyboard visibility. Fix overflow, clipping and inaccessible controls.
* English default on first launch; Bangla selectable and persisted.
* Support **Light**, **Dark**, and **System** theme preferences in Profile, persisted across guest and authenticated sessions.
* All UI strings use localization resources (both English and Bangla).
* Format BDT consistently.
* Bus cards show available seats, never ratings.
* Show only facilities present in demo data.
* Clearly label demo payment, simulated tracking, local approval and
simulated notifications.
* Follow approved UI design for layout, typography, spacing, colours
and navigation.

## 14\. Error Handling and Security

* Validate inputs at presentation and domain boundaries.
* Convert database exceptions into user-friendly failures.
* Prevent duplicate booking/payment confirmation; reject idempotency fingerprint mismatches (`FailureType.conflict`).
* Revalidate seats transactionally to prevent double allocation: only actively `'held'` seats owned by the current checkout owner are eligible for confirmation (reject expired, `'available'`, `'booked'`, `'blocked'`, or foreign-owned seats).
* Fail safely (never crash or silently regenerate a replacement token/key) when QR encryption keys are missing on read, authentication tags/ciphertexts are corrupted, `key_version` is unsupported, or decrypted token/`token_hash` disagrees; exclude `revoked` tokens from active retrieval.
* Never log raw QR tokens, encryption keys, plaintext QR payloads, or sensitive cryptographic material.
* Enforce ownership checks for saved passengers, profile, tickets and notifications.
* Guest ticket lookup requires both trimmed Ticket Number and normalized BD Mobile Number matching the same ticket record, and must not reveal ticket existence on failure.
* Never log or encode passenger PII, ticket number, DB UUID, or `token_hash` in QR payloads.
* Do not present local demo authentication, offline QR encryption, or disabled OS backup as production/cross-device security.

## 15\. Performance and Reliability

* Avoid expensive database operations in UI build paths.
* Limit or paginate long local lists when appropriate.
* Avoid unnecessary full-table queries.
* Dispose controllers/subscriptions correctly.
* Home and core workflows must work offline.
* Preserve user-created data through app restarts and schema
migrations.

## 16\. Testing Requirements

### Unit

* Use-case validation and business rules.
* Guest/signed-in access.
* Profile autofill and multi-passenger mapping.
* Saved Passenger validation (`full_name` required, `display_name` derivation, stable relationship keys, duplicate canonical mobile conflict, own-mobile rejection, no user cap).
* Connecting journey invariants.
* Ticket Number generation and exact lookup.
* Ticket Flex transitions and revenue split.

### BLoC

* Loading/success/empty/error transitions.
* Session restore and Guest Home routing.
* Booking and demo payment outcomes.
* Guest ticket lookup (Ticket Number + Mobile Number).
* Saved passenger selection.
* Ticket Flex flow.

### Database

* Schema and migrations (`v1` and implemented `v2` `uidx_saved_passengers_user_mobile` pre-check failure + uniqueness enforcement); foreign keys and unique indexes.
* Seat collision and transaction rollback.
* Ticket/QR creation and old-token revocation.
* Guest ticket lookup (Ticket Number + Mobile Number).
* Guest cannot browse ticket history.
* Saved passenger ownership constraints, empty seed verification, and `ON DELETE SET NULL` snapshot preservation on `booking_passengers`.

### Widget/integration

* First launch versus returning launch.
* Guest purchase without login.
* Guest can retrieve only the matching ticket using Ticket Number + Mobile Number.
* Signed-in passenger autofill.
* Additional seats require distinct Friend/Family records.
* Downloaded ticket includes QR and ticket details.
* Connecting journey creates one master booking and two legs.

## 17\. Antigravity Workflow

1. Read approved UI Design, updated Project Flow, Agent Role, Database
Design and this Technical Requirements document completely.
2. Do not code immediately. Produce a requirement audit, architecture
confirmation, database relationship review, conflict list and
pending-decision list.
3. Wait for explicit user approval before implementation.
4. Implement one small feature/phase at a time.
5. Before each phase, list prerequisites, planned files and acceptance
checks.
6. After each phase, report changed files, behaviours, tests/results,
known issues and next phase.
7. Do not mark a phase complete unless acceptance checks pass.
8. If requirements conflict or are ambiguous, stop and ask; do not
invent policy values.
9. Keep Passenger App and local-demo boundaries unchanged.
10. Do not modify AGENTS/Agent Role as part of these specifications.

## 18\. Remaining Unresolved Decisions --- Do Not Guess

* Credential-storage hashing implementation details (`PD-T06` — resolved for Phase 3 Auth).
* Phase 2.6 cancellation, demo refund, Ticket Flex, Demo Operator, and Notifications Inbox decisions (`R-02`, `R-04`, `R-06`, `PD-P06`, `PD-B02`, `PD-B07`, `Q-06`, `Q-08`, `D1`–`D8`, and **`Ticket Flex`** terminology sync) are now **Approved** (see `JatraNova_Decision_Log.md` Section 16). *(Seat hold duration & back-nav timer [`BK-04` / `R-03`] and expired hold draft handling [`BK-05` / `R-01`] remain approved.)*
* PDF/export package deferral (`pdf`, `path_provider`, `share_plus`) until E-Ticket PDF implementation approval.

