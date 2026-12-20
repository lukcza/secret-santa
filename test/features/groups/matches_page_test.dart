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

const _users = [
  UserEntity(uid: 'a', email: 'kris@x.pl', nickname: 'Kris Kringle'),
  UserEntity(uid: 'b', email: 'anna@x.pl', nickname: 'Anna Nowak'),
  UserEntity(uid: 'c', email: 'piotr@x.pl', nickname: 'Piotr Kowalski'),
];

class _FakeGroupBloc extends Bloc<GroupEvent, GroupState>
    implements GroupBloc {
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
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late _FakeGroupBloc bloc;

  Future<void> pump(WidgetTester tester) async {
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
    final before = bloc.events.whereType<DrawPairsLocalEvent>().length;
    await tester.tap(find.text('Draw again'));
    await tester.pump();
    expect(bloc.events.whereType<DrawPairsLocalEvent>().length, before + 1);
  });

  testWidgets('"Confirm drawing" wysyła zatwierdzenie', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Confirm drawing'));
    await tester.pump();
    expect(bloc.events.whereType<ConfirmDrawEvent>().length, 1);
  });
}
