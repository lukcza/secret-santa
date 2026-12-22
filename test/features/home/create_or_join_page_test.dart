import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:secret_santa/features/home/presentation/pages/create_or_join_page.dart';

Widget _app(ThemeData theme) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder:
            (_, __) => Scaffold(
              body: Builder(
                builder:
                    (c) => TextButton(
                      onPressed: () => c.push('/decision'),
                      child: const Text('HOME'),
                    ),
              ),
            ),
      ),
      GoRoute(path: '/decision', builder: (_, __) => const CreateOrJoinPage()),
    ],
  );
  return MaterialApp.router(routerConfig: router, theme: theme);
}

void main() {
  for (final theme in [ThemeData.light(), ThemeData.dark()]) {
    final name = theme.brightness.name;

    testWidgets(
      'X po prawej, brak przycisku po lewej, kolor z motywu ($name)',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_app(theme));
        await tester.tap(find.text('HOME'));
        await tester.pumpAndSettle();

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.leading, isNull);
        expect(appBar.automaticallyImplyLeading, isFalse);

        final close = find.widgetWithIcon(IconButton, Icons.close);
        expect(close, findsOneWidget);
        expect(tester.getCenter(close).dx, greaterThan(400));
        // po lewej stronie paska nie ma żadnego przycisku
        final left = find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(IconButton),
        );
        expect(left, findsOneWidget);

        final button = tester.widget<IconButton>(close);
        final shape = button.style?.shape?.resolve({}) as CircleBorder?;
        expect(shape, isNotNull);
        expect(shape!.side.color, theme.colorScheme.outline);

        final icon = tester.widget<Icon>(find.byIcon(Icons.close));
        expect(icon.color, theme.colorScheme.onSurface);
      },
    );

    testWidgets('dotknięcie X wraca na ekran główny ($name)', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(theme));
      await tester.tap(find.text('HOME'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(CreateOrJoinPage), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
    });
  }
}
