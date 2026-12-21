import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/core/enums/group_status.dart';
import 'package:secret_santa/core/enums/user_status.dart';
import 'package:secret_santa/core/l10n/app_localizations.dart';
import 'package:secret_santa/features/auth/domain/entities/user_entity.dart';
import 'package:secret_santa/features/groups/domain/entities/group_entity.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_bloc.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_event.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_state.dart';
import 'package:secret_santa/features/groups/presentation/pages/matches/matches_page.dart';
import 'package:secret_santa/features/groups/presentation/widgets/confirm_button.dart';
import 'package:secret_santa/features/groups/presentation/widgets/match_tile.dart';
import 'package:secret_santa/features/groups/presentation/widgets/outline_button.dart';

const _users = [
  UserEntity(uid: 'a', email: 'kris@x.pl', nickname: 'Kris Kringle'),
  UserEntity(uid: 'b', email: 'anna@x.pl', nickname: 'Anna Nowak'),
  UserEntity(uid: 'c', email: 'piotr@x.pl', nickname: 'Piotr Kowalski'),
];

class _FakeGroupBloc extends Bloc<GroupEvent, GroupState> implements GroupBloc {
  final List<GroupEvent> events = [];
  _FakeGroupBloc() : super(const GroupState()) {
    on<DrawPairsLocalEvent>((e, emit) {
      events.add(e);
      emit(
        state.copyWith(
          status: GroupStatus.drawn,
          matches: {'a': 'b', 'b': 'c', 'c': 'a'},
        ),
      );
    });
    on<ConfirmDrawEvent>((e, emit) => events.add(e));
  }
  void setState(GroupState s) => emit(s);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late _FakeGroupBloc bloc;

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1.0,
    TextDirection direction = TextDirection.ltr,
  }) async {
    bloc = _FakeGroupBloc();
    final group = GroupEntity(
      id: 'g',
      title: 'T',
      authorUID: 'a',
      participants: {for (final u in _users) u.uid: UserStatus.confirmed},
      participantsUIDs: [for (final u in _users) u.uid],
      budgetLimit: 50,
      currency: 'PLN',
      eventDate: DateTime(2026, 12, 25),
      createdAt: DateTime(2026, 12, 1),
      inviteCode: 'X',
      state: GroupStatus.draft,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder:
            (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: Directionality(textDirection: direction, child: child!),
            ),
        home: BlocProvider<GroupBloc>.value(
          value: bloc,
          child: MatchesPage(group: group, participants: _users),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('pokazuje tytuł, kolumny, pary i przyciski', (tester) async {
    await pump(tester);
    expect(find.text('Drawn Pairs'), findsOneWidget);
    expect(find.text('Givers'), findsOneWidget);
    expect(find.text('Receivers'), findsOneWidget);
    expect(find.text('Kris Kringle'), findsNWidgets(2));
    expect(find.text('Draw again'), findsOneWidget);
    expect(find.text('Confirm drawing'), findsOneWidget);
  });

  testWidgets('"Draw again" nadal uruchamia losowanie', (tester) async {
    await pump(tester);
    // pierwsze losowanie wykonuje initState
    expect(bloc.events.whereType<DrawPairsLocalEvent>().length, 1);
    await tester.tap(find.text('Draw again'));
    await tester.pump();
    expect(bloc.events.whereType<DrawPairsLocalEvent>().length, 2);
  });

  testWidgets('"Confirm drawing" wysyła zatwierdzenie', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Confirm drawing'));
    await tester.pump();
    expect(bloc.events.whereType<ConfirmDrawEvent>().length, 1);
  });

  testWidgets('wymiary przycisków zgodne z Figmą (52 i 44, dotyk 48)', (
    tester,
  ) async {
    await pump(tester);
    expect(tester.getSize(find.byType(CustomConfirmButton)).height, 52);
    // cel dotyku 48 dp, widoczny przycisk 44
    expect(tester.getSize(find.byType(CustomOutlineButton)).height, 48);
    expect(
      tester
          .getSize(
            find
                .descendant(
                  of: find.byType(CustomOutlineButton),
                  matching: find.byType(Container),
                )
                .first,
          )
          .height,
      44,
    );
  });

  for (final w in [320.0, 390.0, 800.0]) {
    testWidgets('nagłówek „Receivers" wyrównany do kolumny odbiorcy ($w px)', (
      tester,
    ) async {
      tester.view.physicalSize = Size(w, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      final header = tester.getTopLeft(find.text('Receivers')).dx;
      final avatar =
          tester
              .getTopLeft(
                find
                    .descendant(
                      of: find.byType(MatchTile).first,
                      matching: find.byType(CircleAvatar),
                    )
                    .last,
              )
              .dx;
      expect(header, closeTo(avatar, 0.5));
    });
  }

  testWidgets('duża skala tekstu nie psuje przycisków', (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(CustomConfirmButton)).height,
      greaterThanOrEqualTo(52),
    );
  });

  testWidgets('po zatwierdzeniu pojawia się nakładka ładowania', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Confirm drawing'));
    await tester.pump();
    expect(find.text('Saving matches...'), findsOneWidget);
  });

  testWidgets('stan confirmed: przycisk nie wysyła zatwierdzenia', (
    tester,
  ) async {
    await pump(tester);
    bloc.setState(
      bloc.state.copyWith(
        status: GroupStatus.drawn,
        group: GroupEntity(
          id: 'g',
          title: 'T',
          authorUID: 'a',
          participants: const {},
          participantsUIDs: const ['a', 'b', 'c'],
          budgetLimit: 1,
          currency: 'PLN',
          eventDate: DateTime(2026),
          createdAt: DateTime(2026),
          inviteCode: 'X',
          state: GroupStatus.drawn,
          matches: const {'a': 'b'},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Confirmed ✓'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    final handle = tester.ensureSemantics();
    await tester.pump();
    expect(
      tester.getSemantics(find.byType(CustomConfirmButton)),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        label: 'Confirmed',
      ),
    );
    handle.dispose();
    await tester.tap(find.byType(CustomConfirmButton));
    await tester.pump();
    expect(bloc.events.whereType<ConfirmDrawEvent>(), isEmpty);
  });

  testWidgets('„Givers" 13 px przed awatarem, e-mail jako login@…', (
    tester,
  ) async {
    await pump(tester);
    final givers = tester.getTopLeft(find.text('Givers')).dx;
    final avatar =
        tester
            .getTopLeft(
              find
                  .descendant(
                    of: find.byType(MatchTile).first,
                    matching: find.byType(CircleAvatar),
                  )
                  .first,
            )
            .dx;
    expect(givers, closeTo(avatar - 13, 0.5));
    expect(find.text('kris@…'), findsWidgets);
  });

  testWidgets('RTL: „Givers" 13 px za awatarem po prawej', (tester) async {
    await pump(tester, direction: TextDirection.rtl);
    final givers = tester.getTopRight(find.text('Givers')).dx;
    final avatar =
        tester
            .getTopRight(
              find
                  .descendant(
                    of: find.byType(MatchTile).first,
                    matching: find.byType(CircleAvatar),
                  )
                  .first,
            )
            .dx;
    expect(givers, closeTo(avatar + 13, 0.5));
  });

  testWidgets('przycisk główny ma semantykę przycisku', (tester) async {
    await pump(tester);
    final handle = tester.ensureSemantics();
    await tester.pump();
    expect(
      tester.getSemantics(find.byType(CustomConfirmButton)),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        label: 'Confirm drawing',
      ),
    );
    handle.dispose();
  });

  testWidgets('podwójne zatwierdzenie daje jedno zdarzenie', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Confirm drawing'));
    await tester.pump();
    await tester.tap(find.byType(CustomConfirmButton), warnIfMissed: false);
    await tester.pump();
    expect(bloc.events.whereType<ConfirmDrawEvent>().length, 1);
  });

  testWidgets('e-mail ma pełną etykietę semantyczną', (tester) async {
    await pump(tester);
    final handle = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('kris@x\\.pl')), findsWidgets);
    handle.dispose();
  });
}
