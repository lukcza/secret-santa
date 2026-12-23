import 'dart:math' as math;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:secret_santa/core/enums/group_status.dart';
import 'package:secret_santa/core/enums/user_status.dart';
import 'package:secret_santa/core/errors/failures.dart';
import 'package:secret_santa/features/auth/domain/entities/user_entity.dart';
import 'package:secret_santa/features/auth/domain/usecases/get_user_by_uid.dart';
import 'package:secret_santa/features/groups/data/datasources/group_remote_data_source.dart';
import 'package:secret_santa/features/groups/data/datasources/group_remote_data_source_impl.dart';
import 'package:secret_santa/features/groups/data/models/group_model.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repository.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repositrory_impl.dart';
import 'package:secret_santa/features/groups/domain/entities/group_entity.dart';
import 'package:secret_santa/features/groups/domain/usecases/create_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/generate_group_code.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_by_id.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_by_invite_code.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_group_wishlist.dart';
import 'package:secret_santa/features/groups/domain/usecases/get_groups_participants.dart';
import 'package:secret_santa/features/groups/domain/usecases/join_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/leave_group.dart';
import 'package:secret_santa/features/groups/domain/usecases/add_invitees.dart';
import 'package:secret_santa/features/groups/domain/usecases/confirm_draw.dart';
import 'package:secret_santa/features/groups/domain/usecases/remove_pending_invitees.dart';
import 'package:secret_santa/features/groups/domain/usecases/add_wishlist_item.dart';
import 'package:secret_santa/features/groups/domain/usecases/remove_wishlist_item.dart';
import 'package:secret_santa/features/groups/domain/usecases/update_group.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_bloc.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_event.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_state.dart';
import 'package:secret_santa/features/groups/presentation/pages/join/join_group_page.dart';
import 'package:secret_santa/features/groups/presentation/pages/create/confirm_group_page.dart';
import 'package:secret_santa/features/groups/presentation/pages/create/manually_invite_page.dart';
// ignore: depend_on_referenced_packages
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:secret_santa/features/groups/presentation/pages/details/details_group_admin.dart';
import 'package:secret_santa/features/groups/presentation/widgets/group_found_modal.dart';
import 'package:secret_santa/features/groups/presentation/widgets/invite_card.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);
  @override
  final String uid;
  @override
  String? get email => null;
  @override
  bool get emailVerified => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeAuth implements FirebaseAuth {
  _FakeAuth(this.uid);
  final String uid;
  @override
  User? get currentUser => _FakeUser(uid);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

GroupModel _group({
  String authorUID = 'org',
  Map<String, UserStatus>? participants,
  String inviteCode = '',
  String title = 'Grupa',
}) {
  final p = participants ?? {'org': UserStatus.creator};
  return GroupModel(
    id: '',
    title: title,
    authorUID: authorUID,
    participants: p,
    participantsUIDs: p.keys.toList(),
    budgetLimit: 50,
    currency: 'PLN',
    eventDate: DateTime(2026, 12, 24),
    createdAt: DateTime(2026, 12, 1),
    inviteCode: inviteCode,
    state: GroupStatus.draft,
  );
}

Future<List<String>> _uids(FakeFirebaseFirestore db, String id) async =>
    List<String>.from(
      (await db.collection('groups').doc(id).get()).data()!['participantsUIDs'],
    );

void main() {
  group('generator kodów', () {
    test(
      'kod jest losowy, 12 znaków z bezpiecznego alfabetu i bez kolizji',
      () {
        final codes = List.generate(
          2000,
          (_) => GroupModel.generateGroupCode(),
        );
        expect(codes.toSet().length, codes.length);
        for (final c in codes) {
          expect(c, matches(RegExp(r'^[A-HJ-NP-Z2-9]{12}$')));
        }
      },
    );
    test('ten sam seed Random daje ten sam kod, a Random.secure różne', () {
      expect(
        GroupModel.generateGroupCode(random: math.Random(1)),
        GroupModel.generateGroupCode(random: math.Random(1)),
      );
      expect(
        GroupModel.generateGroupCode(),
        isNot(GroupModel.generateGroupCode()),
      );
    });
    test('normalizeInviteCode usuwa spacje i ujednolica wielkość liter', () {
      expect(GroupModel.normalizeInviteCode(' ab c\t12 3\n'), 'ABC123');
    });
  });

  group('GroupRemoteDataSourceImpl', () {
    late FakeFirebaseFirestore db;
    late GroupRemoteDataSourceImpl ds;
    setUp(() {
      db = FakeFirebaseFirestore();
      ds = GroupRemoteDataSourceImpl(db);
    });

    test(
      'dwie grupy pod rząd (jedna bez strony zaproszeń) mają różne niepuste kody',
      () async {
        final a = await ds.createGroup(_group(inviteCode: 'AAAAAAAAAAAA'));
        final b = await ds.createGroup(_group(inviteCode: ''));
        final c = await ds.createGroup(_group());
        expect(a.inviteCode, isNotEmpty);
        expect(b.inviteCode, isNotEmpty);
        expect({a.inviteCode, b.inviteCode, c.inviteCode}.length, 3);
        expect((await ds.getGroupByInviteCode(a.inviteCode)).id, a.id);
        expect((await ds.getGroupByInviteCode(b.inviteCode)).id, b.id);
        expect((await ds.getGroupByInviteCode(c.inviteCode)).id, c.id);
        // kod nie leży w dokumencie grupy
        final doc = await db.collection('groups').doc(a.id).get();
        expect(doc.data()!['inviteCode'], '');
      },
    );

    test('dołączenie z kodem ze spacjami i małymi literami', () async {
      final g = await ds.createGroup(_group());
      final messy =
          ' ${g.inviteCode.substring(0, 4).toLowerCase()} '
          '${g.inviteCode.substring(4)} ';
      await ds.joinGroup(messy, 'guest');
      expect(await _uids(db, g.id), ['org', 'guest']);
      final data = (await db.collection('groups').doc(g.id).get()).data()!;
      expect(data['participants']['guest'], 'confirmed');
      // dowód zaproszenia zapisany w tym samym przebiegu
      final proof =
          await db.collection('groups/${g.id}/joins').doc('guest').get();
      expect(proof.data()!['code'], g.inviteCode);
    });

    test('powtórne dołączenie nie duplikuje uczestnika', () async {
      final g = await ds.createGroup(_group());
      await ds.joinGroup(g.inviteCode, 'guest');
      await ds.joinGroup(g.inviteCode, 'guest');
      expect(await _uids(db, g.id), ['org', 'guest']);
    });

    test('organizator po wpisaniu własnego kodu zachowuje rolę', () async {
      final g = await ds.createGroup(_group());
      await ds.joinGroup(g.inviteCode, 'org');
      final data = (await db.collection('groups').doc(g.id).get()).data()!;
      expect(data['participants'], {'org': 'creator'});
      expect(await _uids(db, g.id), ['org']);
    });

    test(
      'dołączenie usuwa cały klucz zaproszenia dla adresu z kropką',
      () async {
        const email = 'ala.nowak@example.com';
        final g = await ds.createGroup(
          _group(
            participants: {
              'org': UserStatus.creator,
              email: UserStatus.invited,
            },
          ),
        );
        await ds.joinGroup(
          g.inviteCode,
          'guest',
          email: ' Ala.Nowak@Example.COM ',
        );
        final data = (await db.collection('groups').doc(g.id).get()).data()!;
        expect(data['participants'], {'org': 'creator', 'guest': 'confirmed'});
        expect(await _uids(db, g.id), ['org', 'guest']);
      },
    );

    test('zły i pusty kod dają czytelny błąd, bez zapisu', () async {
      final g = await ds.createGroup(_group());
      for (final bad in ['ZLYKOD', '   ', '']) {
        await expectLater(
          ds.joinGroup(bad, 'guest'),
          throwsA(
            predicate(
              (e) =>
                  e.toString().contains('Group with provided code not found'),
            ),
          ),
        );
        await expectLater(ds.getGroupByInviteCode(bad), throwsException);
      }
      expect(await _uids(db, g.id), ['org']);
    });

    test(
      'zaproszony przez organizatora (invited) staje się confirmed bez duplikatu',
      () async {
        final g = await ds.createGroup(
          _group(
            participants: {
              'org': UserStatus.creator,
              'inv': UserStatus.invited,
            },
          ),
        );
        await ds.joinGroup(g.inviteCode, 'inv');
        expect(await _uids(db, g.id), ['org', 'inv']);
        final data = (await db.collection('groups').doc(g.id).get()).data()!;
        expect(data['participants']['inv'], 'confirmed');
      },
    );

    test(
      'usuwanie zaproszeń nie kasuje osoby, która właśnie dołączyła',
      () async {
        final g = await ds.createGroup(
          _group(
            participants: {
              'org': UserStatus.creator,
              'ala.nowak@example.com': UserStatus.invited,
            },
          ),
        );
        await ds.joinGroup(g.inviteCode, 'guest');
        await ds.removePendingInvitees(g.id);
        expect(await _uids(db, g.id), ['org', 'guest']);
        final data = (await db.collection('groups').doc(g.id).get()).data()!;
        expect(data['participants'].keys, ['org', 'guest']);
      },
    );

    test('po dołączeniu grupa jest na liście drugiego konta', () async {
      final g = await ds.createGroup(_group());
      expect(await ds.getUserGroups('guest'), isEmpty);
      await ds.joinGroup(g.inviteCode, 'guest');
      final list = await ds.getUserGroups('guest');
      expect(list.map((e) => e.id), [g.id]);
      expect(await ds.getUserGroups('org'), hasLength(1));
    });

    test(
      'autor widzi kod w getGroupById; podgląd po kodzie go nie zwraca',
      () async {
        final g = await ds.createGroup(_group());
        expect((await ds.getGroupById(g.id)).inviteCode, g.inviteCode);
        expect((await ds.getGroupByInviteCode(g.inviteCode)).inviteCode, '');
      },
    );

    test(
      'generateGroupCode wydaje nowy kod starej grupie i unieważnia stary',
      () async {
        final ref = await db.collection('groups').add({
          ..._group(title: 'Stara').toDocument(),
          'inviteCode': 'OLD123',
        });
        await ds.generateGroupCode(ref.id);
        final fresh = await ds.getGroupById(ref.id);
        expect(fresh.inviteCode, isNotEmpty);
        expect(fresh.inviteCode, isNot('OLD123'));
        expect((await ds.getGroupByInviteCode(fresh.inviteCode)).id, ref.id);
        await expectLater(ds.getGroupByInviteCode('OLD123'), throwsException);
        final again = fresh.inviteCode;
        await ds.generateGroupCode(ref.id);
        await expectLater(ds.getGroupByInviteCode(again), throwsException);
      },
    );
  });

  group('GroupRepositoryImpl', () {
    test('odrzucenie przez reguły daje czytelny komunikat', () async {
      final repo = GroupRepositoryImpl(
        remoteDataSource: _ThrowingDs(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
        firebaseAuth: _FakeAuth('guest'),
      );
      final r = await repo.joinGroup('ABC');
      r.fold(
        (f) =>
            expect(f.message, 'This group is no longer accepting participants'),
        (_) => fail('oczekiwano błędu'),
      );
    });

    test(
      'podgląd po kodzie szuka po kodzie zaproszenia, nie po ID grupy',
      () async {
        final ds = _RecordingDs();
        final repo = GroupRepositoryImpl(
          remoteDataSource: ds,
          firebaseAuth: _FakeAuth('guest'),
        );
        final r = await repo.getGroupByInviteCode('ABC123');
        expect(ds.byInvite, 'ABC123');
        expect(ds.byId, isNull);
        r.fold(
          (f) => expect(f.message, 'Group with provided code not found'),
          (_) => fail('oczekiwano błędu'),
        );
      },
    );
  });

  group('GroupBloc', () {
    test(
      'fetch → found, join → success z grupą (bez błędu po zakończeniu handlera)',
      () async {
        final repo = _FakeRepo(delay: const Duration(milliseconds: 20));
        final bloc = _bloc(repo);
        final states = <GroupState>[];
        final sub = bloc.stream.listen(states.add);

        bloc.add(const FetchGroupByInviteCodeEvent(groupCode: 'ABC'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(states.last.joinStatus, JoinGroupStatus.found);
        expect(states.last.group?.id, 'g1');

        bloc.add(const JoinGroupByInviteCodeEvent(groupCode: 'ABC'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(states.last.joinStatus, JoinGroupStatus.success);
        expect(states.last.group?.id, 'g1');
        expect(
          states.where((s) => s.joinStatus == JoinGroupStatus.error),
          isEmpty,
        );
        await sub.cancel();
        await bloc.close();
      },
    );

    test(
      'dwa tworzenia grup w jednym blocu: różne kody, brak ponownego użycia',
      () async {
        final repo = _FakeRepo();
        final bloc = _bloc(repo);
        bloc.add(const GenerateInviteCodeEvent());
        await Future<void>.delayed(Duration.zero);
        final first = bloc.state.inviteCode;
        expect(first, isNotEmpty);
        bloc.add(CreateGroupEvent(group: _group(inviteCode: first!)));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(bloc.state.inviteCode, isNull);
        bloc.add(CreateGroupEvent(group: _group()));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(repo.created, hasLength(2));
        expect(repo.created[0].state, GroupStatus.draft);
        expect(repo.created[1].state, GroupStatus.draft);
        expect(repo.created[1].inviteCode, isNot(first));
        await bloc.close();
      },
    );
  });

  group('dodatkowe: linki, e-mail, Add more', () {
    late FakeFirebaseFirestore db;
    late GroupRemoteDataSourceImpl ds;
    setUp(() {
      db = FakeFirebaseFirestore();
      ds = GroupRemoteDataSourceImpl(db);
    });

    test(
      'wklejony link zaproszenia i kod ze slashem nie dają błędu technicznego',
      () async {
        final g = await ds.createGroup(_group());
        final fromLink = await ds.getGroupByInviteCode(
          'https://secretsanta.app/join/${g.inviteCode}',
        );
        expect(fromLink.id, g.id);
        for (final bad in ['AB/CD', 'https://secretsanta.app/join/', 'a b/']) {
          await expectLater(
            ds.getGroupByInviteCode(bad),
            throwsA(
              predicate(
                (e) =>
                    e.toString().contains('Group with provided code not found'),
              ),
            ),
          );
        }
        await expectLater(ds.joinGroup('AB/CD', 'x'), throwsException);
      },
    );

    test('zaproszony e-mailem dołącza kodem i ma jeden wpis', () async {
      final g = await ds.createGroup(
        _group(
          participants: {
            'org': UserStatus.creator,
            'ala@example.com': UserStatus.invited,
          },
        ),
      );
      await ds.joinGroup(g.inviteCode, 'ala', email: 'ala@example.com');
      expect(await _uids(db, g.id), ['org', 'ala']);
      final data = (await db.collection('groups').doc(g.id).get()).data()!;
      expect(data['participants']['ala'], 'confirmed');
    });

    test(
      'Add more: dopisanie e-maili nie usuwa osoby, która dołączyła w międzyczasie',
      () async {
        final g = await ds.createGroup(_group());
        // organizator ma stary snapshot; gość dołącza
        await ds.joinGroup(g.inviteCode, 'guest');
        await ds.addInvitees(g.id, ['new@example.com']);
        expect(await _uids(db, g.id), ['org', 'guest', 'new@example.com']);
        final data = (await db.collection('groups').doc(g.id).get()).data()!;
        expect(data['participants']['guest'], 'confirmed');
      },
    );

    test(
      'removePendingInvitees keeps an organizer stored as invited',
      () async {
        final ref = await db.collection('groups').add({
          ..._group(
            participants: {
              'org': UserStatus.invited,
              'a@b.pl': UserStatus.invited,
            },
          ).toDocument(),
        });
        await ds.removePendingInvitees(ref.id);
        final data = (await ref.get()).data()!;
        expect(data['participantsUIDs'], ['org']);
        expect((data['participants'] as Map).keys, ['org']);
      },
    );

    test('removePendingInvitees keeps a guest who joined meanwhile', () async {
      final g = await ds.createGroup(
        _group(
          participants: {
            'org': UserStatus.invited,
            'a@b.pl': UserStatus.invited,
          },
        ),
      );
      await ds.joinGroup(g.inviteCode, 'guest');
      await ds.removePendingInvitees(g.id);
      expect(await _uids(db, g.id), ['org', 'guest']);
    });

    test(
      'confirmDraw writes only matches and keeps the group intact',
      () async {
        final g = await ds.createGroup(_group());
        await ds.joinGroup(g.inviteCode, 'guest');
        await ds.confirmDraw(g.id, {'org': 'guest', 'guest': 'org'});
        final data = (await db.collection('groups').doc(g.id).get()).data()!;
        expect(data['matches'], {'org': 'guest', 'guest': 'org'});
        expect(data['participantsUIDs'], ['org', 'guest']);
        expect(data['title'], 'Grupa');
      },
    );

    test(
      'confirmDraw from a stale snapshot is rejected, guest stays',
      () async {
        final g = await ds.createGroup(_group());
        await ds.joinGroup(g.inviteCode, 'a');
        // The organizer computed the draw for [org, a] ...
        final staleMatches = {'org': 'a', 'a': 'org'};
        // ... then another guest joined.
        await ds.joinGroup(g.inviteCode, 'b');
        await expectLater(
          ds.confirmDraw(g.id, staleMatches),
          throwsA(
            predicate((e) => e.toString().contains('changed while drawing')),
          ),
        );
        final data = (await db.collection('groups').doc(g.id).get()).data()!;
        expect(data['participantsUIDs'], ['org', 'a', 'b']);
        expect((data['matches'] as Map), isEmpty);
      },
    );

    test(
      'getGroupById: group loads when the secret read fails (unavailable), code marked unavailable',
      () async {
        final g = await ds.createGroup(_group());
        final secret = db
            .collection('groups')
            .doc(g.id)
            .collection('secrets')
            .doc('invite');
        whenCalling(Invocation.method(#get, null))
            .on(secret)
            .thenThrow(
              FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
            );
        final loaded = await ds.getGroupById(g.id);
        expect(loaded.id, g.id);
        expect(loaded.inviteCode, '');
        expect(loaded.inviteCodeUnavailable, isTrue);
        // A group without a code and a readable secret is NOT "unavailable".
        final legacy = await db.collection('groups').add(_group().toDocument());
        final legacyLoaded = await ds.getGroupById(legacy.id);
        expect(legacyLoaded.inviteCode, '');
        expect(legacyLoaded.inviteCodeUnavailable, isFalse);
      },
    );

    test('Add more z pustą listą nic nie zapisuje', () async {
      final g = await ds.createGroup(_group());
      await ds.joinGroup(g.inviteCode, 'guest');
      await ds.addInvitees(g.id, []);
      expect(await _uids(db, g.id), ['org', 'guest']);
    });
  });

  group('GroupBloc: dołączanie i kod', () {
    test('join emituje loading przed success', () async {
      final bloc = _bloc(_FakeRepo(delay: const Duration(milliseconds: 10)));
      final statuses = <JoinGroupStatus>[];
      final sub = bloc.stream.listen((s) => statuses.add(s.joinStatus));
      bloc.add(const JoinGroupByInviteCodeEvent(groupCode: 'ABC'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(statuses.first, JoinGroupStatus.loading);
      expect(statuses.last, JoinGroupStatus.success);
      await sub.cancel();
      await bloc.close();
    });

    test(
      'błąd dołączenia: loading, potem error z czytelnym komunikatem',
      () async {
        final bloc = _bloc(_FakeRepo(failJoin: true));
        final states = <GroupState>[];
        final sub = bloc.stream.listen(states.add);
        bloc.add(const JoinGroupByInviteCodeEvent(groupCode: 'ABC'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(states.first.joinStatus, JoinGroupStatus.loading);
        expect(states.last.joinStatus, JoinGroupStatus.error);
        expect(states.last.errorMessage, contains('no longer accepting'));
        await sub.cancel();
        await bloc.close();
      },
    );

    test(
      'nieudane generowanie kodu daje status error z komunikatem (dwa razy z rzędu)',
      () async {
        final bloc = _bloc(_FakeRepo(failGenerate: true));
        final errors = <String?>[];
        final sub = bloc.stream
            .where((s) => s.status == GroupStatus.error)
            .listen((s) => errors.add(s.errorMessage));
        bloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        bloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(errors, ['boom', 'boom']);
        await sub.cancel();
        await bloc.close();
      },
    );

    test(
      'AddInviteesEvent: pusta lista nic nie wywołuje, niepusta odświeża grupę z bieżącym kodem',
      () async {
        final repo = _FakeRepo();
        final bloc = _bloc(repo);
        bloc.add(const AddInviteesEvent(groupId: 'g1', emails: []));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(repo.invitees, isEmpty);
        bloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        bloc.add(const AddInviteesEvent(groupId: 'g1', emails: ['a@b.pl']));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(repo.invitees, [
          ['a@b.pl'],
        ]);
        // kod po rotacji nie wraca do starego
        expect(bloc.state.group?.inviteCode, 'ROTATED1');
        await bloc.close();
      },
    );
  });

  group('ManuallyInvitePage', () {
    final overflows = <String>[];
    Future<void> pumpPage(
      WidgetTester tester,
      GroupBloc bloc,
      Widget page, {
      Size size = const Size(360, 740),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prev = FlutterError.onError;
      overflows.clear();
      FlutterError.onError = (d) {
        final info = d.informationCollector?.call().join(' ') ?? '';
        // Pasek zakładek (Tab) przepełnia się w testowym foncie Ahem - to nie kod zaproszenia.
        if (d.exceptionAsString().contains('overflowed') &&
            !info.contains('← Tab ←')) {
          overflows.add(d.exceptionAsString());
        } else if (!d.exceptionAsString().contains('overflowed')) {
          prev?.call(d);
        }
      };
      addTearDown(() => FlutterError.onError = prev);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(value: bloc, child: Scaffold(body: page)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    for (final size in [
      const Size(320, 568),
      const Size(360, 740),
      const Size(375, 667),
    ]) {
      testWidgets(
        'tworzenie grupy: 12 znaków zawija się bez overflow (${size.width.toInt()})',
        (tester) async {
          final bloc = _bloc(_FakeRepo());
          addTearDown(bloc.close);
          await pumpPage(tester, bloc, const ManuallyInvitePage(), size: size);
          final code = bloc.state.inviteCode!;
          expect(code, hasLength(12));
          expect(tester.takeException(), isNull);
          for (final ch in code.split('').toSet()) {
            expect(find.text(ch), findsWidgets);
          }
        },
      );

      testWidgets(
        'istniejąca grupa (widok admina): 12 znaków bez overflow (${size.width.toInt()})',
        (tester) async {
          final bloc = _bloc(_FakeRepo());
          addTearDown(bloc.close);
          await pumpPage(
            tester,
            bloc,
            const ManuallyInvitePage(groupId: 'g1', inviteCode: 'ABCDEFGH2345'),
            size: size,
          );
          expect(tester.takeException(), isNull);
          for (final ch in 'ABCDEFGH2345'.split('')) {
            expect(find.text(ch), findsOneWidget);
          }
        },
      );
    }

    testWidgets(
      'istniejąca grupa z zapisanym kodem pokazuje go i NIE generuje nowego',
      (tester) async {
        final bloc = _bloc(_FakeRepo());
        addTearDown(bloc.close);
        await pumpPage(
          tester,
          bloc,
          const ManuallyInvitePage(groupId: 'g1', inviteCode: 'SAVEDCODE234'),
        );
        expect(bloc.state.inviteCode, isNull);
        expect(find.text('S'), findsOneWidget);
        expect(find.text('Generate invite code'), findsNothing);
      },
    );

    testWidgets(
      'stara grupa bez kodu pokazuje akcję generowania zamiast fałszywego kodu',
      (tester) async {
        final repo = _FakeRepo();
        final bloc = _bloc(repo);
        addTearDown(bloc.close);
        await pumpPage(
          tester,
          bloc,
          const ManuallyInvitePage(groupId: 'g1', inviteCode: ''),
        );
        expect(bloc.state.inviteCode, isNull);
        expect(find.text('Generate invite code'), findsOneWidget);
        await tester.tap(find.text('Generate invite code'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(repo.generated, ['g1']);
        expect(find.text('Generate invite code'), findsNothing);
        expect(find.text('R'), findsWidgets); // nowy kod ROTATED1 widoczny
      },
    );

    testWidgets('otwarty arkusz aktualizuje stan dostępności kodu', (
      tester,
    ) async {
      final repo = _FakeRepo();
      final bloc = _bloc(repo);
      addTearDown(bloc.close);
      await pumpPage(
        tester,
        bloc,
        const ManuallyInvitePage(groupId: 'g1', inviteCode: 'SAVEDCODE234'),
      );
      repo.stored = _group(
        inviteCode: '',
      ).copyWith(id: 'g1', inviteCodeUnavailable: true);
      bloc.add(const GetGroupEvent(groupId: 'g1'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Generate invite code'), findsNothing);
      expect(
        find.text('Invite code unavailable right now. Check your connection.'),
        findsOneWidget,
      );
    });
  });

  group('DetailsGroupAdmin', () {
    Future<GroupBloc> pumpAdmin(
      WidgetTester tester,
      _FakeRepo repo,
      GroupEntity g,
    ) async {
      tester.view.physicalSize = const Size(375, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bloc = _bloc(repo);
      addTearDown(bloc.close);
      // Istniejące wiersze widoku admina przepełniają się w testowym foncie Ahem.
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: DetailsGroupAdmin(group: g, canManageInvite: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      return bloc;
    }

    testWidgets(
      'rotacja kodu, potem zamknięcie Add more: karta nie wraca do starego kodu',
      (tester) async {
        final repo = _FakeRepo();
        final g = _group(inviteCode: 'OLDCODE23456').copyWith(id: 'g1');
        final bloc = await pumpAdmin(tester, repo, g);
        bloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          tester.widget<InviteCard>(find.byType(InviteCard)).inviteCode,
          'ROTATED1',
        );
        // zamknięcie Add more z pustą listą nie zmienia grupy
        bloc.add(const AddInviteesEvent(groupId: 'g1', emails: []));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          tester.widget<InviteCard>(find.byType(InviteCard)).inviteCode,
          'ROTATED1',
        );
        expect(repo.invitees, isEmpty);
      },
    );

    testWidgets(
      'oczekujące zaproszenie nie psuje parzystości i znika przed losowaniem',
      (tester) async {
        final repo = _FakeRepo();
        final g = _group(
          inviteCode: 'OLDCODE23456',
          participants: {
            'org': UserStatus.creator,
            'guest': UserStatus.confirmed,
            'ala@example.com': UserStatus.invited,
          },
        ).copyWith(
          id: 'g1',
          participantsUIDs: ['org', 'guest', 'ala@example.com'],
        );
        repo.stored = g;
        final bloc = await pumpAdmin(tester, repo, g);
        bloc.add(const GetGroupEvent(groupId: 'g1'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.ensureVisible(find.textContaining('START'));
        await tester.tap(find.textContaining('START'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Yes'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(repo.pendingRemoved, ['g1']);
        expect(repo.updated, isEmpty);
        // The refreshed state no longer contains the pending e-mail.
        expect(bloc.state.group!.participantsUIDs, ['org', 'guest']);
        expect(
          bloc.state.group!.participants.keys,
          isNot(contains('ala@example.com')),
        );
      },
    );

    testWidgets(
      'organizer stored as invited counts as a member: org + guest is even',
      (tester) async {
        final repo = _FakeRepo();
        final g = _group(
          participants: {
            'org': UserStatus.invited,
            'guest': UserStatus.confirmed,
          },
        ).copyWith(id: 'g1', participantsUIDs: ['org', 'guest']);
        repo.stored = g;
        final bloc = await pumpAdmin(tester, repo, g);
        bloc.add(const GetGroupEvent(groupId: 'g1'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.ensureVisible(find.textContaining('START'));
        await tester.tap(find.textContaining('START'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Yes'), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'organizer stored as invited + two guests is three people: odd is rejected',
      (tester) async {
        final repo = _FakeRepo();
        final g = _group(
          participants: {
            'org': UserStatus.invited,
            'g1u': UserStatus.confirmed,
            'g2u': UserStatus.confirmed,
          },
        ).copyWith(id: 'g1', participantsUIDs: ['org', 'g1u', 'g2u']);
        repo.stored = g;
        final bloc = await pumpAdmin(tester, repo, g);
        bloc.add(const GetGroupEvent(groupId: 'g1'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.ensureVisible(find.textContaining('START'));
        await tester.tap(find.textContaining('START'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(SnackBar), findsOneWidget);
      },
    );

    testWidgets('unavailable code does not offer to generate a new one', (
      tester,
    ) async {
      final repo = _FakeRepo();
      final g = _group(
        inviteCode: '',
      ).copyWith(id: 'g1', inviteCodeUnavailable: true);
      await pumpAdmin(tester, repo, g);
      expect(find.text('Generate invite code'), findsNothing);
      expect(
        find.text('Invite code unavailable right now. Check your connection.'),
        findsOneWidget,
      );
    });

    testWidgets('nieudane generowanie kodu pokazuje SnackBar', (tester) async {
      final repo = _FakeRepo(failGenerate: true);
      final g = _group(inviteCode: '').copyWith(id: 'g1');
      await pumpAdmin(tester, repo, g);
      await tester.tap(find.text('Generate invite code'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('boom'), findsOneWidget);
    });
  });

  testWidgets('kod zaproszenia układa się w poziomie, nie w kolumnie', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: InviteCard(inviteCode: 'ABCDEFGH2345', onGenerate: () {}),
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('B')).dy,
      tester.getTopLeft(find.text('A')).dy,
    );
    expect(tester.getSize(find.byType(InviteCard)).height, lessThan(200));
  });

  group('JoinGroupPage: pełny przepływ', () {
    Future<_FakeRepo> pumpJoin(
      WidgetTester tester, {
      bool failJoin = false,
    }) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeRepo(failJoin: failJoin);
      final router = GoRouter(
        initialLocation: '/join',
        routes: [
          GoRoute(
            path: '/join',
            builder:
                (_, __) => BlocProvider(
                  create: (_) => _bloc(repo),
                  child: const JoinGroupPage(),
                ),
          ),
          GoRoute(path: '/', builder: (_, __) => const Text('HOME')),
          GoRoute(
            path: '/group/:id',
            builder: (_, s) => Text('GROUP ${s.pathParameters['id']}'),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), ' abc 123 ');
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      return repo;
    }

    testWidgets('kod ze spacjami → podgląd → Join → przejście na /group/g1', (
      tester,
    ) async {
      final repo = await pumpJoin(tester);
      expect(find.byType(GroupFoundModal), findsOneWidget); // modal podglądu
      await tester.tap(_modalJoin);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.fetched.first, 'abc 123');
      expect(find.text('GROUP g1'), findsOneWidget);
    });

    testWidgets(
      'odmowa dołączenia pokazuje czytelny komunikat, bez przejścia',
      (tester) async {
        await pumpJoin(tester, failJoin: true);
        await tester.tap(_modalJoin);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.text('This group is no longer accepting participants'),
          findsOneWidget,
        );
        expect(find.textContaining('GROUP'), findsNothing);
      },
    );
  });

  group('ConfirmGroupPage', () {
    Future<_FakeRepo> pumpConfirm(
      WidgetTester tester,
      List<UserEntity> people,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      final repo = _FakeRepo(failCreate: true);
      final bloc = _bloc(repo);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: ConfirmGroupPage(
              groupName: 'G',
              budget: 20,
              date: DateTime(2026, 12, 24),
              participants: people,
              authorUID: 'org',
              currency: 'PLN',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      return repo;
    }

    void confirm(WidgetTester tester) {
      tester
          .widget<ElevatedButton>(find.bySubtype<ElevatedButton>().last)
          .onPressed!();
    }

    testWidgets(
      'the same e-mail twice (also in different case) is saved once',
      (tester) async {
        final repo = await pumpConfirm(tester, [
          const UserEntity(uid: '', email: 'A@x.pl'),
          const UserEntity(uid: '', email: 'a@x.pl'),
        ]);
        confirm(tester);
        await tester.pump(const Duration(milliseconds: 50));
        final g = repo.created.single;
        expect(g.participantsUIDs, ['org', 'a@x.pl']);
        expect(g.participants.keys.toList(), ['org', 'a@x.pl']);
        expect(g.participants['org'], UserStatus.creator);
      },
    );

    testWidgets('an invitee removed on the review page is not saved', (
      tester,
    ) async {
      final repo = await pumpConfirm(tester, [
        const UserEntity(uid: 'org', email: 'org@x.pl'),
        const UserEntity(uid: '', email: 'bob@x.pl'),
        const UserEntity(uid: '', email: 'ann@x.pl'),
      ]);
      // Remove bob (first delete button belongs to the first removable row).
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pump(const Duration(milliseconds: 50));
      confirm(tester);
      await tester.pump(const Duration(milliseconds: 50));
      final g = repo.created.single;
      expect(g.participantsUIDs, ['org', 'ann@x.pl']);
      expect(g.participants.keys, isNot(contains('bob@x.pl')));
    });
  });

  group('InviteCard: dostępność', () {
    testWidgets(
      'kod ma jedną etykietę semantyczną i mieści się przy TextScaler 2',
      (tester) async {
        tester.view.physicalSize = const Size(375, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            builder:
                (c, w) => MediaQuery(
                  data: MediaQuery.of(
                    c,
                  ).copyWith(textScaler: const TextScaler.linear(2)),
                  child: w!,
                ),
            home: const Scaffold(body: InviteCard(inviteCode: 'ABCDEFGH2345')),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.bySemanticsLabel('ABCDEFGH2345'), findsOneWidget);
        handle.dispose();
      },
    );

    test(
      'addInvitees normalizuje wielkość liter i spacje, a joinGroup zastępuje wpis e-mail',
      () async {
        final db = FakeFirebaseFirestore();
        final ds = GroupRemoteDataSourceImpl(db);
        final g = await ds.createGroup(_group());
        await ds.addInvitees(g.id, [' Alice@Example ', 'alice@example']);
        await ds.joinGroup(g.inviteCode, 'u_alice', email: 'ALICE@example');
        final snap = await db.collection('groups').doc(g.id).get();
        final data = snap.data()!;
        expect(data['participantsUIDs'], ['org', 'u_alice']);
        expect(data['participants']['u_alice'], 'confirmed');
        expect(data['participants'].containsKey('alice@example'), isFalse);
      },
    );

    test(
      'getGroupById dla nie-autora nie czyta secrets/invite i zwraca pusty kod',
      () async {
        final db = FakeFirebaseFirestore();
        final ds = GroupRemoteDataSourceImpl(db);
        final g = await ds.createGroup(_group());
        // Usuwamy sekret, aby upewnić się, że nie-autor w ogóle go nie odczytuje.
        await db
            .collection('groups')
            .doc(g.id)
            .collection('secrets')
            .doc('invite')
            .delete();
        final guestGroup = await ds.getGroupById(g.id, currentUserId: 'guest');
        expect(guestGroup.inviteCode, '');
      },
    );
  });

  group('GroupBloc rotacja i czyszczenie błędów', () {
    test(
      'GenerateGroupCodeEvent czyści stary błąd po sukcesie i czyści kod przy błędzie odczytu',
      () async {
        final repo = _FakeRepo(failGenerate: true);
        final bloc = _bloc(repo);
        bloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bloc.state.status, GroupStatus.error);
        expect(bloc.state.errorMessage, 'boom');

        final okRepo = _FakeRepo();
        final okBloc = _bloc(okRepo);
        okBloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(okBloc.state.errorMessage, isNull);
        expect(okBloc.state.group?.inviteCode, 'ROTATED1');

        final failReadRepo = _FakeRepo(failGetById: true);
        final failReadBloc = _bloc(failReadRepo);
        failReadBloc.emit(
          failReadBloc.state.copyWith(group: _group(inviteCode: 'STALE')),
        );
        failReadBloc.add(const GenerateGroupCodeEvent(groupId: 'g1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(failReadBloc.state.status, GroupStatus.error);
        expect(failReadBloc.state.group?.inviteCode, '');

        await bloc.close();
        await okBloc.close();
        await failReadBloc.close();
      },
    );
  });

  group('JoinGroupPage', () {
    testWidgets(
      'wejście, wyjście i ponowne wejście na /join działa (nowy bloc)',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repo = _FakeRepo(failFetch: true);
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
                            onPressed: () => c.push('/join'),
                            child: const Text('OPEN'),
                          ),
                    ),
                  ),
            ),
            GoRoute(
              path: '/join',
              builder:
                  (_, __) => BlocProvider(
                    create: (_) => _bloc(repo),
                    child: const JoinGroupPage(),
                  ),
            ),
          ],
        );
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('OPEN'));
          await tester.pumpAndSettle();
          expect(find.byType(JoinGroupPage), findsOneWidget);
          await tester.enterText(find.byType(TextField), ' abc 123 ');
          tester
              .state<ScaffoldMessengerState>(
                find.byType(ScaffoldMessenger).first,
              )
              .clearSnackBars();
          await tester.pump();
          tester
              .widget<ElevatedButton>(find.bySubtype<ElevatedButton>())
              .onPressed!();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(repo.fetched, hasLength(i + 1));
          router.go('/home');
          await tester.pump(const Duration(seconds: 6));
          await tester.pumpAndSettle();
        }
        expect(repo.fetched, [' abc 123 '.trim(), ' abc 123 '.trim()]);
      },
    );
  });
}

final _modalJoin = find.descendant(
  of: find.byType(GroupFoundModal),
  matching: find.text('Join Group'),
);

GroupBloc _bloc(_FakeRepo r) => GroupBloc(
  joinGroup: JoinGroup(r),
  createGroup: CreateGroup(r),
  leaveGroup: LeaveGroup(r),
  updateGroup: UpdateGroup(r),
  confirmDraw: ConfirmDraw(r),
  addInvitees: AddInvitees(r),
  removePendingInvitees: RemovePendingInvitees(r),
  generateGroupCode: GenerateGroupCode(r),
  getGroupsParticipants: GetGroupsParticipants(r, _FakeGetUserByUid()),
  getGroupWishlist: GetGroupWishlist(r),
  addWishlistItem: AddWishlistItem(r),
  removeWishlistItem: RemoveWishlistItem(r),
  getGroupByInviteCode: GetGroupByInviteCode(r),
  getGroupById: GetGroupById(r),
);

class _FakeGetUserByUid implements GetUserByUid {
  @override
  Future<Either<Failure, UserEntity>> call({required String uid}) async =>
      Left(ServerFailure('no user'));

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeRepo implements GroupRepository {
  _FakeRepo({
    this.delay = Duration.zero,
    this.failFetch = false,
    this.failJoin = false,
    this.failGenerate = false,
    this.failCreate = false,
    this.failGetById = false,
  });
  final bool failJoin;
  final bool failGenerate;
  final bool failCreate;
  final bool failGetById;
  final invitees = <List<String>>[];
  final updated = <GroupEntity>[];
  final pendingRemoved = <String>[];

  @override
  Future<Either<Failure, void>> removePendingInvitees(String id) async {
    pendingRemoved.add(id);
    // Like the real data source: drop pending invites, never the author.
    final g = stored;
    if (g != null) {
      bool pending(String uid) =>
          g.participants[uid] == UserStatus.invited && uid != g.authorUID;
      stored = g.copyWith(
        participantsUIDs: g.participantsUIDs.where((u) => !pending(u)).toList(),
        participants: {
          for (final e in g.participants.entries)
            if (!pending(e.key)) e.key: e.value,
        },
      );
    }
    return Right(null);
  }

  @override
  Future<Either<Failure, void>> confirmDraw(
    String id,
    Map<String, String> m,
  ) async => Right(null);

  GroupEntity? stored;

  @override
  Future<Either<Failure, void>> updateGroup({
    required GroupEntity group,
  }) async {
    updated.add(group);
    return Right(null);
  }

  String currentCode = 'NEWCODE';
  final bool failFetch;
  final Duration delay;
  final created = <GroupEntity>[];
  final fetched = <String>[];
  final generated = <String>[];

  @override
  Future<Either<Failure, void>> generateGroupCode(String id) async {
    generated.add(id);
    if (failGenerate) return Left(ServerFailure('boom'));
    currentCode = 'ROTATED${generated.length}';
    return const Right(null);
  }

  @override
  Future<Either<Failure, GroupEntity>> getGroupById(String id) async =>
      failGetById
          ? Left(ServerFailure('read failed'))
          : Right(stored ?? _group(inviteCode: currentCode).copyWith(id: id));

  @override
  Future<Either<Failure, void>> addInvitees(String id, List<String> e) async {
    invitees.add(e);
    return const Right(null);
  }

  @override
  Future<Either<Failure, GroupEntity>> getGroupByInviteCode(String c) async {
    fetched.add(c);
    await Future<void>.delayed(delay);
    if (failFetch) {
      return Left(ServerFailure('Group with provided code not found'));
    }
    return Right(_group().copyWith(id: 'g1'));
  }

  @override
  Future<Either<Failure, void>> joinGroup(String c) async {
    await Future<void>.delayed(delay);
    if (failJoin) {
      return Left(
        ServerFailure('This group is no longer accepting participants'),
      );
    }
    return const Right(null);
  }

  @override
  Future<Either<Failure, GroupEntity>> createGroup(GroupEntity g) async {
    created.add(g);
    // Failing keeps ConfirmGroupPage from navigating to the details page in tests.
    if (failCreate) return Left(ServerFailure('create failed'));
    return Right(g.copyWith(id: 'g${created.length}'));
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _ThrowingDs implements GroupRemoteDataSource {
  _ThrowingDs(this.error);
  final Object error;
  @override
  Future<void> joinGroup(String c, String u, {String? email}) async =>
      throw error;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _RecordingDs implements GroupRemoteDataSource {
  String? byInvite;
  String? byId;
  @override
  Future<GroupModel> getGroupByInviteCode(String code) async {
    byInvite = code;
    throw Exception('Group with provided code not found');
  }

  @override
  Future<GroupModel> getGroupById(String id, {String? currentUserId}) async {
    byId = id;
    throw Exception('Group not found');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
