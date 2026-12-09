import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;

import 'package:employeeos/core/index.dart';

/// Status bar + navigation bar icon colors for [brightness].
SystemUiOverlayStyle systemOverlayStyleFor(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness:
        isDark ? Brightness.light : Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  );
}

/// The look of every anchored popup in the app.
ResponsivePopupStyle popupStyleFor(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return ResponsivePopupStyle(
    gradient: LinearGradient(
      colors: isDark
          ? const [
              Color.fromARGB(255, 84, 47, 45),
              Color.fromARGB(255, 27, 30, 39),
              Color.fromARGB(255, 27, 30, 39),
              Color.fromARGB(255, 33, 70, 80),
            ]
          : const [
              Color.fromARGB(255, 254, 237, 221),
              Color.fromARGB(255, 251, 251, 251),
              Color.fromARGB(255, 251, 251, 251),
              Color.fromARGB(255, 225, 255, 255),
            ],
      stops: isDark ? const [0.0, .17, .834, 1] : const [0.05, 0.3, .7, 0.99],
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
    ),
    borderRadius: AppRadius.card,
    padding: const EdgeInsets.symmetric(
      vertical: AppSpacing.component,
      horizontal: AppSpacing.tight,
    ),
    anchorGap: AppSpacing.inline,
    screenMargin: AppSpacing.inline,
  );
}

class AppTheme {
  static ThemeData lightTheme = buildTheme(brightness: Brightness.light);

  // Theme Data for Dark Mode
  static ThemeData darkTheme = buildTheme(brightness: Brightness.dark);
}

ThemeData buildTheme({
  Presets preset = Presets.green,
  Brightness brightness = Brightness.light,
  Fonts font = Fonts.publicSans,
}) {
  final colorscheme = AppPallete.primaryPresets.entries
      .firstWhere((entry) => entry.key == preset)
      .value;
  final secondaryScheme = AppPallete.secondaryPresets.entries
      .firstWhere((entry) => entry.key == preset)
      .value;

  final baseTextTheme = TextTheme(
    displayLarge: AppTypography.displayLarge.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    displayMedium: AppTypography.displayMedium.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    displaySmall: AppTypography.displaySmall.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    titleLarge: AppTypography.titleLarge.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    titleMedium: AppTypography.titleMedium.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    bodyLarge: AppTypography.bodyLarge.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    bodyMedium: AppTypography.bodyMedium.copyWith(
      color: brightness == Brightness.dark
          ? AppPallete.grey500
          : AppPallete.grey600,
    ),
    bodySmall: AppTypography.bodySmall.copyWith(
      color: brightness == Brightness.dark
          ? AppPallete.grey600
          : AppPallete.grey500,
    ),
    labelLarge: AppTypography.buttonLarge.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    labelMedium: AppTypography.buttonMedium.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
    labelSmall: AppTypography.buttonSmall.copyWith(
      color:
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
    ),
  );
  final googleTextTheme = GoogleFonts.getTextTheme(
    AppTypography.fontFamily(font),
    baseTextTheme,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    extensions: [popupStyleFor(brightness)],
    primaryColor: colorscheme["Main"],
    primaryColorDark: colorscheme["Darker"],
    primaryColorLight: colorscheme["Lighter"],
    scaffoldBackgroundColor:
        brightness == Brightness.dark ? AppPallete.grey900 : AppPallete.white,
    dividerColor:
        brightness == Brightness.dark ? AppPallete.grey600 : AppPallete.grey500,
    disabledColor:
        brightness == Brightness.dark ? AppPallete.grey500 : AppPallete.grey600,
    cardColor:
        brightness == Brightness.dark ? AppPallete.grey800 : AppPallete.white,
    shadowColor: brightness == Brightness.dark
        ? AppPallete.grey900
        // ignore: deprecated_member_use
        : AppPallete.black.withOpacity(.08),
    indicatorColor: brightness == Brightness.dark
        ? AppPallete.infoDark
        : AppPallete.infoMain,
    hoverColor: brightness == Brightness.dark
        ? const Color.fromARGB(255, 33, 41, 49)
        : AppPallete.grey300,
    //-------------------------------------------------------------------------------------

    //Text Theme
    fontFamily: AppTypography.primaryFont,
    textTheme: googleTextTheme,
    //-------------------------------------------------------------------------------------

    //AppBar Theme
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      iconTheme: IconThemeData(
        color: brightness == Brightness.dark
            ? AppPallete.white
            : AppPallete.grey800,
      ),
      systemOverlayStyle: systemOverlayStyleFor(brightness),
    ),
    //-------------------------------------------------------------------------------------

    //Color Scheme
    colorScheme: brightness == Brightness.dark
        ? ColorScheme.dark(
            primary: colorscheme["Main"],
            primaryFixedDim: colorscheme["Light"],
            primaryContainer: colorscheme["Lighter"],
            primaryFixed: colorscheme["Lighter"],
            secondary: secondaryScheme["Dark"],
            secondaryFixedDim: secondaryScheme["Darker"],
            secondaryContainer: secondaryScheme["Lighter"],
            error: AppPallete.errorMain,
            errorContainer: AppPallete.errorMain,
            surface: AppPallete.grey800,
            tertiary: AppPallete.white,
            surfaceContainer: AppPallete.containerColor,
            surfaceDim: AppPallete.grey700,
            surfaceContainerHigh: AppPallete.grey900,
          )
        : ColorScheme.light(
            primary: colorscheme["Main"],
            primaryFixedDim: colorscheme["Dark"],
            primaryContainer: colorscheme["Lighter"],
            primaryFixed: colorscheme["Dark"],
            secondary: secondaryScheme["Main"],
            secondaryFixedDim: secondaryScheme["Light"],
            secondaryContainer: secondaryScheme["Dark"],
            error: AppPallete.errorMain,
            errorContainer: AppPallete.errorLight,
            surface: AppPallete.grey200,
            tertiary: AppPallete.grey900,
            surfaceContainer: AppPallete.grey300,
            surfaceDim: AppPallete.grey300,
            surfaceContainerHigh: AppPallete.grey300,
          ),

    //-------------------------------------------------------------------------------------

    //TextField Theme
    inputDecorationTheme: InputDecorationTheme(
      enabledBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: AppPallete.grey500),
        borderRadius: BorderRadius.circular(7),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(7)),
    ),

    //-------------------------------------------------------------------------------------

    //Text Button Theme
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            side: BorderSide(
              color: brightness == Brightness.dark
                  ? AppPallete.grey600
                  : AppPallete.grey300,
              width: 1.3,
            ),
          ),
        ),
      ),
    ),
    //-------------------------------------------------------------------------------------

    //Check Box Theme
    checkboxTheme: CheckboxThemeData(
      side: const BorderSide(color: AppPallete.grey500, width: 1.5),
      checkColor: const WidgetStatePropertyAll(AppPallete.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    //-------------------------------------------------------------------------------------

    //Icon Button Theme
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(24, 24)),
        maximumSize: WidgetStatePropertyAll(Size(35, 35)),
        padding: WidgetStatePropertyAll(EdgeInsets.all(5)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    //-------------------------------------------------------------------------------------

    //TimePicker Theme
    timePickerTheme: TimePickerThemeData(
      confirmButtonStyle: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        backgroundColor: WidgetStatePropertyAll(
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
        ),
        foregroundColor: WidgetStatePropertyAll(
          brightness == Brightness.dark ? AppPallete.grey800 : AppPallete.white,
        ),
      ),
      cancelButtonStyle: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        foregroundColor: const WidgetStatePropertyAll(AppPallete.grey500),
      ),
      dayPeriodTextColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? brightness == Brightness.dark
                ? AppPallete.grey800
                : AppPallete.white
            : brightness == Brightness.dark
                ? AppPallete.white
                : AppPallete.grey800,
      ),
      dayPeriodColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? brightness == Brightness.dark
                ? AppPallete.white
                : AppPallete.grey800
            : brightness == Brightness.dark
                ? AppPallete.grey800
                : AppPallete.white,
      ),
    ),
    //-------------------------------------------------------------------------------------

    //DatePicker Theme
    datePickerTheme: DatePickerThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      dividerColor: AppPallete.grey500,
      dayStyle: AppTypography.bodyMedium,
      headerHeadlineStyle: AppTypography.displayMedium,
      yearStyle: AppTypography.bodyMedium,
      weekdayStyle: AppTypography.bodyMedium,
      confirmButtonStyle: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        backgroundColor: WidgetStatePropertyAll(
          brightness == Brightness.dark ? AppPallete.white : AppPallete.grey800,
        ),
        foregroundColor: WidgetStatePropertyAll(
          brightness == Brightness.dark ? AppPallete.grey800 : AppPallete.white,
        ),
      ),
      cancelButtonStyle: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        foregroundColor: const WidgetStatePropertyAll(AppPallete.grey500),
      ),
      rangeSelectionBackgroundColor: (colorscheme["Main"] as Color).withOpacity(
        .15,
      ),
      rangePickerShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    //-------------------------------------------------------------------------------------

    //Switch Theme
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(
        brightness == Brightness.dark ? AppPallete.black : AppPallete.white,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStatePropertyAll(
        brightness == Brightness.dark ? AppPallete.white : AppPallete.grey400,
      ),
    ),
    //-------------------------------------------------------------------------------------

    //Tab Bar Theme
    tabBarTheme: TabBarThemeData(
      labelStyle: AppTypography.buttonLarge.copyWith(
        color: brightness == Brightness.dark
            ? AppPallete.white
            : AppPallete.grey800,
      ),
      unselectedLabelColor: brightness == Brightness.dark
          ? AppPallete.grey500
          : AppPallete.grey600,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Colors.transparent,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(
          width: 2,
          color: brightness == Brightness.dark
              ? AppPallete.white
              : AppPallete.grey800,
        ),
        insets: const EdgeInsets.symmetric(horizontal: 4),
      ),
    ),
  );
}
