import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'tokens.dart';

/// The app theme for one appearance. Light and dark follow the system;
/// there is no in-app switch (docs/design-principles.md).
ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.accentSoft,
    onPrimaryContainer: c.label,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.destructive,
    onError: c.onAccent,
    surface: c.surface,
    onSurface: c.label,
    onSurfaceVariant: c.secondaryLabel,
    surfaceContainerLowest: c.background,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surfaceRaised,
    surfaceContainerHighest: c.fill,
    outline: c.separator,
    outlineVariant: c.separator,
  );
  final text = const TextTheme(
    displaySmall: AppText.largeTitle,
    headlineMedium: AppText.title,
    headlineSmall: AppText.title2,
    titleLarge: AppText.title3,
    titleMedium: AppText.headline,
    titleSmall: AppText.subheadline,
    bodyLarge: AppText.body,
    bodyMedium: AppText.callout,
    bodySmall: AppText.footnote,
    labelLarge: AppText.headline,
    labelMedium: AppText.footnote,
    labelSmall: AppText.caption2,
  ).apply(bodyColor: c.label, displayColor: c.label);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: text,
    fontFamily: appFontFamily,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    dividerTheme: DividerThemeData(
      color: c.separator,
      thickness: 0.5,
      space: 0.5,
    ),
    extensions: [c],
    // The web build always draws Android's ←; an iPhone gets its ‹, as in the app.
    actionIconTheme: kIsWeb ? const ActionIconThemeData(backButtonIconBuilder: _webBackIcon) : null,
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.label,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: AppText.headline.copyWith(fontFamily: appFontFamily, color: c.label),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.accentSoft,
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => AppText.caption.copyWith(
          fontFamily: appFontFamily,
          color: s.contains(WidgetState.selected) ? c.accent : c.secondaryLabel,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? c.accent : c.secondaryLabel,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.tertiaryLabel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.l)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surfaceRaised,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      // An action wider than a quarter of the toast (Material's default)
      // went under its message, two lines for a few words: 「已儲存」 and
      // 通知 N 位同工 on a phone (#197). Beside it while the message keeps
      // half.
      actionOverflowThreshold: 0.5,
      backgroundColor: brightness == Brightness.dark ? c.surfaceRaised : const Color(0xFF2C2C2E),
      contentTextStyle: AppText.subheadline.copyWith(fontFamily: appFontFamily, color: Colors.white),
      actionTextColor: AppColors.dark.accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.m),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.inputFill,
      hintStyle: AppText.body.copyWith(fontFamily: appFontFamily, color: c.secondaryLabel),
      labelStyle: AppText.body.copyWith(fontFamily: appFontFamily, color: c.secondaryLabel),
      floatingLabelStyle: AppText.subheadline.copyWith(fontFamily: appFontFamily, color: c.secondaryLabel),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.m,
        vertical: 14,
      ),
      // A hairline outline says "type here"; the fill alone was 1.2:1 on
      // white and 1.0:1 in a dark dialog.
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.m),
        borderSide: BorderSide(color: c.inputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.m),
        borderSide: BorderSide(color: c.inputBorder),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.m),
        borderSide: BorderSide(color: c.separator),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.m),
        borderSide: BorderSide(color: c.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.m),
        borderSide: BorderSide(color: c.destructive, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.m),
        borderSide: BorderSide(color: c.destructive, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        textStyle: AppText.headline.copyWith(fontFamily: appFontFamily),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.m),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        minimumSize: const Size(48, 48),
        textStyle: AppText.body.copyWith(fontFamily: appFontFamily),
      ),
    ),
    // Like an iOS segmented control: a neutral track, the chosen part a
    // raised block. The track's own colour as the border insets the block
    // and divides the parts. The accent stays for actions and status.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.segment : c.fill,
        ),
        foregroundColor: WidgetStatePropertyAll(c.label),
        overlayColor: WidgetStatePropertyAll(c.label.withValues(alpha: 0.06)),
        side: WidgetStatePropertyAll(BorderSide(color: c.fill, width: 2)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.s + 2)),
        ),
        textStyle: WidgetStateProperty.resolveWith(
          (s) => AppText.subheadline.copyWith(
            fontFamily: appFontFamily,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      tileColor: c.surface,
      textColor: c.label,
      iconColor: c.secondaryLabel,
      titleTextStyle: AppText.body.copyWith(fontFamily: appFontFamily, color: c.label),
      subtitleTextStyle: AppText.subheadline.copyWith(fontFamily: appFontFamily, color: c.secondaryLabel),
      minTileHeight: 48,
    ),
  );
}

Widget _webBackIcon(BuildContext context) => switch (Theme.of(context).platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => const Icon(Icons.arrow_back_ios_new_rounded),
  // As Flutter's own: Android's screen reader reads the label besides the tooltip.
  _ => Icon(
    Icons.arrow_back,
    semanticLabel: defaultTargetPlatform == TargetPlatform.android
        ? MaterialLocalizations.of(context).backButtonTooltip
        : null,
  ),
};
