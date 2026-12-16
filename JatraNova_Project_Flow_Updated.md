JATRANOVA

Passenger App

Complete Screen Flow, UI Components & Business Logic

A clear, step-by-step specification for design and Flutter development

DEMO APPLICATION SPECIFICATION • VERSION 1.0 • 23 NOVEMBER 2026

# Document Purpose

This document explains how the JatraNova Passenger App should look and
behave. It defines the purpose of each screen, the order of its UI
components, what happens when a user interacts with those components,
and the business rules that must be followed.

It is written in simple English so that a UI/UX designer, Flutter
developer, tester, or project reviewer can understand the same product
requirements.

# Project Scope and Important Boundaries

| Area \| Project decision \|

| --- \| --- \|

| Application \| Passenger mobile application only. \|

| Implementation type \| Local demo application. No production backend
  or API integration. \|

| State management \| BLoC. \|

| Architecture \| Feature-first Clean Architecture. \|

| Local database \| sqflite. \|

| Payment \| Demo payment selection and simulation only. No real payment
  gateway or money transfer. \|

| Authentication \| Local demo account/session behaviour. No OTP flow.
  \|

| Notifications \| Locally generated demo notifications. No real
  push-notification service. \|

| Live tracking \| Simulated bus position and journey progress. No live
  GPS or operator dispatch integration. \|

| Operator approval \| Clearly labelled local demo approval. It must not
  be presented as real operator approval. \|

Important: Every screen must clearly communicate when an action is
simulated. Do not show a successful real payment, real refund, real
operator approval, or live bus location when the application only uses
local demo data.

# How to Read Each Screen Specification

Purpose explains why the screen exists.

Recommended layout explains the top-to-bottom component order.

UI components lists the visible controls and information.

User actions explains what should happen after a tap or selection.

Business rules and validation define what is allowed and what must be
blocked.

Required UI states describe loading, empty, error, disabled, and success
conditions where relevant.

Navigation explains the next screen or return path.

# Contents

1.  Product-wide rules and navigation

2.  Onboarding and account access

3.  Home and passenger discovery

4.  Search and bus discovery

5.  Seat selection and booking

6.  Tickets, cancellation and history

7.  Ticket handover

8.  Connecting journeys

9.  Tracking and supporting screens

10. Data and business logic rules

11. Reusable UI components

12. Main user flow diagrams

13. Corrections and decisions to confirm

# 1. Product-wide Rules and Navigation

## 1.1 User types and permissions

| Feature \| Guest user \| Logged-in user \|

| --- \| --- \| --- \|

| Search buses (from Home) \| Allowed \| Allowed \|

| View bus details \| Allowed \| Allowed \|

| Browse seat layout \| Allowed \| Allowed \|

| Create a booking \| Allowed (manual passenger entry) \| Allowed \|

| Access My Tickets \| Allowed (Ticket Lookup: Ticket Number + Mobile Number) \| Allowed (Full ticket list & history) \|

| Ticket Flex & Ticket Cancellation (`D1`) | Login required | Allowed |

| Access Profile & App Preferences \| Allowed (Theme, Language, Notification Preferences, Help, About, Legal, Login/Register) \| Allowed (Full profile & account management) \|

| Personal Info, Saved Passengers & Account Management \| Login required \| Allowed \|

| Browse public app information \| Allowed \| Allowed \|

When a guest opens an account-dependent feature or action (such as Personal Information, Saved Passengers, Ticket Flex actions, Ticket Cancellation, or Account Management), show a Login Required dialog.
Explain the reason in plain language, then provide Login and Create
Account actions. Keep the guest's current search details and app preferences (Theme, Language, Notification Preferences) when possible
so the user does not need to start again after signing in.

## 1.2 Main bottom navigation

The Bottom Navigation contains exactly **three** items for both Guest and signed-in users:

| Tab \| Purpose \| Guest behaviour \|

| --- \| --- \| --- \|

| Home \| Main dashboard and integrated Bus Search \| Available \|

| My Tickets \| Guest Ticket Lookup (guests) or Upcoming/Completed/Cancelled tickets (signed-in) \| Available (public route; shows Ticket Number + Mobile Number lookup) \|

| Profile \| App preferences, public info, and account management \| Available (public route; preferences & public info open directly; account-dependent actions require login) \|

Rules:
- Search is integrated into the **Home Screen**; there is no separate Search Bottom Navigation tab.
- Both Guest and signed-in users see the exact same three tabs (`Home`, `My Tickets`, `Profile`); do not replace `Profile` with `Login` for guests.
- `My Tickets` and `Profile` are public routes at the navigation level; account-dependent actions inside them enforce authentication individually.

## 1.3 Shared interaction rules

Show a clear page title and back action on secondary screens.

Use consistent spacing, typography, button styles, field styles, icons,
and status colours.

Disable a primary action until its required fields are valid.

Show a short, understandable error message beside the relevant field or
in a clear message area.

Ask for confirmation before destructive actions such as cancellation,
logout, or declining a handover.

Never show a rating on bus result cards. Show available seat count
instead.

Only display bus facilities that exist in the local demo dataset.

Preserve form selections when moving between related steps unless the
user changes them.

# 2. Onboarding and Account Access

## 1. Splash Screen

Purpose: Show the JatraNova identity while the app starts.

Recommended layout:

Place the JatraNova logo and app name in the centre.

Place the tagline below the app name.

Show a small loading indicator near the lower area.

Show the app version at the bottom.

UI components:

JatraNova logo

App name

Tagline: "Your Journey, Connected"

Loading indicator

App version

User actions and expected behaviour:

Load saved language preference and local user session.

If this is the first launch, open Onboarding, then Language Selection,
then Welcome Choice. Mark the first-launch flow as completed after the
user finishes or skips onboarding.

On every second and subsequent app launch, open Home directly. Restore a
valid signed-in session when one exists; otherwise open Home in Guest
mode. Do not show Onboarding, Language Selection, or Welcome Choice
again automatically.

If there is no signed-in session on a subsequent launch, continue
directly to Guest Home. Login and Create Account remain available from
account/protected-feature entry points.

## 2. Onboarding Screens

Purpose: Introduce the app's main benefits before the user enters the
app.

Recommended layout:

Use a full-screen illustration for each page.

Place a short heading and one or two lines of description below the
illustration.

Place page indicators near the bottom.

Place Skip and Next actions at the bottom; replace Next with Get Started
on the final page.

UI components:

Illustration

Heading and short description

Page indicator

Skip button

Next button

Get Started button

User actions and expected behaviour:

Page 1 introduces easy bus search and booking.

Page 2 introduces digital QR tickets and journey management.

Page 3 introduces ticket handover and connecting journeys.

Next opens the next onboarding page. Skip or Get Started opens Language
Selection, followed by Welcome Choice. This onboarding sequence is shown
only on the first app launch.

## 3. Language Selection and Welcome Choice

Purpose: Let the user choose a language, then choose how to enter the
app.

Recommended layout:

First show a language selection panel with the heading "Choose Your
Language".

Show Bangla and English as two selectable cards.

Show a selected indicator on the active card and a Continue button.

After Continue, show the JatraNova logo, welcome heading, and three
clear actions.

UI components:

Bangla language card

English language card (default)

Selected language indicator

Continue button

JatraNova logo

Welcome heading

Login button

Create Account button

Continue as Guest button

Language switch

User actions and expected behaviour:

English is selected by default on the first launch.

Save the chosen language in local preferences.

Continue opens the Welcome Choice view.

Login opens Login Screen; Create Account opens Registration; Continue as
Guest opens Home in guest mode.

The language switch can reopen language selection.

Business rules and validation:

Language selection is shown only during the first-launch setup. On later
launches, use the saved language and open Home directly. The user can
change language later from Settings.

## 4. Login Screen

Purpose: Allow an existing demo user to access their account.

Recommended layout:

Show the page title and a short welcome message.

Place the email/mobile field first, then password field.

Place Remember Me and Forgot Password below the password field.

Place the primary Login button, then Create Account and Continue as
Guest links.

UI components:

Email or Bangladesh mobile number input

Password input

Password visibility toggle

Remember Me checkbox

Forgot Password link

Login button

Create Account link

Continue as Guest link

User actions and expected behaviour:

Accept either a valid email address or a valid Bangladesh mobile number
in the same identifier field.

Validate that the password is not empty.

Show a clear message when the credentials do not match a local demo
account.

On success, save the local user session and open Home.

Continue as Guest opens Home without creating a signed-in session. Guest
users may search buses, select seats, enter passenger details, complete
the local demo purchase, and view a purchased ticket by entering its
unique ticket number. All other account-based features remain
login-protected.

Business rules and validation:

Do not create an OTP screen.

Remember Me controls whether the local session remains active after the
app is closed; define this behaviour consistently.

Do not expose whether an email or phone number belongs to an account in
a way that reveals another user's private information.

## 5. Registration and Forgot Password

Purpose: Create a local demo account or simulate password recovery.

Recommended layout:

Use two separate pages: Registration and Forgot Password.

Registration: show fields in a single scrollable form with the Create
Account button at the bottom.

Forgot Password: show one identifier field, a Continue button, demo
information, and Back to Login.

UI components:

Registration: Full Name

Mobile Number

Email Address

Password

Confirm Password

Terms and Conditions checkbox

Create Account button

Already Have an Account link

Forgot Password: registered email or mobile input

Continue button

Demo recovery information

Back to Login link

User actions and expected behaviour:

Require a name and valid Bangladesh mobile number.

Require a valid email address and check that email and mobile are not
already used in the local database.

Password and Confirm Password must match.

Require acceptance of Terms and Conditions before account creation.

On successful registration, save the user locally and open Home or Login
according to the agreed experience.

Forgot Password must display a demo recovery result only.

Business rules and validation:

There is no real email/SMS recovery or server identity verification.

Never claim that an actual email or SMS has been sent.

# 3. Home and Passenger Discovery

## 6. Home Screen

Purpose: Help passengers start a bus search quickly and discover useful
routes and features.

Recommended layout:

Header: greeting and account actions.

Search card: From and To on the first row; swap control between or
beside them; date and passenger count on the next row; Search button at
the bottom.

Popular Routes: horizontal route cards.

Popular Buses: vertical cards showing operator, bus type, route,
available seats, and fare.

Feature cards: connecting journey and ticket handover.

Bottom navigation fixed at the bottom.

UI components:

Greeting and user name or Guest label

Profile icon

Notification icon

From location selector

To location selector

Swap button

Journey date

Passenger count

Search Bus button

Popular Routes cards

Popular Buses cards

Connecting Journey information card

Ticket Flex information card

Bottom navigation: Home, My Tickets, Profile (3 items; no Search tab)

User actions and expected behaviour:

Tapping Search Bus opens Search Results (separate screen) using the selected search
values.

Tapping a popular route pre-fills origin and destination on the Home Search form
(or opens Search Results directly; there is no separate Search landing screen).

Tapping a popular bus opens Bus Details.

Notification icon opens Notifications.

Guest users can open My Tickets directly via the Bottom Navigation (or a
Find My Ticket entry point) to perform Guest Ticket Lookup using **both**
Ticket Number (trimmed) and Mobile Number (normalized via `AuthInputNormalizer`),
matching the same ticket record before displaying ticket details, E-Ticket, and QR Code.
Do not expose ticket history, another passenger's ticket by Ticket Number alone,
or reveal whether a ticket exists when lookup fails.

Ticket Flex card opens the Ticket Flex workflow; Ticket Flex actions require login (`D6`).

Business rules and validation:

Use available seats, not ratings, on bus cards.

Do not show unsupported bus facilities or unverified data.

If no popular buses exist in demo data, show a useful empty state.

## 7. Notification Screen

Purpose: Show authenticated account updates about bookings, journeys, cancellations, demo refunds, and Ticket Flex.

Recommended layout:

Place the title and Mark All as Read action in the header.

Place category filters below the header.

Show notifications as a vertical list, newest first.

UI components:

Notification list

Notification icon

Title

Description

Date and time

Read/unread indicator

Mark All as Read button

Category filter

User actions and expected behaviour:

Authenticated users only (`notifications` SQLite table; guest users have no notification inbox, no push notifications, and no remote backend).

Support booking success, payment success, journey reminder, bus delay, ticket cancellation, demo refund updates, Ticket Flex request updates, Demo Operator approved/rejected, receiver accepted, Ticket Flex completed, and connecting journey reminder.

Tapping a notification marks/opens the relevant Ticket Details, booking, or Ticket Flex request (such as Incoming Ticket Flex Requests) when `related_record_type` / `related_record_id` applies.

Mark All as Read updates all local notification records for the authenticated user.

Business rules and validation:

States: Loading, Empty, Read, and Unread.

Clear cached notification state immediately on `SessionBloc` logout or account switch.

A notification must not claim that a real payment, real refund, or live bus event occurred if it was generated by demo logic.

## 8. Profile Screen

Purpose: Show account information and shortcuts to account-related
features.

Recommended layout:

For a signed-in user, show avatar, name, email, and mobile number at the
top.

Show Edit Profile as a prominent action.

Show ticket and handover shortcuts in a grouped list.

Place language, notification settings, Help & Support, About, and Logout
below.

UI components:

Profile image or initials avatar

Full name

Email

Mobile number

Edit Profile

My Tickets shortcut

Handover History shortcut

Language

Notification Settings

Light & dark theme

Help & Support

About JatraNova

Logout

User actions and expected behaviour:

Edit Profile opens Edit Profile screen.

My Tickets and Handover History open their respective screens.

Language opens Language Settings (English, Bangla).

Theme settings allow choosing Light, Dark, or System theme.

Logout opens a confirmation dialog; confirm clears the local session and
returns to Guest Home while preserving guest app preferences (Theme,
Language, Notification Preferences).

For guests, Profile is directly accessible via the Bottom Navigation and
provides Theme preference (Light, Dark, System), Language preference
(English, Bangla), Notification Preferences, Help & Support, About
JatraNova, Privacy Policy, Terms & Conditions, and Login / Register
actions. Account-dependent features (Personal Information / Edit Profile,
Saved Passengers, Ticket Flex actions, Demo Operator (`D6`), Account Management, and
signed-in ticket history) require login and prompt authentication
individually.

# 4. Search and Bus Discovery

## 9. Home-Integrated Bus Search (No Separate Search Tab)

Purpose: Collect the route, travel date, and passenger count directly on
the Home Screen to find buses without a separate Search landing screen or
Search Bottom Navigation tab. Location, date, and passenger selectors
may open dedicated selection screens, modals, or bottom sheets, and
**Search Results** remains a separate screen.

Recommended layout:

Show From and To selectors at the top with a swap button.

Show date and passenger selector beneath them (displaying seat-occupying count `adults + children` separately from accompanying `infants` per `BK-01`).

Place Search button as the main action.

Show Recent Searches and Popular Routes below the form.

UI components:

From location selector

To location selector

Swap button

Journey date picker

Passenger selector (`Adults`, `Children`, `Infants`; max 4 seat-occupying passengers)

Search button

Recent Searches

Popular Routes

User actions and expected behaviour:

Location selector opens a searchable city list with popular cities and a
clear selection state.

Swap exchanges origin and destination.

Date and passenger selection can open a bottom sheet or full-screen
selector.

Search opens Bus Search Results using the selected values.

Business rules and validation:

Origin and destination cannot be the same.

Past dates cannot be selected.

Passenger count must be within the supported range configured for the
demo.

Show a validation message instead of silently changing invalid values.

## 10. Date and Passenger Selector

Purpose: Allow the passenger to select a valid travel date and passenger
count.

Recommended layout:

Use a calendar for date selection.

Place month navigation above the calendar and a Today marker where
relevant.

Place passenger count controls below the calendar or on a separate
tab/section.

Place Done at the bottom.

UI components:

Calendar

Previous/Next month controls

Today indicator

Selected date indicator

Disabled past dates

Adult count

Increase/decrease buttons

Total passenger count

Done button

User actions and expected behaviour:

Selecting a date updates the search form.

Increase/decrease changes the passenger count within the allowed range.

Done returns the selected date and count to the previous screen.

## 11. Bus Search Results

Purpose: Display available direct and connecting journey options.

Recommended layout:

Keep a compact search summary at the top with Change Search.

Use separate Direct Buses and Connecting Journeys tabs.

Place Filter and Sort controls near the result count.

Show each bus in a clear card; use a separate layout for two-leg journey
cards.

UI components:

Search summary header

Change Search action

Journey date

Result count

Direct Bus tab

Connecting Journey tab

Filter button

Sort button

Bus cards with operator, bus name/type, departure/arrival,
boarding/drop-off, available seats, fare, and View Seats/Details

User actions and expected behaviour:

Direct results must be clearly separate from connecting results.

Bus card tap opens Bus Details or Connection Details.

Change Search returns to the search form with existing values prefilled.

Filter and Sort update the displayed local results.

Business rules and validation:

Show Available Seats instead of Rating.

Sort options: Lowest Fare, Earliest Departure, Earliest Arrival.

Filters: AC/Non-AC, bus type, departure time, fare range, and available
seats.

Show an empty state when no matching buses exist.

## 12. Filter and Sort

Purpose: Help passengers narrow down and order search results.

Recommended layout:

Show filter groups in a scrollable page or bottom sheet.

Place Reset and Apply Filter actions at the bottom.

Sort can be a separate bottom sheet or a clearly labelled section.

UI components:

Price range slider

AC/Non-AC

Sleeper/Seater

Departure time range

Arrival time range

Operator

Boarding point

Available seat count

Reset button

Apply Filter button

User actions and expected behaviour:

Apply Filter updates search results and closes the filter view.

Reset restores default filter values.

Keep selected filter values when the user reopens the filter panel.

## 13. Bus Details

Purpose: Present all information needed before choosing seats.

Recommended layout:

Show operator image/logo and bus name at the top.

Show departure and arrival times with route and duration.

Show a route timeline and boarding/drop-off points.

Show available seats and fare prominently.

Place facilities, cancellation policy, and Ticket Flex policy in separate information sections.

Keep Select Seats as the primary bottom action.

UI components:

Bus image or operator logo

Operator name

Bus type

Departure and arrival

Journey duration

Route timeline

Boarding point

Drop-off point

Available seats

Fare information

Bus facilities

Cancellation policy

Ticket Flex policy

Select Seats button

User actions and expected behaviour:

Only display facilities available in the local dataset: AC, charging
point, Wi-Fi (if present), water, and reclining seat.

Select Seats opens Seat Selection.

Policies must be readable before the user continues.

# 5. Seat Selection and Booking

## 14. Seat Selection

Purpose: Let the passenger view the physical coach deck/seat arrangement and
choose or hold the required number of available seats for the selected trip.

Recommended layout:

Show a compact trip summary card at the top (route, bus name, required seat
count badge, and separate accompanying infant count chip when `infants > 0`,
plus Refresh action in the AppBar).

Show an active 5-minute demo seat-hold timer banner and, once acquired, a
hold-confirmed status banner beneath the summary card.

Show the six-state seat availability legend above the deck container.

Render the coach layout via the Dynamic Bus Layout Engine (including deck tabs
on multi-deck coaches and decorative elements such as driver, door, stairs,
toilet, and aisle alongside seats).

Show selected seat numbers and estimated total fare summary in a persistent
bottom bar with **Confirm Seats & Hold** (plus **Release Hold** when an active
caller hold exists).

UI components:

Trip summary card (route, bus name, required seat count, infant badge if any)

AppBar Refresh button (`SeatSelectionRefreshRequested`)

Demo seat-hold timer banner (when active)

Hold-confirmed status banner (`SeatSelectionStatus.holdConfirmed`, when held)

Six-state Seat Availability Legend:

1. Available — free seat in SQLite `trip_seats` (selectable)
2. Selected — chosen locally by the current user for this selection (tap again to deselect)
3. Held by you (`Your Hold`) — temporarily locked in SQLite `trip_seats` under the caller's own `hold_user_id` or `hold_session_id` (resumed on back-navigation and releaseable)
4. Held by another (`Held`) — temporarily locked in SQLite `trip_seats` by another user/session with an unexpired hold (disabled)
5. Booked — permanently assigned to a confirmed booking in SQLite `trip_seats` (disabled)
6. Blocked — unavailable for passenger booking in SQLite `trip_seats` (disabled)

Dynamic bus layout area (Grid, Position, Hybrid, or Multi-Deck container)

Localized deck tabs (`ChoiceChip`, multi-deck layouts only) and coach decorative elements

Selected seats summary & estimated total fare

Confirm Seats & Hold button (primary action)

Release Hold button (secondary action shown while an active hold exists)

Full-screen Loading, fail-closed Error View with Retry, and inline conflict/expiry banners

User actions and expected behaviour:

**Seat selection & availability rules:**

Tap an Available (or resumed self-held) seat to add/remove it in local UI
selection state; selected count cannot exceed the required seat-occupying
passenger count (`adults + children`, max 4).

Held-by-another, Booked, and Blocked seats are disabled and cannot be selected.

Updating local selection updates the selected seats summary and estimated fare
immediately without writing to SQLite until **Confirm Seats & Hold** is tapped.

**Dynamic Bus Layout rendering (`BLE-01`–`BLE-11`):**

Physical coach layouts are resolved asynchronously from bundled JSON assets
under `assets/layouts/` (`non_ac_2x2.json`, `ac_business_2x1.json`,
`ac_sleeper_multi_deck.json`) through the JSON-first catalog
(`JsonFirstBusLayoutCatalogImpl`). Fallback to `DemoBusLayoutCatalogImpl` is
used only when a known demo coach asset file is missing (`layout_asset_missing`);
malformed JSON, parser/validation errors, and unsupported coach types fail
closed with an Error View and Retry option.

Layouts are parsed (`BusLayoutJsonParser`) and validated (`BusLayoutValidator`)
before rendering, and every bookable `seatCode` maps strictly 1-to-1 to SQLite
`trip_seats.seat_number` (`BusLayoutValidator.mapSeatsToTrip`). Physical layout
geometry and live SQLite inventory/hold/fare state are strictly separated.

Supported deck renderers (`DeckLayoutRendererRegistry`) are:
- **Grid** (`GridDeckRenderer` — weighted columns, gaps, aspect ratio, row/column spans)
- **Position** (`PositionDeckRenderer` — normalized canvas `(x, y, width, height, rotationDeg)` with orientation support)
- **Hybrid** (`HybridDeckRenderer` — **Grid Base + Freeform Decorative Overlay** sharing one logical canvas transform; bookable seats must use grid coordinates and freeform elements are strictly non-bookable decorative elements that must not overlap grid seats)
- **Multi-Deck Container** (`MultiDeckBusLayoutRenderer` — orders decks by `deckOrder`, renders localized deck selection tabs, and delegates each deck to `DeckLayoutRendererRegistry`)

**Multi-deck and decorative elements:**

Multi-deck coaches (such as AC Sleeper) expose localized deck selection tabs and
preserve the active deck index per leg.

Decorative elements (`driver`, `door`, `stairs`, `toilet`, `aisle`, `empty`) can
render alongside bookable seats (`seat`, `sleeper`) using `LayoutElementRendererRegistry`,
with localized deck/element labels resolved via `BookingL10nMapper`. Unknown
decorative elements render safely as non-interactive elements, whereas
unsupported bookable element types fail closed and never render as selectable
seats.

Business rules and validation:

**Seat hold & confirmation boundary (`BK-04`, `BK-05`):**

- **Selecting locally vs. acquiring a hold:** Tapping a seat only updates local
  selection; tapping **Confirm Seats & Hold** executes a SQLite transaction
  (covering both legs atomically on connecting journeys) to set `'held'` for
  5 minutes (`300,000 ms`) under the caller's `hold_user_id` (signed-in) or
  `hold_session_id` (guest), releasing any previously self-held seats that were
  deselected.
- **Restoring, releasing, or expiring a hold:** Returning to Seat Selection
  resumes active self-held seats and preserves the remaining SQLite countdown
  without resetting `hold_expiry` (`BK-04`). Tapping **Release Hold** clears
  the caller's holds in SQLite; lazy expiry (`hold_expiry < now`) clears
  expired holds automatically on subsequent reads/transactions, while the
  `SharedPreferences` Booking Draft foundation preserves journey and entered
  passenger info with cleared seats (`BK-05`, Step 2D).
- **Hold-confirmed vs. final booking confirmation boundary:** The currently
  implemented Seat Selection confirmation state (`SeatSelectionStatus.holdConfirmed`
  and its hold-confirmed banner) confirms only a **temporary 5-minute SQLite
  seat hold**, **not** a completed booking or issued ticket.
- **Pending downstream checkout UI:** Passenger Information UI, Booking Review
  UI, Demo Payment UI/transaction, Booking Confirmation UI, and E-Ticket
  Viewer/QR/PDF UI remain **pending** until approved and provided with
  reference screenshots.

## 15. Passenger Information

Purpose: Collect the passenger details and map each passenger to a
selected seat.

Recommended layout:

Only seat-occupying passengers (`adults + children`, max 4) receive Passenger Forms and seats; accompanying infants are shown separately in search/booking summaries without separate seats, Passenger Forms, or E-Tickets (`BK-01`).

For a signed-in user, prefill Passenger 1 automatically from the authenticated account profile (`Full Name`, `Mobile Number`, optional `Email`) as **read-only** fields (`saved_passenger_id = NULL`) without duplicating the user as a Saved Passenger (`BK-02`). For a guest, show empty manual passenger forms. To book additional seats (`2..N`), signed-in users must select distinct Friends or Family profiles from **Saved Passengers**.

For each selected seat, show a separate passenger section. Show the accompanying infant count (when non-zero) separately in summary headers. A signed-in user books Passenger 1 as themselves by default; additional tickets must use distinct Saved Passengers (`SP-01`–`SP-07`). Do not duplicate the account holder as multiple passengers.

Show the seat number beside each passenger section.

Place Continue at the bottom.

UI components:

Passenger full name (read-only profile autofill for signed-in Passenger 1; manual entry for guests)

Mobile number (read-only profile autofill for signed-in Passenger 1; manual entry for guests)

Optional email (read-only profile autofill for signed-in Passenger 1; manual entry for guests)

Passenger details

Accompanying infant count display (separate from seat-occupying forms when `infants > 0`)

Seat-to-passenger mapping

Select / Add Saved Passenger to Profile (signed-in users, seats `2..N` only)

Continue button

User actions and expected behaviour:

Every seat-occupying passenger must have a required Full Name and a valid canonical Bangladesh mobile number. For signed-in users, Passenger 1's prefilled profile fields are read-only at booking time and captured as an independent booking-time snapshot (later profile edits never alter past bookings/tickets). Additional seats require distinct Saved Passengers (`2..N`).

For guest bookings, every passenger must have a separately entered Full Name and valid canonical Bangladesh mobile number; multiple passengers within the same guest booking may share the same canonical mobile number (`BK-03`), while still receiving separate seats, booking snapshots, and E-Tickets.

Validate all required passenger fields.

Passenger form count must match selected seat count (`adults + children`, max 4).

For a connecting journey, collect passenger information once (between Seat Selection and Booking Review/Demo Payment) and associate it with every journey leg.

Continue opens Booking Review.

## 16. Booking Review

Purpose: Give the passenger a final opportunity to check all booking
information.

Recommended layout:

Show bus/operator and route summary first.

Show date/time, boarding/drop-off, seats, and passenger information.

Show fare breakdown and total amount.

Show cancellation and handover policy summaries.

Place Terms checkbox and Proceed to Payment at the bottom.

UI components:

Bus/operator information

Route

Departure date and time

Boarding and drop-off

Selected seats

Passenger details

Ticket fare

Service charge only if configured in demo data

Discount/promo only if enabled

Total amount

Cancellation rule

Handover rule

Terms checkbox

Proceed to Payment button

User actions and expected behaviour:

The total must equal the sum of the displayed fare components minus any
enabled discount.

Do not invent a service charge or discount if it is not configured in
demo data.

Require Terms acceptance before payment.

For a connecting journey, show Leg 1, transfer point, waiting duration,
Leg 2, seat per leg, combined fare, and a clear combined-booking notice.

## 17. Demo Payment

Purpose: Simulate a payment choice without moving real money.

Recommended layout:

Show booking ID and total amount at the top.

Show a visible DEMO PAYMENT label.

Show payment method cards.

Place Confirm Demo Payment as the primary action and payment status
below.

UI components:

Booking ID

Total amount

Demo Payment label

Mobile banking option (`mobile_banking`)

Card option (`card`)

Demo Cash option (`cash_demo`)

Demo Simulation Outcome selector (`Success` [default], `Failed`, `Cancelled`)

Confirm Demo Payment button

Cancel Payment button

Payment status

User actions and expected behaviour:

Payment methods and simulation outcomes are strictly for local demonstration; there is no payment gateway (`Phase 2.4C Decision 3`).

Before executing payment, revalidate all active seat holds owned by the current checkout owner (`'held'` only; reject expired, `'available'`, or foreign-owned seats).

On **Confirm Demo Payment** (`Success`), execute one atomic SQLite transaction (`Phase 2.4C Decision 4`): revalidate holds, persist booking/legs/passenger snapshots/payment (`success`), mark seats `'booked'`, create ticket records, create leg records (`ticket_legs`), create encrypted QR token records (`ticket_qr_tokens`), and create notifications for authenticated users; roll back completely if any step fails.

Prevent duplicate booking/payment creation or confirmation using `idempotency_key` + request fingerprint validation (reject mismatches with conflict).

Support Processing, Success, Failed, and Cancelled states; selecting **Failed** or pressing **Cancel Payment** / **Cancelled** retains the failed/cancelled booking attempt safely for retry with a new `idempotency_key` without issuing any tickets or QR tokens.

*(Boundary: Ticket DB records and encrypted QR token records are created on successful payment; E-Ticket viewer UI, QR display UI, and PDF download belong to a subsequent UI phase. Passenger-side QR scanning is not required.)*

## 18. Booking Confirmation

Purpose: Confirm that the local demo booking has been created.

Recommended layout:

Show a success icon and clear confirmation heading.

Show booking ID, payment status, bus, journey date, and seats.

Place View E-Ticket and My Tickets as primary actions, with Back to Home
as a secondary action.

UI components:

Success icon

Booking Confirmed title

Booking ID

Payment status

Bus name

Journey date

Seat number(s)

View E-Ticket button

My Tickets button

Back to Home button

User actions and expected behaviour:

Display the committed booking reference, unique ticket number(s) (plus Guest Lookup guidance for guest checkouts), journey date, and assigned seat numbers created inside the atomic `Demo Payment` confirmation transaction (`Decision 4`), while full E-Ticket viewer UI, QR display rendering, and local PDF export are handled in the subsequent Ticket UI phase.

Clear the persisted checkout Booking Draft once confirmation succeeds.

Only show a confirmed status after the local demo payment result is successful (`demo_payments.status == 'success'`).

## 19. My Tickets

Purpose: Let signed-in passengers access their upcoming, completed, and
cancelled tickets, and let guest passengers perform Guest Ticket Lookup
using **both** Ticket Number and Mobile Number without logging in.

Recommended layout:

Show tabs at the top: Upcoming, Completed, Cancelled.

Show ticket cards in a vertical list.

Each card should show the route, journey date/time, seat, booking ID,
and status.

UI components:

Upcoming tab

Completed tab

Cancelled tab

Operator

Route

Journey date

Departure time

Seat number

Booking ID

Ticket status

View Details button

User actions and expected behaviour:

View Details opens E-Ticket or Ticket Details. Guests can access My Tickets
via the Bottom Navigation to perform Guest Ticket Lookup using **both**
Ticket Number (trimmed) and Mobile Number (normalized via `AuthInputNormalizer`),
matching the same ticket record before viewing that ticket's details, E-Ticket,
and QR Code. Guests cannot browse a ticket list, view ticket history, or
look up another passenger's ticket by Ticket Number alone; failed lookups
must show a neutral message without revealing whether a ticket exists.

After a completed handover, the new owner's ticket appears in Upcoming
and the previous owner's ticket is removed from their active ticket
list.

Completed tickets cannot be handed over.

## 20. E-Ticket / QR Ticket

Purpose: Show the passenger's ticket details and a scannable demo token.

Recommended layout:

Show JatraNova branding and ticket status at the top.

Show passenger, bus, route, date/time, boarding/drop-off, and seat
details.

Place the QR code prominently, with Download and Share actions below.

UI components:

JatraNova logo

Booking ID

Passenger name

Bus name

Route

Date and departure time

Boarding point

Drop-off point

Seat number

QR code

Ticket status

Download/Share button

User actions and expected behaviour:

The QR code must contain only a unique local ticket token, not personal
information.

After a completed handover, invalidate the old QR token and create a new
token for the new owner's ticket.

The app must validate the token against local ticket data for demo
purposes.

## 21. Ticket History

Purpose: Provide a record of previous booking activity.

Recommended layout:

Show a title and filter chips at the top.

List historical booking records with date, operator, route, booking
status, and payment status.

UI components:

Booking history list

Journey date

Booking date

Bus operator

Route

Booking status

Payment status

View Ticket action

Filters: All, Completed, Cancelled, Handover

User actions and expected behaviour:

View Ticket opens the relevant ticket record if it is still available.

Handover history should remain traceable even when ticket ownership
changes.

## 22. Cancellation and Refund Status

Purpose: Allow authenticated ticket owners to check cancellation eligibility, cancel one passenger ticket at a time, and inspect/simulate local demo refund status.

Recommended layout:

Show ticket summary first.

Show eligibility and the operator cancellation policy.

If eligible, show estimated demo refund and optional cancellation reason field.

Use a confirmation dialog before executing the cancellation transaction.

Show a status timeline and manual `Simulate Demo Refund Completion` button on Refund Status when `refund_pending_demo` applies.

UI components:

Ticket summary

Cancellation eligibility

Operator cancellation policy (`>= 24h`: 100%, `6–24h`: 75%, `< 6h`: 0%)

Estimated demo refund

Cancellation reason

Request Cancellation button

Confirmation dialog

Cancellation & demo refund status timeline

`Simulate Demo Refund Completion` action (when `refund_pending_demo`)

User actions and expected behaviour:

Authenticated users only (`D1`): only the signed-in `owner_user_id` can cancel a ticket; guest ticket lookup remains strictly read-only (**View Details**, **E-Ticket**, **PDF**).

Per-passenger cancellation (`D3`): cancel one passenger's Master E-Ticket at a time (do not add a bulk `Cancel All Eligible Tickets in Booking` CTA). For connecting journeys, cancelling a passenger's Master E-Ticket cancels **both legs (`leg_order` 1 & 2) of that ticket together**, evaluated against Leg 1 departure time; sibling passengers' tickets remain valid (`bookings.booking_status = 'partially_cancelled'` until all tickets are cancelled).

Block cancellation (`D4`) while an active Ticket Flex request (`pending` or `approved`) exists for the ticket; the user must cancel that Ticket Flex request first (never auto-cancel Ticket Flex requests during cancellation).

Calculate demo refund only from the configured cancellation policy using integer poisha `(original_ticket_price_minor * refund_percentage) ~/ 100`: `100%` and `75%` start at `refund_pending_demo`, while `0%` records `no_refund_applicable` (`D2`).

Manual **`Simulate Demo Refund Completion`** on the Refund Status screen transitions eligible `refund_pending_demo` rows to `refund_completed_demo` and updates `bookings.payment_status` strictly by comparing aggregate integer-poisha `completedRefundMinor` against `originalPaidMinor`: `0` → `paid`; `0 < sum < originalPaidMinor` → `partially_refunded_demo`; `sum == originalPaidMinor` (with `originalPaidMinor > 0`) → `refunded_demo`. Pending refunds stay separate on `ticket_cancellations` and are never counted as completed (`D2`).

States: Not Eligible, Eligible, Cancellation Requested, Cancelled, Refund Pending (Demo), Refund Completed (Demo), No Refund Applicable.

A Ticket Flex transferred replacement ticket cannot use the normal cancellation flow (`D7B`).

Clearly label all refund values and statuses as demo simulations.

# 6. Ticket Flex

## 23. Ticket Flex Home

Purpose: Explain Ticket Flex, show Incoming Ticket Flex Requests for the signed-in user, and list eligible upcoming direct tickets.

Recommended layout:

Show the Ticket Flex title and a short explanation.

Show Ticket Flex Rules, Incoming Ticket Flex Requests, and Revenue Sharing cards.

Show eligible ticket count and upcoming direct tickets.

Place Ticket Flex History shortcut below.

UI components:

Header

Short explanation

Ticket Flex rules card

Incoming Ticket Flex Requests section

Revenue sharing information

Eligible ticket count

Upcoming ticket list

Ticket Flex History shortcut

User actions and expected behaviour:

Guests may look up a ticket only through Guest Ticket Lookup in My Tickets using **both** Ticket Number and Mobile Number. All My Tickets lists, Ticket Cancellation, Ticket Flex actions, and Notifications require login (`D1`, `D6`, `D8`).

Show the revenue split based on Original Ticket Price: Bus Operator 30%, Ticket Exchanger 50%, JatraNova 20% (integer poisha floor rounding for Operator/Platform, remainder to Exchanger).

## 24. Available Tickets for Ticket Flex

Purpose: List the user's tickets and make Ticket Flex eligibility clear.

Recommended layout:

Show eligible direct tickets first.

Each ticket card should show bus, route, date, original price, seat, and an eligibility badge.

If ineligible tickets are shown, visually disable them and explain why.

UI components:

Eligible ticket list

Bus name

Route

Journey date

Original ticket price

Seat number

Eligibility badge

Select Ticket button

User actions and expected behaviour:

Ticket must be a **direct** (`D5` — connecting journeys excluded in Phase 2.6), `confirmed`, `issued` (unused, not expired, not cancelled) ticket whose journey cutoff (`exchange_cutoff_minutes`, default 120) has not passed.

Ticket must not be a Ticket Flex replacement ticket (`D7B`) or have an active cancellation/Ticket Flex request (`pending` or `approved`).

Operator policy in the local dataset must allow Ticket Flex (`allows_exchange = 1`).

For an ineligible ticket, show a clear reason such as Connecting Journey Excluded, Cutoff Passed, Already Transferred, Cancelled, Active Request Exists, or Operator Policy Does Not Allow Ticket Flex.

## 25. Ticket Flex Details

Purpose: Let the current owner review ticket details, eligibility, and revenue sharing.

Recommended layout:

Show the selected ticket summary at the top.

Show the eligibility checklist and Ticket Flex conditions.

Show the revenue split as a clear three-row breakdown.

Place Continue at the bottom.

UI components:

Selected ticket summary

Original ticket price

Bus operator

Route

Journey date

Seat number

Current ticket owner

Eligibility checklist

Ticket Flex conditions

Revenue split preview

Continue button

User actions and expected behaviour:

Example for an original ticket price of ৳1,000: Bus Operator ৳300, Exchanger ৳500, JatraNova ৳200.

Calculate all three shares strictly from Original Ticket Price in integer poisha.

## 26. Receiver Information and Ticket Flex Request

Purpose: Collect the intended receiver's information and create a pending Ticket Flex request.

Recommended layout:

Show receiver fields first.

Show a compact ticket summary below or above the form.

Place Submit Request at the bottom.

UI components:

Receiver full name

Registered Bangladesh mobile number

Optional message

Ticket information

Submit Request button

User actions and expected behaviour:

Require full name and a valid Bangladesh mobile number matching an existing local demo user account (`users`).

The current user cannot select themselves as the receiver (`sender_user_id != receiver_user_id`).

Do not allow more than one active request (`pending` or `approved`) for the same ticket (`uidx_active_exchange_per_ticket`).

On submission, save the receiver snapshot and create a request with `Pending` status (`pending`) for Demo Operator review (`D6`).

## 27. Ticket Flex Approval Status

Purpose: Show the current status of the Ticket Flex request across the two-step workflow.

Recommended layout:

Show Request ID and ticket summary at the top.

Show sender and submitted receiver summary (no receiver account PII leaks).

Show a vertical status timeline (`Pending` → `Demo Operator Approve/Reject` → `Approved` → `Receiver Accept/Decline`).

Show Cancel Request only while the request is `Pending` (or before completion per approved cancellation rules).

UI components:

Request ID

Ticket summary

Sender summary

Receiver summary

Request date

Approval status

Timeline

Cancel Request action when pending/cancellable

User actions and expected behaviour:

Possible statuses (`ticket_exchange_requests.status`): `pending`, `approved`, `rejected`, `cancelled`, `declined`, `completed`.

Enforce two-step approval (`D6`): a manually controlled **Demo Operator** screen under **Settings / Profile** lets the user simulate operator **Approve** (`approved`) or **Reject** (`rejected`).

Save the approval result in local SQLite (`notifications` emitted).

Label the step clearly as **Demo Operator Approval**; never imply a real bus operator approved it.

## 28. Receiver Acceptance and Demo Split Summary

Purpose: Allow the approved receiver (logged in after single-device account switch or via Notifications Inbox / Incoming Ticket Flex Requests) to accept or decline the Ticket Flex transfer and view the demo revenue split.

Recommended layout:

Show request and ticket details first.

Show original ticket price and 30/50/20 revenue split breakdown.

Show Demo Settlement Summary.

Place Accept Ticket Flex and Decline as separate actions.

UI components:

Ticket Flex request details

Bus, route, date

Seat number

Original ticket price

Revenue split (30% Operator, 50% Exchanger, 20% JatraNova)

Accept Ticket Flex button

Decline button

Demo settlement summary

User actions and expected behaviour:

Only the registered `receiver_user_id` (`approved` request) can accept or decline after switching to the receiver account (`D6`); clear all `SessionBloc`-scoped private caches on logout/login.

Accept runs the atomic SQLite ownership transfer + QR replacement transaction (`completed`).

Decline updates request status to `declined` and leaves the existing owner's `issued` ticket unchanged.

Inform the receiver clearly before accepting that a transferred replacement ticket cannot be cancelled via normal cancellation or transferred again (`D7B`).

No real payment or payout takes place.

## 29. Ticket Flex Completion and History

Purpose: Enforce role-separated post-transfer views (`D7A` sender privacy vs `D7B` receiver exclusive ownership).

Recommended layout:

- **Receiver View (when receiver accepts and completes Ticket Flex):** Show success icon, Ticket Flex reference, journey summary, and receiver's new Ticket ID with **View New Ticket / E-Ticket QR / PDF** actions.
- **Sender View (in Ticket Flex History / Ticket Details):** Show neutral **Completed** badge, journey summary, and the 30/50/20 demo revenue split breakdown — **never** display the receiver's new Ticket ID, QR token, or QR image (`D7A`).

User actions and expected behaviour:

Before completion (`completed`), the sender's original ticket remains `issued` and valid.

At completion, execute ownership change and QR replacement together in one SQLite `db.transaction`: mark old ticket `revoked_exchanged`, revoke old `ticket_qr_tokens`, mark old `ticket_legs` `invalidated`, create receiver's new `tickets` + `ticket_legs` + pre-generated active encrypted `ticket_qr_tokens`, write `ticket_exchange_history` + `ticket_revenue_splits`, and insert `notifications` for both users (`D8`).

Sender lookup or Ticket Details for a `revoked_exchanged` ticket shows a neutral Ticket Flex revocation notice explaining the ticket is no longer active because of Ticket Flex (never `"Not Found"` and never receiver PII/QR, `D7A`).

The receiver exclusively owns the replacement ticket in Upcoming My Tickets (`D7B`); that ticket cannot be cancelled normally or transferred again.

If any database operation fails, roll back the entire transaction cleanly.

# 7. Connecting Journeys

## 30. Connecting Journey Search

Purpose: Search for both direct and same-operator connecting journeys.

Recommended layout:

Reuse the standard search form: origin, destination, date, and passenger
count.

Add a short information panel explaining that a connecting journey uses
two bus legs.

UI components:

Origin

Destination

Journey date

Passenger count

Search button

Connecting journey information

User actions and expected behaviour:

Search direct and connecting options using local demo data.

Show direct trips first in the Direct tab and connecting options in a
separate Connecting tab.

## 31. Connecting Journey Results

Purpose: Show each two-leg option clearly as a connecting journey.

Recommended layout:

Show search summary at the top.

Use Direct Results and Connecting Results tabs or clearly separated
sections.

Each connecting card must have a visible 2-Leg Journey badge.

Show both legs and the transfer information before the price.

UI components:

Search summary

Direct results section/tab

Connecting results section/tab

Operator name

Leg 1 departure and arrival

Transfer point

Waiting time

Leg 2 departure and arrival

Total journey duration

Combined fare

Available seats

View Connection button

User actions and expected behaviour:

Never display a connecting journey as a direct bus.

Both legs must use the same operator for this demo feature.

Show available seats only when both legs have enough seats for the
passenger count.

## 32. Connection Details

Purpose: Explain the full two-leg journey before the passenger commits.

Recommended layout:

Show an overall journey summary.

Use separate cards for Leg 1 and Leg 2.

Between the leg cards, show a visually prominent transfer point and
waiting duration.

Show total time and combined fare before Continue.

UI components:

Overall journey summary

Operator name

Leg 1 bus details

Leg 1 boarding/drop-off

Transfer point

Waiting time

Leg 2 boarding/drop-off

Leg 2 bus details

Total journey time

Total fare

Connection rules

Continue button

User actions and expected behaviour:

Validate same operator, matching transfer point, minimum transfer time,
maximum waiting time, and seat availability on both legs.

Do not allow continuation if any required validation fails.

Clearly show the passenger that they must change buses at the transfer
point.

## 33. Transfer Point Details

Purpose: Make the transfer process easy to understand and reduce the
risk of a missed connection.

Recommended layout:

Show the transfer hub name as the main heading.

Show Leg 1 arrival and Leg 2 departure times side by side or in a
timeline.

Show waiting duration and second bus boarding point.

Show change-bus instructions and a warning before Continue.

UI components:

Transfer hub name

First bus arrival time

Second bus departure time

Waiting duration

Second bus boarding point

Change bus instructions

Transfer warning

Continue button

User actions and expected behaviour:

Show the exact transfer location from demo data.

If the first bus drop-off and second bus boarding points differ, explain
the difference clearly.

Block booking when transfer time is below the configured minimum.

## 34. Seat Selection for Each Leg

Purpose: Collect a separate seat selection for each bus leg.

Recommended layout:

Use Leg 1 and Leg 2 tabs.

Show the bus details and seat layout for the selected leg.

Show selected seats and combined fare in a persistent summary.

UI components:

Leg 1 tab

Leg 2 tab

Bus details per leg

Separate dynamic bus layout per leg (Grid, Position, Hybrid, or Multi-Deck with per-leg active deck preservation)

Six-state Seat Availability Legend (Available, Selected, Held by you, Held by another, Booked, Blocked)

Selected seat summary

Combined fare

Continue button

User actions and expected behaviour:

Passenger count must match the seat count on each leg.

A passenger should have one selected seat on Leg 1 and one on Leg 2.

If either leg lacks enough available seats, block the combined booking.

Keep the seat selection and active deck tab for each leg when the user switches Leg 1 / Leg 2 tabs, unless a seat becomes unavailable. Hold selected seats across **both** Leg 1 and Leg 2 atomically under one 5-minute (`300,000 ms`) window (currently producing the temporary hold-confirmed state in Seat Selection while Passenger Information, Booking Review, Demo Payment, Confirmation, and E-Ticket UI remain pending), preserving the remaining countdown on backward navigation (`BK-04`) and preserving the Booking Draft across hold expiry (`BK-05`).

## 35. Connecting Journey Checkout

Purpose: Review both legs under one master booking and one demo payment.

Recommended layout:

Show a Master Booking Summary first.

Show Leg 1 and Leg 2 in separate sections.

Show transfer point and waiting time between them.

Show passenger details and fare breakdown.

Place one total payment and one Demo Payment action at the bottom.

UI components:

Master booking summary

Leg 1 details

Leg 2 details

Transfer point

Waiting time

Seat details per leg

Passenger information

Fare breakdown

One total payment

Demo Payment button

User actions and expected behaviour:

Create one Master Booking record and two separate Booking Leg records.

Each leg has its own Trip ID and seat record.

Use one demo payment for the combined journey.

Show one combined journey confirmation after successful demo payment.

## 36. Combined E-Ticket

Purpose: Show the complete connecting journey in one ticket view.

Recommended layout:

Show one Combined Ticket header and Master Booking ID.

Show passenger name and overall route.

Show Leg 1 and Leg 2 in separate, clearly labelled sections.

Show transfer point and seat number for each leg.

Show QR token and Download/Share actions.

UI components:

Master Booking ID

Passenger name

Combined journey route

Leg 1 ticket information

Leg 2 ticket information

Transfer point

Seat number per leg

QR code/ticket token

Download/Share

User actions and expected behaviour:

Use one combined ticket header, but keep the trip, seat, and departure
details separate for each leg.

Do not merge the two leg details into a misleading single bus record.

## 37. Connecting Journey Status

Purpose: Show the passenger's progress through both legs and the
transfer.

Recommended layout:

Show a journey progress timeline from departure to final arrival.

Show Leg 1, transfer, and Leg 2 as separate stages.

Show estimated arrival and any demo delay notice.

Show transfer instructions and View Ticket.

UI components:

Journey progress timeline

Leg 1 status

Transfer status

Leg 2 status

Estimated arrival

Delay notice

Transfer instructions

View Ticket button

User actions and expected behaviour:

Possible states: Upcoming, Leg 1 Boarding, In Transit, Arrived at
Transfer Point, Waiting for Leg 2, Leg 2 Boarding, Journey Completed,
Delayed, Disrupted.

Status changes come from local demo data only.

No live GPS or operator dispatch integration is included.

# 8. Journey Tracking and Supporting Screens

## 8.1 Live Journey Tracking Screen

Purpose: Give the passenger a visual representation of the bus journey.
This is a simulated demo screen, not a real-time tracking service.

Recommended layout:

Map area takes the main space.

Show origin, destination, route line, and a simulated bus marker.

Place journey status, estimated arrival, and delay information in a
bottom information panel.

Components:

Route map

Simulated bus location marker

Origin and destination

Route progress

Estimated arrival time

Journey status

Delay alert

Driver/support information only when demo data exists

Behaviour:

Move the marker only according to predefined local demo progress.

Show simulated ETA and delay notifications.

Do not label the location as live or real-time.

## 8.2 Additional screens and shared UI elements

| Screen / component \| Purpose and expected behaviour \|

| --- \| --- \|

| Edit Profile \| Update the user's name, email, mobile number, and
  profile image in local storage. Validate required fields and unique
  email/mobile values. \|

| App Settings \| Provide language, notification, and general preference
  controls. \|

| Language Settings \| Switch between Bangla and English and save the
  preference locally. \|

| Help & Support \| Show FAQ and demo contact information. Do not invent
  real support channels. \|

| About JatraNova \| Show app information, version, and a short product
  description. \|

| Handover History \| Show completed, pending, and rejected handover
  records. \|

| Saved Passengers \| Save, select, edit, or delete passenger details
  locally, with confirmation for deletion. \|

| Search Location Picker \| Search and select origin/destination from
  the supported local city list. \|

| Payment Result \| Reusable success, failure, and cancelled payment
  result view. Clearly label it as demo. \|

| Login Required Dialog \| Explain why login is required and offer Login
  and Create Account actions. \|

| Confirmation Dialog \| Reusable confirmation for cancellation, logout,
  and declining a handover. \|

| Empty State \| Show a helpful message and a next action when there are
  no tickets or search results. \|

| Error State \| Show a clear error and Retry action when a local
  operation fails. \|

| Offline State \| Show an internet information message only where
  relevant; core demo data is local. \|

# 9. Core Business Logic

## 9.1 Booking lifecycle

| Stage \| Rule \|

| --- \| --- \|

| Search \| Validate origin, destination, date, and passenger count. \|

| Select bus \| Passenger chooses a direct bus or a valid connecting
  option. \|

| Select seats \| Only available seats can be selected; selected count
  must match passenger count. \|

| Passenger information \| Required passenger details must be valid and
  mapped to seats. \|

| Review \| Show route, seats, passenger details, fare, and applicable
  policies. \|

| Demo payment \| Run one local payment simulation; do not create
  duplicate bookings. \|

| Confirmation \| On successful demo payment, save booking/ticket,
  generate a unique token, and create a notification. \|

| Ticket use \| Ticket status changes through local demo states.
  Completed tickets cannot be handed over. \|

## 9.2 Fare calculation

For a normal direct booking, calculate the total from the selected seat
fares and only the extra charges or discounts explicitly configured in
the demo dataset.

Example formula: Total Amount = Ticket Fare + Configured Service Charge
− Enabled Discount.

For a connecting journey, calculate the combined fare from the selected
fare for each leg. Show the leg-level breakdown and one combined total.

## 9.3 Ticket Flex Eligibility

The ticket must be a **direct** (`D5` — connecting journeys excluded in Phase 2.6), `confirmed`, `issued` (unused) ticket.

The journey cutoff (`bus_operators.exchange_cutoff_minutes`, default 120 minutes) must not have passed.

The ticket must not be cancelled.

The ticket must not have been transferred before (`D7B` — replacement tickets cannot be transferred again).

The operator's local demo policy must allow Ticket Flex (`allows_exchange = 1`).

Only one active Ticket Flex request (`pending` or `approved`) may exist for a ticket at a time.

The current owner cannot be the receiver (`sender_user_id != receiver_user_id`).

## 9.4 Revenue Sharing

The revenue split is always calculated in integer poisha strictly from Original Ticket Price (integer floor rounding for Bus Operator 30% and Platform 20%, remainder to Ticket Exchanger).

| Recipient | Share | Example when original ticket price is ৳1,000 |
| --- | --- | --- |
| Bus Operator | 30% | ৳300 |
| Ticket Exchanger | 50% (remainder) | ৳500 |
| JatraNova | 20% | ৳200 |
| Total | 100% | ৳1,000 |

This is a local demo record (`ticket_revenue_splits`) only. The application must not claim that money has actually been collected, transferred, or paid out.

## 9.5 Ticket Flex Status Lifecycle

| Status | Meaning | Ticket ownership |
| --- | --- | --- |
| Pending (`pending`) | Request submitted and waiting for Demo Operator approval (`D6`). | Current owner remains owner (`issued`). |
| Approved (`approved`) | Demo Operator approval passed; receiver action pending after account switch (`D6`). | Current owner remains owner (`issued`). |
| Rejected (`rejected`) | Demo Operator rejected the request. | Current owner remains owner (`issued`). |
| Cancelled / Declined (`cancelled` / `declined`) | Sender cancelled or receiver declined before completion. | Current owner remains owner (`issued`). |
| Completed (`completed`) | Receiver accepted and atomic ownership + QR replacement transaction succeeded (`D7A`/`D7B`). | Ownership changes to receiver exclusively; old ticket becomes `revoked_exchanged`. |

## 9.6 Safe Ownership Transfer

Verify that the request is `approved` (`D6`), receiver matches `SessionBloc` authenticated user, ticket is still an eligible direct `issued` ticket belonging to the sender, and cutoff has not passed.

Create the receiver's replacement ticket record (`tickets.owner_user_id = receiver_user_id`), new `ticket_legs` (`pending`), and pre-generated encrypted active `ticket_qr_tokens` row.

Invalidate the old QR token (`revoked`), mark old ticket `revoked_exchanged`, and mark old `ticket_legs` `invalidated`.

Save `ticket_revenue_splits` and `ticket_exchange_history`.

Create notifications for both previous and new owners (`notifications`, `D8`).

Commit all changes in one `sqflite` database transaction; if any step fails, roll back everything so two valid tickets never exist for the same passenger/seat. Sender never receives the new Ticket ID or QR (`D7A`), and receiver's transferred ticket cannot be cancelled via normal cancellation or transferred again (`D7B`).

## 9.7 Connecting journey rules

A connecting journey consists of exactly two legs in this scope.

Both legs must use the same bus operator.

The first leg's drop-off/arrival point must match the transfer point
used by the second leg, or the app must clearly explain the physical
change between locations.

Waiting time must meet the configured minimum and maximum rules.

Both legs must have enough seats for all passengers.

Passenger information is collected once and associated with both legs.

One Master Booking contains two separate Booking Leg records.

One demo payment covers the combined fare.

Each leg retains its own trip, departure, seat, and ticket information.

# 10. Reusable UI Components

| Reusable component \| Where to use it \| Key requirements \|

| --- \| --- \| --- \|

| Primary Button \| Search, Continue, Submit, Confirm \| Consistent
  height and style; disabled/loading states. \|

| Secondary Button \| Back, Cancel, View details \| Lower visual
  emphasis than primary action. \|

| Text Input \| Login, registration, passenger details \| Label, hint,
  validation message, focus and error states. \|

| Location Selector \| Home and Search \| Selected city, clear action,
  searchable list. \|

| Date Selector \| Home and Search \| Past dates disabled; selected date
  clearly visible. \|

| Passenger Counter \| Search \| Minimum/maximum limits and total count.
  \|

| Bus Card \| Popular buses and search results \| Operator, bus type,
  time, route, available seats, fare. No rating. \|

| Connecting Journey Card \| Connecting results \| Prominent 2-Leg
  badge, both legs, transfer, waiting time, combined fare. \|

| Seat Tile \| Seat layouts \| Available, Selected, Held by you, Held by another, Booked, and Blocked states; dynamic JSON layout rendering. \|

| Status Badge \| Booking, payment, handover, ticket \| Use clear text
  labels, not colour alone. \|

| Fare Breakdown \| Booking review and handover \| Show amounts and
  calculation base. \|

| Timeline \| Handover and connecting status \| Ordered stages with
  current/completed/upcoming states. \|

| Empty State \| Tickets, notifications, search \| Short explanation and
  a useful next action. \|

| Error Message \| Forms and failed operations \| Explain what happened
  and how to recover. \|

| Confirmation Dialog \| Logout, cancel, decline \| State the
  consequence and provide confirm/cancel actions. \|

| Login Gate \| Protected guest features \| Explain why login is
  required and preserve the user's context. \|

## 10.1 Component state standards

Buttons: enabled, disabled, loading.

Inputs: empty, focused, filled, invalid, read-only.

Cards: default, selected, disabled, unavailable.

Lists: loading, populated, empty, error.

Requests: pending, approved, rejected, cancelled, completed.

Payments: processing, success, failed, cancelled (demo only).

# 11. Main User Flow Diagrams

## 11.1 First launch and account entry

``` text
START
  |
Splash Screen
  |
First launch?
  |-- YES --> Onboarding --> Language Selection
  |                            |
  |                       Welcome Choice
  |                     /       |        \
  |                  Login   Register   Guest
  |                    |        |         |
  |                    +-----> Home <-----+
  |
  |-- NO --> Valid local session?
               |-- YES --> Home (Signed in)
               |-- NO  --> Welcome Choice
```

## 11.2 Direct bus booking

``` text
Home / Search
     |
Select Origin + Destination + Date + Passengers
     |
Validate Search
     |
Bus Search Results
     |
Select Direct Bus
     |
Bus Details
     |
Seat Selection
     |
Passenger Information
     |
Booking Review
     |
Demo Payment
   /       \
Success   Failed/Cancelled
  |            |
Booking       Show Result
Confirmation  + Retry/Back
  |
E-Ticket / My Tickets
```

## 11.3 Ticket handover

``` text
Ticket Handover Home
        |
Eligible Tickets
        |
Select Ticket + Review Revenue Split
        |
Enter Receiver Information
        |
Submit Handover Request (Pending)
        |
Local Demo Approval
    /           \
Rejected       Approved
  |               |
Keep old ticket   Receiver reviews request
                  /             \
               Decline          Accept
                 |                |
           Keep old ticket   Demo settlement
                                  |
                         Atomic local transfer
                                  |
                      New owner + new QR ticket
                      Old QR invalidated
                      History + notifications
```

## 11.4 Connecting journey booking

``` text
Search
  |
Direct Results / Connecting Results
  |
Select 2-Leg Journey
  |
Connection Details
  |
Transfer Point Details
  |
Select Leg 1 Seat + Leg 2 Seat
  |
Passenger Information (once)
  |
Combined Booking Review
  |
One Demo Payment
  |
One Master Booking + Two Booking Legs
  |
Combined E-Ticket + Journey Status
```

# 12. Data and Implementation Notes

## 12.1 Suggested local data records

| Record \| Important fields (suggested) \|

| --- \| --- \|

| User \| id, fullName, mobile, email, passwordHash/demoCredential,
  language, createdAt \|

| BusOperator \| id, name, logoPath \|

| Trip \| id, operatorId, busName, busType, origin, destination,
  departureAt, arrivalAt, boardingPoint, dropOffPoint, facilities, fare
  \|

| Seat \| id, tripId, seatNumber, status \|

| Booking \| id, userId, masterBookingId (optional), bookingStatus,
  paymentStatus, totalAmount, createdAt \|

| BookingLeg \| id, bookingId, tripId, seatIds, legOrder \|

| Passenger \| id, bookingId, name, mobile, email (optional), seatNumber
  \|

| Ticket \| id, bookingId, ownerUserId, token, status,
  originalTicketPrice \|

| HandoverRequest \| id, ticketId, senderId, receiverId, status,
  createdAt \|

| HandoverRecord \| id, ticketId, previousOwnerId, newOwnerId,
  completedAt \|

| RevenueSplit \| id, handoverId, originalTicketPrice, operatorShare,
  handovererShare, platformShare \|

| PaymentDemo \| id, bookingId, method, status, amount, createdAt \|

| Notification \| id, userId, title, message, category, isRead,
  createdAt \|

These are suggested logical records to help keep the app's data
consistent. The final table structure and relationships should be
confirmed during implementation. Store passwords safely even in a demo;
do not save plain-text passwords.

## 12.2 Important implementation safeguards

Use database transactions for operations that must succeed together,
especially handover ownership and QR replacement.

Use unique IDs for bookings, tickets, handover requests, and QR tokens.

Prevent duplicate payment confirmation and duplicate active handover
requests.

Keep the source of truth in the local database; do not rely only on
temporary widget state.

Separate UI state from business rules through BLoC and feature-first
Clean Architecture.

Keep demo services/repositories clearly separated so a future backend
can replace local data sources.

Do not expose sensitive personal information inside QR codes.

Do not present simulated tracking, approvals, notifications, or payments
as real integrations.

# 13. Corrections and Decisions to Confirm

| Item \| Correction / recommendation \|

| --- \| --- \|

| Core screen count \| The source says 39 core screens, but its numbered
  list contains 37. This document uses 37 numbered core screens and
  lists supporting screens separately. \|

| Screen naming \| The source combines language selection, guest entry,
  and login as one group, but these are separate UI states/pages. This
  document describes them as distinct views within the entry flow. \|

| Home and Search \| Both can start a search. Keep one shared search
  model so values stay consistent when moving between them. \|

| Payment and refund wording \| Use "Demo Payment" and "Demo Refund"
  labels everywhere. Do not imply real money movement. \|

| Handover approval \| The local approval engine is a simulation, not
  actual bus operator approval. \|

| Revenue split \| Always calculate 30% / 50% / 20% from the Original
  Ticket Price. \|

| Handover price \| If shown, treat the receiver amount or handover
  price as a separate field. Do not use it as the revenue-share base. \|

| QR ownership \| Old QR must be invalidated and a new QR generated at
  the exact moment the ownership transfer commits. \|

| Connecting journey \| Keep one Master Booking and two separate Booking
  Leg records. Show each leg's seat and trip details separately. \|

| Live tracking \| The source describes simulated location and ETA. Name
  the feature "Journey Tracking (Demo)" or show a persistent Demo label.
  \|

| Bus ratings \| Remove ratings from bus cards and show available seat
  count instead. \|

| Facilities \| Only display facilities included in the local demo
  dataset. \|

| Passenger selector limits \| Define a single maximum passenger count
  and enforce it consistently in search, seat selection, and checkout.
  \|

| Cancellation policy \| Define demo policy values and calculation
  examples in the dataset before showing refund estimates. \|

| Booking failure \| Resolved (`R-01`, `BK-05`, `Phase 2.4C Decision 1`): pre-payment drafts persist in `SharedPreferences`; a failed or cancelled Demo Payment leaves `bookings.booking_status` as `'payment_failed'` or `'payment_cancelled'` with `'pending'` payment status and **zero** issued tickets. \|

| Ticket handover price/payment \| The original source mentions a
  separate receiver amount but does not define how it is calculated or
  collected. Keep it informational/demo-only until the product owner
  confirms the rule. \|

# Final Product Rule

The JatraNova demo must behave consistently from the passenger's point
of view. Every screen should show only information supported by local
demo data, every important action should have a clear result, and all
simulated features must be labelled honestly. The most sensitive
operations are booking confirmation, payment simulation, ticket
cancellation, and ticket ownership transfer; these must follow the rules
in this document without creating duplicate or inconsistent records.

# Version 1.1 --- Approved Passenger Access & Booking Rules

**Update date:** 24 November 2026

> **Authority:** This section records the latest approved changes to the
> passenger flow. Where an older paragraph or diagram in Version 1.0
> conflicts with this section, Version 1.1 takes precedence. The Agent
> Role / AGENTS file is not changed by this Project Flow update.

## 1. First Launch and Returning Launch Behaviour

### First app launch only

1.  Splash Screen.
2.  Onboarding screens (the introductory slides already defined in this
    Project Flow).
3.  Language Selection. English is selected by default; Bangla remains
    selectable.
4.  Welcome Choice: Login, Create Account, or Continue as Guest.
5.  Save the onboarding-completed flag and selected language locally.

### Second and every later app launch

-   Open the Home screen directly; do not show Onboarding, Language
    Selection, or Welcome Choice again automatically.
-   If a valid signed-in local session exists, show Home in signed-in
    mode.
-   If no signed-in session exists, show Home in Guest mode.
-   The saved language preference must be applied automatically.
-   Login and Create Account remain reachable from the Home/account
    entry points and Login Required prompts.
-   Changing language later is available from Settings and must not
    restart onboarding.

## 2. Guest Mode --- Booking Is Allowed, Account Features Are Restricted

Guest users are allowed to complete a full local demo ticket purchase.
Login must not be forced merely because a guest wants to buy a ticket.

### Guest users can

-   Open Home (with integrated Bus Search), search buses, and view Search Results.
-   View bus results and bus details.
-   Select seats.
-   Enter passenger details manually.
-   Review the booking and complete the local Demo Payment flow.
-   See the purchase confirmation and the ticket generated for that
    purchase.
-   Open **My Tickets** via the Bottom Navigation and use **Guest Ticket Lookup**
    by entering **both** Ticket Number and Mobile Number to open only the
    matching ticket (E-Ticket, QR Code, and Download Ticket).
-   Open **Profile** via the Bottom Navigation and use Theme preference
    (Light, Dark, System), Language preference (English, Bangla), Notification
    Preferences, Help & Support, About JatraNova, Privacy Policy, Terms &
    Conditions, and Login / Register.

### Guest users cannot

-   Open a signed-in My Tickets list or browse ticket history.
-   Use Ticket Flex actions, Ticket Cancellation (`D1`), or Ticket Flex history.
-   Access account-dependent Profile features (Personal Information, Saved
    Passengers, Account Management, account notifications, or other
    account-specific features).
-   View any ticket merely by browsing, guessing, or entering Ticket Number
    alone without the matching Mobile Number.

### Guest ticket lookup

-   Provide **My Tickets** directly in the 3-item Bottom Navigation for both
    guests and signed-in users (and/or a Find My Ticket shortcut).
-   Require **both** Ticket Number and Mobile Number.
-   Trim the Ticket Number before lookup and normalize the Bangladesh mobile
    number using the approved `AuthInputNormalizer` rules.
-   Search local ticket records for an exact match where **both** values match
    the same ticket record.
-   If found and valid, show only that ticket's details, E-Ticket view, QR Code,
    and Download Ticket action.
-   If no match exists, show a neutral message (without revealing whether a
    ticket exists or exposing another passenger's ticket).
-   Do not show a list of tickets, passenger history, or other bookings
    to a guest.
-   Ticket Numbers must be unique and difficult to guess; do not use
    simple sequential numbers.

## 3. Signed-in User Booking and Passenger Autofill (`BK-01`, `BK-02`, `BK-04`, `BK-05`)

-   When a signed-in user reaches Passenger Information (after Seat Selection and before Booking Review/Demo Payment), automatically prefill Passenger 1 with the signed-in user's profile information (`fullName`, `mobile`, optional `email`) as **read-only** fields (`saved_passenger_id = NULL`).
-   Later Edit Profile updates never modify previously created bookings or tickets; booking-time passenger data is stored as an independent snapshot (`BK-02`).
-   By default, one signed-in user books one ticket for themselves. Only seat-occupying passengers (`adults + children`, max `4`) receive Passenger Forms, seats, and E-Tickets; infant count is displayed separately (`BK-01`).
-   If the user wants multiple seats (`2..4`) in the same booking, they must add/select distinct Friends or Family profiles from **Saved Passengers** (`saved_passengers`).
-   Each additional passenger must have their own saved passenger profile and their own details (`full_name`, `display_name`, canonical BD `mobile`, optional `email`).
-   Map each passenger to a separate selected seat (or leg seat pair on a Connecting Journey). Do not copy the signed-in user's personal details into additional passenger records or Saved Passengers, and do not allow selecting the same saved passenger for multiple seats in one booking.
-   The account holder may manage saved Friends/Family profiles from the profile area: add, view, edit, and delete, with confirmation before deletion.
-   A saved passenger is a passenger profile, not a separate login account.
-   Editing or deleting a saved passenger later must never alter existing booking passenger snapshots (`booking_passengers` preserves original details with `ON DELETE SET NULL`).
-   Selected seats receive a 5-minute (`300,000 ms`) hold whose remaining countdown is preserved on back-navigation (`BK-04`). In **Step 2D (Implemented)**, persistent Booking Drafts (`IBookingDraftRepository` / JSON in `SharedPreferences`) and persistent CSPRNG Guest Session IDs (`IGuestSessionStore` / `BookingHoldOwnerProviderImpl` in `SharedPreferences`) survive app restarts without any `booking_drafts` SQLite table (**accepted demo limitation:** passenger PII in `SharedPreferences` drafts is unencrypted; encryption keys and QR raw tokens are never stored there). On app restore, `IRestoreBookingDraftUsecase` validates owner and every leg atomically against SQLite (the authoritative source of truth); if holds expired or are invalid, entered passenger info and journey details are preserved while all seat selections are cleared for fresh seat selection (`BK-05`). Drafts clear on future booking confirmation or explicit abandonment.
-   **Mid-Checkout Session Expiry / Logout (`Phase 2.4C Decision 2 — Switch to Guest`, Step 2D Transition Foundation Implemented):** If an authenticated user logs out or their session expires during checkout, `IHandleBookingAuthToGuestTransitionUsecase` never converts authenticated holds (`hold_user_id`) directly into guest holds: it attempts to release authenticated holds cleanly via `IReleaseSeatHoldsUsecase` (continuing safely via 5-minute SQLite lazy expiry if release fails), strips `savedPassengerId`s while preserving journey details and entered passenger draft info, clears all previous seat selections, resolves/creates the persistent Guest Session ID, switches draft ownership to guest, and requires fresh seat selection and new guest-owned holds before future confirmation (`bookings.user_id = NULL`). *(Booking confirmation, Demo Payment, and ticket issuance remain pending implementation.)*
-   Apply the same passenger mapping and seat-hold rules to Direct and Connecting Journey bookings. For a connecting journey, collect passenger information once and associate it with both legs.

## 4. Updated Passenger Information Screen

### Signed-in flow

1.  Show the signed-in account holder as Passenger 1 with their profile information (`fullName`, `mobile`, optional `email`) prefilled and **read-only**.
2.  Generate Passenger Forms only for seat-occupying passengers (`adults + children`, max `4`); show any accompanying infant count separately without creating extra forms/tickets (`BK-01`).
3.  If more than one seat is selected, require the user to add/select a distinct saved Friend or Family profile for each additional seat (`2..N`).
4.  Display a separate passenger card/section for every selected seat, showing the assigned seat(s) beside each passenger.
5.  Continue to Booking Review and Demo Payment only when every selected seat has one valid passenger and seat holds remain active (preserving draft data if holds expire so seats can be re-selected cleanly).

### Guest flow

1.  Show an empty manual passenger form for each seat-occupying passenger (`adults + children`, max `4`); display accompanying infant count separately without separate forms/seats/E-Tickets (`BK-01`).
2.  Require each passenger to have a separately entered Full Name and valid canonical Bangladesh mobile number; repeated mobile numbers across passengers within the same Guest Booking are allowed (`BK-03`).
3.  Do not require login or expose Saved Passengers; continue to Booking Review and Demo Payment with active guest holds (`hold_session_id`, 5-minute countdown preserved on back navigation, draft preserved on expiry).
4.  After successful demo purchase, show each passenger's ticket and unique Ticket Number, and provide Guest Ticket Lookup guidance (Ticket Number + Mobile Number) for later retrieval in My Tickets.

## 5. Updated Profile and Saved Passengers

For signed-in users, the Profile area must include: - Account holder's
own profile details (Personal Information) and Edit Profile. - **Saved
Passengers** section for Friends and Family (add, edit, delete with
confirmation). - My Tickets and Ticket History (signed-in only). - Ticket
Exchange actions. - Account Management. - App preferences (Theme: Light,
Dark, System; Language: English, Bangla; Notification Preferences), Help &
Support, About JatraNova, Privacy Policy, Terms & Conditions, and Logout.

### Saved Passengers Behaviour & Approved Rules (`SP-01`–`SP-07`)

-   **Authenticated Ownership:** Only signed-in users can access Saved
    Passengers (`RoutePath.savedPassengers`); all reads, updates, and
    deletes are scoped strictly to the logged-in account (`user_id`).
-   **Guest Restriction:** Guests cannot view or save passenger
    profiles. Tapping Saved Passengers in Guest Profile opens
    `LoginRequiredDialog`, and direct route access redirects to Login.
-   **Empty Initial State (`SP-07`):** Demo accounts (`user_rahim`,
    `user_karim`, etc.) do not pre-seed saved passengers; fresh
    installations display the genuine empty state until the user adds a
    passenger.
-   **No Account Limit (`SP-06`):** Do not impose an arbitrary maximum
    count on how many Friends/Family profiles an account may save.
-   **Add / Edit Fields (`SP-01`, `SP-05`):**
    -   **Full Name:** Required (trimmed).
    -   **Display Name:** Optional in the UI; if left empty, derive it
        from the trimmed Full Name (stored `NOT NULL` in SQLite). If a
        custom Display Name is provided (e.g., Full Name:
        `Md Rahim Uddin`, Display Name: `Rahim Bhai`), preserve it
        separately.
    -   **Mobile Number:** Required Bangladesh mobile number, normalized
        to canonical format via `AuthInputNormalizer`.
    -   **Email:** Optional; validated if provided.
    -   **Relationship:** Optional localized selectable options mapped
        to stable keys (`parent`, `spouse`, `friend`, `child`,
        `sibling`, `other`) displayed in English/Bangla. Selecting
        `other` does not require extra free-text input.
-   **Duplicate & Own-Mobile Prevention (`SP-02`, `SP-03`):** Reject
    saving two passengers with the same canonical mobile number under
    the same account (friendly localized conflict error), and prevent a
    signed-in user from saving their own account's canonical mobile
    number as a Saved Passenger.
-   **Delete & Snapshot Safety:** Deleting requires user confirmation
    via `ConfirmationDialog` and removes only the saved profile;
    existing `booking_passengers` snapshots and tickets remain intact.

For Guest users, Profile is directly accessible via the Bottom Navigation
and includes: - Theme preference (Light, Dark, System). - Language
preference (English, Bangla). - Notification Preferences. - Help & Support.
- About JatraNova. - Privacy Policy. - Terms & Conditions. - Login /
Register entry points. Account-dependent features (Personal Information,
Saved Passengers, Ticket Flex actions, Account Management) require
login and prompt authentication individually. Guest preferences must be
preserved across login and logout.

## 6. Updated Home and Navigation Behaviour

-   Bottom Navigation has exactly **three** items for both Guest and
    signed-in users: **Home**, **My Tickets**, **Profile**.
-   There is **no** separate Search Bottom Navigation tab and **no**
    separate Search landing screen; Bus Search (Origin, Destination,
    Journey Date, Passenger Count, Search Buses) is integrated into the
    Home Screen, while **Search Results** remains a separate screen.
-   Location selection may use an existing dedicated selection screen,
    modal, or bottom sheet.
-   Home must be available in both Guest and signed-in modes and retain
    Popular Routes, Popular Buses, Available Seats, Connecting Journey,
    and Ticket Flex content.
-   **My Tickets** and **Profile** are public routes at the navigation
    level; do not replace Profile with Login for guests.
-   Guest taps on account-dependent actions inside My Tickets or Profile
    show a Login Required prompt with Login and Create Account actions.
-   Preserve the guest's current search, booking progress, and app
    preferences when the app prompts for login or transitions between
    guest and authenticated sessions.
-   Do not interrupt an allowed guest booking with a forced login
    prompt.

## 7. Updated Flow Diagrams

### 7.1 App launch and entry

``` text
START
  |
Splash Screen
  |
First launch?
  |-- YES --> Onboarding --> Language Selection --> Welcome Choice
  |                                               /      |       \
  |                                            Login  Register  Guest
  |                                              \       |       /
  |                                               ------ Home
  |
  |-- NO --> Home directly
               |
          Valid signed-in session?
             /             \
           YES              NO
            |                |
      Signed-in Home     Guest Home
```

### 7.2 Guest ticket purchase and lookup

``` text
Guest Home
   |
Search Buses
   |
Bus Results --> Bus Details --> Seat Selection
                                  |
                         Passenger Information
                         (manual entry for each seat)
                                  |
                           Booking Review
                                  |
                             Demo Payment
                              /       \
                          Success    Failed
                            |           |
                    Ticket Created   Retry / Back
                            |
                 Confirmation + Ticket Number
                            |
                   E-Ticket / Download Ticket
                            |
                   Later: My Tickets (Guest Ticket Lookup)
                            |
                   Enter Ticket Number + Mobile Number
                            |
                   Both match same ticket?
                       /          \
                     YES           NO
                      |             |
                Show that ticket  Neutral Not Found message
```

### 7.3 Signed-in booking with additional passengers

``` text
Signed-in Home
      |
  Search Buses
      |
  Select Bus + Seats
      |
Passenger Information
      |
Passenger 1 = Account Holder (profile auto-filled)
      |
More than one seat?
    /          \
   NO           YES
   |             |
Review       Add/Select saved Friend or Family
                 |
          One unique passenger per extra seat
                 |
          Validate all passenger details
                 |
             Booking Review
                 |
             Demo Payment
                 |
        Booking + Passenger Tickets
```

## 8. Acceptance Criteria for These Changes

-   First launch shows onboarding and language selection before Welcome
    Choice.
-   Second and later launches always open Home directly.
-   A returning user without a signed-in session enters Guest Home, not
    Welcome Choice.
-   Guest users can complete a ticket purchase without login.
-   Bottom Navigation has three items (Home, My Tickets, Profile) for both
    Guest and signed-in users, with Bus Search integrated into Home and
    Search Results on a separate screen.
-   Guest users can access My Tickets directly and retrieve only a
    matching ticket by entering **both** its Ticket Number (trimmed) and
    Mobile Number (normalized via `AuthInputNormalizer`).
-   Guest users cannot browse signed-in My Tickets history or view
    another passenger's ticket by Ticket Number alone.
-   Guest users can access Profile directly for Theme (Light/Dark/System),
    Language (English/Bangla), Notification Preferences, Help & Support,
    About JatraNova, Privacy Policy, Terms & Conditions, and
    Login/Register, while account-dependent features require login and
    guest preferences are preserved across login and logout.
-   Signed-in booking automatically prefills the account holder's own
    passenger details.
-   One signed-in account holder is represented as one passenger by
    default.
-   Additional seats require separately saved Friend/Family passenger
    profiles.
-   Each seat maps to exactly one passenger with that passenger's own
    information.
-   Direct and Connecting Journey flows follow the same passenger rules.
-   Existing local-demo-only boundaries remain unchanged; no backend,
    API, or real payment integration is introduced.
