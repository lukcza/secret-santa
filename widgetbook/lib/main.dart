import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:secret_santa/core/theme/app_theme.dart';
import 'package:secret_santa/core/l10n/app_localizations.dart';

import 'usecases/auth/auth_directory.dart';
import 'usecases/home/home_directory.dart';
import 'usecases/groups/groups_directory.dart';
import 'usecases/theme/theme_directory.dart';

void main() {
  runApp(const WidgetbookApp());
}

class WidgetbookApp extends StatelessWidget {
  const WidgetbookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Widgetbook.material(
      appBuilder:
          (context, child) => MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: child,
          ),
      addons: [
        MaterialThemeAddon(
          themes: [
            WidgetbookTheme(name: 'Dark', data: AppTheme.darkThemeMode),
            WidgetbookTheme(name: 'Light', data: AppTheme.lightThemeMode),
          ],
          initialTheme: WidgetbookTheme(name: 'Dark', data: AppTheme.darkThemeMode),
        ),
        ViewportAddon([
          IosViewports.iPhone13,
          IosViewports.iPadPro11Inches,
          AndroidViewports.samsungGalaxyS20,
        ]),
        TextScaleAddon(min: 1.0, max: 2.0),
        LocalizationAddon(
          locales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          initialLocale: const Locale('en'),
        ),
      ],
      directories: [
        authDirectory,
        homeDirectory,
        groupsDirectory,
        themeDirectory,
      ],
    );
  }
}
