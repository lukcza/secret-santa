import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, runTransaction, updateDoc, getDoc, getDocs, collection, deleteDoc, writeBatch, arrayUnion } from 'firebase/firestore';

let env;
let cache = new Map();
const db = (uid) => { if (!cache.has(uid)) cache.set(uid, env.authenticatedContext(uid).firestore()); return cache.get(uid); };
const admin = async (fn) => env.withSecurityRulesDisabled(async (c) => fn(c.firestore()));

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'qa-secret-santa',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  cache = new Map();
  await env.clearFirestore();
  await admin(async (f) => {
    await setDoc(doc(f, 'groups/g1'), { authorUID: 'org', participantsUIDs: ['org', 'inv'], participants: { org: 'creator', inv: 'invited' }, state: 'draft', title: 'T', matches: {} });
    await setDoc(doc(f, 'groups/g2'), { authorUID: 'org', participantsUIDs: ['org'], participants: { org: 'creator' }, state: 'draft', title: 'Other', matches: {} });
    await setDoc(doc(f, 'groups/old'), { authorUID: 'org', participantsUIDs: ['org'], participants: { org: 'creator' }, state: 'draft', title: 'Stara', inviteCode: 'OLD123', matches: {} });
    await setDoc(doc(f, 'invites/CODE-G1'), { groupId: 'g1', authorUID: 'org', groupTitle: 'T' });
    await setDoc(doc(f, 'groups/g1/secrets/invite'), { code: 'CODE-G1' });
    await setDoc(doc(f, 'groups/g2/secrets/invite'), { code: 'CODE-G2' });
    await setDoc(doc(f, 'invites/CODE-G2'), { groupId: 'g2', authorUID: 'org', groupTitle: 'Other' });
  });
});

// Dołączenie = atomowy batch: dowód (joins/{uid}) + update grupy.
const join = (uid, code, gid = 'g1', status = 'confirmed') => {
  const f = db(uid);
  const b = writeBatch(f);
  b.set(doc(f, `groups/${gid}/joins/${uid}`), { code, uid });
  b.update(doc(f, `groups/${gid}`), { participantsUIDs: arrayUnion(uid), [`participants.${uid}`]: status });
  return b.commit();
};
const inviteIds = async (gid) => { let ids = []; await admin(async (f) => { const q = await getDocs(collection(f, 'invites')); ids = q.docs.filter((d) => d.data().groupId === gid).map((d) => d.id); }); return ids; };
const exists = async (path) => { let e; await admin(async (f) => { e = (await getDoc(doc(f, path))).exists(); }); return e; };
// Atomowa rotacja kodu (jak w aplikacji): transakcja czyta sekret i w jednym commit: nowe zaproszenie, nowy sekret, usunięcie starego.
const rotate = (uid, gid, newCode) => {
  const f = db(uid);
  return runTransaction(f, async (tx) => {
    const old = (await tx.get(doc(f, `groups/${gid}/secrets/invite`))).data()?.code;
    tx.set(doc(f, `invites/${newCode}`), { groupId: gid, authorUID: uid, groupTitle: 'T' });
    tx.set(doc(f, `groups/${gid}/secrets/invite`), { code: newCode });
    if (old) tx.delete(doc(f, `invites/${old}`));
  });
};
const members = async (gid = 'g1') => { let d; await admin(async (f) => { d = (await getDoc(doc(f, `groups/${gid}`))).data(); }); return d; };

test('dołączenie z zaproszeniem działa', async () => {
  await assertSucceeds(join('guest', 'CODE-G1'));
  const d = await members();
  assert.deepEqual(d.participantsUIDs, ['org', 'inv', 'guest']);
  assert.equal(d.participants.guest, 'confirmed');
});
test('bez zaproszenia (sam update grupy) odrzucone', async () => {
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), { participantsUIDs: arrayUnion('guest'), 'participants.guest': 'confirmed' }));
});
test('zły kod odrzucony', async () => { await assertFails(join('guest', 'NIEMA')); });
test('kod zaproszenia innej grupy odrzucony', async () => { await assertFails(join('guest', 'CODE-G2', 'g1')); });
test('cudzy uid odrzucony (dowód i dopisanie kogoś innego)', async () => {
  const f = db('guest'); const b = writeBatch(f);
  b.set(doc(f, 'groups/g1/joins/victim'), { code: 'CODE-G1', uid: 'victim' });
  b.update(doc(f, 'groups/g1'), { participantsUIDs: arrayUnion('victim'), 'participants.victim': 'confirmed' });
  await assertFails(b.commit());
  const f2 = db('guest2'); const b2 = writeBatch(f2);
  b2.set(doc(f2, 'groups/g1/joins/guest2'), { code: 'CODE-G1', uid: 'guest2' });
  b2.update(doc(f2, 'groups/g1'), { participantsUIDs: arrayUnion('guest2', 'victim'), 'participants.guest2': 'confirmed', 'participants.victim': 'confirmed' });
  await assertFails(b2.commit());
});
test('brak list na /invites i brak odczytu cudzego dowodu', async () => {
  await assertFails(getDocs(collection(db('guest'), 'invites')));
  await assertSucceeds(getDoc(doc(db('guest'), 'invites/CODE-G1')));
  await assertFails(getDoc(doc(db('guest'), 'groups/g1/joins/inny')));
  await assertFails(getDoc(doc(db('guest'), 'groups/g1/secrets/invite')));
});
test('nie można zmienić innych pól ani przejąć grupy przy dołączeniu', async () => {
  const f = db('guest'); const b = writeBatch(f);
  b.set(doc(f, 'groups/g1/joins/guest'), { code: 'CODE-G1', uid: 'guest' });
  b.update(doc(f, 'groups/g1'), { participantsUIDs: arrayUnion('guest'), 'participants.guest': 'confirmed', authorUID: 'guest' });
  await assertFails(b.commit());
});
test('status inny niż confirmed odrzucony', async () => { await assertFails(join('guest', 'CODE-G1', 'g1', 'creator')); });
test('po losowaniu (niepuste matches) dołączenie odrzucone mimo state=draft', async () => {
  await admin((f) => updateDoc(doc(f, 'groups/g1'), { matches: { org: 'inv' } }));
  await assertFails(join('guest', 'CODE-G1'));
});
test('grupa z błędnie zapisanym state=drawn bez matches nadal przyjmuje dołączenie', async () => {
  await admin((f) => updateDoc(doc(f, 'groups/g1'), { state: 'drawn' }));
  await assertSucceeds(join('guest', 'CODE-G1'));
});
test('zaproszony przez organizatora potwierdza się bez duplikatu uid', async () => {
  await assertSucceeds(join('inv', 'CODE-G1'));
  const d = await members();
  assert.deepEqual(d.participantsUIDs, ['org', 'inv']);
  assert.equal(d.participants.inv, 'confirmed');
});
test('powtórne dołączenie tego samego konta odrzucone (bez duplikatu)', async () => {
  await assertSucceeds(join('guest', 'CODE-G1'));
  await assertFails(join('guest', 'CODE-G1'));
  assert.deepEqual((await members()).participantsUIDs, ['org', 'inv', 'guest']);
});
test('wyścig: dwa konta naraz - oba wchodzą, bez utraty zapisów', async () => {
  const r = await Promise.allSettled([join('a', 'CODE-G1'), join('b', 'CODE-G1')]);
  const ok = r.filter((x) => x.status === 'fulfilled').length;
  const d = await members();
  assert.equal(ok, 2);
  assert.equal(new Set(d.participantsUIDs).size, d.participantsUIDs.length);
  assert.deepEqual([...d.participantsUIDs].sort(), ['a', 'b', 'inv', 'org']);
});
test('wyścig: to samo konto dwa razy naraz - jeden uid', async () => {
  await Promise.allSettled([join('a', 'CODE-G1'), join('a', 'CODE-G1')]);
  assert.equal((await members()).participantsUIDs.filter((u) => u === 'a').length, 1);
});
test('wyścig: unieważnienie zaproszenia przez autora vs dołączenie - po usunięciu dołączenie odrzucone', async () => {
  await assertSucceeds(deleteDoc(doc(db('org'), 'invites/CODE-G1')));
  await assertFails(join('late', 'CODE-G1'));
});
test('stare konto z zalegającym dowodem nie wraca po odwołaniu zaproszenia', async () => {
  await assertSucceeds(join('guest', 'CODE-G1'));
  await admin((f) => updateDoc(doc(f, 'groups/g1'), { participantsUIDs: ['org', 'inv'], participants: { org: 'creator', inv: 'invited' } }));
  await assertSucceeds(deleteDoc(doc(db('org'), 'invites/CODE-G1')));
  const f = db('guest'); const b = writeBatch(f);
  b.update(doc(f, 'groups/g1'), { participantsUIDs: arrayUnion('guest'), 'participants.guest': 'confirmed' });
  await assertFails(b.commit());
});
test('autor wydaje nowy kod dla starej grupy (bez inviteCode lub ze starym kodem)', async () => {
  const f = db('org'); const b = writeBatch(f);
  b.set(doc(f, 'invites/NEW-OLD'), { groupId: 'old', authorUID: 'org', groupTitle: 'Stara', createdAt: 1 });
  b.set(doc(f, 'groups/old/secrets/invite'), { code: 'NEW-OLD' });
  await assertSucceeds(b.commit());
  await assertSucceeds(updateDoc(doc(f, 'groups/old'), { inviteCode: (await import('firebase/firestore')).deleteField() }));
  await assertSucceeds(join('guest', 'NEW-OLD', 'old'));
  await assertSucceeds(getDoc(doc(f, 'groups/old/secrets/invite')));
});
test('nie-autor nie wyda zaproszenia ani sekretu cudzej grupy; stary inviteCode nie wystarcza', async () => {
  await assertFails(setDoc(doc(db('guest'), 'invites/HACK'), { groupId: 'g1', authorUID: 'guest' }));
  await assertFails(setDoc(doc(db('guest'), 'invites/HACK2'), { groupId: 'g1', authorUID: 'org' }));
  await assertFails(setDoc(doc(db('guest'), 'groups/g1/secrets/invite'), { code: 'x' }));
  await assertFails(join('guest', 'OLD123', 'old'));
});
test('kod zaproszenia jest tworzony tylko raz (kolizja = odmowa)', async () => {
  await assertFails(setDoc(doc(db('org'), 'invites/CODE-G1'), { groupId: 'g2', authorUID: 'org', groupTitle: 'x' }));
});
test('/users: dostęp tylko do własnych danych, bez delete i podkolekcji', async () => {
  await assertSucceeds(setDoc(doc(db('u1'), 'users/u1'), { name: 'a' }));
  await assertSucceeds(getDoc(doc(db('u1'), 'users/u1')));
  await assertSucceeds(updateDoc(doc(db('u1'), 'users/u1'), { name: 'b' }));
  await assertFails(getDoc(doc(db('u2'), 'users/u1')));
  await assertFails(setDoc(doc(db('u2'), 'users/u1'), { name: 'x' }));
  await assertFails(deleteDoc(doc(db('u1'), 'users/u1')));
  await assertFails(setDoc(doc(db('u1'), 'users/u1/wishlists/g/items/i'), { n: 1 }));
});
test('autor nadal edytuje i usuwa grupę; uczestnik nie', async () => {
  await assertSucceeds(updateDoc(doc(db('org'), 'groups/g1'), { title: 'Nowy' }));
  await assertFails(updateDoc(doc(db('inv'), 'groups/g1'), { title: 'Nowy' }));
  await assertFails(deleteDoc(doc(db('inv'), 'groups/g1')));
  await assertSucceeds(deleteDoc(doc(db('org'), 'groups/g1')));
});
test('brak logowania odrzucony', async () => {
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'invites/CODE-G1')));
});

// ── atomowe tworzenie grupy ──
const createBatch = (uid, gid, code) => {
  const f = db(uid); const b = writeBatch(f);
  b.set(doc(f, `groups/${gid}`), { authorUID: uid, participantsUIDs: [uid], participants: { [uid]: 'creator' }, state: 'draft', title: 'N', matches: {}, inviteCode: '' });
  b.set(doc(f, `invites/${code}`), { groupId: gid, authorUID: uid, groupTitle: 'N' });
  b.set(doc(f, `groups/${gid}/secrets/invite`), { code });
  return b.commit();
};
test('tworzenie: grupa + zaproszenie + sekret w jednym batchu przechodzą', async () => {
  await assertSucceeds(createBatch('newbie', 'n1', 'NEWCODE1'));
  await assertSucceeds(getDoc(doc(db('newbie'), 'groups/n1/secrets/invite')));
  await assertSucceeds(join('guest', 'NEWCODE1', 'n1'));
});
test('tworzenie: kolizja kodu odrzuca CAŁY batch (brak osieroconej grupy), ponowna próba daje jedną grupę', async () => {
  await assertFails(createBatch('newbie', 'n1', 'CODE-G1'));
  assert.equal(await exists('groups/n1'), false);
  assert.equal(await exists('groups/n1/secrets/invite'), false);
  await assertSucceeds(createBatch('newbie', 'n1', 'FRESH-CODE'));
  assert.equal(await exists('groups/n1'), true);
  assert.deepEqual(await inviteIds('n1'), ['FRESH-CODE']);
});
test('tworzenie: zaproszenie/sekret cudzej grupy w batchu odrzucone', async () => {
  const f = db('evil'); const b = writeBatch(f);
  b.set(doc(f, 'invites/EVIL1'), { groupId: 'g1', authorUID: 'evil', groupTitle: 'x' });
  await assertFails(b.commit());
  const b2 = writeBatch(f);
  b2.set(doc(f, 'groups/g1/secrets/invite'), { code: 'EVIL1' });
  await assertFails(b2.commit());
});

// ── rotacja kodu ──
test('rotacja: nowy kod działa, stary odrzucony, stare zaproszenie usunięte atomowo', async () => {
  await assertSucceeds(rotate('org', 'g1', 'ROT-NEW'));
  assert.deepEqual(await inviteIds('g1'), ['ROT-NEW']);
  await assertFails(join('guest', 'CODE-G1'));
  await assertSucceeds(join('guest', 'ROT-NEW'));
});
test('rotacja: stary kod odrzucony nawet gdy dokument starego zaproszenia jeszcze istnieje', async () => {
  // symulacja zaległego zaproszenia: sekret wskazuje już nowy kod, stary dokument zostaje
  await admin((f) => setDoc(doc(f, 'groups/g1/secrets/invite'), { code: 'ROT-NEW' }));
  await admin((f) => setDoc(doc(f, 'invites/ROT-NEW'), { groupId: 'g1', authorUID: 'org', groupTitle: 'T' }));
  assert.equal(await exists('invites/CODE-G1'), true);
  await assertFails(join('guest', 'CODE-G1'));
  await assertSucceeds(join('guest', 'ROT-NEW'));
});
test('rotacja: nie-autor nie może rotować', async () => {
  await assertFails(rotate('guest', 'g1', 'HACK-NEW'));
  assert.deepEqual(await inviteIds('g1'), ['CODE-G1']);
});
test('rotacja: wyścig dwóch rotacji zostawia dokładnie jeden aktywny kod', async () => {
  await Promise.allSettled([rotate('org', 'g1', 'RACE-A'), rotate('org', 'g1', 'RACE-B')]);
  const ids = await inviteIds('g1');
  assert.equal(ids.length, 1);
  let secret; await admin(async (f) => { secret = (await getDoc(doc(f, 'groups/g1/secrets/invite'))).data().code; });
  assert.equal(ids[0], secret);
  await assertSucceeds(join('guest', secret));
});
test('stara grupa bez sekretu: dołączenie niemożliwe do czasu wydania kodu przez autora', async () => {
  await admin((f) => setDoc(doc(f, 'invites/ORPHAN'), { groupId: 'old', authorUID: 'org', groupTitle: 'S' }));
  await assertFails(join('guest', 'ORPHAN', 'old'));
});

test('zaproszony e-mailem dołącza kodem i ma jeden wpis (e-mail zastąpiony UID)', async () => {
  await admin(async (f) => {
    await setDoc(doc(f, 'groups/g3'), { authorUID: 'org', participantsUIDs: ['org', 'ala@example.com'], participants: { org: 'creator', 'ala@example.com': 'invited' }, state: 'draft', title: 'M', matches: {} });
    await setDoc(doc(f, 'groups/g3/secrets/invite'), { code: 'CODE-G3' });
    await setDoc(doc(f, 'invites/CODE-G3'), { groupId: 'g3', authorUID: 'org', groupTitle: 'M' });
  });
  const pending = env.authenticatedContext('pending', { email: 'ala@example.com', email_verified: false }).firestore();
  const rejected = writeBatch(pending);
  rejected.set(doc(pending, 'groups/g3/joins/pending'), { code: 'CODE-G3', uid: 'pending' });
  rejected.update(doc(pending, 'groups/g3'), { participantsUIDs: ['org', 'pending'], participants: { org: 'creator', pending: 'confirmed' } });
  await assertFails(rejected.commit());
  const f = env.authenticatedContext('ala', { email: 'ala@example.com', email_verified: true }).firestore();
  const b = writeBatch(f);
  b.set(doc(f, 'groups/g3/joins/ala'), { code: 'CODE-G3', uid: 'ala' });
  b.update(doc(f, 'groups/g3'), { participantsUIDs: ['org', 'ala'], participants: { org: 'creator', ala: 'confirmed' } });
  await assertSucceeds(b.commit());
  const d = await members('g3');
  assert.deepEqual(d.participantsUIDs, ['org', 'ala']);
  assert.equal(d.participants['ala@example.com'], undefined);
  // cudzy e-mail w tokenie: odrzucone
  await admin(async (ff) => { await setDoc(doc(ff, 'groups/g3'), { authorUID: 'org', participantsUIDs: ['org', 'ala@example.com'], participants: { org: 'creator', 'ala@example.com': 'invited' }, state: 'draft', title: 'M', matches: {} }); });
  const f2 = env.authenticatedContext('eve', { email: 'eve@example.com', email_verified: true }).firestore();
  const b2 = writeBatch(f2);
  b2.set(doc(f2, 'groups/g3/joins/eve'), { code: 'CODE-G3', uid: 'eve' });
  b2.update(doc(f2, 'groups/g3'), { participantsUIDs: ['org', 'eve'], participants: { org: 'creator', eve: 'confirmed' } });
  await assertFails(b2.commit());
});

test('zaproszony e-mailem z wielkimi literami w tokenie dołącza do znormalizowanego wpisu', async () => {
  await admin(async (f) => {
    await setDoc(doc(f, 'groups/g4'), { authorUID: 'org', participantsUIDs: ['org', 'ala.nowak@example.com'], participants: { org: 'creator', 'ala.nowak@example.com': 'invited' }, state: 'draft', title: 'M', matches: {} });
    await setDoc(doc(f, 'groups/g4/secrets/invite'), { code: 'CODE-G4' });
    await setDoc(doc(f, 'invites/CODE-G4'), { groupId: 'g4', authorUID: 'org', groupTitle: 'M' });
  });
  const f = env.authenticatedContext('ala2', { email: 'Ala.Nowak@Example.COM', email_verified: true }).firestore();
  const b = writeBatch(f);
  b.set(doc(f, 'groups/g4/joins/ala2'), { code: 'CODE-G4', uid: 'ala2' });
  b.update(doc(f, 'groups/g4'), { participantsUIDs: ['org', 'ala2'], participants: { org: 'creator', ala2: 'confirmed' } });
  await assertSucceeds(b.commit());
  const d = await members('g4');
  assert.deepEqual(d.participantsUIDs, ['org', 'ala2']);
  assert.equal(d.participants['ala.nowak@example.com'], undefined);
});
