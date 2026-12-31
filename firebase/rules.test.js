import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, setDoc } from 'firebase/firestore';

// What the app writes, by path under the person's own record.
const records = {
  'logs/a': { title: 'Study', year: 2027, position: 1 },
  'logs/a/days/2027-01-04': {
    color: '5EAD42',
    score: 10,
    note: 'n'.repeat(2000),
    tags: Array(10).fill('t'),
    updatedAt: '2027-01-04T09:00:00Z',
  },
  'activities/gym': { name: 'Gym', remindAt: '09:00', remindOn: { 6: '10:30', 7: null } },
  'routines/2027-01-04': { days: { 1: ['gym'] } },
  'routineDays/2027-01-04': { done: { gym: true } },
  'tasks/passport': { name: 'Renew passport', level: 'hard', day: '2027-01-03', remindAt: '18:30', position: 1, doneOn: '2027-01-04' },
  'focusDays/2027-01-04': { sessions: { 1: { minutes: 25, activityId: null } } },
  'profile/score': { deletedDays: 2 },
  'profile/focus': { focus: 25, rest: 5 },
  'profile/camp': { away: ['fox', 'owl'], bought: { castle: 100 }, looks: { home: 'castle' } },
  'profile/me': { looks: { hair: 'curly', hat: 'turban', hatColor: '12AB34' } },
  'timer/current': { startedAt: 1, focus: 25, rest: 5, activityId: null },
};

let env;
let me;
let other;
let nobody;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-habeat',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
  });
  me = env.authenticatedContext('me').firestore();
  other = env.authenticatedContext('other').firestore();
  nobody = env.unauthenticatedContext().firestore();
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

test('people can keep every kind of record', async () => {
  for (const [path, data] of Object.entries(records)) {
    const mine = doc(me, `users/me/${path}`);
    await assertSucceeds(setDoc(mine, data, { merge: true }));
    await assertSucceeds(getDoc(mine));
    await assertSucceeds(getDocs(collection(me, mine.parent.path)));
    await assertSucceeds(deleteDoc(mine));
  }
});

test("nobody can reach another person's records", async () => {
  for (const [path, data] of Object.entries(records)) {
    await setDoc(doc(me, `users/me/${path}`), data);
    for (const db of [other, nobody]) {
      const theirs = doc(db, `users/me/${path}`);
      await assertFails(getDoc(theirs));
      await assertFails(getDocs(collection(db, theirs.parent.path)));
      await assertFails(setDoc(theirs, data));
      await assertFails(deleteDoc(theirs));
    }
  }
});

test('oversized and unknown data is refused', async () => {
  const day = doc(me, 'users/me/logs/a/days/2027-01-04');
  await assertFails(setDoc(day, { note: 'n'.repeat(2001) }));
  await assertFails(setDoc(day, { tags: Array(11).fill('t') }));
  for (const score of [0, 11, 7.5, '7']) {
    await assertFails(setDoc(day, { score }));
  }
  await assertSucceeds(setDoc(day, { score: null }));
  await assertFails(setDoc(day, { extra: 1 }));
  await assertFails(setDoc(doc(me, 'users/me/logs/a'), { title: 't'.repeat(101) }));
  await assertFails(setDoc(doc(me, 'users/me/profile/camp'), { away: Array(101).fill('a') }));
  const many = Object.fromEntries(Array.from({ length: 101 }, (_, i) => [`a${i}`, 1]));
  await assertFails(setDoc(doc(me, 'users/me/profile/camp'), { bought: many }));
  await assertFails(setDoc(doc(me, 'users/me/profile/camp'), { looks: many }));
  const gym = doc(me, 'users/me/activities/gym');
  await assertSucceeds(setDoc(gym, { name: 'Gym', remindAt: null }));
  await assertFails(setDoc(gym, { name: 'Gym', remindAt: '9:00' }));
  const task = doc(me, 'users/me/tasks/a');
  const passport = { name: 'Renew passport', level: 'hard', day: '2027-01-04', position: 1 };
  for (const wrong of [
    { name: 'n'.repeat(101) },
    { level: 'epic' },
    { position: '1' },
    { day: null },
    { remindAt: '24:00' },
    { remindAt: 9 },
    { doneOn: 'today' },
    { extra: 1 },
  ]) {
    await assertFails(setDoc(task, { ...passport, ...wrong }));
  }
  await assertSucceeds(setDoc(task, passport));
  await assertSucceeds(setDoc(task, { doneOn: '2027-01-04' }, { merge: true }));
  await assertSucceeds(setDoc(task, { doneOn: null }, { merge: true }));
  await assertFails(setDoc(doc(me, 'users/me/elsewhere/a'), { a: 1 }));
  await assertFails(setDoc(doc(me, 'shared/a'), { a: 1 }));
});
