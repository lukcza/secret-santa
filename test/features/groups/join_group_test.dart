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
import 'package:secret_santa/features/groups/domain/usecases/add_wishlist_item.dart';
import 'package:secret_santa/features/groups/domain/usecases/remove_wishlist_item.dart';
import 'package:secret_santa/features/groups/domain/usecases/update_group.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_bloc.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_event.dart';
import 'package:secret_santa/features/groups/presentation/bloc/group_state.dart';
import 'package:secret_santa/features/groups/presentation/pages/join/join_group_page.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);
  @override
  final String uid;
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
    test('stary generator dawał identyczne kody w tej samej milisekundzie', () {
      // Regresja: kod zależał tylko od czasu; tu dwa kody z tego samego
      // ziarna Random są równe (determinizm), a z Random.secure różne.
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

GroupBloc _bloc(_FakeRepo r) => GroupBloc(
  joinGroup: JoinGroup(r),
  createGroup: CreateGroup(r),
  leaveGroup: LeaveGroup(r),
  updateGroup: UpdateGroup(r),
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
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeRepo implements GroupRepository {
  _FakeRepo({this.delay = Duration.zero, this.failFetch = false});
  final bool failFetch;
  final Duration delay;
  final created = <GroupEntity>[];
  final fetched = <String>[];
  final generated = <String>[];

  @override
  Future<Either<Failure, void>> generateGroupCode(String id) async {
    generated.add(id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, GroupEntity>> getGroupById(String id) async =>
      Right(_group(inviteCode: 'NEWCODE').copyWith(id: id));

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
    return const Right(null);
  }

  @override
  Future<Either<Failure, GroupEntity>> createGroup(GroupEntity g) async {
    created.add(g);
    return Right(g.copyWith(id: 'g${created.length}'));
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _ThrowingDs implements GroupRemoteDataSource {
  _ThrowingDs(this.error);
  final Object error;
  @override
  Future<void> joinGroup(String c, String u) async => throw error;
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
  Future<GroupModel> getGroupById(String id) async {
    byId = id;
    throw Exception('Group not found');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
