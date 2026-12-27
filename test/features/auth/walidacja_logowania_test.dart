import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/core/l10n/app_localizations.dart';
import 'package:secret_santa/core/theme/app_theme.dart';
import 'package:secret_santa/features/auth/domain/entities/user_entity.dart';
import 'package:secret_santa/features/auth/domain/repositories/auth_repository.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_current_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/login_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/register_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/sign_out_user.dart';
import 'package:secret_santa/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:secret_santa/features/auth/presentation/pages/login_page.dart';

class _RepozytoriumTestowe extends Fake implements AuthRepository {
  final logowania = <({String email, String haslo})>[];

  @override
  Future<Either<Failure, UserEntity>> signIn({
    required String email,
    required String password,
  }) async {
    logowania.add((email: email, haslo: password));
    return const Left(AuthFailure());
  }
}

const _bladEmaila = 'Please enter a valid email address';
const _bladHasla = 'Password must be at least 6 characters';

Future<_RepozytoriumTestowe> _otworzLogowanie(WidgetTester tester) async {
  final repozytorium = _RepozytoriumTestowe();
  final bloc = AuthBloc(
    loginUser: LoginUser(repozytorium),
    registerUser: RegisterUser(repozytorium),
    signOutUser: SignOutUser(repozytorium),
    getCurrentUser: GetCurrentUser(repozytorium),
  );
  addTearDown(bloc.close);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightThemeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: BlocProvider.value(value: bloc, child: const LoginPage()),
    ),
  );
  return repozytorium;
}

final _przyciskLogowania = find.widgetWithText(ElevatedButton, 'login');

bool _przyciskAktywny(WidgetTester tester) =>
    tester.widget<ElevatedButton>(_przyciskLogowania).enabled;

void main() {
  testWidgets('błędne pola pokazują komunikaty i blokują logowanie', (
    tester,
  ) async {
    await _otworzLogowanie(tester);
    final pola = find.byType(TextFormField);

    expect(_przyciskAktywny(tester), isFalse);
    expect(find.text(_bladEmaila), findsNothing);
    expect(find.text(_bladHasla), findsNothing);

    await tester.enterText(pola.at(0), 'santa@northpole');
    await tester.pumpAndSettle();
    expect(find.text(_bladEmaila), findsOneWidget);
    expect(find.text('Password is required'), findsNothing);

    await tester.enterText(pola.at(1), 'noel');
    await tester.pumpAndSettle();
    expect(find.text(_bladHasla), findsOneWidget);
    expect(_przyciskAktywny(tester), isFalse);
  });

  testWidgets('poprawienie obu pól usuwa błędy i odblokowuje logowanie', (
    tester,
  ) async {
    await _otworzLogowanie(tester);
    final pola = find.byType(TextFormField);

    await tester.enterText(pola.at(0), 'santa@northpole');
    await tester.pumpAndSettle();
    await tester.enterText(pola.at(1), 'noel');
    await tester.pumpAndSettle();

    await tester.enterText(pola.at(0), 'santa@example.com');
    await tester.pumpAndSettle();
    expect(find.text(_bladEmaila), findsNothing);
    expect(find.text(_bladHasla), findsOneWidget);
    expect(_przyciskAktywny(tester), isFalse);

    await tester.enterText(pola.at(1), '  noel  ');
    await tester.pumpAndSettle();
    expect(_przyciskAktywny(tester), isFalse);

    await tester.enterText(pola.at(1), 'noel123');
    await tester.pumpAndSettle();
    expect(find.text(_bladHasla), findsNothing);
    expect(_przyciskAktywny(tester), isTrue);

    await tester.enterText(pola.at(0), '');
    await tester.pumpAndSettle();
    expect(find.text('Email is required'), findsOneWidget);
    expect(_przyciskAktywny(tester), isFalse);
  });

  testWidgets('kliknięcie loguje raz tylko z poprawnymi danymi', (
    tester,
  ) async {
    final repozytorium = await _otworzLogowanie(tester);
    final pola = find.byType(TextFormField);
    await tester.enterText(pola.at(1), 'noel123');

    for (final email in ['santa@example.com@x', 'santa claus@example.com']) {
      await tester.enterText(pola.at(0), email);
      await tester.pumpAndSettle();
      expect(find.text(_bladEmaila), findsOneWidget);
      expect(_przyciskAktywny(tester), isFalse);

      await tester.ensureVisible(_przyciskLogowania);
      await tester.tap(_przyciskLogowania);
      await tester.pumpAndSettle();
      expect(repozytorium.logowania, isEmpty);
    }

    await tester.enterText(pola.at(0), 'santa@example.com');
    await tester.pumpAndSettle();
    expect(_przyciskAktywny(tester), isTrue);

    await tester.ensureVisible(_przyciskLogowania);
    await tester.tap(_przyciskLogowania);
    await tester.pumpAndSettle();
    expect(repozytorium.logowania, [
      (email: 'santa@example.com', haslo: 'noel123'),
    ]);
  });
}
