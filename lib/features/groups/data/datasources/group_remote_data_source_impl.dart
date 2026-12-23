import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:secret_santa/features/groups/data/models/group_model.dart';
import 'package:secret_santa/features/groups/data/datasources/group_remote_data_source.dart';
import 'package:secret_santa/features/wishlist/data/models/wishlist_item_model.dart';

class GroupRemoteDataSourceImpl implements GroupRemoteDataSource {
  final FirebaseFirestore _firestore;

  GroupRemoteDataSourceImpl(this._firestore);

  Map<String, dynamic> _inviteDoc(GroupModel group, String groupId) => {
    'groupId': groupId,
    'authorUID': group.authorUID,
    'groupTitle': group.title,
    'description': group.description,
    'budgetLimit': group.budgetLimit,
    'currency': group.currency,
    'eventDate': Timestamp.fromDate(group.eventDate),
    'createdAt': Timestamp.fromDate(DateTime.now()),
  };

  static bool _isCollision(FirebaseException e) =>
      e.code == 'permission-denied';

  static String _normalizeEmail(String email) => email.trim().toLowerCase();

  /// Tworzy grupę, zaproszenie i sekret autora JEDNYM atomowym batchem
  /// (id grupy wygenerowane z góry). Kolizja kodu = odmowa reguł (dokument
  /// zaproszenia już istnieje) - nic nie zostało zapisane, więc ponawiamy cały
  /// batch z nowym kodem i tym samym id grupy. Inny błąd: nic nie zostaje zapisane.
  @override
  Future<GroupModel> createGroup(GroupModel group) async {
    final groupRef = _firestore.collection('groups').doc();
    var code = GroupModel.normalizeInviteCode(group.inviteCode);
    for (var attempt = 0; attempt < 5; attempt++) {
      if (code.isEmpty) code = GroupModel.generateGroupCode();
      final created = group.copyWith(id: groupRef.id, inviteCode: code);
      final batch = _firestore.batch();
      batch.set(groupRef, created.toDocument());
      batch.set(
        _firestore.collection('invites').doc(code),
        _inviteDoc(group, groupRef.id),
      );
      batch.set(groupRef.collection('secrets').doc('invite'), {'code': code});
      try {
        await batch.commit();
        return created;
      } on FirebaseException catch (e) {
        if (!_isCollision(e)) rethrow;
        // Odmowa = kolizja tylko wtedy, gdy zaproszenie o tym kodzie naprawdę istnieje;
        // inaczej to realna odmowa reguł (np. reguły jeszcze niewdrożone) - zgłoś ją.
        final taken = await _firestore.collection('invites').doc(code).get();
        if (!taken.exists) rethrow;
        code = ''; // kolizja kodu - nowy kod, ta sama grupa
      }
    }
    throw Exception('Could not issue an invite code');
  }

  @override
  Future<List<GroupModel>> getUserGroups(String userId) async {
    final querySnapshot =
        await _firestore
            .collection('groups')
            .where('participantsUIDs', arrayContains: userId)
            .get();

    final list =
        querySnapshot.docs.map((doc) => GroupModel.fromSnapshot(doc)).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<Map<String, dynamic>> _getInvite(String groupCode) async {
    // Wklejony link (https://.../join/KOD) -> ostatni segment ścieżki.
    final raw =
        groupCode.trim().split('/').where((p) => p.isNotEmpty).lastOrNull;
    final code = GroupModel.normalizeInviteCode(raw ?? '');
    // Walidacja przed doc(): kod to wyłącznie A-Z, 0-9 i '-'.
    if (!RegExp(r'^[A-Z0-9-]+$').hasMatch(code)) {
      throw Exception('Group with provided code not found');
    }
    final invite = await _firestore.collection('invites').doc(code).get();
    if (!invite.exists) {
      throw Exception('Group with provided code not found');
    }
    return {...invite.data()!, 'code': code};
  }

  @override
  Future<void> joinGroup(
    String groupCode,
    String userId, {
    String? email,
  }) async {
    final invite = await _getInvite(groupCode);
    final groupId = invite['groupId'] as String;
    final groupRef = _firestore.collection('groups').doc(groupId);
    final normalizedEmail = email == null ? null : _normalizeEmail(email);

    await _firestore.runTransaction((tx) async {
      final groupDoc = await tx.get(groupRef);
      if (!groupDoc.exists) {
        throw Exception('Group with provided code not found');
      }
      final data = groupDoc.data()!;
      final uids = List<String>.from(data['participantsUIDs'] ?? const []);
      final statuses = Map<String, dynamic>.from(
        data['participants'] ?? const {},
      );
      final status = statuses[userId];
      if (uids.contains(userId) &&
          (status == 'confirmed' || status == 'creator')) {
        return;
      }

      // Dowód zaproszenia i członkostwo w jednej transakcji (reguły sprawdzają getAfter).
      tx.set(groupRef.collection('joins').doc(userId), {
        'code': invite['code'],
        'uid': userId,
      });
      final byEmail =
          normalizedEmail != null &&
          normalizedEmail.isNotEmpty &&
          !uids.contains(userId) &&
          uids.contains(normalizedEmail) &&
          statuses[normalizedEmail] == 'invited';
      if (byEmail) {
        // Zaproszony e-mailem: zastąp wpis e-mail jego UID (bez duplikatu).
        tx.set(groupRef, {
          ...data,
          'participantsUIDs': [
            ...uids.where((u) => u != normalizedEmail),
            userId,
          ],
          'participants': {
            for (final entry in statuses.entries)
              if (entry.key != normalizedEmail) entry.key: entry.value,
            userId: 'confirmed',
          },
        });
      } else {
        tx.update(groupRef, {
          if (!uids.contains(userId))
            'participantsUIDs': FieldValue.arrayUnion([userId]),
          'participants.$userId': 'confirmed',
        });
      }
    });
  }

  /// Dopisuje zaproszonych e-mailem polami (arrayUnion + `participants.mail`),
  /// bez nadpisywania dokumentu - nie kasuje osób, które właśnie dołączyły.
  @override
  Future<void> addInvitees(String groupId, List<String> emails) async {
    final normalized =
        emails.map(_normalizeEmail).where((e) => e.isNotEmpty).toSet().toList();
    if (normalized.isEmpty) return;
    final groupRef = _firestore.collection('groups').doc(groupId);
    await groupRef.update(<Object, Object?>{
      'participantsUIDs': FieldValue.arrayUnion(normalized),
      for (final e in normalized) FieldPath(['participants', e]): 'invited',
    });
  }

  /// Removes pending invitations from a freshly read group and touches only
  /// those entries - people who joined after the screen was opened stay.
  /// The author is never pending (older groups stored them as `invited`).
  @override
  Future<void> removePendingInvitees(String groupId) async {
    final groupRef = _firestore.collection('groups').doc(groupId);
    await _firestore.runTransaction((tx) async {
      final data = (await tx.get(groupRef)).data() ?? {};
      final authorUID = data['authorUID'];
      bool isPending(String id, Object? status) =>
          status == 'invited' && id != authorUID;
      final participants = Map<String, dynamic>.from(
        data['participants'] ?? const {},
      );
      final pending = [
        for (final e in participants.entries)
          if (isPending(e.key, e.value)) e.key,
      ];
      if (pending.isEmpty) return;
      participants.removeWhere((id, status) => isPending(id, status));
      // Whole-document set is safe: the transaction guarantees `data` is current.
      tx.set(groupRef, {
        ...data,
        'participantsUIDs': [
          for (final id in (data['participantsUIDs'] as List? ?? const []))
            if (!pending.contains(id)) id,
        ],
        'participants': participants,
      });
    });
  }

  /// Saves the draw in a transaction: checks the CURRENT participants and
  /// writes only `matches`. A stale draw (someone joined or left since it was
  /// computed) is rejected instead of overwriting the group.
  @override
  Future<void> confirmDraw(String groupId, Map<String, String> matches) async {
    final groupRef = _firestore.collection('groups').doc(groupId);
    await _firestore.runTransaction((tx) async {
      final data = (await tx.get(groupRef)).data();
      if (data == null) throw Exception('Group not found');
      final authorUID = data['authorUID'];
      final statuses = Map<String, dynamic>.from(data['participants'] ?? {});
      final expected = {
        for (final id in (data['participantsUIDs'] as List? ?? const []))
          if (statuses[id] != 'invited' || id == authorUID) id as String,
      };
      final drawn = {...matches.keys, ...matches.values};
      if (expected.length != matches.length ||
          !expected.containsAll(matches.keys) ||
          !expected.containsAll(drawn)) {
        throw Exception('The group changed while drawing. Please draw again.');
      }
      tx.update(groupRef, {'matches': matches});
    });
  }

  @override
  Future<void> leaveGroup(String groupCode, String userId) async {
    final query =
        await _firestore
            .collection('groups')
            .where('inviteCode', isEqualTo: groupCode)
            .limit(1)
            .get();

    if (query.docs.isEmpty) {
      throw Exception('Group not found');
    }

    final groupDoc = query.docs.first;

    await groupDoc.reference.update({
      'participantsUIDs': FieldValue.arrayRemove([userId]),
    });
  }

  @override
  Future<void> updateGroup(GroupModel group) async {
    final groupRef = _firestore.collection('groups').doc(group.id);
    await groupRef.update(group.toDocument());
  }

  /// Rotacja kodu w jednej transakcji: nowe zaproszenie + nadpisany sekret +
  /// usunięcie starego zaproszenia + usunięcie legacy pola inviteCode.
  /// Transakcja czyta sekret, więc wyścig dwóch rotacji jest serializowany
  /// (druga widzi nowy sekret i usuwa jego zaproszenie) - zostaje jeden aktywny kod.
  @override
  Future<void> generateGroupCode(String groupId) async {
    final groupRef = _firestore.collection('groups').doc(groupId);
    final secretRef = groupRef.collection('secrets').doc('invite');
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = GroupModel.generateGroupCode();
      final newInvite = _firestore.collection('invites').doc(code);
      try {
        await _firestore.runTransaction((tx) async {
          final groupSnap = await tx.get(groupRef);
          if (!groupSnap.exists) throw Exception('Group not found');
          final group = GroupModel.fromSnapshot(groupSnap);
          final oldCode = (await tx.get(secretRef)).data()?['code'] as String?;
          tx.set(newInvite, _inviteDoc(group, groupId));
          tx.set(secretRef, {'code': code});
          if (oldCode != null && oldCode.isNotEmpty) {
            tx.delete(_firestore.collection('invites').doc(oldCode));
          }
          tx.update(groupRef, {'inviteCode': FieldValue.delete()});
        });
        return;
      } on FirebaseException catch (e) {
        if (!_isCollision(e)) rethrow;
        final taken = await _firestore.collection('invites').doc(code).get();
        if (!taken.exists) rethrow;
      }
    }
    throw Exception('Could not issue an invite code');
  }

  @override
  Future<GroupModel> getGroupById(
    String groupId, {
    String? currentUserId,
  }) async {
    final groupRef = _firestore.collection('groups').doc(groupId);
    final groupDoc = await groupRef.get();
    if (!groupDoc.exists) {
      throw Exception('Group not found');
    }
    final group = GroupModel.fromSnapshot(groupDoc);
    // Nie-autor nigdy nie widzi sekretu zaproszenia (unika niepotrzebnego odczytu offline/permission-denied).
    if (currentUserId != null && group.authorUID != currentUserId) {
      return group.copyWith(inviteCode: '');
    }
    // Kod widzi tylko autor (reguły); dla pozostałych odczyt jest odrzucany.
    try {
      final secret = await groupRef.collection('secrets').doc('invite').get();
      final code = secret.data()?['code'] as String?;
      if (code != null) return group.copyWith(inviteCode: code);
    } on FirebaseException catch (e) {
      // Expected denial (not the author) means "no code". Any other failure
      // (offline, unavailable...) must not hide the group nor look like a
      // missing code, so the group loads with the code marked unavailable.
      if (e.code != 'permission-denied') {
        return group.copyWith(inviteCode: '', inviteCodeUnavailable: true);
      }
    }
    return group.copyWith(inviteCode: '');
  }

  @override
  Future<GroupModel> getGroupByInviteCode(String groupCode) async {
    final invite = await _getInvite(groupCode);
    final groupDoc =
        await _firestore.collection('groups').doc(invite['groupId']).get();
    if (!groupDoc.exists) {
      throw Exception('Group with provided code not found');
    }
    // Podgląd bez kodu: inviteCode celowo puste.
    return GroupModel.fromSnapshot(groupDoc).copyWith(inviteCode: '');
  }

  @override
  Stream<List<GroupModel>> getUserGroupsStream(String userId) {
    return _firestore
        .collection('groups')
        .where('participantsUIDs', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
          final list =
              snapshot.docs.map((doc) => GroupModel.fromSnapshot(doc)).toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  CollectionReference<Map<String, dynamic>> _wishlistCol(
    String uid,
    String groupId,
  ) => _firestore
      .collection('users')
      .doc(uid)
      .collection('wishlists')
      .doc(groupId)
      .collection('items');

  @override
  Future<List<WishlistItemModel>> getGroupWishlist(
    String uid,
    String groupId,
  ) async {
    final snap = await _wishlistCol(uid, groupId).get();
    return snap.docs
        .map((doc) => WishlistItemModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> addWishlistItem(
    String uid,
    String groupId,
    WishlistItemModel item,
  ) async {
    if (item.id.isEmpty) {
      await _wishlistCol(uid, groupId).add(item.toMap());
    } else {
      await _wishlistCol(uid, groupId).doc(item.id).set(item.toMap());
    }
  }

  @override
  Future<void> removeWishlistItem(
    String uid,
    String groupId,
    String itemId,
  ) async {
    await _wishlistCol(uid, groupId).doc(itemId).delete();
  }

  @override
  Future<void> updateWishlistItemImage(
    String uid,
    String groupId,
    String itemId,
    String imageUrl,
  ) async {
    await _wishlistCol(uid, groupId).doc(itemId).update({'imageUrl': imageUrl});
  }
}
