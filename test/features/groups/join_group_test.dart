import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/features/groups/data/datasources/group_remote_data_source.dart';
import 'package:secret_santa/features/groups/data/models/group_model.dart';
import 'package:secret_santa/features/groups/data/repositories/group_repositrory_impl.dart';

class _FakeUser implements User {
  @override
  final String uid = 'guest';
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeAuth implements FirebaseAuth {
  @override
  User? get currentUser => _FakeUser();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeDs implements GroupRemoteDataSource {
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

void main() {
  test('normalizeInviteCode usuwa spacje i ujednolica wielkość liter', () {
    expect(GroupModel.normalizeInviteCode(' ab c\t12 3\n'), 'ABC123');
    expect(GroupModel.normalizeInviteCode('ABC123'), 'ABC123');
  });

  test(
    'podgląd po kodzie zaproszenia szuka po inviteCode, nie po ID grupy',
    () async {
      final ds = _FakeDs();
      final repo = GroupRepositoryImpl(
        remoteDataSource: ds,
        firebaseAuth: _FakeAuth(),
      );
      final result = await repo.getGroupByInviteCode('ABC123');
      expect(ds.byInvite, 'ABC123');
      expect(ds.byId, isNull);
      result.fold(
        (f) => expect(f.message, 'Group with provided code not found'),
        (_) => fail('oczekiwano błędu'),
      );
    },
  );
}
