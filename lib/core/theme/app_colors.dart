import 'package:flutter/material.dart';

/// Centralized brand, semantic, surface, and theme tokens for JatraNova.
///
/// The verified Home Screen Light Theme serves as the canonical visual
/// reference. Backward-compatible screen-level aliases are retained and mapped
/// explicitly to their canonical tokens.
abstract final class AppColors {
  // ── Canonical Brand & Accent Tokens ───────────────────────────────────────

  /// Primary brand navy (`#123B70`).
  static const Color primary = Color(0xFF123B70);

  /// Secondary interactive blue (`#1976D2`).
  static const Color secondary = Color(0xFF1976D2);

  /// Teal brand accent (`#14BBA6`).
  static const Color accent = Color(0xFF14BBA6);

  /// Canonical dark navy used for prominent primary CTA buttons (`#092854`).
  static const Color ctaNavy = Color(0xFF092854);

  /// Pure white (`#FFFFFF`).
  static const Color white = Color(0xFFFFFFFF);

  // ── Hero Gradient & Splash Tokens ─────────────────────────────────────────

  /// Home hero header gradient start (`#0A2E6E`).
  static const Color heroGradientStart = Color(0xFF0A2E6E);

  /// Home hero header gradient end (`#1976D2`).
  static const Color heroGradientEnd = secondary;

  /// Splash screen deep navy fallback background (`#072C62`).
  static const Color splashBackgroundFallback = Color(0xFF072C62);

  // ── Semantic Status & Feature Accents ─────────────────────────────────────

  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  /// Feature-specific accents preserved across Ticket Handover & Connecting Journey.
  static const Color handoverAccent = Color(0xFFF97316);
  static const Color connectingAccent = Color(0xFF7C3AED);

  /// Semantic status surface tints (Light / Dark).
  static const Color successSurfaceLight = Color(0xFFDCFCE7);
  static const Color successSurfaceDark = Color(0xFF133322);
  static const Color warningSurfaceLight = Color(0xFFFEF3C7);
  static const Color warningSurfaceDark = Color(0xFF3A2A10);
  static const Color destructiveSurfaceLight = Color(0xFFFEE2E2);
  static const Color destructiveSurfaceDark = Color(0xFF3B151B);

  // ── Canonical Light Theme Surface, Text, Border & Navigation Tokens ───────

  /// Light scaffold background (`#F2F7FD`).
  static const Color lightScaffold = Color(0xFFF2F7FD);

  /// Light card and sheet surface (`#FFFFFF`).
  static const Color lightSurface = white;

  /// Subtle tinted light secondary surface (`#F8FBFF`).
  static const Color lightSurfaceSecondary = Color(0xFFF8FBFF);

  /// Crisp 1px light card & input outline (`#E2E8F0`).
  static const Color lightCardBorder = Color(0xFFE2E8F0);

  /// Soft light horizontal divider (`#E6EEF7`).
  static const Color lightDivider = Color(0xFFE6EEF7);

  /// Light primary heading & body text (`#0A2246`).
  static const Color lightTextPrimary = Color(0xFF0A2246);

  /// Light secondary label text (`#334155`).
  static const Color lightTextSecondary = Color(0xFF334155);

  /// Light muted helper/caption text (`#64748B`).
  static const Color lightTextMuted = Color(0xFF64748B);

  /// Light disabled control surface & foreground.
  static const Color lightDisabledBackground = lightCardBorder;
  static const Color lightDisabledForeground = lightTextMuted;

  /// Light icon badge & pill surfaces.
  static const Color lightIconBgBlue = Color(0xFFE8F1FC);
  static const Color lightIconBgTeal = Color(0xFFE6F7F4);
  static const Color lightBadgeInfoBg = Color(0xFFE0F2FE);
  static const Color lightNavSelectedPill = Color(0xFFDBEAFE);

  /// Subtle light-mode floating hero card shadow (`#140A2246`).
  static const Color heroCardShadow = Color(0x140A2246);

  // ── Canonical Dark Theme Surface, Text, Border & Navigation Tokens ────────

  /// Dark scaffold background (`#0B1324`).
  static const Color darkScaffold = Color(0xFF0B1324);

  /// Dark card and sheet surface (`#131E33`).
  static const Color darkSurface = Color(0xFF131E33);

  /// Dark secondary surface for inputs and elevated containers (`#1A2740`).
  static const Color darkSurfaceSecondary = Color(0xFF1A2740);

  /// Crisp 1px dark card & input outline (`#263552`).
  static const Color darkCardBorder = Color(0xFF263552);

  /// Soft dark horizontal divider (`#23324D`).
  static const Color darkDivider = Color(0xFF23324D);

  /// Dark primary text (`#F1F5F9`).
  static const Color darkTextPrimary = Color(0xFFF1F5F9);

  /// Dark secondary label text (`#CBD5E1`).
  static const Color darkTextSecondary = Color(0xFFCBD5E1);

  /// Dark muted helper/caption text (`#94A3B8`).
  static const Color darkTextMuted = Color(0xFF94A3B8);

  /// Dark disabled control surface & foreground.
  static const Color darkDisabledBackground = darkCardBorder;
  static const Color darkDisabledForeground = darkTextMuted;

  /// Dark icon badge & navigation selection pill tokens.
  static const Color darkNavSelectedPill = Color(0xFF1D355E);
  static const Color darkIconBgBlue = darkNavSelectedPill;
  static const Color darkIconBgTeal = Color(0xFF12323A);

  // ── Backward-Compatible Screen Aliases ────────────────────────────────────
  // Preserved so existing screens and tests remain source-compatible while
  // progressively migrating toward the canonical tokens above.

  /// Alias of [lightScaffold].
  static const Color onboardingBackgroundFallback = lightScaffold;

  /// Alias of [lightTextPrimary].
  static const Color onboardingHeadingNavy = lightTextPrimary;

  /// Alias of [lightTextSecondary].
  static const Color onboardingSubtitleSlate = lightTextSecondary;

  static const Color onboardingProgressTrack = Color(0xFFC8DDE9);
  static const Color onboardingDotInactive = Color(0xFFB4C7DC);

  /// Alias of [ctaNavy].
  static const Color onboardingButtonNavy = ctaNavy;

  static const Color languageCardSelectedFill = Color(0xFFEAF2FB);
  static const Color languageCardSelectedBorder = Color(0xFF7FA6D6);

  /// Alias of [lightCardBorder].
  static const Color languageCardUnselectedBorder = lightCardBorder;

  static const Color languageRadioUnselectedBorder = Color(0xFFB8C2CE);
  static const Color welcomeDivider = Color(0xFFD5E0EB);

  /// Alias of [darkTextMuted] (`#94A3B8`) used on light auth input icons.
  static const Color loginInputIcon = darkTextMuted;

  /// Alias of [heroGradientStart].
  static const Color homeHeroStart = heroGradientStart;

  /// Alias of [heroGradientEnd].
  static const Color homeHeroEnd = heroGradientEnd;

  /// Alias of [lightIconBgBlue].
  static const Color homeIconBgBlue = lightIconBgBlue;

  /// Alias of [lightIconBgTeal].
  static const Color homeIconBgTeal = lightIconBgTeal;

  /// Alias of [lightBadgeInfoBg].
  static const Color homeDemoBadgeBg = lightBadgeInfoBg;

  /// Alias of [lightTextMuted].
  static const Color homeTextMuted = lightTextMuted;

  /// Alias of [lightCardBorder].
  static const Color homeSurfaceBorder = lightCardBorder;

  /// Legacy profile card shadow (`#14123B70`); retained for compatibility.
  static const Color profileCardShadow = Color(0x14123B70);
}
