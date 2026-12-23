import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/l10n/app_localizations.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_current_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/login_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/register_user.dart';
import 'package:secret_santa/features/auth/domain/usecases/sign_out_user.dart';
import 'package:secret_santa/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:secret_santa/features/auth/presentation/pages/login_page.dart';

class _FakeLogin implements LoginUser {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeRegister implements RegisterUser {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeSignOut implements SignOutUser {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _FakeGetCurrent implements GetCurrentUser {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  testWidgets('LoginPage: zielony przycisk i dopisek pod tytułem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final bloc = AuthBloc(
      loginUser: _FakeLogin(),
      registerUser: _FakeRegister(),
      signOutUser: _FakeSignOut(),
      getCurrentUser: _FakeGetCurrent(),
    );
    addTearDown(bloc.close);

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: bloc,
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: LoginPage(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Wesołych Świąt!'), findsOneWidget);

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.style?.backgroundColor?.resolve({}), Colors.green);

    final title = tester.getTopLeft(find.text('Ho ho ho! Who are you?')).dy;
    final greeting = tester.getTopLeft(find.text('Wesołych Świąt!')).dy;
    expect(greeting, greaterThan(title));
  });
}
