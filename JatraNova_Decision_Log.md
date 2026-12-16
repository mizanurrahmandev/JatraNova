# JatraNova — Phase 0/2 Conflict-Resolution & Decision Log

**Document Status:** `Database Baseline Approved` *(User Confirmed Master E-Ticket & Unified 20-Table Database Architecture; remaining non-DDL behavioral/UI items await confirmation)*  
**Scope:** JatraNova Passenger App (Local Offline Demo)  
**Date:** 2026-11-25 (Phase 2 Consolidated Database & Specification Alignment)  
**Authority References:**
- `AGENTS.md` (Aligned with approved database, C-08, and exchange-split baseline)
- `JatraNova_Project_Flow_Updated.md` (v1.0 + v1.1 Product Behaviour)
- `JatraNova_Database_Design.md` (v1.2 Aligned 20-Table SQLite Schema)
- `JatraNova_Technical_Requirements.md` (v1.1 Aligned Persistence & Domain Rules)

> **Status Note:** **Master E-Ticket (`UC-01`)** and the **Unified 20-Table SQLite Architecture** (Guest Identity, Payment Failure/Cancellation `bookings` statuses, Refund Lifecycle, Partial Refund statuses, Missed Boarding & `missed_at`, Master Ticket terminal statuses `used`/`partially_used`/`expired`, Point-to-Point Trips, `trip_seats` mutually exclusive hold ownership, Exchange Holder Snapshot, `passenger_group_index` `1..4` & `R-07` FKs, `ticket_cancellations` `0/75/100` tiers, approved defaults, `C-08` poisha/UTC epoch ms, and 30/50/20 floor-rounding exchange split) are **`User Confirmed` / `Approved`**. Remaining behavioral/UI items and minor schema clarifications are explicitly tracked in Section 9.1.

---

## 1. Locked Baseline, User Confirmed & Proposed Decisions

### 1.1 Baseline Requirements Consistent Across Specifications
*(These items already agree across the four source documents and establish the project baseline.)*

| ID | Area | Baseline Requirement | Source |
| :--- | :--- | :--- | :--- |
| **L-01** | Product Scope | Passenger mobile app only; offline-first local demo (`sqflite`). No backend, REST API, Firebase, real payments, OTP, push notifications, live GPS, or operator/admin/driver apps. | All 4 docs |
| **L-02** | Architecture | Feature-first Clean Architecture (`presentation -> domain <- data`) with strict feature ownership; no global `lib/bloc/`, `lib/usecases/`, etc. | `AGENTS.md`, `Tech Req` |
| **L-03** | State Management | `flutter_bloc` with **`Bloc` only** (`<name>_bloc.dart`, `_event.dart`, `_state.dart`, `Equatable`). No `Cubit`, `Provider`, `ChangeNotifier` (feature logic), `Riverpod`, or `GetX`. | `AGENTS.md`, `Tech Req` |
| **L-04** | DI & Result Types | `get_it` + `injectable` (`@injectable`, `@singleton`, `@module`) + `dartz` (`Either<Failure, T>`) + hand-written `fromMap`/`toMap` models (no `freezed`/`json_serializable`). | `AGENTS.md`, `Tech Req` |
| **L-05** | Guest Lookup Privacy | *(Superseded by Section 11 — Phase 4)* Guest **Find My Ticket** previously used `ticket_number` alone; now **My Tickets** Guest Ticket Lookup requires **both** `ticket_number` + `holder_mobile`. | `Project Flow v1.1`, `DB Design`, `Tech Req` |
| **L-06** | Passenger Mapping (v1.1) | Signed-in Passenger 1 autofills from account profile (booking-time edits do not overwrite saved profile). Each extra seat requires a distinct Saved Friend/Family profile. Guests enter each passenger manually. Connecting journeys collect passenger identity once and map to both legs. | `Project Flow v1.1`, `DB Design`, `Tech Req` |
| **L-07** | QR & Ticket Security | QR encodes **only** an opaque random/UUID token (zero PII). Only one active QR token per ticket. Old QR is revoked atomically on Ticket Exchange or Cancellation. | All 4 docs |
| **L-08** | Connecting Journey Invariants | Exactly 2 legs, **same operator**, matching transfer hub, wait within `[min_buffer, max_wait]`, sufficient free seats on both legs, 1 Master Booking + 2 Booking Legs + 1 Demo Payment + 1 Master E-Ticket per passenger. Direct trips always separated from connecting trips. | All 4 docs + `UC-01` |
| **L-09** | Bus Cards & Demo Labels | Bus cards display **Available Seats** (never ratings) and only dataset-backed facilities. Demo Payment, Demo Operator Approval, Demo Refunds, and Demo Journey Tracking must be clearly labelled as Demo. | `Project Flow`, `Tech Req` |

### 1.2 User Confirmed Product Decisions

| ID | Decision Topic | Confirmed Requirement | Status |
| :--- | :--- | :--- | :--- |
| **UC-01** | **Master E-Ticket for Connecting Journeys** | **A Connecting Journey must use one Master E-Ticket per passenger, not separate tickets for each leg.**<br>1. Each passenger receives one Master E-Ticket covering the complete Connecting Journey (both legs and both seats).<br>2. Each passenger has one QR code (one active opaque non-guessable token, zero PII) associated with their Master E-Ticket.<br>3. The same QR code is used for boarding validation on either leg using current leg context.<br>4. Each leg maintains independent boarding/validation status (`ticket_legs`).<br>5. A passenger validated on Leg 1 remains eligible for validation on Leg 2.<br>6. Duplicate validation on the same leg is prevented atomically.<br>7. Revoked, exchanged (`revoked_exchanged`), cancelled, fully `used`, or otherwise invalid tickets cannot pass validation.<br>8. Works uniformly for both direct (1 leg) and connecting (2 legs) journeys without duplicate ticket records, and remains compatible with passenger-ticket-level Ticket Exchange. | **`User Confirmed`** |

### 1.3 Proposed Decisions (All `Proposed — Awaiting Approval`)

#### A. Proposed Product Decisions
| ID | Decision Topic | Proposed Value | Status |
| :--- | :--- | :--- | :--- |
| **PD-P01** | Default first-launch language | **English** is the default application language (Bangla selectable on first launch and in Settings) | `Proposed — Awaiting Approval` |
| **PD-P02** | Guest booking permission | Guest users **can** complete the entire demo booking process without registration | `Proposed — Awaiting Approval` |
| **PD-P03** | Returning launch routing | Returning users without an authenticated session enter **Guest Home** directly (not Welcome Choice) | `Proposed — Awaiting Approval` |
| **PD-P04** | Bottom navigation tabs | *(Superseded by Section 11 — Phase 4)* Previously proposed 4 tabs (`Home, Search, My Tickets, Profile`); now **3 tabs (`Home, My Tickets, Profile`)** with Search integrated into Home. | `Superseded (Phase 4)` |
| **PD-P05** | Scope exclusions | *(Partially superseded by Section 11 — Phase 4)* Preserve exclusions for **Filter & Sort, Forgot Password, Promo Codes, Discounts, Service Charges**; **Dark Theme** (Light, Dark, System) is now **APPROVED** in Profile. | `Superseded in part (Phase 4)` |
| **PD-P06** | Operator approval UI | Use a manually controlled **Demo Operator Approval** screen under **Settings / Profile** (`Pending → Demo Operator Approve/Reject → Approved → Receiver Accept/Decline`) | `User Confirmed` *(Phase 2.6 D6)* |
| **PD-P07** | User-facing flex/exchange term | *(Superseded by Phase 2.6 Terminology Sync)* Previously proposed `"Ticket Exchange"`; now **`"Ticket Flex"`** is approved for all user-facing terminology and updated docs (preserving SQLite `ticket_exchange_*` tables & internal `features/handover/` directory). | `Superseded (Phase 2.6 — Ticket Flex)` |
| **PD-P08** | Internal folder convention | Keep **`features/handover/`** as the internal feature folder name | `Proposed — Awaiting Approval` |
| **PD-P09** | Money storage unit | Store monetary values as integer **poisha** (`*_minor INTEGER`, 100 poisha = ৳1) | `User Confirmed` |
| **PD-P10** | Timestamp storage format | Store SQLite timestamps as **UTC epoch milliseconds** (`INTEGER`); Domain uses Dart `DateTime` | `User Confirmed` |
| **PD-P11** | Ticket Exchange revenue split | Fixed split: **Bus Operator 30%, Ticket Exchanger 50%, JatraNova Platform 20%**, calculated strictly from **Original Ticket Price** (not exchange price) | `User Confirmed` |

#### B. Business Decisions
| ID | Business Rule | Value | Status |
| :--- | :--- | :--- | :--- |
| **PD-B01** | Ticket Exchange cutoff | **2 hours** (`120` min default in `bus_operators.exchange_cutoff_minutes DEFAULT 120`) before departure | `User Confirmed` |
| **PD-B02** | Connecting ticket Ticket Flex eligibility | Connecting Journey tickets **cannot use Ticket Flex** in Phase 2.6 (direct `issued` tickets only) | `User Confirmed` *(Phase 2.6 D5)* |
| **PD-B03** | Receiver payment on exchange | Informational only; no real payment or settlement | `Proposed — Awaiting Approval` |
| **PD-B04** | Max passengers per booking | **4** passengers maximum per booking (`CHECK(passenger_group_index BETWEEN 1 AND 4)`) | `User Confirmed` |
| **PD-B05** | Seat hold duration | **5 minutes** (`300,000 ms`, lazy DB expiry) | `Approved` *(via `BK-04`)* |
| **PD-B06** | Connecting Journey buffer limits | Minimum **30 minutes**, maximum **240 minutes** (`min_buffer_minutes DEFAULT 30`, `max_buffer_minutes DEFAULT 240`) | `User Confirmed` |
| **PD-B07** | Connecting ticket cancellation | Cancelling a connecting passenger's Master E-Ticket applies to **both legs (`leg_order` 1 & 2) of that passenger's ticket together** using Leg 1 departure time for cutoff calculation; other passengers' Master E-Tickets in the same booking stay valid (`partially_cancelled`) | `User Confirmed` *(Phase 2.6 D3)* |
| **PD-B08** | Post-registration flow | Successful registration **automatically logs the user in** (opens Home) | `Proposed — Awaiting Approval` |
| **PD-B09** | Profile image handling | Use **preset avatars or initials** only (`users.avatar_key DEFAULT 'initials'`) | `User Confirmed` |
| **PD-B10** | Demo Payment outcomes | Demo Payment supports **Success**, **Failed**, and **Cancelled** outcomes | `Explicitly Defined` |
| **PD-B11** | Journey Tracking (Demo) | Journey tracking uses **manually simulated progress** | `Proposed — Awaiting Approval` |
| **PD-B12** | Demo cancellation policy & exact boundaries | Based on `delta = departure_at - now` at cancellation time:<br>• `delta >= 24 hours`: **100%** demo refund<br>• `6 hours <= delta < 24 hours`: **75%** demo refund<br>• `0 < delta < 6 hours`: **0%** demo refund<br>• `delta <= 0`: **Not Eligible** (`CHECK(refund_percentage IN (0, 75, 100))`) | `User Confirmed` |

#### C. Proposed Technical Decisions
| ID | Technical Area | Proposed Value | Status |
| :--- | :--- | :--- | :--- |
| **PD-T01** | Responsive UI scaling | Propose **`flutter_screenutil`**, subject to Flutter/Dart SDK compatibility verification | `Proposed — Awaiting Approval` |
| **PD-T02** | Design reference dimensions | **`375 x 812`** (`Size(375, 812)` in `ScreenUtilInit`) | `Proposed — Awaiting Approval` |
| **PD-T03** | Download Ticket format | Local **PDF** containing complete ticket details and QR code | `Proposed — Awaiting Approval` |
| **PD-T04** | Share Ticket behaviour | **Local file sharing** only (sharing the generated local PDF) | `Proposed — Awaiting Approval` |
| **PD-T05** | Export / share packages | Propose **`pdf`**, **`path_provider`**, **`share_plus`**, subject to SDK compatibility verification | `Proposed — Awaiting Approval` |
| **PD-T06** | Credential storage | Local demo authentication using salted SHA-256 via **`crypto`** in SQLite `users.credential_hash`. **Explicit Security Notice:** Salted SHA-256 is suitable **only** for this offline local demonstration and is **not** production-grade password security (production requires adaptive KDFs such as Argon2id/bcrypt/PBKDF2 and server-side auth). | `Proposed — Awaiting Approval` |
| **PD-T07** | Session & preferences truth | Use **`shared_preferences`** as the sole source of truth for preferences and session state (no duplicate SQLite `app_preferences` table) | `User Confirmed` |

---

## 2. Resolutions for Questions Q-01 to Q-10

| ID | Question | Resolution | Status |
| :--- | :--- | :--- | :--- |
| **Q-01** | `Remember Me` checkbox behaviour on Login | **Checked** = persistent login across app restarts (`session_user_id` stored in `shared_preferences`). **Unchecked** = session-only login held in memory (cleared on app close/restart, returning to Guest Home next launch). | `User Confirmed` *(Phase 1)* |
| **Q-02** | Single source of truth for preferences & session | Use **`shared_preferences`** as the sole preference and session storage mechanism (`onboarding_completed`, `selected_language`, `bangla_numerals_enabled`, `session_user_id`, `remember_me`). **Do not create a duplicate `app_preferences` database table.** | `User Confirmed` |
| **Q-03** | `core/` sub-folder names & `saved_passengers` placement | Use **`core/error`** for error components, **`core/route`** for routing, **`lib/l10n`** for localization resources, and keep **Saved Passengers** as an independent feature (**`features/saved_passengers/`**). | `User Confirmed` *(Phase 1)* |
| **Q-04** | Normalized `stops`/`routes` & `trip_seats` PK | Preserve normalized **`stops`** and **`routes`** tables (no `route_stops`), and use **`trip_seats.id`** as the primary key (with `UNIQUE(trip_id, seat_number)`). | `User Confirmed` |
| **Q-05** | Old ticket status & receiver info on Ticket Exchange | Original ticket receives status **`revoked_exchanged`**. The newly issued ticket displays the **new ticket holder's information** (`holder_name`, `holder_mobile`, `holder_email`) while preserving the original `booking_passengers` snapshot intact. | `User Confirmed` |
| **Q-06** | Single-device receiver demonstration UX | For single-device testing of Ticket Flex receiver acceptance, the original user **logs out** and the receiver **logs in on the same device** (e.g., seeded accounts Rahim and Karim), wiping all `SessionBloc`-scoped caches on identity change and accessing the approved request via **Notifications Inbox** or **Incoming Ticket Flex Requests**. | `User Confirmed` *(Phase 2.6 D6, D8)* |
| **Q-07** | Demo Payment failure/cancelled controls | Provide explicit Demo Payment controls for **Mobile Banking**, **Card**, and **Demo Cash**, a **Demo Simulation Outcome** selector (**Success** [default], **Failed**, **Cancelled**), and **Confirm Demo Payment** + **Cancel Payment** actions. Failed/cancelled attempts preserve idempotency and issue zero tickets. | `Approved` *(via Phase 2.4C Decision 3)* |
| **Q-08** | Cancellation demo refund lifecycle & labels | Refund starts as `refund_pending_demo` on `ticket_cancellations` (`no_refund_applicable` for `< 6h` `0%` tier) and transitions to `refund_completed_demo` via the manual **`Simulate Demo Refund Completion`** action on the **Refund Status** screen; `bookings.payment_status` compares aggregate integer-poisha `completedRefundMinor` against `originalPaidMinor` (`0` → `paid`, `0 < sum < paid` → `partially_refunded_demo`, `sum == paid` with `paid > 0` → `refunded_demo`). | `User Confirmed` *(Phase 2.6 D2)* |
| **Q-09** | Optional Bangla numerals toggle | Optional **Bangla Numerals** setting in Settings (persisted in `shared_preferences`). | `Explicitly Defined` / `User Confirmed` |
| **Q-10** | Integer rounding remainder in 30/50/20 split | Calculate **Operator (30%)** and **Platform (20%)** shares using **floor rounding** (`(price * 30) ~/ 100`, `(price * 20) ~/ 100`). Assign the **remaining amount** (`price - operatorShare - platformShare`) to the **Exchanger** so all three shares always sum exactly to `Original Ticket Price`. | `User Confirmed` |

---

## 3. Conflict-by-Conflict Resolution Table

| Conflict ID | Conflicting Documents | Exact Conflicting Requirements | Technical / Product Impact | Proposed Resolution | Source Files Eventually Requiring Updates | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **C-01** | `AGENTS.md` vs `Project Flow` (v1.0/v1.1), `DB Design`, `Tech Req` | `AGENTS.md` states *"Bangla is the default locale"*. The other 3 docs state **English** is default on first launch. | Determines initial `LocaleBloc` state and default Language Selection card. | Set **English** as default first-launch language (PD-P01); Bangla remains selectable. | `AGENTS.md` | `Proposed — Awaiting Approval` |
| **C-02** | `AGENTS.md` & `Project Flow v1.0` vs `Project Flow v1.1` & `Tech Req` | `AGENTS.md` says *"Redirect unauthenticated users to login"* and v1.0 table requires login for booking; v1.1 mandates Guest Home on returning launch and full Guest booking. | Controls `AppRoute` redirect guard, nullable `user_id` on `bookings`/`tickets`, and guest seat holds. | Adopt **Project Flow v1.1**: Guest booking allowed (PD-P02), returning unauthenticated launch enters Guest Home (PD-P03); restrict auth guard to account-only routes. | `AGENTS.md`, `JatraNova_Project_Flow_Updated.md` (v1.0 table cross-reference) | `Proposed — Awaiting Approval` |
| **C-03** | `AGENTS.md` vs `Project Flow` (Sec 1.2 & #6) | *(Superseded by Section 11 — Phase 4)* Previously resolved 4 tabs (`Home, Search, My Tickets, Profile`); now **3 tabs (`Home, My Tickets, Profile`)** with Search integrated into Home. | Defines the 3 tabs in `app_bottom_nav` and shell branches. | Use **`Home, My Tickets, Profile`** (Section 11); reach Bus Search on Home and Journey Tracking from E-Ticket. | `AGENTS.md` | `Superseded (Phase 4)` |
| **C-04** | `AGENTS.md` vs `Project Flow` (v1.0) | `Project Flow` v1.0 includes Filter & Sort (#12), Forgot Password (#5b), Light & Dark Theme (#8), and conditional Discounts/Service Charge (#16). `AGENTS.md` excludes them. | Prevents scope creep and clarifies screen inventory for Phase 1–9. | Enforce agreed exclusions: **exclude** Filter & Sort, Forgot Password, Dark Theme, Promo Codes, Discounts, and Service Charges from initial scope (PD-P05). | `JatraNova_Project_Flow_Updated.md` (scope note) | `Proposed — Awaiting Approval` |
| **C-05** | `AGENTS.md` vs `Project Flow` (#27) | `AGENTS.md` requires a manual **Demo Operator** screen under `settings`; `Project Flow` describes a rule-based local approval engine. | Determines how Pending Ticket Flex requests become Approved/Rejected. | Use a **manually controlled Demo Operator** screen under **Settings / Profile** (`Pending → Demo Operator Approve/Reject → Approved → Receiver Accept/Decline`, PD-P06, Phase 2.6 D6). | `JatraNova_Project_Flow_Updated.md` (Sec 6 #27 note) | `User Confirmed` *(Phase 2.6 D6)* |
| **C-06** | `AGENTS.md` vs `Tech Req` & `DB Design` | `AGENTS.md` uses `features/handover/`, `core/error/`, `core/route/`, `lib/l10n/`, and legacy "Ticket Handover" / "Ticket Exchange" wording; `Tech Req` uses `ticket_exchange`, `core/errors/`, `core/routing/`, `core/localization/`, adds `saved_passengers`/`profile`, and previously proposed "Ticket Exchange". | Affects directory structure, localization keys, and UI copy. | Use **`"Ticket Flex"`** in all user-facing terminology and updated docs (`Phase 2.6 Terminology Sync`); keep SQLite identifiers (`ticket_exchange_*`), **`features/handover/`**, **`core/error/`**, **`core/route/`**, **`lib/l10n/`**, and **`features/saved_passengers/`** (Q-03). | `AGENTS.md`, `JatraNova_Technical_Requirements.md`, `JatraNova_Project_Flow_Updated.md` | `User Confirmed` *(Phase 2.6)* |
| **C-07** | `AGENTS.md` vs `DB Design` | `AGENTS.md` listed 13 tables; `DB Design` v1.1 listed 16 tables without `stops`/`routes`/`connection_rules`/`ticket_legs`/`ticket_cancellations` and included `app_preferences`. | Unified SQLite schema creation. | **Approved 20-table unified architecture** (Section 5); no `app_preferences`, no `route_stops`, no `handover_requests`, no `passenger_assignment_id`. | `AGENTS.md`, `JatraNova_Database_Design.md` *(Aligned)* | `User Confirmed` |
| **C-08** | `AGENTS.md` vs `DB Design` | `AGENTS.md`: whole BDT `INTEGER` & UTC epoch ms `INTEGER`. `DB Design`: `*_minor INTEGER` (poisha) & ISO-8601 `TEXT`. | Financial columns, timestamps, formatters, and calculators. | Store money as **integer poisha** (`*_minor INTEGER`, PD-P09) and SQLite timestamps as **UTC epoch milliseconds** (`INTEGER`, PD-P10); Domain uses Dart `DateTime`. | `AGENTS.md`, `JatraNova_Database_Design.md` *(Aligned)* | `User Confirmed` |
| **C-09** | `AGENTS.md` vs `Project Flow` / `DB Design` / `Tech Req` | `AGENTS.md` mentioned 50% refund + variable `handover_commission_pct` without JatraNova 20%. The other 3 docs fix **30% Operator / 50% Exchanger / 20% JatraNova**. | Determines `handover_calculator.dart` and `ticket_revenue_splits`. | Fixed **30% / 50% / 20%** split on Original Ticket Price with floor rounding for Operator & Platform and remainder to Exchanger (PD-P11, Q-10). | `AGENTS.md` *(Aligned)* | `User Confirmed` |
| **C-10** | `AGENTS.md` vs `Tech Req` | `Tech Req` mandates `flutter_screenutil` and PDF/export for Download Ticket; `AGENTS.md` forbids unapproved packages. | `pubspec.yaml` dependencies. | `flutter_screenutil` (`375x812`) added in Phase 1; PDF/share packages deferred to Phase 7. | `AGENTS.md` (`flutter_screenutil` note pending) | `Partially Approved` (`flutter_screenutil` Phase 1; PDF deferred) |
| **C-11** | `AGENTS.md` vs `Tech Req` & `DB Design` | `AGENTS.md` uses `crypto` SHA-256 + `user_id` in `shared_preferences`. `DB Design` v1.1 added `app_preferences` table. `Tech Req` restricted `shared_preferences` to non-sensitive prefs. | Preference & session store. | Use **`shared_preferences`** as sole preference/session store (`session_user_id`, `remember_me`, prefs; no passwords/hashes); drop `app_preferences` table (PD-T07, Q-01, Q-02). Salted SHA-256 (`PD-T06`) remains pending Phase 3 review. | `JatraNova_Database_Design.md`, `JatraNova_Technical_Requirements.md` *(Aligned)* | `User Confirmed` *(storage)* / `Proposed` (`PD-T06`) |

---

## 4. Technical Review Findings (`R-01`–`R-07`) & Master E-Ticket Architecture

### 4.1 Technical Review Items (`R-01`–`R-07`)

#### R-01: Payment Idempotency & Failed/Cancelled Booking Status (`User Confirmed` / `Approved`, except abandoned draft expiry)
- **Approved Resolution (`User Confirmed`):**
  1. **One Booking Draft & Separate Attempt Status:** Keep `bookings.booking_status` and `bookings.payment_status` distinct from individual `demo_payments.status` attempts (`pending`, `success`, `failed`, `cancelled`).
  2. **Guest Identity (`Approach A` — `User Confirmed`):** `bookings.user_id` is nullable; guest bookings do **not** require `guest_session_id` and are identified by the unique `bookings.id` UUID.
  3. **Payment Failure / Cancellation (`Approach B` — `User Confirmed`):**
     - Failed payment sets `bookings.booking_status = 'payment_failed'`.
     - Cancelled payment sets `bookings.booking_status = 'payment_cancelled'`.
     - Retrying may transition `bookings.booking_status` back to `'pending_payment'`, keeps `bookings.payment_status = 'pending'`, records a separate `demo_payments` row with a **new `idempotency_key`**, and issues zero tickets unless `demo_payments.status == 'success'`.
  4. **Idempotency Key & Request Fingerprint Validation:**
     - Repeated submission of the exact same request reuses the same `idempotency_key` and replays the stored attempt outcome without creating duplicate records/tickets.
     - Fingerprint compares `booking_id`, `amount_minor`, `method`, `booking_type`, and `user_id` (`NULL` for guest bookings). Mismatched request rejects with `FailureType.CONFLICT`.
     - `uidx_demo_payments_success_booking` enforces at most one `'success'` attempt per booking.
- **Affected Tables & Constraints:**
  - `demo_payments`: `idempotency_key TEXT NOT NULL UNIQUE`, `booking_id`, `method`, `amount_minor`, `uidx_demo_payments_success_booking`.
  - `bookings`: `user_id NULL` (no `guest_session_id`), `booking_status IN ('pending_payment', 'payment_failed', 'payment_cancelled', 'confirmed', 'cancelled', 'partially_cancelled')`, `payment_status IN ('pending', 'paid', 'partially_refunded_demo', 'refunded_demo')`.
- **Expired Hold & Abandoned Draft Resolution (`BK-05`, `Approved` & Phase 2.4C Decision 1):** When a seat hold expires lazily, `trip_seats` return to `'available'`; the persistent JSON Booking Draft in `SharedPreferences` retains entered passenger details and journey info while blocking confirmation (`FailureType.holdExpired`) until the user returns to Seat Selection and obtains fresh active caller-owned holds; abandoned `pending_payment` / `payment_failed` / `payment_cancelled` rows never issue tickets or occupy seats once holds expire.

#### R-02: Multiple Ticket Cancellation Records & Refund Lifecycle (`User Confirmed` via Phase 2.6 D2, D3, D4)
- **Approved Resolution (`User Confirmed`):**
  1. Dedicated **`ticket_cancellations`** table (`UNIQUE(ticket_id)`) with composite **`FOREIGN KEY (ticket_id, booking_id) REFERENCES tickets(id, booking_id) ON DELETE CASCADE`**.
  2. **Refund Lifecycle (`Approach B` + Phase 2.6 D2 — `User Confirmed`):** Refundable cancellations begin as `'refund_pending_demo'` in `ticket_cancellations.refund_status` (`'no_refund_applicable'` for `< 6h` `0%` tier) and transition to `'refund_completed_demo'` via the manual **`Simulate Demo Refund Completion`** action on the **Refund Status** screen.
  3. **Aggregate Payment Status Rule (Integer Poisha, `Phase 2.6 D2` — `User Confirmed`):** Pending refunds remain separately identifiable on `ticket_cancellations.refund_status` and never count as completed refunds. Compare `completedRefundMinor` (`SUM` of `refund_amount_minor` where `refund_status = 'refund_completed_demo'`) against `originalPaidMinor`: `completedRefundMinor == 0` → `'paid'` (including pending-only or all-`0%` cancellations); `0 < completedRefundMinor < originalPaidMinor` → `'partially_refunded_demo'`; `completedRefundMinor == originalPaidMinor` (with `originalPaidMinor > 0`) → `'refunded_demo'`. Never mark a booking `'refunded_demo'` merely because all refundable tickets completed their refunds.
  4. **Multi-Passenger & Connecting Cancellation (`Phase 2.6 D3` & `D4` — `User Confirmed`):** Cancel one passenger's Master E-Ticket at a time (without a bulk `Cancel All Eligible Tickets in Booking` CTA in Phase 2.6); connecting ticket cancellation cancels **both legs (`leg_order` 1 & 2) of that passenger's ticket together** using Leg 1 departure time for cutoff evaluation, leaving sibling passengers' tickets valid (`bookings.booking_status = 'partially_cancelled'` until all tickets are cancelled). Block cancellation while an active `pending` or `approved` Ticket Flex request exists.

#### R-03: Seat Hold Integrity (`User Confirmed` / `Approved` DDL, back-nav timer `Unresolved`)
- **Approved Resolution (`User Confirmed`):**
  - SQLite is the sole source of truth for seat availability and hold expiry.
  - `trip_seats` includes `hold_user_id`, `hold_session_id`, `hold_expiry`, and four supported `status` values (`'available'`, `'held'`, `'booked'`, `'blocked'` — where `'blocked'` is a seat not available for passenger booking):
    - **`available`**: no hold owner (`hold_user_id IS NULL AND hold_session_id IS NULL`), no `hold_expiry`, no `booking_id`.
    - **`held`**: **exactly one** owner identity (`hold_user_id` for signed-in OR `hold_session_id` for guest; **`hold_user_id` and `hold_session_id` cannot both be populated**), non-null `hold_expiry`, and `booking_id IS NULL`.
    - **`booked`**: non-null `booking_id`, no hold owner (`hold_user_id IS NULL AND hold_session_id IS NULL`), no `hold_expiry`.
    - **`blocked`**: seat not available for passenger booking; no hold owner (`hold_user_id IS NULL AND hold_session_id IS NULL`), no `hold_expiry`, no `booking_id`.
- **Back-Navigation Timer Resolution (`BK-04`, `Approved`):** Navigating backward from Passenger Information, Booking Review, or Demo Payment to Seat Selection preserves the remaining countdown of the active 5-minute (`300,000 ms`) seat hold without resetting it.

#### R-04: Ticket Lookup & Privacy After Ticket Flex (`User Confirmed` via Phase 2.6 D7A / D7B)
- **Approved Resolution (`User Confirmed`):**
  1. Filter `My Tickets` active view to non-revoked tickets (`status IN ('issued', 'used', 'partially_used', 'expired')`), validate QR strictly on `ticket_qr_tokens.status = 'active' AND tickets.status = 'issued'`.
  2. **Sender View & Neutral Revoked Lookup (`D7A`):** Sender sees only a neutral completion summary and the 30/50/20 revenue split — never the receiver's new Ticket ID, QR token, or QR image. Sender or guest lookup on a `revoked_exchanged` ticket number displays a neutral Ticket Flex revocation message (no receiver PII, and never a misleading `"Not Found"` message).
  3. **Receiver Ticket Restrictions (`D7B`):** Receiver exclusively owns and accesses the transferred replacement ticket, E-Ticket, QR, and PDF. That replacement ticket cannot be cancelled via normal cancellation and cannot be transferred again via Ticket Flex.

#### R-05: Trip & Route Consistency (`User Confirmed`)
- **Approved Resolution (`User Confirmed` — `Trip Structure Approach A`):**
  1. Every trip is strictly **point-to-point** (one origin stop, one destination stop, no intermediate boarding/drop-off stops, **no `route_stops` table**).
  2. Normalized **`stops`** and **`routes`** (`UNIQUE(id, origin_stop_id, destination_stop_id)`), composite FK on `trips`, `CHECK(arrival_at > departure_at)`, `CHECK(origin_stop_id != destination_stop_id)`.
  3. `available_seats` is derived dynamically from `trip_seats` (no redundant column on `trips`).

#### R-06: Guest Ticket Cancellation (`User Confirmed` via Phase 2.6 D1)
- **Approved Resolution (`User Confirmed` — Option A):** Only signed-in authenticated users can cancel tickets (resolving owner identity at the use-case boundary). Guest ticket lookup remains strictly read-only: **View Details**, **E-Ticket**, and **PDF**. (`ticket_cancellations.cancelled_by_user_id` remains nullable in DDL.)

#### R-07: Master E-Ticket Relational Integrity (`User Confirmed`)
- **Approved Resolution (`User Confirmed`):**
  1. One Master E-Ticket per passenger per booking (`passenger_group_index` `1..4`, `CHECK(passenger_group_index BETWEEN 1 AND 4)`). Do **not** use `passenger_assignment_id`.
  2. Composite FKs across `booking_legs`, `booking_passengers`, `trip_seats`, `tickets`, and `ticket_legs` structurally enforce booking/leg/trip/seat/passenger consistency inside SQLite (`PRAGMA foreign_keys = ON`).

---

### 4.2 How Master E-Ticket & Per-Leg QR Validation Work (`User Confirmed` Behaviour + `Proposed` Schema Mechanics)

#### A. Master E-Ticket Structure (Direct & Connecting)
- **Direct Booking (`N` passengers, 1 leg):** Creates `1` `bookings`, `1` `booking_legs`, `N` `booking_passengers`, `N` `tickets`, `N` active `ticket_qr_tokens`, and `N` `ticket_legs` (`leg_order = 1`).
- **Connecting Booking (`N` passengers, 2 legs):** Creates `1` Master `bookings`, `2` `booking_legs` (`leg_order = 1`, `leg_order = 2`), `2 × N` `booking_passengers` (`passenger_group_index` `1..N` across both legs), **`N` Master E-Tickets** (`tickets`, one per passenger), **`N` active QR tokens** (`ticket_qr_tokens`, one per Master E-Ticket), and **`2 × N` `ticket_legs` rows** (`leg_order = 1` and `leg_order = 2` for each Master E-Ticket).
- **UI & PDF Presentation:** E-Ticket / Combined E-Ticket displays the single `ticket_number`, single QR code, current `tickets.holder_*` name/mobile, and joins `ticket_legs → booking_legs → trips` & `booking_passengers` to show both legs' distinct bus/departure/arrival/transfer/seat details without creating duplicate tickets.

#### B. Per-Leg QR Validation & Duplicate-Boarding Prevention (`db.transaction`)
1. **Inputs:** Opaque QR token string `rawToken` (contains **zero** PII) + current leg validation context (`targetTripId` or `targetBookingLegId` from demo boarding/validation context).
2. **Step 1 — Token & Ticket Verification:**
   - Compute `tokenHash = SHA-256(rawToken)`.
   - Look up `ticket_qr_tokens` + `tickets` where `token_hash = ?`.
   - Reject if not found, `ticket_qr_tokens.status != 'active'`, or `tickets.status != 'issued'` (blocks `revoked_exchanged`, `cancelled`, `used`, `invalidated`).
3. **Step 2 — Leg Context Resolution:**
   - Query `ticket_legs` joined with `booking_legs` for `ticket_id = ticket.id` matching `booking_legs.trip_id = targetTripId` (or `booking_leg_id = targetBookingLegId`).
   - Reject if no matching leg exists on this Master E-Ticket (prevents validating a Leg 1 bus with a ticket for an unrelated trip).
4. **Step 3 — Atomic Duplicate-Boarding Prevention:**
   - Check `ticket_legs.boarding_status`:
     - If `'boarded'` → reject as **Already Validated / Boarded on This Leg** (`FailureType.CONFLICT`).
     - If `'cancelled'`, `'invalidated'`, or `'missed'` → reject (`FailureType.NOT_ELIGIBLE`).
   - Execute guarded update: `UPDATE ticket_legs SET boarding_status = 'boarded', validated_at = ?, validated_by_demo_context = ? WHERE id = ? AND boarding_status = 'pending'`. Require `affectedRows == 1`.
5. **Step 4 — Sequential Leg Eligibility & Master Ticket Completion:**
   - Query remaining `ticket_legs` for `ticket_id`:
     - If **Leg 1** was just boarded on a 2-leg ticket, **Leg 2** remains `boarding_status = 'pending'` and `tickets.status` stays `'issued'`, so the same QR code remains eligible when boarding Leg 2.
     - Once **all** `ticket_legs` for `ticket_id` have `boarding_status = 'boarded'`, update `tickets.status = 'used'` (and see Section 4.2D regarding `ticket_qr_tokens` revocation on terminal completion).

#### C. Master E-Ticket Compatibility with Ticket Exchange
- Ownership transfer operates at the **`tickets` (passenger-ticket) level**:
  - Old `tickets` row → `status = 'revoked_exchanged'`.
  - Old `ticket_qr_tokens` → `status = 'revoked'`.
  - Old `ticket_legs` rows → `boarding_status = 'invalidated'`.
  - New `tickets` row issued to `receiver_user_id` (`holder_*` from receiver's `users` profile), linked to the same `booking_id` & `passenger_group_index`, with a **new** `ticket_number`, **new** active `ticket_qr_tokens`, and **new** `ticket_legs` row(s) (`boarding_status = 'pending'`) pointing to the preserved `booking_id`, `booking_leg_id`, `leg_order`, and `booking_passenger_id` (original `booking_passengers` snapshot untouched).
  - Under `PD-B02`, Connecting Journey tickets are non-exchangeable in the initial version; however, this `ticket_legs` model supports both direct (1 leg) and future connecting (2 legs) exchanges cleanly without schema rework.

#### D. Missed Boarding & Master Ticket Final Status (`User Confirmed`)
- **Approved Missed Boarding Policy (`Approach A` — `User Confirmed`):**
  1. Boarding status is **independent per journey leg** (`ticket_legs`).
  2. Missing an earlier leg (e.g., Leg 1 = `'missed'`) does **not** automatically invalidate a later leg (Leg 2 remains `'pending'` and boardable under its own rules).
  3. Missed boarding is recorded per `ticket_legs` row via **`missed_at INTEGER NULL`** (UTC epoch ms `INTEGER`), remaining `NULL` unless `boarding_status == 'missed'`.
- **Approved Master Ticket Final Status (`User Confirmed`):**
  - All `ticket_legs` `'boarded'` -> `tickets.status = 'used'`
  - Some legs `'boarded'` and some `'missed'` (zero `'pending'`) -> `tickets.status = 'partially_used'`
  - All `ticket_legs` `'missed'` -> `tickets.status = 'expired'`
  - Preserve `'revoked_exchanged'`, `'cancelled'`, and `'invalidated'` for their respective cases.
- **Remaining Behavioral Confirmations (`Proposed — Awaiting Approval`, non-DDL):**
  - Confirm `'missed'` irreversibility (once `'missed'`, cannot revert to `'pending'`/`'boarded'`).
  - Confirm atomic `ticket_qr_tokens` revocation (`status = 'revoked'`) whenever `tickets.status` enters a terminal state (`'used'`, `'partially_used'`, `'expired'`, `'cancelled'`, `'revoked_exchanged'`, `'invalidated'`).

---

## 5. Approved Unified Database Schema (20 Tables — `User Confirmed`)

This unified SQLite schema (`sqflite`, not Drift) incorporates `UC-01` (Master E-Ticket), `R-01`–`R-07`, `Q-02` (no `app_preferences` table), `Q-04` (normalized `stops`, `routes`, `trip_seats.id`, no `route_stops`), `C-08` (integer poisha `*_minor INTEGER` and UTC epoch ms `INTEGER`; Domain uses Dart `DateTime`), and all Phase 2 approved defaults & `CHECK` constraints.

### 5.0 Mandatory SQLite Foreign-Key Enforcement Requirement
- **Technical Requirement:** Every SQLite database connection **must** enable foreign-key enforcement using:
  `PRAGMA foreign_keys = ON`
- **Flutter `sqflite` Configuration:** In the future `sqflite` implementation, `PRAGMA foreign_keys = ON` must be executed for **every** opened database connection (for example, inside the database `onConfigure` callback in `AppDatabase`).
- **Why Mandatory:** SQLite disables foreign-key constraint checking by default on each connection. Therefore, **none** of the single or composite foreign-key constraints defined in Section 5.1 (`trips -> routes`, `booking_passengers -> booking_legs`, `booking_passengers -> trip_seats`, `ticket_legs -> tickets`, `ticket_legs -> booking_legs`, `ticket_legs -> booking_passengers`, etc.) can be relied upon unless `PRAGMA foreign_keys = ON` is enabled on every connection.

### 5.1 Table Specifications

#### 1. `users`
- **Purpose:** Local signed-in user accounts and demo credentials.
- **Columns:** `id TEXT`, `full_name TEXT NOT NULL`, `mobile TEXT NOT NULL`, `email TEXT NULL`, `credential_hash TEXT NOT NULL`, `avatar_key TEXT NOT NULL DEFAULT 'initials'`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **Unique:** `UNIQUE(mobile)`, `UNIQUE(email)` | **Indexes:** `mobile`, `email` (unique auto-indexes).

#### 2. `saved_passengers`
- **Purpose:** Friends & Family passenger profiles owned by a signed-in user (`features/saved_passengers/`). Never login accounts.
- **Columns:** `id TEXT`, `user_id TEXT NOT NULL`, `display_name TEXT NOT NULL`, `full_name TEXT NOT NULL`, `mobile TEXT NOT NULL`, `email TEXT NULL`, `relationship_label TEXT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `user_id -> users(id) ON DELETE CASCADE` | **Indexes:** `idx_saved_passengers_user ON saved_passengers(user_id)` *(v1)*; `uidx_saved_passengers_user_mobile ON saved_passengers(user_id, mobile)` *(implemented in `migration_v2.dart`, `SP-04`)*.

#### 3. `bus_operators` *(replaces `operators` in `AGENTS.md`)*
- **Purpose:** Demo bus operators, bilingual names, exchange & cancellation policy metadata.
- **Columns:** `id TEXT`, `name_en TEXT NOT NULL`, `name_bn TEXT NOT NULL`, `logo_path TEXT NULL`, `is_verified INTEGER NOT NULL DEFAULT 1`, `allows_exchange INTEGER NOT NULL DEFAULT 1`, `exchange_cutoff_minutes INTEGER NOT NULL DEFAULT 120`, `cancellation_policy_json TEXT NOT NULL`, `created_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **Check:** `CHECK(is_verified IN (0, 1))`, `CHECK(allows_exchange IN (0, 1))`, `CHECK(exchange_cutoff_minutes >= 0)`.

#### 4. `stops` *(preserved normalized table; `Q-04`)*
- **Purpose:** Bilingual cities and transfer hubs.
- **Columns:** `id TEXT`, `city_code TEXT NOT NULL`, `name_en TEXT NOT NULL`, `name_bn TEXT NOT NULL`, `is_popular INTEGER NOT NULL DEFAULT 0`, `is_transfer_hub INTEGER NOT NULL DEFAULT 0`.
- **PK:** `PRIMARY KEY (id)` | **Unique:** `UNIQUE(city_code)` | **Check:** `CHECK(is_popular IN (0, 1))`, `CHECK(is_transfer_hub IN (0, 1))`.

#### 5. `routes` *(preserved normalized table; `Q-04`, `R-05`)*
- **Purpose:** Normalized origin-to-destination route definitions and Popular Routes.
- **Columns:** `id TEXT`, `origin_stop_id TEXT NOT NULL`, `destination_stop_id TEXT NOT NULL`, `name_en TEXT NOT NULL`, `name_bn TEXT NOT NULL`, `is_popular INTEGER NOT NULL DEFAULT 0`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `origin_stop_id -> stops(id)`, `destination_stop_id -> stops(id)`.
- **Unique:** `UNIQUE(origin_stop_id, destination_stop_id)`, `UNIQUE(id, origin_stop_id, destination_stop_id)` *(supports `R-05` composite FK)*.
- **Check:** `CHECK(origin_stop_id != destination_stop_id)`, `CHECK(is_popular IN (0, 1))`.

#### 6. `trips` *(enhanced with `R-05` composite FK)*
- **Purpose:** Scheduled bus trips, bilingual boarding/drop-off points, dataset-only facilities, and fare.
- **Columns:** `id TEXT`, `operator_id TEXT NOT NULL`, `route_id TEXT NOT NULL`, `origin_stop_id TEXT NOT NULL`, `destination_stop_id TEXT NOT NULL`, `bus_name_en TEXT NOT NULL`, `bus_name_bn TEXT NOT NULL`, `bus_type TEXT NOT NULL`, `departure_at INTEGER NOT NULL`, `arrival_at INTEGER NOT NULL`, `boarding_point_en TEXT NOT NULL`, `boarding_point_bn TEXT NOT NULL`, `drop_off_point_en TEXT NOT NULL`, `drop_off_point_bn TEXT NOT NULL`, `facilities_json TEXT NULL`, `fare_minor INTEGER NOT NULL`, `total_seats INTEGER NOT NULL`, `is_popular INTEGER NOT NULL DEFAULT 0`, `is_active INTEGER NOT NULL DEFAULT 1`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `operator_id -> bus_operators(id)`, `(route_id, origin_stop_id, destination_stop_id) -> routes(id, origin_stop_id, destination_stop_id)` (`R-05`).
- **Check:** `CHECK(arrival_at > departure_at)`, `CHECK(fare_minor >= 0)`, `CHECK(total_seats > 0)`, `CHECK(bus_type IN ('ac_business', 'ac_sleeper', 'non_ac'))`, `CHECK(is_popular IN (0, 1))`, `CHECK(is_active IN (0, 1))`.
- **Indexes:** `idx_trips_search ON trips(origin_stop_id, destination_stop_id, departure_at, is_active)`.

#### 7. `connection_rules`
- **Purpose:** Minimum/maximum transfer wait limits and bilingual transfer instructions at hubs.
- **Columns:** `id TEXT`, `hub_stop_id TEXT NOT NULL`, `operator_id TEXT NULL`, `min_buffer_minutes INTEGER NOT NULL DEFAULT 30`, `max_buffer_minutes INTEGER NOT NULL DEFAULT 240`, `transfer_instructions_en TEXT NOT NULL`, `transfer_instructions_bn TEXT NOT NULL`, `is_active INTEGER NOT NULL DEFAULT 1`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `hub_stop_id -> stops(id)`, `operator_id -> bus_operators(id)`.
- **Check:** `CHECK(min_buffer_minutes >= 0)`, `CHECK(max_buffer_minutes >= min_buffer_minutes)`, `CHECK(is_active IN (0, 1))`.

#### 8. `trip_seats` *(uses `id` PK per `Q-04` + mutually exclusive hold ownership)*
- **Purpose:** Per-trip seat inventory and lazy-expiring seat holds. SQLite is the source of truth.
- **Columns:** `id TEXT`, `trip_id TEXT NOT NULL`, `seat_number TEXT NOT NULL`, `seat_class TEXT NULL`, `status TEXT NOT NULL`, `hold_user_id TEXT NULL` *(signed-in holder; `NULL` for guests)*, `hold_session_id TEXT NULL` *(guest checkout session UUID; `NULL` when signed in)*, `hold_expiry INTEGER NULL` *(UTC epoch ms)*, `booking_id TEXT NULL` *(populated only when `status = 'booked'`)*.
- **PK:** `PRIMARY KEY (id)` | **FK:** `trip_id -> trips(id) ON DELETE CASCADE`, `hold_user_id -> users(id)`, `booking_id -> bookings(id)`.
- **Unique:** `UNIQUE(trip_id, seat_number)`, `UNIQUE(id, trip_id)` *(supports `booking_passengers` composite FK)*.
- **Check:**
  - `CHECK(status IN ('available', 'held', 'booked', 'blocked'))` *(`'blocked'` = seat not available for passenger booking; `User Confirmed`)*
  - `CHECK(NOT (hold_user_id IS NOT NULL AND hold_session_id IS NOT NULL))` *(`hold_user_id` and `hold_session_id` cannot both be populated)*
  - `CHECK((status != 'available') OR (hold_user_id IS NULL AND hold_session_id IS NULL AND hold_expiry IS NULL AND booking_id IS NULL))`
  - `CHECK((status != 'held') OR (((hold_user_id IS NOT NULL AND hold_session_id IS NULL) OR (hold_user_id IS NULL AND hold_session_id IS NOT NULL)) AND hold_expiry IS NOT NULL AND booking_id IS NULL))`
  - `CHECK((status != 'booked') OR (booking_id IS NOT NULL AND hold_user_id IS NULL AND hold_session_id IS NULL AND hold_expiry IS NULL))`
  - `CHECK((status != 'blocked') OR (hold_user_id IS NULL AND hold_session_id IS NULL AND hold_expiry IS NULL AND booking_id IS NULL))`
- **Indexes:** `idx_trip_seats_trip_status ON trip_seats(trip_id, status, hold_expiry)`.

#### 9. `bookings` *(aligned `booking_status` and `payment_status` CHECKs)*
- **Purpose:** Master booking header for direct (1-leg) and connecting (2-leg) purchases, supporting guest (`user_id NULL`, no `guest_session_id`) and signed-in bookings.
- **Columns:** `id TEXT`, `booking_number TEXT NOT NULL`, `user_id TEXT NULL`, `booking_type TEXT NOT NULL`, `booking_status TEXT NOT NULL`, `payment_status TEXT NOT NULL`, `total_amount_minor INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `user_id -> users(id)` | **Unique:** `UNIQUE(booking_number)`.
- **Check:** `CHECK(booking_type IN ('direct', 'connecting'))`, `CHECK(booking_status IN ('pending_payment', 'payment_failed', 'payment_cancelled', 'confirmed', 'cancelled', 'partially_cancelled'))`, `CHECK(payment_status IN ('pending', 'paid', 'partially_refunded_demo', 'refunded_demo'))`, `CHECK(total_amount_minor >= 0)`.
- **Indexes:** `idx_bookings_user_created ON bookings(user_id, created_at DESC)`.

#### 10. `booking_legs` *(enhanced with parent composite `UNIQUE` keys for Master E-Ticket integrity)*
- **Purpose:** Links a Master Booking to 1 trip (direct) or 2 trips (connecting), plus simulated journey tracking state.
- **Columns:** `id TEXT`, `booking_id TEXT NOT NULL`, `trip_id TEXT NOT NULL`, `leg_order INTEGER NOT NULL`, `transfer_point_en TEXT NULL`, `transfer_point_bn TEXT NULL`, `buffer_minutes INTEGER NULL`, `demo_tracking_stage TEXT NULL`, `demo_delay_minutes INTEGER NOT NULL DEFAULT 0`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `booking_id -> bookings(id) ON DELETE CASCADE`, `trip_id -> trips(id)`.
- **Unique:** `UNIQUE(booking_id, leg_order)`, `UNIQUE(id, booking_id, leg_order)` *(for `ticket_legs` FK)*, `UNIQUE(id, booking_id, trip_id)` *(for `booking_passengers` FK)*.
- **Check:** `CHECK(leg_order IN (1, 2))`, `CHECK(demo_delay_minutes >= 0)`.

#### 11. `booking_passengers` *(Immutable original checkout passenger snapshot; composite FK enforces seat-belongs-to-leg-trip)*
- **Purpose:** Preserves exact original passenger-to-seat assignment per booking leg; **never** overwritten by profile edits or Ticket Exchange.
- **Columns:** `id TEXT`, `booking_id TEXT NOT NULL`, `booking_leg_id TEXT NOT NULL`, `trip_id TEXT NOT NULL`, `saved_passenger_id TEXT NULL`, `passenger_group_index INTEGER NOT NULL`, `passenger_name TEXT NOT NULL`, `passenger_mobile TEXT NOT NULL`, `passenger_email TEXT NULL`, `seat_id TEXT NOT NULL`, `seat_number_snapshot TEXT NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:**
  - `booking_id -> bookings(id) ON DELETE CASCADE`
  - `FOREIGN KEY (booking_leg_id, booking_id, trip_id) REFERENCES booking_legs(id, booking_id, trip_id) ON DELETE CASCADE` *(enforces same booking & same trip as leg)*
  - `FOREIGN KEY (seat_id, trip_id) REFERENCES trip_seats(id, trip_id)` *(enforces assigned seat belongs to that leg's trip)*
  - `saved_passenger_id -> saved_passengers(id) ON DELETE SET NULL`
- **Unique:** `UNIQUE(booking_leg_id, seat_id)`, `UNIQUE(booking_leg_id, passenger_group_index)`, `UNIQUE(id, booking_id, booking_leg_id, passenger_group_index)` *(for `ticket_legs` FK)*.
- **Check:** `CHECK(passenger_group_index BETWEEN 1 AND 4)`.

#### 12. `demo_payments` *(revised per `R-01`)*
- **Purpose:** Records local demo payment attempts and idempotency guarantees.
- **Columns:** `id TEXT`, `booking_id TEXT NOT NULL`, `idempotency_key TEXT NOT NULL`, `method TEXT NOT NULL`, `status TEXT NOT NULL`, `amount_minor INTEGER NOT NULL`, `created_at INTEGER NOT NULL`, `completed_at INTEGER NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `booking_id -> bookings(id) ON DELETE CASCADE` | **Unique:** `UNIQUE(idempotency_key)`.
- **Check:** `CHECK(method IN ('mobile_banking', 'card', 'cash_demo'))`, `CHECK(status IN ('pending', 'success', 'failed', 'cancelled'))`, `CHECK(amount_minor >= 0)`.
- **Indexes:** `uidx_demo_payments_success_booking ON demo_payments(booking_id) WHERE status = 'success'` *(at most 1 successful payment per booking)*.

#### 13. `tickets` *(revised per `UC-01` Master E-Ticket & `R-07`)*
- **Purpose:** Issued E-Ticket / Master E-Ticket (one per passenger across all legs of a booking) tracking current ticket holder info and lifecycle status.
- **Columns:** `id TEXT`, `ticket_number TEXT NOT NULL`, `booking_id TEXT NOT NULL`, `passenger_group_index INTEGER NOT NULL`, `owner_user_id TEXT NULL`, `holder_name TEXT NOT NULL`, `holder_mobile TEXT NOT NULL`, `holder_email TEXT NULL`, `original_ticket_price_minor INTEGER NOT NULL`, `status TEXT NOT NULL`, `issued_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `booking_id -> bookings(id) ON DELETE CASCADE`, `owner_user_id -> users(id)`.
- **Unique:** `UNIQUE(ticket_number)`, `UNIQUE(id, booking_id)` *(for `ticket_cancellations` composite FK)*, `UNIQUE(id, booking_id, passenger_group_index)` *(for `ticket_legs` composite FK)*.
- **Check:** `CHECK(passenger_group_index BETWEEN 1 AND 4)`, `CHECK(original_ticket_price_minor >= 0)`, `CHECK(status IN ('issued', 'used', 'partially_used', 'expired', 'revoked_exchanged', 'cancelled', 'invalidated'))`.
- **Indexes:** `idx_tickets_number ON tickets(ticket_number)`, `idx_tickets_owner_issued ON tickets(owner_user_id, issued_at DESC)`, `uidx_active_ticket_per_booking_passenger ON tickets(booking_id, passenger_group_index) WHERE status IN ('issued', 'used', 'partially_used', 'expired')` *(`User Confirmed`: prevents duplicate active or finalized tickets for the same booking passenger while excluding `'revoked_exchanged'`, `'cancelled'`, and `'invalidated'` so a replacement ticket can be issued after revocation or cancellation)*.

#### 14. `ticket_legs` *(New table per `UC-01` & `R-07`; composite FKs enforce full relational integrity)*
- **Purpose:** Links one Master E-Ticket (`tickets`) to each applicable `booking_legs` and `booking_passengers` seat assignment, and stores independent per-leg boarding validation status and audit timestamps (`validated_at`, proposed `missed_at`) to prevent duplicate boarding while supporting Leg 1 → Leg 2 sequential travel.
- **Columns:** `id TEXT`, `ticket_id TEXT NOT NULL`, `booking_id TEXT NOT NULL`, `booking_leg_id TEXT NOT NULL`, `leg_order INTEGER NOT NULL`, `booking_passenger_id TEXT NOT NULL`, `passenger_group_index INTEGER NOT NULL`, `boarding_status TEXT NOT NULL DEFAULT 'pending'`, `validated_at INTEGER NULL` *(UTC epoch ms when `'boarded'`)*, `missed_at INTEGER NULL` *(proposed audit timestamp, UTC epoch ms when `'missed'`; `NULL` otherwise; preserved for audit)*, `validated_by_demo_context TEXT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK (Composite Relational Enforcement):**
  - `FOREIGN KEY (ticket_id, booking_id, passenger_group_index) REFERENCES tickets(id, booking_id, passenger_group_index) ON DELETE CASCADE` *(enforces same booking & same `passenger_group_index` as ticket)*
  - `FOREIGN KEY (booking_leg_id, booking_id, leg_order) REFERENCES booking_legs(id, booking_id, leg_order) ON DELETE CASCADE` *(enforces `booking_leg` belongs to same booking & `leg_order` matches)*
  - `FOREIGN KEY (booking_passenger_id, booking_id, booking_leg_id, passenger_group_index) REFERENCES booking_passengers(id, booking_id, booking_leg_id, passenger_group_index) ON DELETE CASCADE` *(enforces passenger belongs to same booking, same leg, and same `passenger_group_index`)*
- **Unique:** `UNIQUE(ticket_id, booking_leg_id)`, `UNIQUE(ticket_id, leg_order)` | **Check:** `CHECK(leg_order IN (1, 2))`, `CHECK(passenger_group_index BETWEEN 1 AND 4)`, `CHECK(boarding_status IN ('pending', 'boarded', 'missed', 'cancelled', 'invalidated'))`, `CHECK((boarding_status != 'boarded') OR (validated_at IS NOT NULL))`, `CHECK((boarding_status != 'missed') OR (missed_at IS NOT NULL))`, `CHECK((boarding_status == 'missed') OR (missed_at IS NULL))`.
- **Indexes:** `idx_ticket_legs_ticket ON ticket_legs(ticket_id, leg_order)`, `idx_ticket_legs_leg_status ON ticket_legs(booking_leg_id, boarding_status)`, `uidx_active_ticket_leg_passenger ON ticket_legs(booking_leg_id, booking_passenger_id) WHERE boarding_status != 'invalidated'`.

#### 15. `ticket_qr_tokens`
- **Purpose:** Tracks opaque random QR token hashes (`token_hash`, zero PII) and active/revoked lifecycle; Schema `v3` (`migration_v3.dart`, implemented) adds nullable encrypted raw-token recovery columns while leaving `tickets` unmodified (`Phase 2.4C Decision 5 & Decision 8`).
- **Schema (`v3` Implemented) Columns:** `id TEXT`, `ticket_id TEXT NOT NULL`, `token_hash TEXT NOT NULL`, `encrypted_token TEXT NULL`, `key_version INTEGER NULL`, `status TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `revoked_at INTEGER NULL`. Pre-existing legacy hash-only rows retain `NULL` for both `encrypted_token` and `key_version` without inventing placeholder tokens. *(Step 2C QR security services `IQrTokenGenerator`, `IQrMasterKeyStore`, `IQrTokenCipher`, and `IQrTokenService` are implemented under `lib/features/tickets/`; booking confirmation, atomic ticket/QR persistence, QR UI, PDF export, and physical-device restart verification remain **pending**.)*
- **PK:** `PRIMARY KEY (id)` | **FK:** `ticket_id -> tickets(id) ON DELETE CASCADE` | **Unique:** `UNIQUE(token_hash)`.
- **Check:** `CHECK(status IN ('active', 'revoked'))` | **Indexes:** `uidx_active_qr_per_ticket ON ticket_qr_tokens(ticket_id) WHERE status = 'active'`.

#### 16. `ticket_cancellations` *(New table per `R-02`; composite FK enforces ticket belongs to booking)*
- **Purpose:** Stores per-ticket cancellation records, reasons, and demo refund audit details without overwriting booking-wide state when multi-seat bookings cancel partially or individually.
- **Columns:** `id TEXT`, `booking_id TEXT NOT NULL`, `ticket_id TEXT NOT NULL`, `cancelled_by_user_id TEXT NULL`, `reason TEXT NULL`, `refund_percentage INTEGER NOT NULL`, `refund_amount_minor INTEGER NOT NULL`, `refund_status TEXT NOT NULL`, `cancelled_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:**
  - `booking_id -> bookings(id) ON DELETE CASCADE`
  - `FOREIGN KEY (ticket_id, booking_id) REFERENCES tickets(id, booking_id) ON DELETE CASCADE` *(enforces `tickets.booking_id == ticket_cancellations.booking_id`)*
  - `cancelled_by_user_id -> users(id)`
- **Unique:** `UNIQUE(ticket_id)` | **Check:** `CHECK(refund_percentage IN (0, 75, 100))`, `CHECK(refund_amount_minor >= 0)`, `CHECK(refund_status IN ('refund_pending_demo', 'refund_completed_demo', 'no_refund_applicable'))` *(adds `'refund_pending_demo'` for `Project Flow` #22 alignment; transition behavior pending approval)*.
- **Indexes:** `idx_ticket_cancellations_booking ON ticket_cancellations(booking_id, cancelled_at DESC)`.

#### 17. `ticket_exchange_requests` *(replaces `handover_requests` in `AGENTS.md`)*
- **Purpose:** Tracks Ticket Exchange request submission, Demo Operator approval/rejection, and receiver decision.
- **Columns:** `id TEXT`, `ticket_id TEXT NOT NULL`, `sender_user_id TEXT NOT NULL`, `receiver_user_id TEXT NOT NULL`, `receiver_name_snapshot TEXT NOT NULL`, `receiver_mobile_snapshot TEXT NOT NULL`, `optional_message TEXT NULL`, `status TEXT NOT NULL`, `created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `ticket_id -> tickets(id)`, `sender_user_id -> users(id)`, `receiver_user_id -> users(id)`.
- **Check:** `CHECK(sender_user_id != receiver_user_id)`, `CHECK(status IN ('pending', 'approved', 'rejected', 'cancelled', 'declined', 'completed'))`.
- **Indexes:** `uidx_active_exchange_per_ticket ON ticket_exchange_requests(ticket_id) WHERE status IN ('pending', 'approved')`.

#### 18. `ticket_exchange_history`
- **Purpose:** Immutable audit log of completed Ticket Exchange ownership transfers.
- **Columns:** `id TEXT`, `request_id TEXT NOT NULL`, `old_ticket_id TEXT NOT NULL`, `new_ticket_id TEXT NOT NULL`, `previous_owner_id TEXT NOT NULL`, `new_owner_id TEXT NOT NULL`, `completed_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `request_id -> ticket_exchange_requests(id)`, `old_ticket_id -> tickets(id)`, `new_ticket_id -> tickets(id)`, `previous_owner_id -> users(id)`, `new_owner_id -> users(id)`.
- **Unique:** `UNIQUE(request_id)`, `UNIQUE(old_ticket_id)`, `UNIQUE(new_ticket_id)`.

#### 19. `ticket_revenue_splits`
- **Purpose:** Local demo 30% / 50% / 20% revenue allocation computed strictly from `Original Ticket Price`.
- **Columns:** `id TEXT`, `request_id TEXT NOT NULL`, `original_ticket_price_minor INTEGER NOT NULL`, `operator_share_minor INTEGER NOT NULL`, `exchanger_share_minor INTEGER NOT NULL`, `platform_share_minor INTEGER NOT NULL`, `created_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `request_id -> ticket_exchange_requests(id)` | **Unique:** `UNIQUE(request_id)`.
- **Check:** `CHECK(original_ticket_price_minor >= 0)`, `CHECK(operator_share_minor >= 0)`, `CHECK(exchanger_share_minor >= 0)`, `CHECK(platform_share_minor >= 0)`, `CHECK(operator_share_minor + exchanger_share_minor + platform_share_minor = original_ticket_price_minor)`.

#### 20. `notifications`
- **Purpose:** Local bilingual in-app notifications for signed-in users.
- **Columns:** `id TEXT`, `user_id TEXT NOT NULL`, `title_en TEXT NOT NULL`, `title_bn TEXT NOT NULL`, `message_en TEXT NOT NULL`, `message_bn TEXT NOT NULL`, `category TEXT NOT NULL`, `is_read INTEGER NOT NULL DEFAULT 0`, `related_record_type TEXT NULL`, `related_record_id TEXT NULL`, `created_at INTEGER NOT NULL`.
- **PK:** `PRIMARY KEY (id)` | **FK:** `user_id -> users(id) ON DELETE CASCADE`.
- **Check:** `CHECK(category IN ('booking', 'payment', 'reminder', 'delay', 'cancellation', 'exchange'))`, `CHECK(is_read IN (0, 1))`.
- **Indexes:** `idx_notifications_user_read_created ON notifications(user_id, is_read, created_at DESC)`.

*(Table count change: revised from 18 tables to **20 tables** by adding **`ticket_legs`** for Master E-Ticket per-leg validation and **`ticket_cancellations`** for multi-ticket cancellation records.)*

### 5.2 Revised Relationships Diagram
```text
users 1 ── N saved_passengers
users 1 ── N bookings (user_id NULL for guest)
users 1 ── N notifications
bus_operators 1 ── N trips
stops 1 ── N routes (origin / destination)
routes 1 ── N trips (composite FK on route_id, origin_stop_id, destination_stop_id)
stops 1 ── N connection_rules
trips 1 ── N trip_seats (UNIQUE(id, trip_id))
bookings 1 ── N booking_legs (1 for direct, 2 for connecting; UNIQUE(id, booking_id, leg_order), UNIQUE(id, booking_id, trip_id))
booking_legs N ── 1 trips
bookings 1 ── N booking_passengers
booking_legs 1 ── N booking_passengers (composite FK on booking_leg_id, booking_id, trip_id)
saved_passengers 1 ── N booking_passengers (optional)
trip_seats 1 ── N booking_passengers (composite FK on seat_id, trip_id)
bookings 1 ── N demo_payments (at most 1 with status = 'success')
bookings 1 ── N tickets (1 Master E-Ticket per passenger_group_index; UNIQUE(id, booking_id, passenger_group_index))
tickets 1 ── N ticket_legs (composite FK on ticket_id, booking_id, passenger_group_index)
booking_legs 1 ── N ticket_legs (composite FK on booking_leg_id, booking_id, leg_order)
booking_passengers 1 ── N ticket_legs (composite FK on booking_passenger_id, booking_id, booking_leg_id, passenger_group_index; max 1 non-invalidated)
tickets 1 ── N ticket_qr_tokens (at most 1 with status = 'active')
tickets 1 ── 0..1 ticket_cancellations (composite FK on ticket_id, booking_id)
bookings 1 ── N ticket_cancellations
tickets 1 ── N ticket_exchange_requests (at most 1 in 'pending' / 'approved')
ticket_exchange_requests 1 ── 0..1 ticket_exchange_history
ticket_exchange_requests 1 ── 0..1 ticket_revenue_splits
```

### 5.3 Atomic Transaction Summary
1. **Seat Hold / Release (`db.transaction`, `R-03`):** Clear expired holds (`status = 'held' AND hold_expiry < now` → `status = 'available'`, all hold fields `NULL`) → verify seats are `'available'` or held by the matching caller owner (`hold_user_id` for signed-in OR `hold_session_id` for guest, with `hold_expiry >= now`) → update `status = 'held'`, set **exactly one** owner (`hold_user_id` OR `hold_session_id`, never both), and set `hold_expiry = now + 300,000` (`booking_id = NULL`).
2. **Booking & Demo Payment (`db.transaction`, `UC-01`, `R-01`, `R-05`, `R-07`):** Inside `db.transaction`, branch immediately on whether the supplied `idempotency_key` already exists in `demo_payments`:
   - **Branch A — Existing Idempotency Key:**
     1. Find the existing `demo_payments` attempt using the supplied `idempotency_key`.
     2. Validate its immutable request fingerprint against the incoming request (`booking_id`, `amount_minor`, `method`, `booking_type`, and `user_id` [`NULL` for guest bookings; no `guest_session_id`]).
     3. **Exact fingerprint match:** return the previously stored payment attempt outcome immediately (a replay of a previously successful payment returns that stored success result without creating duplicate tickets; a replay of a previous `failed` or `cancelled` attempt returns that recorded outcome—a new retry requires a new `idempotency_key`).
     4. Do **not** run new-attempt checks (`booking_status` not confirmed, no prior successful payment, or seat availability checks).
     5. Do **not** create another `demo_payments` attempt or issue duplicate `tickets` / `ticket_legs` / `ticket_qr_tokens`.
     6. **Mismatched fingerprint:** reject immediately with `FailureType.CONFLICT`.
   - **Branch B — New Idempotency Key:**
     1. Revalidate `bookings.booking_status` (must permit payment: `'pending_payment'`, or retry transitioning `'payment_failed'`/`'payment_cancelled'` back to `'pending_payment'`).
     2. Verify that no `'success'` payment already exists for the booking (`NOT EXISTS` in `demo_payments` with `status = 'success'`, backed by `uidx_demo_payments_success_booking`).
     3. Clear expired holds (`hold_expiry < now`), revalidate that every seat is actively `'held'` by the current caller owner (`hold_user_id` or `hold_session_id`, `hold_expiry >= now` — never confirm `'available'`, expired, booked, blocked, or foreign-held seats), and validate Section 5.4 invariants.
     4. Execute all checks above atomically inside `db.transaction`.
     5. Process and record the new `demo_payments` attempt (`'success'`, `'failed'`, or `'cancelled'`).
     6. **Create tickets only when the new payment succeeds (`status == 'success'`):** transition `bookings.booking_status = 'confirmed'`, `bookings.payment_status = 'paid'`, mark `trip_seats` `'booked'` (`booking_id = bookings.id`, clearing hold fields to `NULL`), create `N` Master E-Tickets (`tickets`) + `N` active encrypted `ticket_qr_tokens` (`encrypted_token`, `key_version`, `token_hash`) + `N × legCount` `ticket_legs` (`pending`), and insert `notifications` (if signed-in). Roll back the entire transaction on any failure. If `'failed'`, set `bookings.booking_status = 'payment_failed'`; if `'cancelled'`, set `bookings.booking_status = 'payment_cancelled'`; keep `bookings.payment_status = 'pending'`, create zero tickets, and retain the attempt for retry with a new `idempotency_key`.
3. **Per-Leg QR Validation & Missed Marking (`db.transaction`, `UC-01`, `R-04`, `Sec 4.2D`):** Resolve active `ticket_qr_tokens` + `issued` `tickets` → match `ticket_legs` for current leg context → atomically update `boarding_status = 'pending' -> 'boarded'` (`rowsAffected == 1`). Missing a leg records `boarding_status = 'missed'` and `missed_at = now` independently without invalidating later legs. When zero `'pending'` legs remain on a ticket: all `'boarded'` → `tickets.status = 'used'`; mixed `'boarded'`/`'missed'` → `'partially_used'`; all `'missed'` → `'expired'`.
4. **Ticket Cancellation (`db.transaction`, `R-02`, `R-06`, `Phase 2.6 D1`–`D4`, `D7B`):** Require an authenticated session (`D1` — signed-in only) and verify `tickets.owner_user_id == actingUser`, `tickets.status == 'issued'`, `tickets.booking_id == targetBookingId`, no active Ticket Flex request (`status IN ('pending', 'approved')`, `D4`), ticket is not a Ticket Flex replacement (`NOT EXISTS` in `ticket_exchange_history.new_ticket_id`, `D7B`), and `delta = leg1.departure_at - now > 0` (`D3` uses Leg 1 departure for connecting journeys) → calculate tier (`PD-B12`: 100% / 75% / 0%) using integer poisha `(original_ticket_price_minor * refund_percentage) ~/ 100` → cancel the targeted passenger's Master E-Ticket and all its `ticket_legs` (`leg_order` 1, or 1 & 2 on connecting per `D3`, leaving sibling passenger tickets untouched) → insert `ticket_cancellations` (`'refund_pending_demo'` for 100%/75% tiers, or `'no_refund_applicable'` for 0%) → revoke active QR tokens & set `ticket_legs` `'cancelled'` → free only the cancelled ticket's `trip_seats` (`status = 'available'`, `booking_id = NULL`, hold fields `NULL`) → update `bookings.booking_status` (`'partially_cancelled'` while sibling tickets remain active, `'cancelled'` when none remain) and compute `bookings.payment_status` strictly from aggregate integer-poisha `completedRefundMinor` vs `originalPaidMinor` (`0` → `'paid'`, `0 < sum < paid` → `'partially_refunded_demo'`, `sum == paid` with `paid > 0` → `'refunded_demo'`, `D2`) → notify the authenticated holder. Manual completion on the Refund Status screen (`Simulate Demo Refund Completion`, `D2`) transitions `'refund_pending_demo'` → `'refund_completed_demo'` and recomputes `bookings.payment_status` under the same aggregate integer-poisha rule.
5. **Atomic Ticket Flex Ownership Transfer (`db.transaction`, `UC-01`, `R-04`, `R-07`, `Phase 2.6 D5`–`D7`):** Enforce `Pending → Demo Operator Approve/Reject (Settings/Profile) → Approved → Receiver Accept/Decline (D6)` → revalidate `approved` request, `issued` **direct** ticket (`D5` excludes connecting journeys), not previously transferred (`D7B`), cutoff (`PD-B01`), operator `allows_exchange`, no cancellation row, and sender ownership → keep `booking_passengers` untouched → pre-generate new encrypted QR outside `db.transaction` → inside `db.transaction`, revoke old QR token, mark old ticket `revoked_exchanged`, mark old `ticket_legs` `'invalidated'` → insert new `tickets` (`holder_*` from receiver) + new active `ticket_qr_tokens` + new `ticket_legs` (`pending`) → update request `completed`, insert `ticket_exchange_history` & `ticket_revenue_splits` (`Q-10` floor rounding), and insert `notifications` for both users (`D8`). Sender sees neutral completion + 30/50/20 split only; receiver alone sees replacement ticket/QR (`D7A`/`D7B`).

### 5.4 Database-Enforced Rules vs. Application-Level Transactional Validation
*(Nothing is claimed as DB-enforced unless backed by an explicit SQLite constraint above, and all SQLite FK constraints depend on `PRAGMA foreign_keys = ON` per Section 5.0.)*

| Invariant / Rule | Enforcement Mechanism | Exact Constraint or Transaction Rule |
| :--- | :--- | :--- |
| Ticket & `ticket_legs` belong to the same booking & `passenger_group_index` | **SQLite Composite FK** | `ticket_legs(ticket_id, booking_id, passenger_group_index) -> tickets(id, booking_id, passenger_group_index)` |
| `ticket_legs` belongs to the same booking & `leg_order` as `booking_legs` | **SQLite Composite FK** | `ticket_legs(booking_leg_id, booking_id, leg_order) -> booking_legs(id, booking_id, leg_order)` |
| `ticket_legs` passenger belongs to the same booking, leg, & `passenger_group_index` | **SQLite Composite FK** | `ticket_legs(booking_passenger_id, booking_id, booking_leg_id, passenger_group_index) -> booking_passengers(id, booking_id, booking_leg_id, passenger_group_index)` |
| `booking_passengers` assigned seat belongs to that leg's `trip_id` | **SQLite Composite FK** | `booking_passengers(booking_leg_id, booking_id, trip_id) -> booking_legs` + `booking_passengers(seat_id, trip_id) -> trip_seats(id, trip_id)` |
| `trips` stops match `routes` stops | **SQLite Composite FK** | `trips(route_id, origin_stop_id, destination_stop_id) -> routes(id, origin_stop_id, destination_stop_id)` |
| `ticket_cancellations` ticket belongs to the referenced booking | **SQLite Composite FK** | `ticket_cancellations(ticket_id, booking_id) -> tickets(id, booking_id)` (plus transactional check before insert) |
| Seat status & mutually exclusive hold/booking fields | **SQLite `CHECK` Constraints** | `trip_seats` mutual-exclusivity and status-specific `CHECK` clauses (Section 5.1 #8) |
| At most 1 `success` payment per booking & unique `idempotency_key` | **SQLite Unique & Partial Index** | `UNIQUE(idempotency_key)` + `uidx_demo_payments_success_booking` |
| Idempotency request fingerprint match (`booking_id`, `amount_minor`, `method`, `booking_type`, `user_id`) | **Transactional App Validation** | On existing `idempotency_key` (Branch A), verified against stored `demo_payments` and `bookings` context inside `db.transaction`: exact match immediately returns the stored payment outcome without running Branch B checks or creating duplicate payments/tickets; mismatch rejects with `FailureType.CONFLICT` |
| `trip_seats.booking_id` equals `booking_passengers.booking_id` when booked | **Transactional App Validation** | Cannot use composite FK because `trip_seats.booking_id` is `NULL` when `available`/`held`; verified inside booking & cancellation `db.transaction` |
| Minimum child cardinality (`direct` = 1 leg, `connecting` = 2 legs, every connecting Master E-Ticket has both `ticket_legs` rows) | **Transactional App Validation** | SQLite FKs validate row existence, not minimum child counts; enforced before commit in booking `db.transaction` |
| Same-operator, hub-match, and `[30, 240]` min buffer across Leg 1 & Leg 2 | **Transactional App Validation** | Verified across `trips` & `connection_rules` inside search & booking `db.transaction` |
| Cross-leg passenger identity parity & distinct `saved_passenger_id` for extra seats | **Transactional App Validation** | Verified across `passenger_group_index` pairs on Leg 1 & Leg 2 inside booking `db.transaction` |
| Seed seat count matches `trips.total_seats` | **Pending Seed / Test Validation** | Planned for Phase 2 verification via executable seed logic and `sqflite_common_ffi` schema tests (not yet run) |

### 5.5 Design-Level Consistency Review *(Actual SQLite Validation Pending)*
> **Validation Status Notice:** This section documents a **design-level consistency review** of the proposed schema only. **No SQLite migration scripts have been generated or executed, and no SQL execution, foreign-key tests, or database tests have been performed.** Actual SQLite validation remains pending until Phase 2, when executable migration scripts and `sqflite_common_ffi` schema/integrity tests will be run.

- **Foreign Keys & Parent Unique Keys (Design-Level Review):** Every proposed composite FK (`trips -> routes`, `booking_passengers -> booking_legs`, `booking_passengers -> trip_seats`, `ticket_legs -> tickets`, `ticket_legs -> booking_legs`, `ticket_legs -> booking_passengers`, `ticket_cancellations -> tickets`) is designed to target an explicit parent `UNIQUE` or `PRIMARY KEY` with matching column types (`TEXT` or `INTEGER`), contingent on `PRAGMA foreign_keys = ON` (Section 5.0).
- **PK vs. Unique Non-Contradiction (Design-Level Review):** Single-column `id TEXT PRIMARY KEY` coexists cleanly on paper with composite `UNIQUE(id, ...)` targets and natural unique indexes (`UNIQUE(trip_id, seat_number)`, `UNIQUE(booking_id, leg_order)`).
- **Direct & Connecting Parity (Design-Level Review):** Direct journeys map to `1` `booking_legs` + `1` `ticket_legs` per ticket; connecting journeys map to `2` `booking_legs` + `2` `ticket_legs` per ticket; multi-passenger connecting bookings produce `N` Master E-Tickets (`passenger_group_index` `1..N`), each mapped to both legs.
- **Exchange & Cancellation Compatibility (Design-Level Review):** `uidx_active_ticket_per_booking_passenger` and `uidx_active_ticket_leg_passenger` exclude `revoked_exchanged`/`cancelled`/`invalidated` rows so replacement tickets do not collide with historical rows; `ticket_cancellations` enforces `UNIQUE(ticket_id)` per ticket.
- **No Obsolete Fields or Extra Tables (Design-Level Review):** Zero active schema references remain to removed `original_passenger_assignment_id`, booking-level `cancellation_reason`/`refund_amount_minor`/`cancelled_at`, or `app_preferences`. Table count remains **20** (with `missed_at` added to `ticket_legs`).
- **Pending Executable Verification (Phase 2 Required):** Executable `migration_v1.dart` DDL compilation in SQLite, `PRAGMA foreign_keys = ON` rejection tests, composite FK violation tests, `trip_seats` `CHECK` constraint tests, partial unique index tests, and atomic transaction rollback tests remain **pending**.

---

## 6. Final Package Approval List

### 6.1 Baseline Packages (`AGENTS.md`)
- **Runtime:** `flutter_bloc`, `equatable`, `get_it`, `injectable`, `dartz`, `go_router`, `sqflite`, `path`, `intl`, `flutter_localizations` (SDK), `qr_flutter`, `crypto`, `shared_preferences`, `uuid`
- **Dev / Test:** `injectable_generator`, `build_runner`, `bloc_test`, `mocktail`, `sqflite_common_ffi`, `flutter_lints`

### 6.2 Proposed Additional Packages (`Proposed — Awaiting Approval`, Subject to SDK Compatibility Check Before Installation)
| Package | Purpose | Reason Required | Status |
| :--- | :--- | :--- | :--- |
| `flutter_screenutil` | Responsive scaling (`.w`, `.h`, `.sp`, `.r`) with `designSize: Size(375, 812)` | Mandated by `Tech Req` Sec 3 & 13; absent from `AGENTS.md` | `Approved & Installed` *(Phase 1)* |
| `cryptography` | Authenticated `AES-256-GCM` encryption/decryption of raw QR tokens | Mandated by Phase 2.4C Decision 5 & 6 *(existing `crypto` handles SHA-256 only)* | `Approved & Installed` *(v2.9.0, Phase 2.4C Step 2A)* |
| `flutter_secure_storage` | Secure encryption key storage (Android Keystore-backed) | Mandated by Phase 2.4C Decision 5 & 6 *(keys never in SQLite/SharedPreferences)* | `Approved & Installed` *(v11.2.0, Phase 2.4C Step 2A)* |
| `pdf` | Generate local PDF E-Ticket containing complete ticket details + QR code | Mandated by `Tech Req` Sec 9 (no QR-only download) | `Proposed — Awaiting Approval` |
| `path_provider` | Resolve local device directory to save generated PDF offline | Required for offline local PDF storage | `Proposed — Awaiting Approval` |
| `share_plus` | Local OS file sharing for generated PDF ticket | Required by `Project Flow` #20 & #36 Share action | `Proposed — Awaiting Approval` |

*(Updated 2026-12-02: `cryptography 2.9.0` and `flutter_secure_storage 11.2.0` were added in Step 2A, SQLite Schema `v3` was implemented in Step 2B [`migration_v3.dart`], and Step 2C QR security services were implemented in `lib/features/tickets/`; PDF/share packages remain uninstalled. Booking confirmation, ticket issuance, QR display UI, PDF export, and physical-device Keystore restart verification remain pending.)*

---

## 7. Complete Phase 1 Design System Scope *(Values Not in Specs Marked `Unresolved — Requires Clarification`)*

The Phase 1 design system (`lib/core/theme/` and `lib/core/widgets/`) must cover all 17 categories below consistently across all features, using **Light Theme only** (per `PD-P05`):

| # | Category | Required Scope & Specification Alignment | Defined vs. Pending Design Values |
| :--- | :--- | :--- | :--- |
| **1** | **Color Palette & Semantic Colors** | `AppColors` constants (no inline `Color(0x...)` literals in widgets): Primary, Secondary, Accent, Success, Warning, Error, Handover/Exchange accent, Connecting Journey accent, Scaffold/Surface/Card backgrounds, Borders/Dividers, Text Primary/Secondary/Muted, Disabled states. | **Defined (`AGENTS.md`):** Primary `#123B70`, Secondary `#1976D2`, Accent `#14BBA6`, Success `#22C55E`, Warning `#F59E0B`, Error `#EF4444`.<br>**`Unresolved — Requires Clarification`:** Exact hex values for Handover/Exchange orange, Connecting Journey violet, light scaffold/surface/border/text-neutral tokens. |
| **2** | **Typography Scale** | `AppTextStyles`: Display, Headline, Title (Large/Medium/Small), Body (Large/Medium/Small), Label, Caption/Helper, Numeric/Fare emphasis (`tabularFigures` for fares & timers). | **`Unresolved — Requires Clarification`:** Exact font sizes (`.sp`), weights, and line-height multipliers for each scale step. |
| **3** | **English & Bengali Typography** | Bundled font assets: **`Inter`** for English (`en`), **`Noto Sans Bengali`** for Bengali (`bn`). Locale-aware theme switching via `LocaleBloc`; extra vertical line-height headroom for Bengali vowel signs (*kar*/matra). | **Defined:** `Inter` + `Noto Sans Bengali` bundled assets.<br>**`Unresolved — Requires Clarification`:** Exact Bengali line-height adjustment factor and fallback font weights available in asset bundle. |
| **4** | **Spacing System** | Standardized spacing tokens (`xs`, `sm`, `md`, `lg`, `xl`, `xxl`) applied via `.w` / `.h` for screen horizontal padding, card internal padding, vertical section gaps, and form field spacing. | **`Unresolved — Requires Clarification`:** Exact pixel/dp values on the `375x812` grid (e.g. `4/8/12/16/24/32` scale). |
| **5** | **Border Radius** | Standardized radius tokens (`sm`, `md`, `lg`, `pill`) via `.r` for inputs, buttons, cards, badges/chips, seat tiles, and bottom sheets. | **`Unresolved — Requires Clarification`:** Exact corner radii per component tier. |
| **6** | **Elevation & Shadows** | Light-theme surface elevation rules: subtle card elevation or 1dp border separation, sticky bottom summary/CTA bar elevation, modal/sheet elevation. | **`Unresolved — Requires Clarification`:** Exact shadow color/opacity, blur radius, and elevation dp values. |
| **7** | **Buttons & States** | Reusable `AppButton` supporting Primary, Secondary/Outlined, Destructive, and Text variants; minimum touch target height; explicit `enabled`, `disabled`, and `loading` (inline spinner, double-tap guarded) states. | **Defined:** Min tap target ≥ 48dp; disabled until valid.<br>**`Unresolved — Requires Clarification`:** Exact button heights and disabled opacity/color tokens. |
| **8** | **Text Fields & Validation States** | Reusable `AppTextField` supporting label, hint, prefix/suffix (including password toggle), and explicit `empty`, `focused`, `filled`, `invalid` (inline localized error message), and `readOnly` (prefilled/locked) states. | **`Unresolved — Requires Clarification`:** Exact field height, border stroke width, and focused/error border colors beyond `AppColors.error`. |
| **9** | **Cards** | Reusable `AppCard` + specialized cards: Bus Card (Available Seats, **no ratings**), 2-Leg Connecting Card (`2-Leg Journey` badge, legs, transfer hub, wait time), Ticket Card / Master E-Ticket Card, Exchange Card, Popular Route Card. States: `default`, `selected`, `disabled`, `unavailable`. | **Defined:** No ratings on bus cards; clear visual hierarchy.<br>**`Unresolved — Requires Clarification`:** Exact card padding, border stroke, and selected-card highlight styling. |
| **10** | **Dialogs & Bottom Sheets** | Reusable `AppModal`, `ConfirmationDialog` (logout, cancellation, declining exchange), `LoginRequiredDialog` (explains reason, preserves search/booking context, Login & Create Account actions), Date/Passenger/Location Picker sheets. | **`Unresolved — Requires Clarification`:** Sheet max-height ratio, drag-handle dimensions, and dialog padding/max-width. |
| **11** | **Loading Indicators** | Reusable `LoadingView` for full-screen/list loading states + inline button loading indicator; never block UI silently on DB queries. | **`Unresolved — Requires Clarification`:** Indicator size, stroke width, and optional skeleton card spec. |
| **12** | **Empty States** | Reusable `EmptyView`: illustrative icon, localized title & short explanation, and contextual next-step CTA (e.g., Clear/Change Search, Explore Trips). | **`Unresolved — Requires Clarification`:** Icon/illustration sizing and vertical spacing. |
| **13** | **Error States** | Reusable `ErrorView`: branches strictly on `FailureType` enum (never raw error strings), displays localized explanation + `Retry` action. | **`Unresolved — Requires Clarification`:** Error card/banner vs full-screen layout thresholds. |
| **14** | **Navigation & Icon Guidelines** | `app_bottom_nav` (4 tabs: `Home`, `Search`, `My Tickets`, `Profile`), secondary screen AppBar (clear title + back action), consistent icon family, and `StatusBadge` (always pairs text label + semantic color, never color alone). | **Defined:** 4 tabs (`PD-P04`), text+color badges (`Project Flow` Sec 10).<br>**`Unresolved — Requires Clarification`:** Exact bottom nav height, active/inactive icon style (filled vs outlined), and badge pill padding. |
| **15** | **Responsive Layout Rules** | `ScreenUtilInit(designSize: Size(375, 812))` + `.w`, `.h`, `.sp`, `.r` paired with `LayoutBuilder`, `MediaQuery.sizeOf`, `SafeArea`, `Expanded`/`Flexible`, and `ConstrainedBox(maxWidth: ...)` for tablet/large screens; never lock orientation or branch on device type. | **Defined:** `375x812` reference size (`PD-T02`), adaptive `LayoutBuilder` rules.<br>**`Unresolved — Requires Clarification`:** Tablet/large-screen `maxWidth` breakpoint. |
| **16** | **Bengali & English Text Expansion** | Prevent `RenderFlex` overflow when switching English ↔ Bengali: use `Expanded`/`Flexible`, `softWrap: true`, `TextOverflow.ellipsis` where bounded, avoid fixed-width/height text boxes, and verify all cards/buttons in both locales. | **Defined:** Zero overflow in EN & BN (`Tech Req` Sec 13). |
| **17** | **Accessibility & System Font Scaling** | Minimum 48×48dp interactive hit areas, semantic labels on icon buttons/seat tiles, keyboard-safe scrollable forms (`resizeToAvoidBottomInset` + `SingleChildScrollView`), WCAG AA text contrast, and layout verification under enlarged system `TextScaler` / font scale. | **`Unresolved — Requires Clarification`:** Maximum supported `TextScaler` clamp policy (if any) vs unconstrained scaling. |

---

## 8. `AGENTS.md` Alignment Status

The database, `C-08` (integer poisha & UTC epoch ms), `C-09` (30/50/20 split), `Q-02` (`shared_preferences` sole store), `UC-01` (Master E-Ticket), `trip_seats` hold mutual exclusivity, `bookings` status sets, and `ticket_exchange_requests` updates in `AGENTS.md` (items #2, #5, #6) have now been **applied**. Remaining non-database `AGENTS.md` clauses (e.g., #1 default locale wording, #3 `flutter_screenutil`/PDF packages, #4 `saved_passengers/` folder tree, #7 navigation guard, #8 bottom nav tabs) remain tracked for their respective phases/approvals.

---

## 9. Remaining Unresolved Clarifications (Post-Phase 2 Alignment)

### 9.1 Remaining `Unresolved — Requires Clarification` Items *(Non-DDL)*
1. **Guest Ticket Cancellation (`R-06`, non-DDL):** Resolved via **Phase 2.6 `D1`** (`User Confirmed` — Signed-in users only; guest lookup stays read-only View Details / E-Ticket / PDF).
2. **Abandoned Draft Expiry (`R-01`, non-DDL):** Resolved via **`BK-05 (Option B)`** *(Approved — draft passenger info is preserved across hold expiry without confirming booking/payment; seat re-selection and transactional revalidation are required)*.
3. **Multi-Seat Cancellation UX & Refund Completion Trigger (`R-02`, non-DDL):** Resolved via **Phase 2.6 `D2`, `D3`, `D4`** (`User Confirmed` — cancel one passenger's Master E-Ticket at a time with both legs on connecting tickets using Leg 1 departure; no bulk Cancel All CTA; block when active Ticket Flex request exists; manual `Simulate Demo Refund Completion` on Refund Status screen; aggregate integer-poisha `completedRefundMinor` vs `originalPaidMinor` rule for `bookings.payment_status`).
4. **Back-Navigation Seat Hold Timer (`R-03`, non-DDL):** Resolved via **`BK-04 (Option A)`** *(Approved — 5-minute / `300,000 ms` hold preserved without resetting on back-navigation)*.
5. **Revoked Ticket Lookup Display (`R-04`, non-DDL):** Resolved via **Phase 2.6 `D7A`** (`User Confirmed` — neutral message explaining the ticket is no longer active because of Ticket Flex, without receiver PII or misleading Not Found).
6. **Missed Boarding Behavioral Confirmations (`Section 4.2D`, non-DDL):** Confirm `'missed'` irreversibility and atomic `ticket_qr_tokens` revocation whenever `tickets.status` enters a terminal state (`'used'`, `'partially_used'`, `'expired'`, `'cancelled'`, `'revoked_exchanged'`, `'invalidated'`).
7. **Post-Transfer Receiver Ticket Cancellation (`Project Flow` #22 vs `R-02`, non-DDL):** Resolved via **Phase 2.6 `D7B`** (`User Confirmed` — transferred replacement ticket is non-cancellable via normal cancellation and cannot be transferred again).
8. **Design System Visual Tokens (`Section 7`):** Supply approved UI Design specs + bundled `Inter` / `Noto Sans Bengali` font files, or authorize proposing concrete Phase 1 tokens.
9. **Remaining Non-DB `Proposed` Items:** `PD-P06`, `PD-P07` (superseded by Ticket Flex), `PD-B02`, `PD-B07`, `Q-06`, `C-05`, and `C-06` are now resolved under **Phase 2.6 (`D1`–`D8` & Terminology Sync)**. Remaining unconfirmed non-DB `Proposed` items (`PD-P04`–`PD-P05` historical notes superseded in Sec 11, `PD-P08`, `PD-B03`, `PD-B08`, `PD-B11`, `PD-T03`–`PD-T06`, `C-01`–`C-04`) stay tracked for their respective phases. *(Note: `Q-07` Demo Payment controls and `cryptography`/`flutter_secure_storage` dependencies are resolved via Phase 2.4C.)*

### 9.2 Phase 2 Implementation Gate
1. **Schema Baseline Locked & Ready for SQLite Implementation:** Zero DDL blockers remain. All 20 tables, PKs, composite FKs, unique/partial indexes (`uidx_active_ticket_per_booking_passenger`), `trip_seats.status` (`available`, `held`, `booked`, `blocked`) and mutual-exclusivity `CHECK` constraints, integer poisha (`*_minor`), UTC epoch ms (`INTEGER`), and defaults are locked and aligned across `AGENTS.md`, `JatraNova_Database_Design.md`, `JatraNova_Technical_Requirements.md`, and `JatraNova_Decision_Log.md`.
2. **Phase 2 Execution Prerequisites:** Add `sqflite_common_ffi` to `pubspec.yaml` `dev_dependencies`, build `AppDatabase` (`onConfigure: PRAGMA foreign_keys = ON`), `migration_v1.dart`, and `seed_data.dart`, and verify with `sqflite_common_ffi` in-memory schema/FK/constraint/rollback tests.

---

## 10. Phase 3A Approved Decisions & Entry Flow Navigation Alignment

*(Recorded 2026-11-29 during Phase 3A Entry Flow Navigation Fix.)*

| ID / Topic | Approved Decision | Status |
| :--- | :--- | :--- |
| **Continue as Guest Root Navigation** | Tapping **Continue as Guest** on Welcome resets the navigation stack to Guest Home (`context.go(RoutePath.guestHome)`), removing Welcome and earlier entry-flow screens. Pressing System Back from Guest Home exits the app directly on both first launch and returning launches; Guest Home never returns to Welcome on System Back. | `User Confirmed` |
| **Returning Launch Routing (`PD-P03`)** | Returning unauthenticated users navigate directly from Splash to Guest Home; returning authenticated users navigate directly from Splash to Authenticated Home. Both exit the app on System Back when at root. | `User Confirmed` |
| **Credential Hashing (`PD-T06`)** | Local demo authentication uses salted SHA-256 (`crypto`) with a unique random salt per user in `users.credential_hash` (demo-only; never store raw passwords). | `User Confirmed` *(for Phase 3B)* |
| **Remember Me (`Q-01`)** | Checked = persistent session (`session_user_id` in `shared_preferences`); unchecked = in-memory session only (clears on app restart, returning to Guest Home). | `User Confirmed` |
| **Confirm Password** | Registration requires a **Confirm Password** field matching Password. | `User Confirmed` *(for Phase 3C)* |
| **Dark Theme** | Dark Theme remains an approved requirement scheduled for a later phase (not implemented in Phase 3A). *(Updated in Section 11: Light, Dark, and System theme preferences are APPROVED for Profile.)* | `User Confirmed` *(updated in Phase 4)* |

---

## 11. Phase 4 Approved Decisions — Guest Access, Bottom Navigation & Home Search

*(Recorded 2026-11-30 during Phase 4 Step 1 Documentation Alignment.)*

| ID / Topic | Approved Decision | Status |
| :--- | :--- | :--- |
| **Guest My Tickets Access** | Guest users can access **My Tickets** directly without logging in (`RoutePath.myTickets` is public at the navigation level). | `APPROVED` |
| **Guest Ticket Lookup Method** | Guest Ticket Lookup requires **both** trimmed **Ticket Number** (`tickets.ticket_number`) and normalized Bangladesh **Mobile Number** (`tickets.holder_mobile`, normalized via `AuthInputNormalizer`) matching the same ticket record. Never reveal ticket existence on failure or expose another passenger's ticket by Ticket Number alone. Valid matches show ticket details, E-Ticket, and QR Code. Supported directly by the existing `tickets` schema without DDL changes. | `APPROVED` |
| **Guest Profile Access** | Guest users can access **Profile** directly (`RoutePath.profile` is public at the navigation level; do not replace Profile with Login for guests). Guest-accessible items: Theme preference (Light, Dark, System), Language preference (English, Bangla), Notification Preferences, Help & Support, About JatraNova, Privacy Policy, Terms & Conditions, and Login / Register. | `APPROVED` |
| **Guest Theme & Language Preferences** | Theme preference (**Light**, **Dark**, **System**) and Language preference (**English**, **Bangla**) are accessible to guests in Profile and must be preserved across login and logout. | `APPROVED` |
| **Guest Account-Dependent Features** | Account-dependent features inside My Tickets and Profile (Personal Information, Saved Passengers, Ticket Exchange actions, Account Management, signed-in ticket history, and other account-specific features) enforce authentication individually. | `LOGIN REQUIRED` |
| **Bottom Navigation** | Exactly **three** Bottom Navigation items for both Guest and signed-in users: **Home**, **My Tickets**, **Profile**. | `APPROVED` |
| **Separate Search Bottom Navigation Tab** | Separate **Search** Bottom Navigation tab and separate Search landing screen are removed. | `REMOVED` |
| **Search Entry Point** | **Home Screen** is the primary entry point for Bus Search (Origin, Destination, Journey Date, Passenger Count, Search Buses action), reusing existing `SearchBloc` and data sources while preserving Popular Routes, Popular Buses, Available Seats, Connecting Journey, and Ticket Exchange. Location selection may use an existing dedicated selection screen, modal, or bottom sheet. | `APPROVED` |
| **Search Results** | **Search Results** remains a separate screen reached from Home Search. | `APPROVED` |

---

## 12. Phase 2.3 Approved Decisions — Saved Passengers (`SP-01`–`SP-07`)

*(Recorded 2026-12-02. **Implementation Status:** Database `v2` migration [`migration_v2.dart`, `uidx_saved_passengers_user_mobile`], Saved Passengers Domain & Data layers [`features/saved_passengers/{domain,data}` + DI], Saved Passengers BLoC [`features/saved_passengers/presentation/bloc/`], Saved Passengers UI [`SavedPassengersPage`, `AddSavedPassengerPage`, `EditSavedPassengerPage`, `SavedPassengerFormView`, `SavedPassengerCard`], English/Bangla localization keys, and Profile/GoRouter navigation integration are **Implemented**. Remaining planned work: Booking integration.)*

| ID | Decision Topic | Approved Requirement | Status |
| :--- | :--- | :--- | :--- |
| **SP-01** | **Full Name and Display Name** | `full_name` is required (trimmed). `display_name` is optional in the UI; if left empty, derive it from the trimmed `full_name`. The SQLite `saved_passengers.display_name` column remains `NOT NULL`. When a custom Display Name is provided (e.g., Full Name: `Md Rahim Uddin`, Display Name: `Rahim Bhai`), preserve it separately from `full_name`. | `APPROVED` *(Implemented)* |
| **SP-02** | **Duplicate Mobile Prevention** | A user cannot save two passengers with the same canonical Bangladesh mobile number. Normalize mobile numbers using `AuthInputNormalizer` before checking or saving. Duplicate attempts must return a conflict failure (`FailureType.conflict`) with a localized message. | `APPROVED` *(Implemented)* |
| **SP-03** | **Account Holder's Own Mobile Prevention** | A signed-in user cannot save their own account mobile number (`users.mobile`) as a Saved Passenger. Compare canonical normalized mobile numbers, enforce this rule in the domain/repository flow (not UI-only), and return a validation or conflict failure (`FailureType.validation` or `FailureType.conflict`). | `APPROVED` *(Implemented)* |
| **SP-04** | **Database-Level Uniqueness (v2 Migration)** | Implemented SQLite **v2 migration** (`migration_v2.dart`, `databaseVersion = 2`) adding unique index `uidx_saved_passengers_user_mobile` on `saved_passengers(user_id, mobile)`. Migration pre-checks existing data for duplicate `(user_id, mobile)` canonical rows before index creation and fails safely (`DatabaseMigrationException`) if conflicting legacy rows exist without silently deleting passenger data. Repository-level conflict handling (`FailureType.conflict`) and all existing foreign keys/indexes (`idx_saved_passengers_user`, `user_id -> users(id) ON DELETE CASCADE`, `booking_passengers.saved_passenger_id -> saved_passengers(id) ON DELETE SET NULL`) remain intact. | `APPROVED` *(Implemented)* |
| **SP-05** | **Relationship Selection** | Use optional localized selectable options backed by stable database keys: `parent`, `spouse`, `friend`, `child`, `sibling`, `other`. Display localized labels in English and Bangla; store only stable keys in `saved_passengers.relationship_label` (or `NULL`), never localized display strings. Selecting `other` must not require an additional free-text field unless approved in a future decision. | `APPROVED` *(Implemented)* |
| **SP-06** | **No Maximum Saved Passenger Limit** | Do not impose a product-level maximum number of saved passengers per account. Do not introduce an arbitrary cap in UI, BLoC, repository, or database. | `APPROVED` *(Implemented)* |
| **SP-07** | **Empty Demo Seed Data** | Do not pre-seed `saved_passengers` records for `user_rahim`, `user_karim`, or any other demo account. Fresh installations must display the genuine empty state until the user adds saved passengers. | `APPROVED` *(Implemented)* |

### 12.1 Preserved Saved Passengers Invariants
- Saved Passengers are Friends & Family booking profiles only, never separate login accounts (`L-06`).
- Only authenticated users may create, view, edit, or delete their own saved passengers; every `SELECT`, `UPDATE`, and `DELETE` enforces ownership (`user_id = ?`). Guest users receive `LoginRequiredDialog` or login redirect (`Section 11`).
- In signed-in bookings, Passenger 1 autofills from the authenticated account holder's `users` profile (`fullName`, `mobile`, `email`), while extra seats (`2..4`) require distinct Saved Passengers (`L-06`, never selecting the same saved passenger for multiple seats in one booking).
- `booking_passengers` stores immutable text snapshots (`passenger_name`, `passenger_mobile`, `passenger_email`) and references `saved_passengers(id)` with `ON DELETE SET NULL`, so editing or deleting a saved passenger never alters existing booking or ticket records.

---

## 13. Phase 2.4 Approved Decisions — Booking Passenger Integration & Seat Holds (`BK-01`–`BK-05`)

*(Recorded 2026-12-02 following the Phase 2.4 Step 0 Pre-Implementation Audit. **Implementation Status:** Phase 2.4A Step 1 — Trip Details, Connection Details, and Transactional Seat Hold Domain & Data layers [`features/booking/{domain,data}` + DI] — is **Implemented**. Remaining planned work: Bus/Connection Details UI, Seat Selection UI/BLoC, Passenger Selection, Booking Review, Demo Payment, and Ticket issuance.)*

### `BK-01` — Infant Booking Behavior (`Option B` — `Approved`)
- **Topic:** Relationship between non-seat `infants` in `PassengerBreakdown`, seat counts, Passenger Forms, `booking_passengers`, and E-Tickets.
- **Approved Option:** **Option B** — Seat-occupying passengers (`adults + children`) only receive seats, Passenger Forms, `booking_passengers` rows, and E-Tickets; infants remain separately represented in Search and Booking UI.
- **Exact Business Rules:**
  - Only seat-occupying passengers (`adults + children`, `seatCount` range `1..4`) receive Passenger Forms.
  - Maximum number of seat-occupying passengers per booking is `4`.
  - Infants (`infantsRequireSeat = false` in `PassengerSeatPolicy`) do **not** receive separate seats, Passenger Forms, `booking_passengers` rows, or separate E-Tickets (`seatCount` excludes `infants`).
  - Infant count remains separately represented in Search (`PassengerBreakdown.infants`) and Booking UI summaries; Home Search must display seat-occupying passenger count separately from infant count instead of collapsing them into one indistinguishable count.
  - Booking passenger form count and selected seat count must remain strictly consistent (`passengerForms.length == selectedSeatCount`), preserving all existing SQLite constraints (`passenger_group_index BETWEEN 1 AND 4`, `booking_passengers.seat_id NOT NULL`).
- **Affected Features & Database Tables:** `home`, `search`, `booking` (and future seat selection / tickets UI); `trip_seats`, `booking_passengers`, `tickets`, `ticket_legs` (no schema change).
- **Implementation Implications:** Adjust `HomePage` passenger summary display to keep seat-occupying count separate from infant count; drive Booking Passenger Form slots and leg-seat mapping strictly from `PassengerBreakdown.seatCount` (`1..4`); display accompanying infant count separately in Booking Review/Summary.
- **Status:** `Approved` *(Implementation Planned)*

### `BK-02` — Authenticated Passenger 1 Autofill & Read-Only Snapshot (`Option C` — `Approved`)
- **Topic:** Sourcing, editability, and snapshot independence of Passenger 1 for signed-in bookings.
- **Approved Option:** **Option C** — Autofill Passenger 1 (`Full Name`, `Mobile Number`, `Email`) from the authenticated user's profile as **read-only** fields (`saved_passenger_id = NULL`) and persist an independent booking-time snapshot.
- **Exact Business Rules:**
  - For authenticated users, Passenger 1 (`passenger_group_index = 1`) loads `fullName`, `mobile`, and optional `email` from the authenticated `users` profile (`IGetUserByIdUsecase` + `UserEntity`).
  - All three Passenger 1 fields (`Full Name`, `Mobile Number`, `Email`) are **read-only** during booking (user must use Edit Profile beforehand if they want to change account identity).
  - Passenger 1 is **not** selected from `saved_passengers`, `saved_passenger_id` **must** be `NULL`, and account-holder details must never be duplicated into `saved_passengers` (`SP-03`).
  - Additional passengers (`passenger_group_index = 2..seatCount`) are selected from distinct `saved_passengers` records owned by the user via `IGetSavedPassengersUsecase` (no Saved Passenger selected more than once in the same booking).
  - Booking confirmation persists Passenger 1's details into `booking_passengers` and `tickets.holder_*` as an independent point-in-time snapshot; subsequent Edit Profile updates never modify previously created bookings or tickets.
- **Affected Features & Database Tables:** `authentication`, `booking`, `saved_passengers`, `tickets`; `users`, `booking_passengers`, `tickets`.
- **Implementation Implications:** Reuse `IGetUserByIdUsecase`, `UserEntity`, `IGetSavedPassengersUsecase`, `SavedPassengerEntity`, and `RoutePath.addSavedPassenger` directly in `booking` domain/presentation; lock Passenger 1 form controls as read-only when authenticated while persisting snapshot columns into `booking_passengers` and `tickets`.
- **Status:** `Approved` *(Implementation Planned)*

### `BK-03` — Guest Passenger Mobile Number Allowance (`Option A` — `Approved`)
- **Topic:** Whether multiple passengers inside a single Guest Booking may share the same canonical Bangladesh mobile number.
- **Approved Option:** **Option A** — Allow repeated canonical Bangladesh mobile numbers across passengers in the same Guest Booking; require separate Full Names and issue separate seats/E-Tickets per passenger.
- **Exact Business Rules:**
  - In Guest Booking, every seat-occupying passenger must have a separately entered Full Name and a valid canonical Bangladesh mobile number (normalized via `AuthInputNormalizer`) plus optional Email.
  - Multiple passengers within the same Guest Booking **may** share the same canonical mobile number (no uniqueness check or conflict error between guest passengers in one booking).
  - Each passenger still receives a separate seat, `booking_passengers` snapshot row (`passenger_mobile` snapshot stored per passenger), Master E-Ticket (`tickets.holder_mobile`), and unique opaque QR token (`ticket_qr_tokens`).
  - Guest Ticket Lookup in `MyTicketsPage` continues matching both trimmed `ticket_number` and canonical `holder_mobile` on the target ticket record.
  - Guest Booking must never require login or expose `saved_passengers` UI/usecases, and must not add any database uniqueness constraint on `booking_passengers.passenger_mobile` or guest mobiles.
- **Affected Features & Database Tables:** `booking`, `tickets`; `booking_passengers`, `tickets` (no schema change).
- **Implementation Implications:** Validate each guest slot with `SavedPassengerValidator.validate` / `AuthInputNormalizer` independently without cross-passenger mobile deduplication; store `bookings.user_id = NULL` and `tickets.owner_user_id = NULL`.
- **Status:** `Approved` *(Implementation Planned)*

### `BK-04` — Seat Hold Duration & Back-Navigation Countdown Preservation (`Option A` — `Approved`)
- **Topic:** Seat hold TTL, lazy expiry, owner identity, connecting coverage, and countdown behavior on backward navigation (`PD-B05`, `R-03`).
- **Approved Option:** **Option A** — 5-minute (`300,000 ms`) seat hold persisted in SQLite whose remaining countdown is preserved (never reset) across backward navigation.
- **Exact Business Rules:**
  - Selected seats receive a 5-minute hold (`hold_expiry = nowUtcMs + 300000`, `300,000 ms`) in `trip_seats`.
  - Backward navigation from Passenger Information, Booking Review, or Demo Payment to Seat Selection **must preserve** the remaining hold duration and must **not** reset the 5-minute countdown.
  - Expired holds (`hold_expiry < nowUtcMs`) must no longer block other users; seat queries and seat-hold transactions clear expired holds first (`lazy expiry`) before checking availability.
  - Authenticated holds set `hold_user_id` (`hold_session_id = NULL`); guest holds set a generated checkout `hold_session_id` UUID (`hold_user_id = NULL`).
  - Connecting Journey holds cover selected seats on **both** Leg 1 and Leg 2 consistently under one shared `hold_expiry` window.
- **Affected Features & Database Tables:** `booking`, `connecting_journey` (or seat selection / trips); `trip_seats`.
- **Implementation Implications:** Treat SQLite `trip_seats.hold_expiry` as source of truth and derive remaining timer duration from stored `hold_expiry - now` on re-entry rather than starting a fresh timer; execute hold acquisition, refresh/release, and lazy expiry cleanup inside `db.transaction`.
- **Status:** `Approved` *(Implementation Planned)*

### `BK-05` — Expired Hold & Booking Draft Preservation (`Option B` — `Approved`)
- **Topic:** Handling entered passenger data and Booking Drafts when a seat hold expires prior to booking confirmation (`R-01`).
- **Approved Option:** **Option B** — Preserve the in-progress Booking Draft and entered Passenger Information when a seat hold expires, require returning to Seat Selection for new holds, and revalidate holds transactionally at confirmation.
- **Exact Business Rules:**
  - Expiration of a seat hold must **not** delete the in-progress Booking Draft or discard entered Passenger Information (authenticated Saved Passenger picks or guest manual inputs remain intact in the draft).
  - The user must be navigated/prompted back to Seat Selection to pick new available seats and acquire fresh 5-minute holds.
  - Existing Passenger Information in the draft may be reused once seat holds are re-acquired and revalidated (trimming/remapping only if the seat count changed).
  - Confirmation must **never** succeed with expired, `'available'`, or foreign-held seat holds: immediately before confirming booking/payment, `db.transaction` must lazily clear expired holds and verify every selected seat is **actively `'held'` by this caller** (`hold_user_id` or `hold_session_id`, `hold_expiry >= nowUtcMs`); if any seat expired or changed hands, reject cleanly (`FailureType.holdExpired` / `FailureType.conflict`) and route back to Seat Selection with the draft preserved.
  - The Booking Draft remains completely separate from confirmed `bookings` and `demo_payments` rows until payment simulation executes; never create confirmed bookings or payments solely from draft state.
- **Affected Features & Database Tables:** `booking`, `connecting_journey`; `trip_seats`, `bookings`, `booking_legs`, `booking_passengers`, `demo_payments`.
- **Implementation Implications:** Keep passenger selections and seat-slot assignments in the persisted `SharedPreferences` draft state (`Phase 2.4C Decision 1`) independent of `trip_seats.hold_expiry`, perform transactional seat-hold revalidation inside `db.transaction` at Demo Payment confirmation, and support returning from Seat Selection without wiping still-valid passenger slots.
- **Status:** `Approved` *(Implementation Pending — updated via Phase 2.4C)*

---

## Implementation Note — Phase 2.4B, Step 1 (Bus Details, Connection Details & Hybrid Seat Selection)

- **Implemented (`2026-12-02`):** `BusDetailsPage`/`BusDetailsBloc`, `ConnectionDetailsPage`/`ConnectionDetailsBloc`, `SeatSelectionPage`/`SeatSelectionBloc`, initial Seat Layout Engine (`BusLayout`, `DeckLayout`, `LayoutElement`, `BusLayoutValidator`, Grid 2+2 / Grid 2+1 / Position / Multi-Deck renderers), `SearchResultsPage` navigation, `HomePage`/`SearchBusesPage` separate seat-vs-infant summary (`BK-01`), public `/bus-details`, `/connection-details`, and `/seat-selection` routes, and 5-minute persisted hold countdown preservation (`BK-04`).
- **Demo Adapter Note & Future Schema *(Historical `2026-12-02` — Superseded by `Layout-1C.2` & SQLite Schema `v3`)*:** At Phase 2.4B Step 1, SQLite (`trips` and `trip_seats`) stored `bus_type` and `trip_seats.seat_number` (note: `trip_seats` does **not** contain `row_index` or `col_index` columns) without normalized layout blueprint tables, and `DemoBusLayoutCatalogImpl` served hardcoded templates for `non_ac`, `ac_business`, and `ac_sleeper`. Since **`Layout-1C.2` (`2026-12-15`)**, `JsonFirstBusLayoutCatalogImpl` is the production `IBusLayoutCatalog` resolving bundled JSON blueprints (`assets/layouts/*.json`) whose bookable `seatCode` values map 1-to-1 to `trip_seats.seat_number` inventory records under SQLite **`databaseVersion = 3`**, while `DemoBusLayoutCatalogImpl` remains strictly as the approved missing-asset fallback for known demo coach types. Supporting operator-managed dynamic layouts in a future `v4+` migration would require normalized `bus_layouts`, `deck_layouts`, and `layout_elements` tables plus a `trips.layout_id` foreign key (deferred / out of scope).
- **Still Planned *(Updated via Section 14, Step 2D)*:** Passenger Information UI, Booking Review UI, Demo Payment UI/transaction, atomic Ticket/QR issuance (`tickets`, `ticket_legs`, encrypted `ticket_qr_tokens` via Schema `v3`), and E-Ticket Viewer/PDF UI remain pending. Seat confirmation in `SeatSelectionPage` currently stops after hold acquisition with a pending notice banner. *(Note: Persistent `SharedPreferences` Booking Draft storage, SQLite hold-validated draft restoration via `IRestoreBookingDraftUsecase`, and Auth-to-Guest transition foundation via `IHandleBookingAuthToGuestTransitionUsecase` were subsequently implemented in **Phase 2.4C Step 2D** — see Section 14.)*

---

## 14. Phase 2.4C Approved Decisions — Passenger Checkout, Demo Payment & Encrypted QR Architecture

*(Recorded 2026-12-02 following Phase 2.4C Audits. Implementation status: **Step 2A (`cryptography 2.9.0`, `flutter_secure_storage 11.2.0`, `android:allowBackup="false"`, `AGENTS.md` alignment), Step 2B (`migration_v3.dart` at `databaseVersion = 3` adding nullable `encrypted_token` and `key_version` to `ticket_qr_tokens`; `tickets` unmodified), Step 2C (QR security services under `lib/features/tickets/`), and Step 2D (`SharedPreferences` persistent Guest Session ID + JSON Booking Draft foundation, SQLite hold-validated restoration, and Auth-to-Guest transition usecases under `lib/features/booking/`) are Implemented**. Checkout UI/BLoCs, Demo Payment transaction, booking confirmation, ticket issuance [`tickets`/`ticket_legs`/`ticket_qr_tokens` writes], QR display UI, PDF export, and physical-device Android Keystore restart verification remain **Pending**.)*

| Decision # | Topic | Approved Option & Exact Requirements | Status |
| :--- | :--- | :--- | :--- |
| **Decision 1 (`PC-01`)** | **Persistent Booking Draft Storage** | **Option B — `SharedPreferences`:** Persist booking draft as JSON (journey type, trip IDs, `PassengerBreakdown`, `seatCount` & `infantCount`, selected seats, `BookingDraftPassengerEntity` slots using `fullName`, cached expiry metadata, and `BookingDraftOwnerContext`) AND persist CSPRNG Guest Session ID (`IGuestSessionStore`) so active guest holds remain recognizable after app restart. Validate owner + every hold against SQLite (`IRestoreBookingDraftUsecase` + `IVerifySeatHoldsUsecase`, single source of truth; connecting legs verified/cleared atomically). Expired/invalid holds preserve journey & passenger info while clearing seats and requiring new seat selection. Clear draft after future confirmation or explicit abandonment. **Demo Limitation Notice:** `SharedPreferences` is unencrypted storage, so passenger PII at rest in drafts is an accepted local demo limitation; **never** store encryption keys, QR raw tokens, or cryptographic secrets in `SharedPreferences` and never create a `booking_drafts` SQLite table. *(Persistence, restoration & transition foundation implemented in Step 2D; Checkout UI/confirmation pending.)* | `Implemented — Foundation Ready (UI & Confirmation Pending)` |
| **Decision 2 (`PC-02`)** | **Auth Session Expiry / Logout Mid-Checkout** | **Option B — Switch to Guest:** Never convert authenticated (`hold_user_id`) holds directly into guest (`hold_session_id`) holds. Attempt clean release of authenticated holds via `IReleaseSeatHoldsUsecase.releaseAuthenticatedHoldsOnTransition`; if release fails, report failure cleanly and proceed safely because SQLite lazy expiry reclaims stale authenticated holds after 5 minutes. Resolve/create persistent Guest Session ID via `BookingHoldOwnerProviderImpl.resolveOrCreateGuestOwner`, preserve journey & entered passenger draft information (`fullName`, `mobile`, `email`), strip `savedPassengerId`s, clear previous seat selections, switch ownership to guest, and require fresh seat selection + new guest-owned holds before future confirmation (`bookings.user_id = NULL`). *(Transition usecase implemented in Step 2D; Checkout UI & confirmation pending.)* | `Implemented — Transition Foundation Ready (UI Pending)` |
| **Decision 3 (`PC-03`)** | **Demo Payment UI** | **Option A — Outcome Selector:** Support payment methods `Mobile Banking` (`mobile_banking`), `Card` (`card`), and `Demo Cash` (`cash_demo`), plus explicit simulation outcome selector (`Success` [default], `Failed`, `Cancelled`), and actions `Confirm Demo Payment` and `Cancel Payment`. Enforce `idempotency_key` + request fingerprint checks and revalidate active caller seat holds immediately before confirmation; failed or cancelled payments issue zero tickets. | `Approved` *(Pending Implementation)* |
| **Decision 4 (`PC-04`)** | **Atomic Booking Confirmation & Ticket Issuance** | **Option A — Single SQLite Transaction:** On `Success`, a single atomic `db.transaction` executes all 10 steps: (1) revalidate active seat holds & caller ownership, (2) create `bookings`, (3) create `booking_legs`, (4) create `booking_passengers` snapshots, (5) persist `demo_payments` (`success`), (6) mark `trip_seats` `booked` (clearing hold fields), (7) create `tickets`, (8) create `ticket_legs` (2 legs for connecting), (9) create encrypted `ticket_qr_tokens`, (10) create `notifications` (authenticated users only). Commit only when all succeed; roll back everything on any failure. **Boundary:** DB ticket/QR records are created at confirmation; E-Ticket viewer, QR display UI, and PDF export remain future UI phases; passenger-side QR scanning is not required. Connecting invariants remain `1` Master Booking, `2` `booking_legs`, `2` `booking_passengers` per logical passenger, `1` Master E-Ticket per seat-occupying passenger, `2` `ticket_legs` & `1` encrypted QR token per Master E-Ticket. | `Approved` *(Pending Implementation)* |
| **Decision 5 (`PC-05`)** | **QR Raw Token Storage** | **Option A — Encrypted Token Storage:** Generate a cryptographically secure random opaque token; store its `SHA-256` hash (`token_hash`) for verification; encrypt the raw token using authenticated encryption (`AES-256-GCM`) with keys kept strictly in secure key storage (never in SQLite or `SharedPreferences`). Recover the exact same raw token after app restart without silently generating replacement tokens when decryption/key lookup fails. Never include passenger PII, ticket number, database UUID, or `token_hash` inside the QR payload. Local encryption does **not** provide cross-device or server-side verification. *(Security services implemented in Step 2C; booking/ticket persistence, QR UI, PDF export, and device verification pending.)* | `Implemented — Services Verified (Persistence & UI Pending)` |
| **Decision 6 (`PC-06`)** | **Security Dependencies** | **Option A — `cryptography` + `flutter_secure_storage`:** Installed as direct dependencies in Step 2A: `cryptography: ^2.9.0` (resolved `2.9.0` for `AES-256-GCM`), `flutter_secure_storage: ^11.2.0` (resolved `11.2.0` for secure key storage), and existing `crypto: ^3.0.6` (`3.0.8` for `SHA-256`), verified against Flutter `3.38.5` / Dart `3.10.4` / AGP `8.11.1` / Kotlin `2.2.20` (`minSdk 24`). Step 2C security services implemented under `lib/features/tickets/`. | `Implemented — Verified in Tests` |
| **Decision 7 (`PC-07`)** | **Android Backup Policy** | **Option A — Disable App Backup:** Implemented `android:allowBackup="false"` in `android/app/src/main/AndroidManifest.xml` (Step 2A). Do not rely on Android OS Backup to recover local drafts, SQLite database contents, or QR encryption keys; app reinstall or device change does not guarantee recovery of local QR tokens and provides no server-side/cross-device recovery. | `Approved` *(Manifest Configured)* |
| **Decision 8 (`PC-08`)** | **SQLite Schema v3 (`ticket_qr_tokens`)** | **Option A — Combined Ciphertext:** Implemented via `migration_v3.dart` (`databaseVersion = 3`) adding nullable columns `encrypted_token TEXT NULL` and `key_version INTEGER NULL` directly on `ticket_qr_tokens` (`tickets` unmodified; `token_hash` remains on `ticket_qr_tokens`). Preserves all existing columns, foreign keys, checks, and `uidx_active_qr_per_ticket`. Legacy hash-only rows keep `NULL` for both new columns without placeholder tokens. *(Step 2C security services implemented; booking confirmation, ticket issuance, and physical-device Keystore verification remain pending.)* | `Implemented — Schema v3 & Security Services Ready` |

### 14.1 Phase 2.4C Additional Security & Data Integrity Mandates
1. SQLite is the single source of truth for seat availability, ownership, and hold expiry.
2. Payment confirmation (`success`) cannot proceed with expired, `'available'`, `'booked'`, `'blocked'`, or foreign-owned seats.
3. Only currently active `'held'` seats owned by the active checkout owner (`hold_user_id` OR `hold_session_id`, `hold_expiry >= nowUtcMs`) are eligible for confirmation.
4. `demo_payments` idempotency fingerprint mismatches (`booking_id`, `amount_minor`, `method`, `booking_type`, `user_id`) must fail with `FailureType.conflict`.
5. Only one `status = 'success'` payment is allowed per booking (`uidx_demo_payments_success_booking`).
6. Raw tokens, encryption keys, plaintext QR payloads, and sensitive cryptographic blobs must never be logged.
7. Missing keys, invalid authentication tags, corrupted ciphertext, unsupported `key_version` values, and decrypted token/`token_hash` mismatches must fail safely without fallback token creation.
8. Missing key on read must never trigger automatic key recreation (keys are initialized only on write if absent).
9. Revoked `ticket_qr_tokens` (`status = 'revoked'`) must never be returned by active-token retrieval.
10. Infants (`BK-01`) never occupy seats, never create `booking_passengers` rows, and never receive separate E-Tickets.
11. Saved Passenger ownership (`SP-01`–`SP-07`) and immutable `booking_passengers` snapshots (`BK-02` / `ON DELETE SET NULL`) remain strictly enforced.
12. All money stays integer poisha (`*_minor INTEGER`) and all SQLite timestamps stay UTC epoch milliseconds (`INTEGER`).

---

## Implementation Note — Dynamic Bus Layout Engine (`Layout-1A`, Domain Schema & Backward Compatibility)

- **Implemented (`2026-12-11`):** Backward-compatible evolution of the physical Bus Layout domain entities in `lib/features/booking/domain/entities/bus_layout.dart` plus validation report value objects in `lib/features/booking/domain/entities/layout_validation_report.dart`:
  - **`BusLayout`:** Added `schemaVersion` (default `1`), `revision` (default `1`), optional compatibility `coachTypeKey` (default `''`), `operatorId` (`String?`), `localizedNames` (`Map<String, String>`), and `metadata` (`Map<String, Object?>`), while keeping `version` (default `'1.0.0'`) and `rendererKind` (`LayoutRendererKind`: `grid`, `position`, `multiDeck`) compatible.
  - **Layout vs Deck Rendering Separation:** Kept layout-level `LayoutRendererKind` (`grid`, `position`, `multiDeck`) separate from deck-level `DeckRenderMode` (`grid`, `position`, `hybrid`) while projecting compatible getters (`deck.rendererKind`, `deck.rows`, `deck.columns`, `deck.canvasWidth`, `deck.canvasHeight`) so existing renderers and `BusLayoutValidator` continue working unchanged.
  - **`GridDeckConfig` & `LayoutCanvasSize`:** Added pure immutable `Equatable` domain value objects (`rows`, `columns`, `columnWeights`, `rowGap`, `columnGap`, `cellAspectRatio`; `width`, `height`) with zero Flutter UI imports.
  - **`LayoutElement` & Extensible Element Types:** Added canonical `elementTypeKey` (`String`), nullable `knownType` (`LayoutElementType?`), explicit `isBookable` override, `seatCategory`, `localizedLabels`, `accessibilityTags`, `rowSpan` / `colSpan` (default `1`), and `hints`, retaining unknown canonical element type strings without expanding the closed `LayoutElementType` enum or altering current renderers.
  - **Validation Report Value Objects:** Added `LayoutValidationSeverity`, `LayoutValidationIssue`, and `LayoutValidationReport` to prepare fatal-error vs visual-warning reporting for Layout-1B without altering `BusLayoutValidator` yet.
- **Physical Layout vs Trip Inventory Invariant:** Physical layout definitions remain strictly decoupled from trip inventory (`trip_seats`), fares, holds, and booking ownership (`seatCode` ↔ `trip_seats.seat_number` 1-to-1 bijection).
- **Database Schema:** SQLite remains on **`databaseVersion = 3`** with zero table, column, migration, or seed modifications.

---

## Implementation Note — Dynamic Bus Layout Engine (`Layout-1B`, Versioned JSON Schema, Parser & Bundled Assets)

- **Implemented (`2026-12-12`):**
  - **Versioned JSON Schema (`schema_version = 1`):** Snake-case JSON blueprint specification covering root layout properties (`schema_version`, `layout_id`, `layout_revision`, `version`, `coach_type_key`, `operator_id`, `localized_names`, `renderer_kind`, `metadata`, `decks`), deck properties (`id`, `deck_order`, `label_key`, `localized_labels`, `render_mode`, `grid_config`, `canvas_size`, `elements`), grid configuration (`rows`, `columns`, `column_weights`, `row_gap`, `column_gap`, `cell_aspect_ratio`), and element properties (`id`, `type`, `is_bookable`, `seat_code`, `seat_category`, `localized_labels`, `accessibility_tags`, `row`, `column`, `row_span`, `col_span`, `x`, `y`, `width`, `height`, `rotation`, `orientation`, `hints`, `metadata` — with element `orientation` and `metadata` stored immutably inside `LayoutElement.hints`).
  - **Handwritten Type-Safe Parser (`lib/features/booking/data/parsers/bus_layout_json_parser.dart`):** `BusLayoutJsonParser` converts JSON strings/maps into deeply unmodifiable Layout-1A domain entities (`Either<Failure, BusLayout>`), validates JSON primitive types and finite bounds before construction, requires non-empty `coach_type_key` at parse time, rejects unsupported `schema_version` values (`parse_unsupported_schema_version`), rejects empty/whitespace localized strings (`localized_names` / `localized_labels`), rejects conflicting duplicate keys when both top-level `orientation`/`metadata` and matching `hints` keys are provided, preserves unknown non-empty element `type` strings without enum coercion, and prevents raw `TypeError` / null-check crashes on malformed inputs. Parsing errors (`parse_*` codes) remain separate from `BusLayoutValidator` rules.
  - **Validation Integration (`lib/features/booking/domain/validators/bus_layout_validator.dart`):** Preserves unknown non-bookable decorative elements cleanly while explicitly rejecting unknown bookable element types (`unsupported_bookable_element`), blank element types (`invalid_element_type`), and unsupported schema/revision headers (`schemaVersion != 1` / `revision <= 0`).
  - **Bundled Physical Layout Assets (`assets/layouts/` + `AppAssets` + `BundledLayoutAssetLoader`):** Added `non_ac_2x2.json`, `ac_business_2x1.json`, and `ac_sleeper_multi_deck.json` registered in `pubspec.yaml`, preserving `A1`–`D4` seat parity with `DemoBusLayoutCatalogImpl` and strictly excluding live seat status, booking holds, or trip fares.
- **Legacy Preservation & Current Limitations *(Historical at `Layout-1B` [`2026-12-12`] — Superseded by `Layout-1C.1`–`Layout-1C.5.2`)*:** At the conclusion of `Layout-1B`, `DemoBusLayoutCatalogImpl` remained the active `IBusLayoutCatalog`, renderers (`GridDeckRenderer`, `PositionDeckRenderer`, `MultiDeckBusLayoutRenderer`) and `SeatSelectionBloc` were untouched, and `BusLayoutValidator` validated single-cell occupancy and unrotated AABBs only. Subsequent `Layout-1C` milestones superseded those limitations while keeping SQLite at **`databaseVersion = 3`**:
  - Renderer registries & safe fallback dispatch: implemented in **`Layout-1C.1`**.
  - Production JSON-first `IBusLayoutCatalog` (`JsonFirstBusLayoutCatalogImpl`, with `DemoBusLayoutCatalogImpl` retained solely as missing-asset fallback) and `SeatSelectionBloc` async load guard: implemented in **`Layout-1C.2`**.
  - Spanned grid overlap, custom `columnWeights`, gaps, and `cellAspectRatio`: implemented in **`Layout-1C.3`** (originally listed as deferred to `Layout-1D/1E/1F`).
  - Rotated OBB validation and orientation-aware rendering: implemented in **`Layout-1C.4`**.
  - Hybrid deck rendering (`Grid Base + Freeform Decorative Overlay`): implemented in **`Layout-1C.5`**.
  - Shared hybrid logical geometry (`HybridDeckGeometry`) and cross-layer SAT OBB collision validation: implemented in **`Layout-1C.5.2`**.
  - *(Still deferred)*: Future layouts adding seat counts/codes beyond the seeded 16-seat (`A1`–`D4`) model or operator-managed layouts remain deferred and would require matching `SeedData` or a future `v4+` SQLite schema expansion (`trips.layout_id`) when in scope.

---

## Implementation Note — Dynamic Bus Layout Engine (`Layout-1C.1` & `Layout-1C.2`, Renderer Registries & JSON-First Async Catalog)

- **Layout-1C.1 (`2026-12-15`):** Introduced compile-time `DeckLayoutRendererRegistry` (`DeckRenderMode.grid`, `DeckRenderMode.position`; `DeckRenderMode.hybrid` initially failed closed cleanly because its renderer was not yet registered — subsequently implemented and registered in **`Layout-1C.5`**) and `LayoutElementRendererRegistry` (separating bookable `'seat'`/`'sleeper'` tiles from built-in decor, rendering unknown decor safely via `GenericDecorElementWidget`, and failing closed on unknown bookable elements via `UnsupportedBookableElementWidget`), locale-aware `BookingL10nMapper` resolution (`resolveDeckLabelForLocale`, `resolveElementLabelForLocale`), and non-mutating `deckOrder` sorting in `MultiDeckBusLayoutRenderer`.
- **Layout-1C.2 (`2026-12-15`):** Integrated bundled JSON layout resolution into production via asynchronous `IBusLayoutCatalog.resolveLayoutForCoachType(String busType)` implemented by `@LazySingleton(as: IBusLayoutCatalog)` `JsonFirstBusLayoutCatalogImpl` (`lib/features/booking/data/services/json_first_bus_layout_catalog_impl.dart`):
  - **Resolution Policy:** Valid bundled JSON (`BundledLayoutAssetLoader` + `BusLayoutJsonParser` + `BusLayoutValidator`) is the primary production source (`non_ac` → `assets/layouts/non_ac_2x2.json`, `ac_business` → `assets/layouts/ac_business_2x1.json`, `ac_sleeper` → `assets/layouts/ac_sleeper_multi_deck.json`), cached immutably in memory and deduplicated across concurrent calls.
  - **Missing-Asset-Only Fallback:** Genuinely missing assets (`layout_asset_missing`) for registered demo bus types fall back to `@lazySingleton DemoBusLayoutCatalogImpl.resolveLayoutForCoachTypeSync` with a diagnostic warning; bundle unavailability (`layout_asset_bundle_unavailable`), malformed JSON, parser failures, validation failures, and unsupported bus types (`notFound`) never fall back and are never cached.
  - **SeatSelectionBloc & DI:** Updated `ServiceModule` (`AssetBundle => rootBundle`), regenerated `lib/core/di/injection.config.dart`, updated `SeatSelectionBloc` direct and connecting flows with a monotonic `_loadGeneration` guard preventing stale async completions from overwriting newer requests, and preserved SQLite **`databaseVersion = 3`** alongside all existing seat hold, booking, payment, and QR rules.
- **Layout-1C.3 (`2026-12-15`):** Extended `BusLayoutValidator` and `GridDeckRenderer` (`lib/features/booking/domain/validators/bus_layout_validator.dart`, `lib/features/booking/presentation/widgets/seat_layout/grid_deck_renderer.dart`) to honor `rowSpan`, `colSpan`, `columnWeights`, `rowGap`, `columnGap`, and `cellAspectRatio` (`width / height`) while keeping SQLite `databaseVersion = 3` and existing seat selection/hold rules untouched.
  - **Validator Rules:** Enforces positive `rowSpan`/`colSpan`, span grid bounds (`r + rowSpan <= rows`, `c + colSpan <= columns`), full-span cell reservation (`overlapping_layout_elements` in any element order), finite positive `columnWeights` matching column count (`invalid_grid_column_weights`), finite non-negative `rowGap`/`columnGap` (`invalid_grid_gaps`), and finite positive `cellAspectRatio` (`invalid_cell_aspect_ratio`).
  - **Grid Renderer Strategy:** Normalizes `columnWeights` against the widest track (`maxWeight`, preserving exact track ratios and scale-invariance while bounding `1.0` reference width to `[44.0, 68.0]` at `Layout-1C.3` — subsequently updated to a practical `48.0` logical px minimum seat-dimension floor with `480.0` max skew boost in **`Layout-1C.6 Step 2`** — and applying `cellAspectRatio` as `width / height` or preserving legacy `max(50.0, unitWidth * 1.02)` when omitted), places deterministically sorted elements into a bounded `Stack` via `Positioned` slots spanning multi-cell tracks including internal gaps, and wraps in horizontal `SingleChildScrollView` so narrow or dense grids scroll without overflow.
- **Layout-1C.4 (`2026-12-15`):** Added shared rotated-rectangle geometry (`lib/features/booking/domain/validators/layout_rotation_geometry.dart`), rotated canvas/OBB validation in `BusLayoutValidator`, rotated hit-test bounding box framing in `PositionDeckRenderer`, and orientation-aware arrangement in `SeatLayoutTileWidget` and decor widgets (`vertical`, `horizontal`, `forward`, unknown fallback to `standard`) while preserving seat identity, `Key('seat_tile_${tripSeat.id}')`, and SQLite **`databaseVersion = 3`**.
- **Layout-1C.5 (`2026-12-15`):** Implemented `HybridDeckRenderer` (`Grid Base + Freeform Decorative Overlay`) in `lib/features/booking/presentation/widgets/seat_layout/hybrid_deck_renderer.dart` and registered `DeckRenderMode.hybrid` inside `DeckLayoutRendererRegistry.standard()`:
  - **Coordinate Classification & Validation:** Added deterministic `BusLayoutValidator.classifyHybridElement` strictly distinguishing grid vs freeform elements without type-name inference, rejecting ambiguous grid+freeform fields (`ambiguous_element_coordinates`), missing coordinates (`missing_element_coordinates` / `invalid_grid_coordinates` / `invalid_position_coordinates`), and bookable freeform elements (`bookable_element_must_be_grid`), while enforcing both grid constraints and rotated-OBB canvas constraints on hybrid decks.
  - **Shared Synchronized Rendering:** Extracted non-scrolling stack builders (`GridDeckRenderer.computeGeometry` / `buildGridStack` and `PositionDeckRenderer.buildPositionStack`) so `HybridDeckRenderer` renders Grid Base first and Freeform Decorative Overlay above it with identical top-left origin, uniform `gridWidth / canvasWidth` transform (intermediate `Layout-1C.5` approach, subsequently superseded in **`Layout-1C.5.2`** by `HybridDeckGeometry` `canvasSize`-anchored tracks and `scale = renderWidth / canvasWidth`), single horizontal `SingleChildScrollView`, and bounded `Stack`. SQLite remains **`databaseVersion = 3`**.
- **Layout-1C.5.2 (`2026-12-15`):** Introduced `HybridDeckGeometry` (`lib/features/booking/domain/validators/hybrid_deck_geometry.dart`) anchoring `DeckRenderMode.hybrid` grid tracks directly to `DeckLayout.canvasSize` (`logicalUnitWidth = (canvasWidth - totalColGaps) / sumNormalizedColumnWeights`, `logicalRowHeight = cellAspectRatio != null ? logicalUnitWidth / cellAspectRatio : logicalUnitWidth * 1.02`, validating `grid_exceeds_canvas_bounds`). Updated `BusLayoutValidator` to perform deterministic cross-layer SAT OBB collision checks (`overlapping_layout_elements` with conflicting element IDs) between every bookable grid seat and every freeform decorative overlay element, and updated `HybridDeckRenderer` to scale the unified `(canvasWidth × canvasHeight)` frame uniformly (`scale = renderWidth / canvasWidth`) across all viewport widths without altering relative grid-to-overlay positions. SQLite remains **`databaseVersion = 3`**.
- **Layout-1C.6 Step 1 (`2026-12-15`):** Stabilized `SeatLayoutTileWidget` (`lib/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart`) by replacing viewport-dependent ScreenUtil `.w`/`.h`/`.sp`/`.r` internal tile metrics with `LayoutBuilder` constraint-derived `_SeatTileMetrics` (clamped proportional padding, border radius, icon sizing, icon-to-label gap, and nominal label size independent of outer screen resolution), replacing unbounded `FittedBox` text shrinking with `TextPainter`-bounded sizing clamped at `9.5` logical px (`TextOverflow.ellipsis` + `maxLines: 1`) while preserving full seat identifiers in `Semantics` (`excludeSemantics: true`) and `Tooltip(excludeFromSemantics: true)`. Renderer geometry, inventory mapping, booking logic, and SQLite **`databaseVersion = 3`** remain unchanged.
- **Layout-1C.6 Step 2 (`2026-12-15`):** Implemented responsive renderer scaling, `48px` bookable seat sizing, `480px` Position/Hybrid tablet width capping, and horizontal centering across all four deck renderers while keeping SQLite **`databaseVersion = 3`** and `HybridDeckGeometry` invariants intact:
  - **`GridDeckRenderer`:** Raised usable floor from `44.0` to `48.0` and evaluates every placed bookable seat's column weights, spans, internal gaps, and `cellAspectRatio` so the narrowest bookable seat scales toward `>= 48.0` (scrolling horizontally on narrow viewports, with extreme aspect/weight skew capped cleanly at `480.0` grid width to prevent unbounded bloat).
  - **`DeckResponsiveSizing`, `PositionDeckRenderer`, and `HybridDeckRenderer`:** Shared sizing helper (`lib/features/booking/presentation/widgets/seat_layout/deck_responsive_sizing.dart`) computes `minRenderWidth` from bookable dimensions (bounded by `2.5×` max scale boost for tiny boxes), caps rendered deck width at `480.0` (`max(480.0, minRenderWidth)` when wider geometry is needed to preserve `48px` seats), applies the uniform `renderWidth / canvasWidth` transform across `HybridDeckRenderer` grid + overlay layers without decoupling, and centers narrowed decks horizontally inside `SingleChildScrollView`.
  - **`MultiDeckBusLayoutRenderer`:** Replaced `.w`/`.h`/`.r` container scaling with fixed responsive container padding (`6.0` below `340px` width, `8.0` otherwise), centered `Wrap` deck tabs, and top-center aligned active deck containers.
- **Layout-1C.6 Step 3 (`2026-12-15`):** Removed unbounded ScreenUtil `.w`/`.h`/`.r`/`.sp` outer chrome inflation from `SeatSelectionPage` (`lib/features/booking/presentation/pages/seat_selection_page.dart`) and added optional `borderRadius` on `ProfileMenuCard` (`lib/core/widgets/profile_menu_card.dart`), introducing `_SeatSelectionMetrics` (`MediaQuery.sizeOf`-bounded horizontal page padding `12.0` / `16.0` / `24.0`, card padding `10.0` / `12.0` / `16.0`, fixed `16.0` card radius, `14.0` banner radius, `20.0` banner icons, and compact bottom-bar insets) without adding a global page-width limit or altering Step 2's `480px` Position/Hybrid policy, booking rules, or SQLite **`databaseVersion = 3`**. Verified in `test/responsive/responsive_audit_test.dart` (Grid 2+2 `trip_dac_cgp_d0` and Multi-Deck Position `trip_dac_zyl_d0` `SeatSelectionPage` across all 7 viewports `320×640`..`1080×2340` with Light/Dark & EN/BN; Hybrid and Connecting `SeatSelectionPage` seat toggles, blocked-seat immunity, fare summary, and CTA gating across boundary viewports `320×640` and `1080×2340`; plus `Secondary & Booking Responsive Coverage` across `320×640`, `375×812`, `430×932`, `640×360`, and `812×375`) and in `test/features/booking/presentation/widgets/seat_layout/responsive_deck_renderers_test.dart` (Grid `non_ac_2x2`, AC Business `ac_business_2x1`, Multi-Deck Position `ac_sleeper_multi_deck`, and Hybrid deck renderers verified across all 7 viewports `320×640`..`1080×2340`).
- **Layout-1C.7 Step 1 (`2026-12-15`):** Hardened end-to-end booking integration and `SeatSelectionBloc` regression coverage with zero production architecture or database (`databaseVersion = 3`) changes:
  - **Direct AC Business 2+1 & System Theme Flow (`test/features/booking/presentation/pages/booking_flow_integration_test.dart`):** Added deterministic end-to-end verification for `trip_dac_rjh_d0` (Dhaka → Rajshahi, resolving `ac_business_2x1.json` 2+1 row geometry and back 4-seat row via JSON-first catalog), SQLite seat hold acquire/release round-trip, EN/BN localization toggling, and `ThemeMode.system` platform brightness transitions (`Brightness.dark` ↔ `Brightness.light` with `addTearDown` brightness reset and `rootBundle.clear()` cross-test isolation).
  - **Connecting Hold Resumption (`test/features/booking/presentation/pages/booking_flow_integration_test.dart`):** Extended connecting journey integration flow to verify Leg 1 & Leg 2 SQLite `hold_expiry`, back navigation to `ConnectionDetailsPage`, deterministic `+90s` clock advance without extending original `hold_expiry`, resumed countdown accuracy, independent Leg 1 / Leg 2 tab switching, and clean release leaving zero stale SQLite or UI selections.
  - **Fail-Closed Catalog Error & Retry Recovery (`test/features/booking/presentation/pages/booking_flow_integration_test.dart`):** Verified fail-closed `ErrorView` (`Key('seat_selection_error_view')`) with zero interactive seat tiles on catalog failure, followed by clean Retry recovery loading the valid JSON layout and supporting hold acquire/release.
  - **BLoC Regression Coverage (`test/features/booking/presentation/bloc/seat_selection_bloc_test.dart`):** Verified `leg1ActiveDeckIndex` / `leg2ActiveDeckIndex` preservation across hold acquisition, refresh, release, and leg switching, plus connecting multi-leg hold expiry clearing both leg selections and holds cleanly while retaining loaded layouts and active deck indices.

---

## 15. Dynamic Bus Layout Engine Approved Decisions (`BLE-01`–`BLE-11`)

*(Consolidated from `Layout-1A` through `Layout-1C.7` implementation records. All 11 architectural decisions below are implemented and test-verified with SQLite remaining at `databaseVersion = 3` and the passenger app remaining an offline local demo.)*

| ID | Decision Topic | Approved Rule & Architectural Invariants | Milestone(s) | Status |
| :--- | :--- | :--- | :--- | :--- |
| **`BLE-01`** | **Versioned JSON Schema & Immutable Domain Model** | Physical coach blueprints use pure, deeply immutable `Equatable` domain models (`BusLayout`, `DeckLayout`, `GridDeckConfig`, `LayoutCanvasSize`, `LayoutElement`, `LayoutRendererKind`, `DeckRenderMode`) with `schemaVersion = 1` and `revision >= 1`. Unknown canonical `elementTypeKey` strings are retained without expanding the closed `LayoutElementType` enum, and domain entities keep zero Flutter UI imports. | `Layout-1A`, `Layout-1B` | `Approved & Implemented` |
| **`BLE-02`** | **JSON Parsing, Validation & Bundled Assets** | Handwritten type-safe `BusLayoutJsonParser` (`Either<Failure, BusLayout>`) validates primitive types, bounds, non-empty `coach_type_key`, `schema_version = 1`, non-empty localized labels, and conflicting duplicate keys before constructing unmodifiable entities. Bundled physical blueprints (`assets/layouts/non_ac_2x2.json`, `ac_business_2x1.json`, `ac_sleeper_multi_deck.json`) are loaded via `BundledLayoutAssetLoader`, preserve `A1`–`D4` seat parity, and strictly exclude live seat statuses, fares, holds, or booking ownership. | `Layout-1B` | `Approved & Implemented` |
| **`BLE-03`** | **JSON-First Asynchronous Catalog Resolution** | `IBusLayoutCatalog` (`resolveLayoutForCoachType`) is implemented in production by `@LazySingleton(as: IBusLayoutCatalog) JsonFirstBusLayoutCatalogImpl`, resolving, parsing, and validating bundled JSON blueprints first, caching validated layouts immutably in memory, and deduplicating concurrent in-flight requests per canonical coach type. `SeatSelectionBloc` guards async loads with a monotonic `_loadGeneration` counter. | `Layout-1C.2` | `Approved & Implemented` |
| **`BLE-04`** | **Missing-Asset Fallback vs. Fail-Closed Error Policy** | Fallback to `DemoBusLayoutCatalogImpl` is permitted **only** when a registered demo coach type's bundled asset is genuinely missing (`layout_asset_missing`), emitting a diagnostic warning without caching the fallback as JSON. Bundle unavailability (`layout_asset_bundle_unavailable`), malformed JSON, parser errors (`parse_*`), validation failures, and unsupported coach types (`notFound`) fail closed without fallback; `SeatSelectionPage` displays `ErrorView` with zero interactive seat tiles and supports Retry recovery. | `Layout-1B`, `Layout-1C.2`, `Layout-1C.7` | `Approved & Implemented` |
| **`BLE-05`** | **Renderer Registries & Unknown Element Handling** | `DeckLayoutRendererRegistry` dispatches `DeckRenderMode` (`grid`, `position`, `hybrid`) and fails closed on unregistered modes (`UnsupportedDeckRenderModeWidget`). `LayoutElementRendererRegistry` separates bookable builders (`'seat'`, `'sleeper'`) from decorative builders (`empty`, `aisle`, `driver`, `door`, `stairs`, `toilet`): unsupported bookable element types fail closed (`unsupported_bookable_element` / `UnsupportedBookableElementWidget`), whereas unknown non-bookable decorative elements use a safe non-interactive fallback (`GenericDecorElementWidget`) with locale-aware label resolution (`BookingL10nMapper`). | `Layout-1C.1`, `Layout-1C.5` | `Approved & Implemented` |
| **`BLE-06`** | **Grid Geometry, Weighted Columns & Spans** | `GridDeckRenderer` and `BusLayoutValidator` support `rowSpan`, `colSpan`, `columnWeights` (normalized against `maxWeight` for scale-invariant track ratios), `rowGap`, `columnGap`, and `cellAspectRatio` (`width / height`; standalone grid defaults row height to `max(50.0, unitWidth * 1.02)` when omitted), validating positive spans, grid bounds, and full-span occupancy (`overlapping_layout_elements`) inside a horizontally scrollable centered stack. | `Layout-1C.3`, `Layout-1C.6 Step 2` | `Approved & Implemented` |
| **`BLE-07`** | **Rotation & Visual Orientation Behavior** | `LayoutRotationGeometry` enforces tight rotated AABB canvas bounds and 2D SAT OBB overlap checks in `BusLayoutValidator`; `PositionDeckRenderer` wraps rotated items in rotated AABB `Positioned` + `OverflowBox` + `Transform.rotate` so hit-test regions match rotated bounds. `SeatLayoutTileWidget` and decor widgets honor `hints['orientation']` (`vertical`, `horizontal`, `forward`, unknown fallback to `standard`) without altering seat codes or identity keys (`Key('seat_tile_${tripSeat.id}')`). | `Layout-1C.4` | `Approved & Implemented` |
| **`BLE-08`** | **Hybrid Layout Engine: Grid Base + Freeform Decorative Overlay** | `DeckRenderMode.hybrid` (`HybridDeckRenderer`) renders a Grid Base layer beneath a Freeform Decorative Overlay layer. `BusLayoutValidator.classifyHybridElement` classifies elements solely by coordinate fields and bookability, rejecting ambiguous mixed grid+position fields (`ambiguous_element_coordinates`), missing coordinates, and bookable freeform elements (`bookable_element_must_be_grid`). | `Layout-1C.5` | `Approved & Implemented` |
| **`BLE-09`** | **Shared Hybrid Logical Geometry & Collision Validation** | `HybridDeckGeometry` anchors hybrid grid tracks directly to `DeckLayout.canvasSize` (`grid_exceeds_canvas_bounds` validation) as the single source of truth shared between `BusLayoutValidator` and `HybridDeckRenderer`. Grid Base and Freeform Decorative Overlay share one unified `(canvasWidth × canvasHeight)` coordinate space and uniform scale transform (`scale = renderWidth / canvasWidth`), and `BusLayoutValidator` enforces SAT OBB non-overlap between every bookable grid seat and every non-empty freeform decorative overlay element (`overlapping_layout_elements`). | `Layout-1C.5.2` | `Approved & Implemented` |
| **`BLE-10`** | **Responsive Sizing, 48px Touch Target Policy & 480px Tablet Cap** | `SeatLayoutTileWidget` uses `LayoutBuilder`-derived `_SeatTileMetrics` and `TextPainter`-bounded sizing (min `9.5` logical px, ellipsis + full `Semantics`/`Tooltip`) instead of ScreenUtil `.w`/`.h`/`.sp`/`.r`; `SeatSelectionPage` uses `MediaQuery.sizeOf`-bounded `_SeatSelectionMetrics` without adding a global page-width cap; `MultiDeckBusLayoutRenderer` uses fixed padding (`6.0`/`8.0`) and centered `Wrap` tabs. `DeckResponsiveSizing` and `GridDeckRenderer` target `>= 48.0` logical px bookable seats (scrolling horizontally on narrow screens) and cap Position/Hybrid deck width at `480.0` logical px on tablets with horizontal centering — with two documented geometry-cap exceptions: (a) `DeckResponsiveSizing.maxBookableScaleFactor = 2.5` for tiny canonical boxes (using `max(480.0, minRenderWidth)` when wider width is required), and (b) `GridDeckRenderer` `maxBoostGridWidth = 480.0` under extreme column-weight or aspect-ratio skew. | `Layout-1C.6 Steps 1–3` | `Approved & Implemented` |
| **`BLE-11`** | **Booking Inventory Separation & SQLite v3 Invariants** | Physical layout blueprints remain strictly separated from SQLite inventory (`BusLayoutValidator.mapSeatsToTrip` enforces 1-to-1 `seatCode` ↔ `trip_seats.seat_number` bijection). SQLite remains at `databaseVersion = 3` (`v4+` layout tables and `trips.layout_id` remain deferred), and existing 16-seat seeded inventory (`SeedData`), 5-minute (`300,000 ms`) lazy-expiring holds (`BK-04`), atomic two-leg connecting holds, back-navigation countdown preservation, `leg1ActiveDeckIndex`/`leg2ActiveDeckIndex` preservation, and offline local-demo boundaries remain unchanged. | `Layout-1A`–`Layout-1C.7` | `Approved & Implemented` |

### 15.1 Final Verification Baseline *(Reported post-`Layout-1C.7` Audit State)*

*(Reported verification results from the completed `Layout-1C.7` audit baseline; earlier milestone notes above remain intact.)*

| Verification | Reported result |
| :--- | :--- |
| Full test suite | 518 passed |
| Failed tests | 0 |
| Skipped tests | 0 |
| Static analysis | 0 errors |
| SQLite schema version | 3 |

---

## 16. Phase 2.6 Approved Decisions — Cancellation, Demo Refund, Ticket Flex & Notifications (`D1`–`D8`)

*(Recorded 2026-12-16 following Phase 2.6 Step 0 / Step 0.1 audit and explicit product-owner approval. SQLite schema remains at `databaseVersion = 3`.)*

| ID | Decision Topic | Approved Requirement & Architectural Rules | Cross-Reference | Status |
| :--- | :--- | :--- | :--- | :--- |
| **`D1`** | **Guest Cancellation** | Only authenticated (signed-in) users can cancel tickets (`tickets.owner_user_id = authenticatedUserId` resolved at the use-case boundary). Guest Ticket Lookup remains read-only (**View Details**, **E-Ticket**, **PDF**). | `R-06`, Sec 11 | `User Confirmed / Approved` |
| **`D2`** | **Demo Refund Completion & Aggregate Payment Status** | Refundable cancellations (`100%` `>= 24h`, `75%` `6h–24h`) begin at `ticket_cancellations.refund_status = 'refund_pending_demo'`; `< 6h` (`0%`) cancellations record `'no_refund_applicable'`. Use a **manual `Simulate Demo Refund Completion` CTA on the Refund Status screen** to transition `'refund_pending_demo'` → `'refund_completed_demo'`. Compute `bookings.payment_status` strictly in integer poisha by comparing aggregate `completedRefundMinor` (`SUM` of `refund_amount_minor` with `refund_status = 'refund_completed_demo'`) against `originalPaidMinor`: `completedRefundMinor == 0` → `'paid'`; `0 < completedRefundMinor < originalPaidMinor` → `'partially_refunded_demo'`; `completedRefundMinor == originalPaidMinor` (with `originalPaidMinor > 0`) → `'refunded_demo'`. Pending refunds remain separate on `ticket_cancellations` and never count as completed; never mark a booking `'refunded_demo'` merely because all refundable tickets completed. | `Q-08`, `R-02`, `C-08` | `User Confirmed / Approved` |
| **`D3`** | **Multi-Passenger & Connecting Cancellation** | Cancel **one passenger's Master E-Ticket at a time** (do not add a bulk `Cancel All Eligible Tickets in Booking` CTA in Phase 2.6). Cancelling a connecting ticket affects **both `ticket_legs` (`leg_order` 1 & 2) of that passenger's ticket together** using Leg 1 `departure_at` for cutoff evaluation, while sibling passengers' tickets remain valid and `bookings.booking_status` transitions to `'partially_cancelled'` until all tickets are cancelled. | `R-02`, `PD-B07`, `UC-01` | `User Confirmed / Approved` |
| **`D4`** | **Cancellation vs. Active Ticket Flex Request** | Block ticket cancellation inside `db.transaction` while an active Ticket Flex request exists (`status IN ('pending', 'approved')`). The passenger must cancel the active Ticket Flex request first; never silently auto-cancel a Ticket Flex request during ticket cancellation. | `uidx_active_exchange_per_ticket`, Sec 5.3 #4 | `User Confirmed / Approved` |
| **`D5`** | **Connecting Journey Ticket Flex Eligibility** | Ticket Flex is available **only for eligible direct `issued` tickets** in Phase 2.6; connecting journey tickets are excluded. | `PD-B02` | `User Confirmed / Approved` |
| **`D6`** | **Demo Operator Approval & Session Isolation** | Enforce the two-step workflow **`Pending → Demo Operator Approve/Reject → Approved → Receiver Accept/Decline`**. Demo Operator controls live under the approved **Settings / Profile** workflow (`L-09` demo-labelled); receiver acceptance/decline runs after switching to the receiver account (`Q-06`). Clear all `SessionBloc`-scoped private caches on account switch/logout, and protect all Ticket Flex and Demo Operator routes with authenticated GoRouter guards. | `C-05`, `PD-P06`, `Q-06` | `User Confirmed / Approved` |
| **`D7A`** | **Post-Transfer Sender View & Neutral Lookup** | Sender sees a neutral Ticket Flex completion summary and the fixed 30/50/20 floor/remainder revenue split only — **never** the receiver's new Ticket ID, QR token, or QR image. Lookup of a `revoked_exchanged` ticket displays a neutral message stating the ticket is no longer active because of Ticket Flex (never exposing receiver PII and never showing a misleading `"Not Found"` message). | `L-07`, `Q-05`, `R-04`, `PC-05` | `User Confirmed / Approved` |
| **`D7B`** | **Receiver Replacement Ticket Exclusivity & Restrictions** | The receiver exclusively owns and accesses the replacement ticket, E-Ticket, QR, and PDF. A transferred replacement ticket **cannot be cancelled** via normal cancellation and **cannot be transferred again** via Ticket Flex. | `Project Flow` #22 / #9.3, Sec 9.1 #7 | `User Confirmed / Approved` |
| **`D8`** | **Notifications Inbox & Incoming Requests** | Include a minimal authenticated **Notifications Inbox** backed by the existing SQLite `notifications` table (no push notifications or backend), supporting listing, mark-as-read, and deep-linking to relevant Ticket Flex requests, alongside **Incoming Ticket Flex Requests** in the Ticket Flex workflow. | Tech Req Sec 7, `Q-06` | `User Confirmed / Approved` |
| **`Sync`** | **Ticket Flex Terminology Synchronization** | Use **`Ticket Flex`** consistently across all user-facing terminology and project documentation (removing user-facing `"Ticket Exchange"` / `"Ticket Handover"` labels as docs/UI are updated), while preserving existing SQLite schema identifiers (`ticket_exchange_requests`, `ticket_exchange_history`, and related columns) and the internal `features/handover/` directory. | `PD-P07`, `C-06` | `User Confirmed / Approved` |
