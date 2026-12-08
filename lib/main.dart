import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_language.dart';
import 'core/database_helper.dart';
import 'pages/home_page.dart';

/// ألوان التطبيق معرّفة مركزياً. أي لون يُستخدم في الواجهة يجب أن يأتي من هنا
/// أو من [ColorScheme] المشتق من هذه القيم، لضمان تناسق الألوان وتباين النصوص.
class AppColors {
  AppColors._();

  /// اللون الأساسي للهوية البصرية.
  static const Color brand = Color(0xFF176B5B);

  // الوضع الفاتح
  static const Color lightBackground = Color(0xFFEFE7DE);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightOnSurface = Color(0xFF191C1B);
  static const Color lightOnSurfaceVariant = Color(0xFF4C5550);
  static const Color lightOutline = Color(0xFFCFC8BF);

  // الوضع الداكن
  static const Color darkBackground = Color(0xFF101613);
  static const Color darkSurface = Color(0xFF1A211E);
  static const Color darkOnSurface = Color(0xFFE4E8E5);
  static const Color darkOnSurfaceVariant = Color(0xFFB6C0BA);
  static const Color darkOutline = Color(0xFF3A453F);
  static const Color darkBar = Color(0xFF16211D);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.database;
  final preferences = await SharedPreferences.getInstance();
  runApp(AjhezatiApp(preferences: preferences));
}

class AjhezatiApp extends StatefulWidget {
  const AjhezatiApp({
    super.key,
    required this.preferences,
  });

  final SharedPreferences preferences;

  @override
  State<AjhezatiApp> createState() => _AjhezatiAppState();
}

class _AjhezatiAppState extends State<AjhezatiApp> {
  static const String _languageKey = 'settings.language';
  static const String _themeKey = 'settings.themeMode';

  late Locale _locale;
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();

    final languageCode = widget.preferences.getString(_languageKey) ?? 'ar';
    AppLanguage.code = languageCode;
    _locale = Locale(languageCode);
    _themeMode = _themeFromName(
      widget.preferences.getString(_themeKey),
    );
  }

  static ThemeMode _themeFromName(String? name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String _themeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  Future<void> _changeLanguage(String languageCode) async {
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _locale = Locale(languageCode);
      AppLanguage.code = languageCode;
    });

    await widget.preferences.setString(_languageKey, languageCode);
  }

  Future<void> _changeThemeMode(ThemeMode mode) async {
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() => _themeMode = mode);

    await widget.preferences.setString(_themeKey, _themeName(mode));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      key: ValueKey(_locale),
      title: 'أجهزتي',
      debugShowCheckedModeBanner: false,
      locale: _locale,
      themeMode: _themeMode,
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: HomePage(
        locale: _locale,
        onLanguageChanged: _changeLanguage,
        themeMode: _themeMode,
        onThemeModeChanged: _changeThemeMode,
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: brightness,
    ).copyWith(
      // ضبط صريح لألوان النصوص لضمان تباين واضح فوق الخلفيات الفاتحة.
      surface: isLight ? AppColors.lightSurface : AppColors.darkSurface,
      onSurface: isLight ? AppColors.lightOnSurface : AppColors.darkOnSurface,
      onSurfaceVariant: isLight
          ? AppColors.lightOnSurfaceVariant
          : AppColors.darkOnSurfaceVariant,
      outlineVariant: isLight ? AppColors.lightOutline : AppColors.darkOutline,
    );

    // خلفية دافئة مريحة للعين (شبيهة بخلفية واتساب) في الوضع الفاتح
    final surface =
        isLight ? AppColors.lightBackground : AppColors.darkBackground;
    final cardColor = scheme.surface;
    final barColor = isLight ? AppColors.brand : AppColors.darkBar;
    final onBar = isLight ? Colors.white : scheme.onSurface;

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    return base.copyWith(
      scaffoldBackgroundColor: surface,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 60,
        backgroundColor: barColor,
        foregroundColor: onBar,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: onBar),
        actionsIconTheme: IconThemeData(color: onBar),
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontSize: 23,
          fontWeight: FontWeight.w600,
          color: onBar,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: isLight ? 0.5 : 0.3,
            ),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: barColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: isLight ? Colors.white : scheme.primary,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          if (isLight) {
            return IconThemeData(
              size: 24,
              color: selected
                  ? AppColors.brand
                  : Colors.white.withValues(alpha: 0.88),
            );
          }
          return IconThemeData(
            size: 24,
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          if (isLight) {
            // الشريط أخضر داكن: النص الفاتح يمنع اندماج العنصر النشط مع الخلفية.
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.78),
            );
          }
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.5),
        thickness: 0.8,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
