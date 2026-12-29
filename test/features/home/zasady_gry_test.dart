import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/l10n/app_localizations.dart';
import 'package:secret_santa/core/theme/app_theme.dart';
import 'package:secret_santa/features/auth/domain/entities/user_entity.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_current_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/login_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/register_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/sign_out_user.dart';
import 'package:secret_santa/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:secret_santa/features/auth/presentation/bloc/auth_state.dart';
import 'package:secret_santa/features/groups/domain/entities/group_entity.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_user_groups_stream.dart';
import 'package:secret_santa/features/home/presentation/bloc/home_bloc.dart';
import 'package:secret_santa/features/home/presentation/pages/home_page.dart';
import 'package:secret_santa/features/home/presentation/widgets/add_group_placeholder.dart';
import 'package:secret_santa/features/home/presentation/widgets/bottom_nav_bar.dart';
import 'package:secret_santa/features/home/presentation/widgets/game_rules_sheet.dart';

class _FakeLoginUser implements LoginUser {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRegisterUser implements RegisterUser {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSignOutUser implements SignOutUser {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGetCurrentUser implements GetCurrentUser {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGetUserGroupsStream implements GetUserGroupsStream {
  @override
  Stream<List<GroupEntity>> call() => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// AuthBloc z zalogowanym użytkownikiem, bez Firebase.
class _ZalogowanyAuthBloc extends AuthBloc {
  _ZalogowanyAuthBloc()
    : super(
        loginUser: _FakeLoginUser(),
        registerUser: _FakeRegisterUser(),
        signOutUser: _FakeSignOutUser(),
        getCurrentUser: _FakeGetCurrentUser(),
      ) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(
      const AuthState(
        status: AuthStatus.authenticated,
        user: UserEntity(
          uid: 'u1',
          email: 'santa@example.com',
          nickname: 'Santa Klaus',
        ),
      ),
    );
  }
}

// Testowy font Ahem jest szeroki, więc przycisk „Create / Join Group” na
// 390 dp się nie mieści; dlatego szersza powierzchnia.
const double _szerokosc = 600;
const double _wysokosc = 1000;

Widget _app() {
  return MultiBlocProvider(
    providers: [
      BlocProvider<AuthBloc>(create: (_) => _ZalogowanyAuthBloc()),
      BlocProvider<HomeBloc>(
        create:
            (_) => HomeBloc(getUserGroupsStream: _FakeGetUserGroupsStream()),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.darkThemeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomePage(),
    ),
  );
}

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(_szerokosc, _wysokosc);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'przycisk „Zasady gry” jest na dole ekranu głównego, nad paskiem nawigacji',
    (tester) async {
      await _pumpHome(tester);

      final button = find.byKey(const Key('gameRulesButton'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.text('Zasady gry')),
        findsOneWidget,
      );

      final buttonRect = tester.getRect(button);
      final navRect = tester.getRect(find.byType(BottomNavBar));
      // Przycisk jest tuż nad paskiem nawigacji, na całą szerokość z marginesem 16.
      expect(buttonRect.bottom, lessThanOrEqualTo(navRect.top));
      expect(navRect.top - buttonRect.bottom, 12);
      expect(buttonRect.left, 16);
      expect(buttonRect.right, _szerokosc - 16);
      expect(buttonRect.bottom, greaterThan(_wysokosc / 2));
    },
  );

  testWidgets('„Zasady gry” otwiera modal z 3 krokami, a „Rozumiem” go zamyka', (
    tester,
  ) async {
    await _pumpHome(tester);

    await tester.tap(find.byKey(const Key('gameRulesButton')));
    await tester.pumpAndSettle();

    expect(find.byType(GameRulesSheet), findsOneWidget);
    final sheet = find.byType(GameRulesSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('Zasady gry')),
      findsOneWidget,
    );
    for (final step in ['1', '2', '3']) {
      expect(
        find.descendant(of: sheet, matching: find.text(step)),
        findsOneWidget,
      );
    }
    expect(find.text('Dodaj uczestników losowania.'), findsOneWidget);
    expect(
      find.text(
        'Uruchom losowanie — każdy dostaje jedną osobę, bez losowania samego siebie.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Sprawdź wynik prywatnie i zachowaj go w tajemnicy.'),
      findsOneWidget,
    );
    expect(find.text('Rozumiem'), findsOneWidget);

    await tester.tap(find.byKey(const Key('gameRulesConfirmButton')));
    await tester.pumpAndSettle();

    expect(find.byType(GameRulesSheet), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byKey(const Key('gameRulesButton')), findsOneWidget);
  });

  testWidgets('modal ma styl z Figmy (tło, zaokrąglenie, tytuł)', (
    tester,
  ) async {
    await _pumpHome(tester);
    await tester.tap(find.byKey(const Key('gameRulesButton')));
    await tester.pumpAndSettle();

    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(GameRulesSheet),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = container.decoration as BoxDecoration;
    expect(decoration.color, const Color(0xFF112217));
    expect(
      decoration.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(28)),
    );

    final title = tester.widget<Text>(
      find.descendant(
        of: find.byType(GameRulesSheet),
        matching: find.text('Zasady gry'),
      ),
    );
    expect(title.style?.fontSize, 24);
    expect(title.style?.fontWeight, FontWeight.bold);

    // Przycisk „Rozumiem” ma font aplikacji (PlusJakartaSans), 16 bold.
    final confirmStyle =
        DefaultTextStyle.of(tester.element(find.text('Rozumiem'))).style;
    expect(confirmStyle.fontFamily, 'PlusJakartaSans');
    expect(confirmStyle.fontSize, 16);
    expect(confirmStyle.fontWeight, FontWeight.bold);
  });

  group('duża czcionka systemowa', () {
    Widget sheetApp() {
      return MaterialApp(
        theme: AppTheme.darkThemeMode,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder:
                (c) => TextButton(
                  onPressed: () => showGameRulesSheet(c),
                  child: const Text('OTWÓRZ'),
                ),
          ),
        ),
      );
    }

    for (final (nazwa, rozmiar, skala) in [
      ('mały telefon, skala 3', const Size(375, 667), 3.0),
      ('poziomo, skala 2', const Size(844, 390), 2.0),
    ]) {
      testWidgets('modal przewija się do „Rozumiem” i się zamyka ($nazwa)', (
        tester,
      ) async {
        tester.view.physicalSize = rozmiar;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = skala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(sheetApp());
        await tester.tap(find.text('OTWÓRZ'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final confirm = find.byKey(const Key('gameRulesConfirmButton'));
        await tester.scrollUntilVisible(
          confirm,
          100,
          scrollable: find.descendant(
            of: find.byType(GameRulesSheet),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(confirm);
        await tester.pumpAndSettle();

        expect(find.byType(GameRulesSheet), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('koniec listy da się przewinąć nad przycisk „Zasady gry”', (
    tester,
  ) async {
    // Szeroko, bo font Ahem przy skali 3 nie mieści „Create / Join Group”.
    tester.view.physicalSize = const Size(1300, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    final placeholder = tester.getRect(find.byType(AddGroupPlaceholder));
    final rulesButton = tester.getRect(
      find.byKey(const Key('gameRulesButton')),
    );
    expect(placeholder.bottom, lessThanOrEqualTo(rulesButton.top));
  });

  Widget sheetOnlyApp() {
    return MaterialApp(
      theme: AppTheme.darkThemeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder:
              (c) => TextButton(
                onPressed: () => showGameRulesSheet(c),
                child: const Text('OTWÓRZ'),
              ),
        ),
      ),
    );
  }

  testWidgets('numer kroku mieści się w kółku przy skali tekstu 3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(sheetOnlyApp());
    await tester.tap(find.text('OTWÓRZ'));
    await tester.pumpAndSettle();

    for (final n in [1, 2, 3]) {
      final digit = find.byKey(Key('gameRulesStepNumber$n'));
      final circle = find.ancestor(
        of: digit,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      final circleRect = tester.getRect(circle);
      expect(circleRect.size, const Size(32, 32));
      // Wyrenderowany (przeskalowany) prostokąt cyfry jest w środku kółka.
      // Naturalny rozmiar tekstu po skalowaniu przez przodków musi się
      // mieścić w kółku (sam rozmiar boxa bywa przycięty do 32×32).
      final paragraph = tester.renderObject<RenderParagraph>(digit);
      final natural = paragraph.textSize;
      final topLeft = paragraph.localToGlobal(Offset.zero);
      final bottomRight = paragraph.localToGlobal(
        Offset(natural.width, natural.height),
      );
      expect(circleRect.inflate(0.01).contains(topLeft), isTrue);
      expect(circleRect.inflate(0.01).contains(bottomRight), isTrue);
    }
    expect(tester.takeException(), isNull);
  });

  for (final strefa in [34.0, 48.0]) {
    testWidgets('dolny odstęp modalu równa się strefie paska Home ($strefa)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(600, 1000);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = FakeViewPadding(bottom: strefa);
      tester.view.padding = FakeViewPadding(bottom: strefa);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(sheetOnlyApp());
      await tester.tap(find.text('OTWÓRZ'));
      await tester.pumpAndSettle();

      final sheetRect = tester.getRect(find.byType(GameRulesSheet));
      final confirmRect = tester.getRect(
        find.byKey(const Key('gameRulesConfirmButton')),
      );
      expect(sheetRect.bottom, 1000);
      expect(sheetRect.bottom - confirmRect.bottom, closeTo(strefa, 2));
    });
  }

  testWidgets('bez paska Home dolny odstęp modalu to 32 z Figmy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(sheetOnlyApp());
    await tester.tap(find.text('OTWÓRZ'));
    await tester.pumpAndSettle();

    final sheetRect = tester.getRect(find.byType(GameRulesSheet));
    final confirmRect = tester.getRect(
      find.byKey(const Key('gameRulesConfirmButton')),
    );
    expect(sheetRect.bottom - confirmRect.bottom, closeTo(32, 2));
  });
}
