
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  PALETTE 01 — Cloud White · Cobalt · Sunshine
//  60 / 30 / 10 rule
//
//  60% Cloud White  → backgrounds, surfaces, cards       (#F8F9FC)
//  30% Cobalt       → sidebar, headings, nav, structure  (#1E3A8A)
//  10% Sunshine     → primary CTA buttons, active badge  (#FBBF24)
// ═══════════════════════════════════════════════════════════════════════════

abstract final class AppColors {
  // ── 60% — Cloud White family ────────────────────────────────────────────
  static const cloudWhite        = Color(0xFFF8F9FC); // page background
  static const cloudWhiteCard    = Color(0xFFFFFFFF); // card surface
  static const cloudWhiteMuted   = Color(0xFFEFF1F7); // input fill, dividers
  static const cloudWhiteVariant = Color(0xFFE2E6F0); // outline / borders

  // ── 30% — Cobalt family ─────────────────────────────────────────────────
  static const cobalt            = Color(0xFF1E3A8A); // sidebar bg, headings
  static const cobaltDark        = Color(0xFF162D6E); // sidebar hover / press
  static const cobaltLight       = Color(0xFF2F52B8); // secondary buttons, links
  static const cobaltMuted       = Color(0xFFDBE4FF); // cobalt tint on white bg

  // ── 10% — Sunshine family ───────────────────────────────────────────────
  static const sunshine          = Color(0xFFFBBF24); // primary CTA
  static const sunshineDark      = Color(0xFFD97706); // CTA pressed / hover
  static const sunshineLight     = Color(0xFFFDE68A); // badge / chip fill
  static const sunshineOnBtn     = Color(0xFF1C1400); // text on sunshine btn

  // ── Semantic ────────────────────────────────────────────────────────────
  static const success  = Color(0xFF10B981);
  static const warning  = Color(0xFFF59E0B);
  static const error    = Color(0xFFEF4444);
  static const info     = Color(0xFF3B82F6);

  // ── Neutrals ────────────────────────────────────────────────────────────
  static const onSurface        = Color(0xFF1A1F36);
  static const onSurfaceVariant = Color(0xFF64748B);
  static const outline          = Color(0xFFCBD5E1);
  static const outlineVariant   = Color(0xFFE2E8F0);
}

// ───────────────────────────────────────────────────────────────────────────

abstract final class AppTheme {
  static ThemeData get light => _buildLight();
  static ThemeData get dark  => _buildDark();

  // ── Light theme ──────────────────────────────────────────────────────────
  static ThemeData _buildLight() {
    const cs = ColorScheme(
      brightness: Brightness.light,

      // 60% Cloud White → backgrounds
      surface:                 AppColors.cloudWhiteCard,
      surfaceContainerLowest:  AppColors.cloudWhite,
      surfaceContainerLow:     AppColors.cloudWhiteMuted,
      surfaceContainer:        AppColors.cloudWhiteMuted,
      surfaceContainerHigh:    AppColors.cloudWhiteVariant,
      surfaceContainerHighest: AppColors.cloudWhiteVariant,

      // 30% Cobalt → primary brand, nav, headings
      primary:            AppColors.cobalt,
      onPrimary:          Color(0xFFFFFFFF),
      primaryContainer:   AppColors.cobaltMuted,
      onPrimaryContainer: AppColors.cobaltDark,

      // 10% Sunshine → accent / CTA
      secondary:            AppColors.sunshine,
      onSecondary:          AppColors.sunshineOnBtn,
      secondaryContainer:   AppColors.sunshineLight,
      onSecondaryContainer: AppColors.sunshineOnBtn,

      // Tertiary — cobalt light for links / chips
      tertiary:            AppColors.cobaltLight,
      onTertiary:          Color(0xFFFFFFFF),
      tertiaryContainer:   AppColors.cobaltMuted,
      onTertiaryContainer: AppColors.cobaltDark,

      // Surfaces
      onSurface:    AppColors.onSurface,
      onSurfaceVariant: AppColors.onSurfaceVariant,

      outline:        AppColors.outline,
      outlineVariant: AppColors.outlineVariant,

      error:    AppColors.error,
      onError:  Color(0xFFFFFFFF),
      errorContainer:   Color(0xFFFFE4E4),
      onErrorContainer: Color(0xFF7F1D1D),

      inverseSurface:    AppColors.onSurface,
      onInverseSurface:  AppColors.cloudWhite,
      inversePrimary:    AppColors.cobaltMuted,
      surfaceTint:       AppColors.cobalt,
      scrim:             Color(0xFF000000),
      shadow:            Color(0xFF000000),
    );

    return _themeFrom(cs);
  }

  // ── Dark theme ───────────────────────────────────────────────────────────
  static ThemeData _buildDark() {
    const cs = ColorScheme(
      brightness: Brightness.dark,

      surface:                 Color(0xFF1E293B),
      surfaceContainerLowest:  Color(0xFF0B1120),
      surfaceContainerLow:     Color(0xFF1A2744),
      surfaceContainer:        Color(0xFF1E2D52),
      surfaceContainerHigh:    Color(0xFF263460),
      surfaceContainerHighest: Color(0xFF2E3D6E),

      primary:            AppColors.cobaltMuted,
      onPrimary:          AppColors.cobaltDark,
      primaryContainer:   AppColors.cobaltDark,
      onPrimaryContainer: AppColors.cobaltMuted,

      secondary:            AppColors.sunshine,
      onSecondary:          AppColors.sunshineOnBtn,
      secondaryContainer:   Color(0xFF78480A),
      onSecondaryContainer: AppColors.sunshineLight,

      tertiary:            AppColors.cobaltLight,
      onTertiary:          Color(0xFFFFFFFF),
      tertiaryContainer:   AppColors.cobaltDark,
      onTertiaryContainer: AppColors.cobaltMuted,

      onSurface:           Color(0xFFE2E8F0),
      onSurfaceVariant:    Color(0xFF94A3B8),

      outline:        Color(0xFF334155),
      outlineVariant: Color(0xFF1E293B),

      error:    Color(0xFFFCA5A5),
      onError:  Color(0xFF7F1D1D),
      errorContainer:   Color(0xFF7F1D1D),
      onErrorContainer: Color(0xFFFCA5A5),

      inverseSurface:   Color(0xFFE2E8F0),
      onInverseSurface: Color(0xFF1E293B),
      inversePrimary:   AppColors.cobalt,
      surfaceTint:      AppColors.cobaltMuted,
      scrim:            Color(0xFF000000),
      shadow:           Color(0xFF000000),
    );

    return _themeFrom(cs);
  }

  // ── Shared builder ───────────────────────────────────────────────────────
  static ThemeData _themeFrom(ColorScheme cs) {
    final isLight = cs.brightness == Brightness.light;

    // Typography — Poppins for headings, Inter for body
    final base = GoogleFonts.interTextTheme().copyWith(
      displayLarge:  GoogleFonts.poppins(fontSize: 57, fontWeight: FontWeight.w700, color: cs.onSurface, letterSpacing: -1.0),
      displayMedium: GoogleFonts.poppins(fontSize: 45, fontWeight: FontWeight.w700, color: cs.onSurface, letterSpacing: -0.5),
      displaySmall:  GoogleFonts.poppins(fontSize: 36, fontWeight: FontWeight.w700, color: cs.onSurface, letterSpacing: -0.5),
      headlineLarge: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.w600, color: cs.onSurface),
      headlineMedium:GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.w600, color: cs.onSurface),
      headlineSmall: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: cs.onSurface),
      titleLarge:    GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600, color: cs.onSurface, letterSpacing: 0.1),
      titleMedium:   GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: cs.onSurface, letterSpacing: 0.1),
      titleSmall:    GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: cs.onSurface, letterSpacing: 0.1),
      bodyLarge:     GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w400, color: cs.onSurface),
      bodyMedium:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w400, color: cs.onSurface),
      bodySmall:     GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w400, color: cs.onSurfaceVariant),
      labelLarge:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: cs.onSurface, letterSpacing: 0.1),
      labelMedium:   GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: cs.onSurfaceVariant, letterSpacing: 0.4),
      labelSmall:    GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500, color: cs.onSurfaceVariant, letterSpacing: 0.5),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      brightness: cs.brightness,
      textTheme: base,

      // ── Scaffold background = 60% Cloud White ──────────────────────
      scaffoldBackgroundColor: cs.surface,

      // ── AppBar ─────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: cs.shadow.withValues(alpha: 0.08),
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
          letterSpacing: 0,
        ),
      ),

      // ── Cards ──────────────────────────────────────────────────────
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: cs.outlineVariant, width: 1),
        ),
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
      ),

      // ── Input fields ───────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? AppColors.cloudWhiteMuted
            : cs.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.cobaltLight, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.error, width: 2),
        ),
        labelStyle: GoogleFonts.inter(
          fontSize: 14,
          color: cs.onSurfaceVariant,
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 14,
          color: cs.onSurfaceVariant.withValues(alpha: 0.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),

      // ── Filled button = 10% Sunshine ───────────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return cs.onSurface.withValues(alpha: 0.12);
            }
            if (states.contains(WidgetState.pressed)) {
              return AppColors.sunshineDark;
            }
            if (states.contains(WidgetState.hovered)) {
              return AppColors.sunshineDark;
            }
            return AppColors.sunshine;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return cs.onSurface.withValues(alpha: 0.38);
            }
            return AppColors.sunshineOnBtn;
          }),
          overlayColor: WidgetStateProperty.all(
            AppColors.sunshineOnBtn.withValues(alpha: 0.08),
          ),
          elevation: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) return 0;
            if (states.contains(WidgetState.hovered)) return 2;
            return 0;
          }),
          shadowColor: WidgetStateProperty.all(
            AppColors.sunshine.withValues(alpha: 0.4),
          ),
          minimumSize: WidgetStateProperty.all(const Size(0, 48)),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          textStyle: WidgetStateProperty.all(
            GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),

      // ── Outlined button = 30% Cobalt border ────────────────────────
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.cobalt,
          side: const BorderSide(color: AppColors.cobalt, width: 1.5),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.cobaltLight,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),

      // ── Navigation rail (tablet) ────────────────────────────────────
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isLight ? AppColors.cobalt : cs.surfaceContainerLow,
        indicatorColor: AppColors.sunshine,
        selectedIconTheme: const IconThemeData(
          color: AppColors.sunshineOnBtn,
        ),
        unselectedIconTheme: IconThemeData(
          color: isLight
              ? Colors.white.withValues(alpha: 0.6)
              : cs.onSurfaceVariant,
        ),
        selectedLabelTextStyle: GoogleFonts.inter(
          color: isLight ? Colors.white : cs.onSurface,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: GoogleFonts.inter(
          color: isLight
              ? Colors.white.withValues(alpha: 0.6)
              : cs.onSurfaceVariant,
          fontSize: 12,
        ),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),

      // ── Navigation bar (mobile bottom) ─────────────────────────────
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surface,
        indicatorColor: AppColors.cobaltMuted,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: cs.shadow.withValues(alpha: 0.1),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.inter(
              color: AppColors.cobalt,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            );
          }
          return GoogleFonts.inter(
            color: cs.onSurfaceVariant,
            fontSize: 11,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.cobalt);
          }
          return IconThemeData(color: cs.onSurfaceVariant);
        }),
      ),

      // ── Chips ──────────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: isLight ? AppColors.cloudWhiteMuted : cs.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),

      // ── Divider ────────────────────────────────────────────────────
      dividerTheme: DividerThemeData(
        color: cs.outlineVariant,
        space: 1,
        thickness: 1,
      ),

      // ── Drawer ─────────────────────────────────────────────────────
      drawerTheme: DrawerThemeData(
        backgroundColor: isLight ? AppColors.cobalt : cs.surfaceContainerLow,
        shape: const RoundedRectangleBorder(),
        width: 280,
      ),

      // ── DataTable ──────────────────────────────────────────────────
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(
          isLight ? AppColors.cloudWhiteMuted : cs.surfaceContainerLow,
        ),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered)) {
            return AppColors.cobaltMuted.withValues(alpha: 0.5);
          }
          return null;
        }),
        headingTextStyle: GoogleFonts.inter(
          color: cs.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.8,
        ),
        dataTextStyle: GoogleFonts.inter(
          color: cs.onSurface,
          fontSize: 13,
        ),
        columnSpacing: 24,
        horizontalMargin: 20,
        dividerThickness: 1,
      ),

      // ── Dialogs ────────────────────────────────────────────────────
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        elevation: 4,
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.cobalt.withValues(alpha: 0.15),
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
      ),

      // ── Tooltips ───────────────────────────────────────────────────
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.cobaltDark,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 12,
        ),
        waitDuration: const Duration(milliseconds: 400),
        showDuration: const Duration(seconds: 2),
      ),

      // ── Scrollbar ──────────────────────────────────────────────────
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged) ||
              states.contains(WidgetState.hovered)) {
            return AppColors.cobaltLight.withValues(alpha: 0.5);
          }
          return AppColors.cobaltLight.withValues(alpha: 0.25);
        }),
        trackColor: WidgetStateProperty.all(Colors.transparent),
        thickness: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered) ? 8 : 4,
        ),
        radius: const Radius.circular(8),
        interactive: true,
      ),

      // ── PopupMenu ──────────────────────────────────────────────────
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: cs.outlineVariant),
        ),
        elevation: 3,
        shadowColor: AppColors.cobalt.withValues(alpha: 0.1),
        color: cs.surface,
        textStyle: GoogleFonts.inter(
          color: cs.onSurface,
          fontSize: 14,
        ),
      ),

      // ── Bottom sheet ───────────────────────────────────────────────
      bottomSheetTheme: BottomSheetThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        modalElevation: 8,
        dragHandleColor: cs.outlineVariant,
        showDragHandle: true,
      ),

      // ── List tile ──────────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        tileColor: Colors.transparent,
      ),

      // ── Badge ──────────────────────────────────────────────────────
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.sunshine,
        textColor: AppColors.sunshineOnBtn,
      ),
    );
  }
}
