import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, updateDoc, getDoc, arrayUnion, deleteDoc } from 'firebase/firestore';

let env;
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
  await env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore();
    await setDoc(doc(f, 'groups/g1'), {
      authorUID: 'org', participantsUIDs: ['org'], participants: { org: 'confirmed' },
      inviteCode: 'ABC123', state: 'draft', title: 'T',
    });
    await setDoc(doc(f, 'groups/g2'), {
      authorUID: 'org', participantsUIDs: ['org'], participants: { org: 'confirmed' },
      inviteCode: 'ZZZ999', state: 'draft', title: 'Other',
    });
  });
});

let cache = new Map();
const db = (uid) => { if (!cache.has(uid)) cache.set(uid, env.authenticatedContext(uid).firestore()); return cache.get(uid); };
const join = (uid, g = 'g1') =>
  updateDoc(doc(db(uid), `groups/${g}`), {
    participantsUIDs: arrayUnion(uid), [`participants.${uid}`]: 'confirmed',
  });

test('drugie konto z poprawnym kodem dołącza', async () => {
  await assertSucceeds(join('guest'));
  let data;
  await env.withSecurityRulesDisabled(async (c) => { data = (await getDoc(doc(c.firestore(), 'groups/g1'))).data(); });
  assert.deepEqual(data.participantsUIDs, ['org', 'guest']);
  assert.equal(data.participants.guest, 'confirmed');
});
test('brak logowania odrzucony', async () => {
  await assertFails(updateDoc(doc(env.unauthenticatedContext().firestore(), 'groups/g1'), { title: 'x' }));
});
test('powtórne dołączenie odrzucone (bez duplikatu)', async () => {
  await assertSucceeds(join('guest'));
  await assertFails(join('guest'));
});
test('nie można dodać cudzego uid', async () => {
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), {
    participantsUIDs: arrayUnion('victim'), 'participants.victim': 'confirmed' }));
});
test('nie można zmienić innych pól ani przejąć grupy', async () => {
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), {
    participantsUIDs: arrayUnion('guest'), 'participants.guest': 'confirmed', authorUID: 'guest' }));
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), { title: 'hack' }));
});
test('organizator nadal może edytować i usuwać', async () => {
  await assertSucceeds(updateDoc(doc(db('org'), 'groups/g1'), { title: 'Nowy' }));
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), { title: 'Nowy' }));
  await assertFails(deleteDoc(doc(db('guest'), 'groups/g1')));
  await assertSucceeds(deleteDoc(doc(db('org'), 'groups/g1')));
});
test('nie można dołączyć do wylosowanej grupy', async () => {
  await env.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), 'groups/g1'), { state: 'drawn' }));
  await assertFails(join('guest'));
});
test('nie można wpisać siebie ze statusem innym niż confirmed', async () => {
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), { participantsUIDs: arrayUnion('guest'), 'participants.guest': 'admin' }));
});
test('uczestnik nie może usunąć innych ani losować', async () => {
  await assertSucceeds(join('guest'));
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), { participantsUIDs: ['guest'] }));
  await assertFails(updateDoc(doc(db('guest'), 'groups/g1'), { matches: { guest: 'org' } }));
});
