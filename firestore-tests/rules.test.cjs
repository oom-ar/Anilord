// Anilord — Firestore security rules tests.
//
// Runs against the Firestore emulator through
// `npm test` in this folder (firebase emulators:exec). Every rule is asserted
// in both directions: what must be allowed and what must be denied.
'use strict';

const { after, before, beforeEach, describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const {
  Timestamp,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} = require('firebase/firestore');

const PROJECT_ID = 'demo-anilord';
const DAY_MS = 24 * 60 * 60 * 1000;
const YEAR_MS = 365 * DAY_MS;

let testEnv;

const alice = () =>
  testEnv.authenticatedContext('alice', {
    email: 'alice@example.com',
    email_verified: true,
  });
const bob = () =>
  testEnv.authenticatedContext('bob', {
    email: 'bob@example.com',
    email_verified: true,
  });
const unverified = () =>
  testEnv.authenticatedContext('carol', {
    email: 'carol@example.com',
    email_verified: false,
  });
const anonymous = () => testEnv.unauthenticatedContext();

const aliceDb = () => alice().firestore();
const bobDb = () => bob().firestore();

const born = (years) =>
  Timestamp.fromDate(new Date(Date.now() - years * YEAR_MS));

/**
 * A timestamp that came from the client clock, never from the server. It is a
 * minute in the past on purpose: a client value taken at "now" can match the
 * emulator's request.time to the millisecond, the rule then accepts it, and
 * the test fails with "Expected request to fail, but it succeeded."
 */
const clientTime = () => Timestamp.fromMillis(Date.now() - 60 * 1000);

/** The exact minimal document registration/Google writes. */
function minimalProfile(overrides = {}) {
  return {
    displayName: '',
    username: '',
    email: 'alice@example.com',
    providers: ['email'],
    syncEnabled: true,
    profileComplete: false,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

async function createMinimal(db, data = minimalProfile(), uid = 'alice') {
  return setDoc(doc(db, `users/${uid}`), data);
}

/**
 * Completes a profile atomically: all required fields plus the handle claim.
 */
async function completeProfile(
  db,
  {
    uid = 'alice',
    username = 'alice1',
    displayName = 'Alice',
    years = 20,
    country = 'SA',
  } = {},
) {
  const batch = writeBatch(db);
  batch.set(doc(db, `usernames/${username}`), {
    uid,
    createdAt: serverTimestamp(),
  });
  batch.update(doc(db, `users/${uid}`), {
    displayName,
    username,
    birthDate: born(years),
    age: years,
    country,
    profileComplete: true,
    updatedAt: serverTimestamp(),
  });
  return batch.commit();
}

/** Creates a complete profile ready for tests. */
async function seedComplete(db, uid = 'alice') {
  await createMinimal(db, minimalProfile(), uid);
  await completeProfile(db, { uid });
}

function animeRef() {
  return { sourceId: 's', key: 'k', path: null };
}

function episodeRef() {
  return { sourceId: 's', animeKey: 'k', key: 'ep', animePath: null };
}

function libraryEntry(overrides = {}) {
  return {
    animeRef: animeRef(),
    snapshot: {
      ref: animeRef(),
      title: 'One Piece',
      alternativeTitle: null,
      coverUrl: 'https://example.com/a.jpg',
      bannerUrl: null,
      genres: ['Action'],
      rating: 8.5,
      status: null,
      type: null,
      year: 1999,
      totalEpisodes: 1000,
      dubbed: false,
    },
    section: 'watching',
    addedAt: new Date().toISOString(),
    schemaVersion: 1,
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function libraryTombstone(overrides = {}) {
  return {
    deleted: true,
    animeRef: animeRef(),
    schemaVersion: 1,
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function progressDoc(overrides = {}) {
  return {
    animeRef: animeRef(),
    episodeRef: episodeRef(),
    episodeNumber: 1,
    positionMs: 120000,
    durationMs: 1440000,
    isWatched: false,
    animeTitle: 'One Piece',
    coverUrl: '',
    schemaVersion: 1,
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function progressTombstone(overrides = {}) {
  return {
    deleted: true,
    episodeRef: episodeRef(),
    schemaVersion: 1,
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function statsDoc(overrides = {}) {
  return {
    date: '2026-12-20T00:00:00.000',
    watchedSeconds: 600,
    episodes: 1,
    animeSeconds: {},
    genreSeconds: {},
    hourSeconds: Array(24).fill(0),
    schemaVersion: 1,
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function settingsDoc(overrides = {}) {
  return {
    values: {
      'appearance.themeMode': 'dark',
      'appearance.amoledBlack': true,
      'appearance.cardLayout': 'grid',
      'appearance.textScale': 'normal',
      'appearance.digits': 'western',
      'appearance.density': 'comfortable',
      'appearance.locale': 'ar',
      'settings.contentKinds': '["tv","movie"]',
      'settings.adultContent': false,
      'library.sort': 'recent',
      'library.sortAscending': false,
      'library.continueHidden': ['opaque-ref-1'],
      'explore.recentSearches': ['one piece'],
      'player.preferences': '{"quality":"auto"}',
      'player.animeOptions': '{"k":{"source":1}}',
      'player.serverScores': '{"s":1}',
      'search.vocab.safe': '["one piece"]',
      'search.vocab.adult': '[]',
    },
    schemaVersion: 1,
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { host: '127.0.0.1', port: 8080 },
  });
  testEnv.clearFirestore();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

describe('users/{uid} profile document', () => {
  it('lets the owner create the minimal profile and read it', async () => {
    const db = aliceDb();
    await assertSucceeds(createMinimal(db));
    await assertSucceeds(getDoc(doc(db, 'users/alice')));
  });

  it('denies another user and an anonymous reader', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    await assertFails(getDoc(doc(bobDb(), 'users/alice')));
    await assertFails(updateDoc(doc(bobDb(), 'users/alice'), { displayName: 'Hijack', updatedAt: serverTimestamp() }));
    await assertFails(getDoc(doc(anonymous().firestore(), 'users/alice')));
    await assertFails(setDoc(doc(anonymous().firestore(), 'users/alice'), minimalProfile()));
  });

  it('refuses a client clock for createdAt/updatedAt', async () => {
    await assertFails(
      createMinimal(
        aliceDb(),
        minimalProfile({
          createdAt: clientTime(),
          updatedAt: clientTime(),
        }),
      ),
    );
  });

  it('keeps createdAt immutable and updatedAt at server time', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        createdAt: Timestamp.fromDate(new Date(0)),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        displayName: 'Client clock',
        updatedAt: clientTime(),
      }),
    );
  });

  it('rejects a forged or changed email', async () => {
    await assertFails(createMinimal(aliceDb(), minimalProfile({ email: 'forged@example.com' })));
    await assertSucceeds(createMinimal(aliceDb()));
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        email: 'forged@example.com',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(completeProfile(aliceDb()));
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        email: 'other@example.com',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('accepts the verified Auth address after an email change', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    await assertSucceeds(completeProfile(aliceDb()));
    // A verified token for the new address may sync it to the profile.
    const newAddress = testEnv.authenticatedContext('alice', {
      email: 'new@example.com',
      email_verified: true,
    }).firestore();
    await assertSucceeds(
      updateDoc(doc(newAddress, 'users/alice'), {
        email: 'new@example.com',
        updatedAt: serverTimestamp(),
      }),
    );
    // An unverified token cannot move the profile address.
    const veryNew = testEnv.authenticatedContext('alice', {
      email: 'newer@example.com',
      email_verified: false,
    }).firestore();
    await assertFails(
      updateDoc(doc(veryNew, 'users/alice'), {
        email: 'newer@example.com',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('refuses a complete profile at creation and refuses skipping fields', async () => {
    const db = aliceDb();
    await assertFails(
      createMinimal(db, minimalProfile({ profileComplete: true })),
    );
    await assertFails(
      createMinimal(db, minimalProfile({ username: 'alice1', profileComplete: false })),
    );
    await assertSucceeds(createMinimal(db));

    // Trying to flip complete with missing birth date/country.
    await assertFails(
      updateDoc(doc(db, 'users/alice'), {
        displayName: 'Alice',
        username: 'alice1',
        profileComplete: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(db, 'users/alice'), {
        displayName: '',
        birthDate: born(20),
        age: 20,
        country: 'SA',
        profileComplete: true,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('accepts the atomic completion transaction and rejects bad ages/countries', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    await assertFails(
      completeProfile(aliceDb(), { years: 12 }),
    );
    await assertFails(
      completeProfile(aliceDb(), { country: 'sa' }),
    );
    await assertFails(
      completeProfile(aliceDb(), { username: 'A' }),
    );
    await assertSucceeds(completeProfile(aliceDb()));
    await assertSucceeds(getDoc(doc(aliceDb(), 'users/alice')));
  });

  it('keeps birth date and country immutable once set', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    await assertFails(
      updateDoc(doc(db, 'users/alice'), {
        birthDate: born(30),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(db, 'users/alice'), {
        country: 'EG',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        preferredLanguage: 'ar',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('enforces the one-change-per-7-days username cooldown and frees the old handle', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();

    // A rename that does not release the old handle is refused.
    await assertFails(
      writeBatch(db)
        .set(doc(db, 'usernames/alice2'), { uid: 'alice', createdAt: serverTimestamp() })
        .update(doc(db, 'users/alice'), {
          username: 'alice2',
          usernameChangedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        })
        .commit(),
    );

    // Correct rename: claim new, release old, stamp the change.
    await assertSucceeds(
      writeBatch(db)
        .set(doc(db, 'usernames/alice2'), { uid: 'alice', createdAt: serverTimestamp() })
        .delete(doc(db, 'usernames/alice1'))
        .update(doc(db, 'users/alice'), {
          username: 'alice2',
          usernameChangedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        })
        .commit(),
    );

    // A second rename inside 7 days is refused even with server time.
    await assertFails(
      writeBatch(db)
        .set(doc(db, 'usernames/alice3'), { uid: 'alice', createdAt: serverTimestamp() })
        .delete(doc(db, 'usernames/alice2'))
        .update(doc(db, 'users/alice'), {
          username: 'alice3',
          usernameChangedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        })
        .commit(),
    );

    // A forged client stamp is refused too.
    await assertFails(
      writeBatch(db)
        .set(doc(db, 'usernames/alice3'), { uid: 'alice', createdAt: serverTimestamp() })
        .delete(doc(db, 'usernames/alice2'))
        .update(doc(db, 'users/alice'), {
          username: 'alice3',
          usernameChangedAt: Timestamp.fromDate(new Date(0)),
          updatedAt: serverTimestamp(),
        })
        .commit(),
    );

    // Seed a change 8 days ago: the next rename is allowed.
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'users/alice'), {
        usernameChangedAt: Timestamp.fromDate(new Date(Date.now() - 8 * DAY_MS)),
      });
    });
    await assertSucceeds(
      writeBatch(db)
        .set(doc(db, 'usernames/alice3'), { uid: 'alice', createdAt: serverTimestamp() })
        .delete(doc(db, 'usernames/alice2'))
        .update(doc(db, 'users/alice'), {
          username: 'alice3',
          usernameChangedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        })
        .commit(),
    );
  });

  it('enforces the one-change-per-24-hours display name cooldown', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        displayName: 'Alice A.',
        displayNameChangedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(db, 'users/alice'), {
        displayName: 'Alice B.',
        displayNameChangedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(db, 'users/alice'), {
        displayName: 'Alice B.',
        displayNameChangedAt: Timestamp.fromDate(new Date(0)),
        updatedAt: serverTimestamp(),
      }),
    );
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'users/alice'), {
        displayNameChangedAt: Timestamp.fromDate(new Date(Date.now() - 25 * 60 * 60 * 1000)),
      });
    });
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        displayName: 'Alice B.',
        displayNameChangedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('forbids setting a change stamp when the value did not change', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        displayNameChangedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('usernames/{username} claims', () => {
  it('allows claiming a free handle only with the completing profile', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    await assertSucceeds(completeProfile(aliceDb()));
    await assertSucceeds(getDoc(doc(aliceDb(), 'usernames/alice1')));
  });

  it('treats an existing handle as taken', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = bobDb();
    await assertSucceeds(createMinimal(db, minimalProfile({ email: 'bob@example.com', providers: ['google'] }), 'bob'));
    const batch = writeBatch(db);
    batch.set(doc(db, 'usernames/alice1'), { uid: 'bob', createdAt: serverTimestamp() });
    batch.update(doc(db, 'users/bob'), {
      displayName: 'Bob',
      username: 'alice1',
      birthDate: born(20),
      age: 20,
      country: 'SA',
      profileComplete: true,
      updatedAt: serverTimestamp(),
    });
    await assertFails(batch.commit());
  });

  it('rejects a claim that does not match the profile username', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    const db = aliceDb();
    const batch = writeBatch(db);
    batch.set(doc(db, 'usernames/someone-else'), { uid: 'alice', createdAt: serverTimestamp() });
    batch.update(doc(db, 'users/alice'), {
      displayName: 'Alice',
      username: 'alice1',
      birthDate: born(20),
      age: 20,
      country: 'SA',
      profileComplete: true,
      updatedAt: serverTimestamp(),
    });
    await assertFails(batch.commit());
  });

  it('rejects a claim on behalf of another user', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    await assertSucceeds(createMinimal(bobDb(), minimalProfile({ email: 'bob@example.com' }), 'bob'));
    await assertFails(
      setDoc(doc(bobDb(), 'usernames/bobby'), {
        uid: 'alice',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('lets a user check a free handle but hides who owns another one', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    // A free handle reads as a missing document, never as a denied read.
    await assertSucceeds(getDoc(doc(bobDb(), 'usernames/free1')));
    // Another account's claim cannot be read: its uid stays private.
    await assertFails(getDoc(doc(bobDb(), 'usernames/alice1')));
    // The owner still reads their own claim.
    const ownDoc = await getDoc(doc(aliceDb(), 'usernames/alice1'));
    assert.strictEqual(ownDoc.exists(), true);
    assert.strictEqual(ownDoc.data().uid, 'alice');
  });

  it('never lists handles and never updates one', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    await assertFails(getDocs(collection(aliceDb(), 'usernames')));
    await assertFails(getDocs(collection(anonymous().firestore(), 'usernames')));
    await assertFails(
      updateDoc(doc(aliceDb(), 'usernames/alice1'), {
        uid: 'alice',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('only lets the owner delete a handle, and not while it is still active', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    await assertFails(deleteDoc(doc(bobDb(), 'usernames/alice1')));
    // Deleting the active handle while the profile still points at it fails.
    await assertFails(deleteDoc(doc(aliceDb(), 'usernames/alice1')));
    // Deleting profile + handle together (account deletion) succeeds.
    const db = aliceDb();
    await assertSucceeds(
      writeBatch(db)
        .delete(doc(db, 'usernames/alice1'))
        .delete(doc(db, 'users/alice'))
        .commit(),
    );
    await assertSucceeds(getDoc(doc(db, 'usernames/alice1')));
  });
});

describe('email verification gate', () => {
  it('lets an unverified account complete its profile and handle', async () => {
    const db = unverified().firestore();
    await assertSucceeds(
      createMinimal(db, minimalProfile({ email: 'carol@example.com' }), 'carol'),
    );
    await assertSucceeds(
      completeProfile(db, { uid: 'carol', username: 'carol1', displayName: 'Carol' }),
    );
  });

  it('denies sync data to an unverified account', async () => {
    const db = unverified().firestore();
    await assertFails(
      setDoc(doc(db, 'users/carol/library/one-piece'), libraryEntry()),
    );
  });

  it('allows sync data to a verified owner only', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    await assertSucceeds(
      setDoc(doc(aliceDb(), 'users/alice/library/one-piece'), libraryEntry()),
    );
    await assertFails(getDoc(doc(bobDb(), 'users/alice/library/one-piece')));
    await assertFails(
      setDoc(doc(aliceDb(), 'users/bob/library/one-piece'), libraryEntry()),
    );
    await assertFails(deleteDoc(doc(bobDb(), 'users/alice/library/one-piece')));
  });
});

describe('sync collections schema', () => {
  it('accepts valid library entries and tombstones, and rejects invalid ones', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    const path = (id) => doc(db, `users/alice/library/${id}`);
    await assertSucceeds(setDoc(path('one-piece'), libraryEntry()));
    await assertSucceeds(setDoc(path('removed'), libraryTombstone()));
    // Tombstone must be deleted: true.
    await assertFails(setDoc(path('bad1'), libraryTombstone({ deleted: false })));
    // Unknown key.
    await assertFails(setDoc(path('bad2'), libraryEntry({ extra: 'x' })));
    // Wrong section.
    await assertFails(setDoc(path('bad3'), libraryEntry({ section: 'hidden' })));
    // Client clock.
    await assertFails(
      setDoc(path('bad4'), libraryEntry({ updatedAt: clientTime() })),
    );
    // Oversized title.
    await assertFails(
      setDoc(
        path('bad5'),
        libraryEntry({
          snapshot: { ...libraryEntry().snapshot, title: 'x'.repeat(301) },
        }),
      ),
    );
    // Unknown snapshot key.
    await assertFails(
      setDoc(
        path('bad6'),
        libraryEntry({ snapshot: { ...libraryEntry().snapshot, extra: true } }),
      ),
    );
  });

  it('accepts valid progress and tombstones, and rejects invalid ones', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    const path = (id) => doc(db, `users/alice/progress/${id}`);
    await assertSucceeds(setDoc(path('p1'), progressDoc()));
    await assertSucceeds(setDoc(path('p2'), progressTombstone()));
    await assertFails(setDoc(path('bad1'), progressDoc({ positionMs: -1 })));
    await assertFails(setDoc(path('bad2'), progressDoc({ isWatched: 'yes' })));
    await assertFails(setDoc(path('bad3'), progressDoc({ extra: 1 })));
    await assertFails(
      setDoc(path('bad4'), progressDoc({ updatedAt: clientTime() })),
    );
    await assertFails(setDoc(path('bad5'), progressTombstone({ episodeRef: {} })));
  });

  it('accepts valid stats and settings and rejects invalid shapes', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    const stats = (day) => doc(db, `users/alice/stats/${day}`);
    await assertSucceeds(setDoc(stats('2026-12-20'), statsDoc()));
    await assertFails(setDoc(stats('not-a-day'), statsDoc()));
    await assertFails(setDoc(stats('2026-12-21'), statsDoc({ hourSeconds: Array(23).fill(0) })));
    await assertFails(setDoc(stats('2026-12-22'), statsDoc({ episodes: -1 })));
    await assertFails(setDoc(stats('2026-12-23'), statsDoc({ deleted: true })));
    await assertFails(
      setDoc(stats('2026-12-24'), statsDoc({ updatedAt: clientTime() })),
    );

    const settings = doc(db, 'users/alice/settings/app');
    await assertSucceeds(setDoc(settings, settingsDoc()));
    await assertFails(setDoc(settings, settingsDoc({ extra: true })));
    await assertFails(setDoc(settings, settingsDoc({ values: 'not-a-map' })));
    const big = {};
    for (let i = 0; i < 151; i += 1) big[`k${i}`] = i;
    await assertFails(setDoc(settings, settingsDoc({ values: big })));
    await assertFails(
      setDoc(doc(db, 'users/alice/settings/other'), settingsDoc()),
    );
  });

  it('denies writes to other subcollections including old ones', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    await assertFails(setDoc(doc(db, 'users/alice/searches/x'), { q: 'x' }));
    await assertFails(setDoc(doc(db, 'users/alice/notifications/x'), { title: 'x' }));
    await assertFails(getDoc(doc(db, 'users/alice/searches/x')));
  });
});

describe('avatar and clock documents', () => {
  it('accepts a server clock document only with server time', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    const db = aliceDb();
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/meta/clock'), { updatedAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/clock'), {
        updatedAt: clientTime(),
      }),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'users/alice/meta/clock'), { updatedAt: serverTimestamp() }),
    );
  });

  it('accepts a compressed image and refuses oversized or extra fields', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    const db = aliceDb();
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/meta/avatar'), {
        data: 'data:image/jpeg;base64,AAAA',
        contentType: 'image/jpeg',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/avatar'), {
        data: 'x'.repeat(55001),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/avatar'), {
        data: 'data:image/jpeg;base64,AAAA',
        updatedAt: serverTimestamp(),
        extra: true,
      }),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'users/alice/meta/avatar'), {
        data: 'data:image/jpeg;base64,AAAA',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/other'), { data: 'x', updatedAt: serverTimestamp() }),
    );
  });
});

describe('consent, devices and wipe markers', () => {
  const DEVICE = 'device_abcdefghijklmnop12';
  function deviceDoc(overrides = {}) {
    return {
      name: 'Phone',
      platform: 'android',
      appVersion: '1.0.0',
      lastActiveAt: serverTimestamp(),
      signedOut: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...overrides,
    };
  }
  function wipeDoc(overrides = {}) {
    return {
      libraryAt: serverTimestamp(),
      progressAt: serverTimestamp(),
      statsAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...overrides,
    };
  }

  it('accepts only a server-stamped terms version from the owner', async () => {
    await assertSucceeds(createMinimal(aliceDb()));
    const db = aliceDb();
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/meta/consent'), {
        termsVersion: '1',
        acceptedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/meta/consent'), {
        termsVersion: '2',
        acceptedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/consent'), {
        termsVersion: '1',
        acceptedAt: clientTime(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/consent'), {
        termsVersion: '1',
        acceptedAt: serverTimestamp(),
        extra: true,
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/consent'), { termsVersion: '' , acceptedAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'users/alice/meta/consent'), {
        termsVersion: '1',
        acceptedAt: serverTimestamp(),
      }),
    );
  });

  it('accepts wipe markers only with four server-stamped fields', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/meta/wipes'), wipeDoc()),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/wipes'), wipeDoc({ updatedAt: clientTime() })),
    );
    const { statsAt, ...missing } = wipeDoc();
    await assertFails(
      setDoc(doc(db, 'users/alice/meta/wipes'), missing),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'users/alice/meta/wipes'), wipeDoc()),
    );
    await assertFails(
      setDoc(doc(unverified().firestore(), 'users/carol/meta/wipes'), wipeDoc()),
    );
  });

  it('accepts device documents from the owner only and locks sign-out', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    const ref = doc(db, `users/alice/devices/${DEVICE}`);
    await assertSucceeds(setDoc(ref, deviceDoc()));
    await assertSucceeds(
      updateDoc(ref, { signedOut: true, signedOutAt: serverTimestamp(), updatedAt: serverTimestamp() }),
    );
    // A signed-out device cannot clear its own flag.
    await assertFails(
      updateDoc(ref, { signedOut: false, updatedAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/devices/short'), deviceDoc()),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/devices/device_abcdefghijklmnop99'), deviceDoc({ name: 'x'.repeat(61) })),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/devices/device_abcdefghijklmnop98'), deviceDoc({ extra: true })),
    );
    await assertFails(
      setDoc(doc(bobDb(), `users/alice/devices/${DEVICE}`), deviceDoc()),
    );
    await assertFails(
      updateDoc(doc(bobDb(), `users/alice/devices/${DEVICE}`), { signedOut: true, updatedAt: serverTimestamp() }),
    );
  });
});

describe('reports', () => {
  it('accepts a well-formed report and refuses the rest', async () => {
    const db = aliceDb();
    await assertSucceeds(
      setDoc(doc(db, 'reports/r1'), {
        type: 'playback',
        note: 'The episode stopped.',
        uid: 'alice',
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(setDoc(doc(db, 'reports/r2'), { note: 'missing type' }));
    await assertFails(
      setDoc(doc(db, 'reports/r3'), {
        type: 'playback',
        note: 'x'.repeat(501),
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'reports/r4'), {
        type: 'playback',
        uid: 'bob',
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'reports/r5'), {
        type: 'playback',
        createdAt: serverTimestamp(),
        extra: true,
      }),
    );
    await assertFails(getDoc(doc(db, 'reports/r1')));
    await assertFails(
      setDoc(doc(anonymous().firestore(), 'reports/r6'), {
        type: 'playback',
        createdAt: serverTimestamp(),
      }),
    );
  });
});

describe('AUTH-01 missing-document completion', () => {
  it('creates a fully completed profile when the handle is reserved in the same batch', async () => {
    const db = aliceDb();
    const batch = writeBatch(db);
    batch.set(doc(db, 'usernames/alice1'), {
      uid: 'alice',
      createdAt: serverTimestamp(),
    });
    batch.set(doc(db, 'users/alice'), {
      displayName: 'Alice',
      username: 'alice1',
      email: 'alice@example.com',
      birthDate: born(20),
      age: 20,
      country: 'SA',
      providers: ['email'],
      syncEnabled: true,
      profileComplete: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
    await assertSucceeds(getDoc(doc(db, 'users/alice')));
  });

  it('refuses completed creation without a reserved handle or with a foreign handle', async () => {
    const db = aliceDb();
    const completed = {
      displayName: 'Alice',
      username: 'alice1',
      email: 'alice@example.com',
      birthDate: born(20),
      age: 20,
      country: 'SA',
      providers: ['email'],
      syncEnabled: true,
      profileComplete: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
    await assertFails(setDoc(doc(db, 'users/alice'), completed));

    const batchNoHandle = writeBatch(db);
    batchNoHandle.set(doc(db, 'users/alice'), completed);
    await assertFails(batchNoHandle.commit());

    await seedComplete(aliceDb());
    const bob = bobDb();
    const batchTaken = writeBatch(bob);
    batchTaken.set(doc(bob, 'usernames/alice1'), {
      uid: 'bob',
      createdAt: serverTimestamp(),
    });
    batchTaken.set(doc(bob, 'users/bob'), {
      ...completed,
      email: 'bob@example.com',
    });
    await assertFails(batchTaken.commit());
  });

  it('still refuses an incomplete or malformed completed creation', async () => {
    const db = aliceDb();
    const batch = writeBatch(db);
    batch.set(doc(db, 'usernames/alice1'), {
      uid: 'alice',
      createdAt: serverTimestamp(),
    });
    batch.set(doc(db, 'users/alice'), {
      displayName: 'Alice',
      username: 'alice1',
      email: 'alice@example.com',
      birthDate: born(12),
      age: 12,
      country: 'SA',
      providers: ['email'],
      syncEnabled: true,
      profileComplete: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await assertFails(batch.commit());
  });
});

describe('AUTH-02 legacy avatarUrl transition', () => {
  async function seedLegacy() {
    await seedComplete(aliceDb());
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'users/alice'), {
        avatarUrl: 'data:image/jpeg;base64,AAAA',
      });
    });
  }

  it('accepts an update that keeps the legacy avatar unchanged', async () => {
    await seedLegacy();
    await assertSucceeds(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        preferredLanguage: 'en',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('accepts the one-time migration that deletes the legacy avatar', async () => {
    await seedLegacy();
    await assertSucceeds(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        avatarUrl: deleteField(),
        preferredLanguage: 'ar',
        updatedAt: serverTimestamp(),
      }),
    );
    const snap = await getDoc(doc(aliceDb(), 'users/alice'));
    assert.strictEqual(snap.data().avatarUrl, undefined);
  });

  it('rejects changing the avatarUrl in place and rejects it on create', async () => {
    await seedLegacy();
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        avatarUrl: 'data:image/jpeg;base64,BBBB',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        avatarUrl: 'x'.repeat(55001),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      createMinimal(aliceDb(), minimalProfile({ avatarUrl: 'data:image/jpeg;base64,AAAA' })),
    );
  });
});

describe('AUTH-03 deletion marker and handle release', () => {
  it('accepts the deletionPending marker on the owned profile', async () => {
    await seedComplete(aliceDb());
    await assertSucceeds(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        deletionPending: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(aliceDb(), 'users/alice'), {
        deletionPending: false,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('requires deleting the handle in the same batch as the profile', async () => {
    await assertSucceeds(seedComplete(aliceDb()));
    const db = aliceDb();
    await assertFails(deleteDoc(doc(db, 'users/alice')));
    await assertFails(writeBatch(db).delete(doc(db, 'users/alice')).commit());
    await assertSucceeds(
      writeBatch(db)
        .delete(doc(db, 'usernames/alice1'))
        .delete(doc(db, 'users/alice'))
        .commit(),
    );
  });
});

describe('RULES-01 problem report schema', () => {
  function fullReport(overrides = {}) {
    return {
      type: 'bad_quality',
      uid: 'alice',
      note: 'The video is blurry.',
      animeTitle: 'One Piece',
      episodeNumber: 12,
      sourceIndex: 2,
      serverIndex: 1,
      appVersion: '1.2.3',
      deviceModel: 'android',
      osVersion: 'Android 15',
      createdAt: serverTimestamp(),
      ...overrides,
    };
  }

  it('accepts every validated metadata field and all six machine types', async () => {
    const db = aliceDb();
    await assertSucceeds(setDoc(doc(db, 'reports/full'), fullReport()));
    for (const type of [
      'playback',
      'bad_quality',
      'wrong_subtitles',
      'audio_sync',
      'wrong_info',
      'other',
    ]) {
      await assertSucceeds(setDoc(doc(db, `reports/${type}`), fullReport({ type })));
    }
    await assertSucceeds(
      setDoc(doc(db, 'reports/minimal'), {
        type: 'other',
        uid: 'alice',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('rejects translated or unknown types, bad ranges, forged uid and client time', async () => {
    const db = aliceDb();
    await assertFails(setDoc(doc(db, 'reports/arabic'), fullReport({ type: 'جودة سيئة' })));
    await assertFails(setDoc(doc(db, 'reports/unknown'), fullReport({ type: 'spam' })));
    await assertFails(setDoc(doc(db, 'reports/source'), fullReport({ sourceIndex: 4 })));
    await assertFails(setDoc(doc(db, 'reports/source-zero'), fullReport({ sourceIndex: 0 })));
    await assertFails(setDoc(doc(db, 'reports/source-name'), fullReport({ sourceIndex: 'anime4up' })));
    await assertFails(setDoc(doc(db, 'reports/server'), fullReport({ serverIndex: 51 })));
    await assertFails(setDoc(doc(db, 'reports/episode'), fullReport({ episodeNumber: 0 })));
    await assertFails(setDoc(doc(db, 'reports/title'), fullReport({ animeTitle: 'x'.repeat(201) })));
    await assertFails(setDoc(doc(db, 'reports/app'), fullReport({ appVersion: 'x'.repeat(33) })));
    await assertFails(setDoc(doc(db, 'reports/device'), fullReport({ deviceModel: 'x'.repeat(65) })));
    await assertFails(setDoc(doc(db, 'reports/uid'), fullReport({ uid: 'bob' })));
    await assertFails(setDoc(doc(db, 'reports/clock'), fullReport({ createdAt: clientTime() })));
    await assertFails(setDoc(doc(db, 'reports/extra'), fullReport({ sourceId: 'anime4up' })));
    await assertFails(setDoc(doc(db, 'reports/old'), fullReport({ androidVersion: '15' })));
    await assertFails(
      setDoc(doc(anonymous().firestore(), 'reports/anon'), {
        type: 'playback',
        uid: 'alice',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('is create-only: no reads, lists, updates or deletes', async () => {
    const db = aliceDb();
    await assertSucceeds(setDoc(doc(db, 'reports/r1'), fullReport()));
    await assertFails(getDoc(doc(db, 'reports/r1')));
    await assertFails(getDocs(collection(db, 'reports')));
    await assertFails(updateDoc(doc(db, 'reports/r1'), { note: 'changed' }));
    await assertFails(deleteDoc(doc(db, 'reports/r1')));
  });
});

describe('RULES-02 nested validation and limits', () => {
  it('rejects abused statistics maps and values', async () => {
    await seedComplete(aliceDb());
    const db = aliceDb();
    const stats = (day) => doc(db, `users/alice/stats/${day}`);
    const manyAnime = {};
    for (let i = 0; i < 301; i += 1) manyAnime[`a${i}`] = 1;
    const manyGenres = {};
    for (let i = 0; i < 101; i += 1) manyGenres[`g${i}`] = 1;
    await assertFails(setDoc(stats('2026-12-01'), statsDoc({ animeSeconds: manyAnime })));
    await assertFails(setDoc(stats('2026-12-02'), statsDoc({ genreSeconds: manyGenres })));
    const bigHour = Array(24).fill(0);
    bigHour[5] = 86401;
    await assertFails(setDoc(stats('2026-12-03'), statsDoc({ hourSeconds: bigHour })));
    const textHour = Array(24).fill(0);
    textHour[0] = '10';
    await assertFails(setDoc(stats('2026-12-04'), statsDoc({ hourSeconds: textHour })));
    await assertFails(setDoc(stats('2026-12-05'), statsDoc({ watchedSeconds: -1 })));
    await assertFails(setDoc(stats('2026-12-06'), statsDoc({ animeSeconds: [] })));
    await assertFails(setDoc(stats('2026-12-07'), statsDoc({ extra: 1 })));
  });

  it('accepts real settings keys and rejects unknown keys, wrong types and huge values', async () => {
    await seedComplete(aliceDb());
    const db = aliceDb();
    const settings = doc(db, 'users/alice/settings/app');
    await assertSucceeds(setDoc(settings, settingsDoc()));
    await assertFails(
      setDoc(settings, settingsDoc({
        values: { ...settingsDoc().values, 'unknown.key': 'x' },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: { ...settingsDoc().values, 'appearance.themeMode': 'purple' },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: { ...settingsDoc().values, 'settings.adultContent': 'yes' },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: { ...settingsDoc().values, 'player.preferences': 'x'.repeat(6001) },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: {
          ...settingsDoc().values,
          'library.continueHidden': Array(501).fill('x'),
        },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: {
          ...settingsDoc().values,
          'explore.recentSearches': Array(11).fill('x'),
        },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: { ...settingsDoc().values, 'player.animeOptions': 4 },
      })),
    );
    await assertFails(
      setDoc(settings, settingsDoc({
        values: { ...settingsDoc().values, 'appearance.locale': 'fr' },
      })),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'users/alice/settings/app'), settingsDoc()),
    );
  });

  it('validates every current app write shape for progress and library', async () => {
    await seedComplete(aliceDb());
    const db = aliceDb();
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/progress/p-complete'), progressDoc({
        isWatched: true,
        nextEpisodeRef: episodeRef(),
        nextEpisodeNumber: 2,
      })),
    );
    await assertFails(
      setDoc(doc(db, 'users/alice/progress/p-bad'), progressDoc({
        nextEpisodeNumber: -1,
      })),
    );
    await assertSucceeds(
      setDoc(doc(db, 'users/alice/library/l-nulls'), libraryEntry({
        snapshot: {
          ...libraryEntry().snapshot,
          rating: null,
          year: null,
          totalEpisodes: null,
        },
      })),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'users/alice/library/l-other'), libraryEntry()),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'usernames/bob2'), {
        uid: 'bob',
        createdAt: serverTimestamp(),
      }),
    );
  });
});

describe('cursor queries, tombstone cleanup and index declarations', () => {
  it('allows the owner cursor query and denies another user for every synced collection', async () => {
    const db = aliceDb();
    await seedComplete(db);
    await assertSucceeds(setDoc(doc(db, 'users/alice/library/l1'), libraryEntry()));
    await assertSucceeds(setDoc(doc(db, 'users/alice/progress/p1'), progressDoc()));
    await assertSucceeds(setDoc(doc(db, 'users/alice/stats/2026-12-20'), statsDoc()));

    const since = Timestamp.fromMillis(Date.now() - 60 * 1000);
    for (const name of ['library', 'progress', 'stats']) {
      const cursorQuery = query(
        collection(db, `users/alice/${name}`),
        where('updatedAt', '>=', since),
        orderBy('updatedAt'),
      );
      const snap = await assertSucceeds(getDocs(cursorQuery));
      assert.strictEqual(snap.size, 1, `${name} cursor query returns the changed document`);
    }

    const bob = bobDb();
    for (const name of ['library', 'progress', 'stats']) {
      const cursorQuery = query(
        collection(bob, `users/alice/${name}`),
        where('updatedAt', '>=', since),
        orderBy('updatedAt'),
      );
      await assertFails(getDocs(cursorQuery));
    }
  });

  it('lets the owner delete tombstones by id in a batch and denies other users', async () => {
    const db = aliceDb();
    await seedComplete(db);
    const libraryA = doc(db, 'users/alice/library/old-a');
    const libraryB = doc(db, 'users/alice/library/old-b');
    const progress = doc(db, 'users/alice/progress/old-p');
    await assertSucceeds(setDoc(libraryA, libraryTombstone()));
    await assertSucceeds(setDoc(libraryB, libraryTombstone()));
    await assertSucceeds(setDoc(progress, progressTombstone()));

    const batch = writeBatch(db);
    batch.delete(libraryA);
    batch.delete(libraryB);
    batch.delete(progress);
    await assertSucceeds(batch.commit());
    const remainingLibrary = await getDocs(collection(db, 'users/alice/library'));
    const remainingProgress = await getDocs(collection(db, 'users/alice/progress'));
    assert.strictEqual(remainingLibrary.size, 0);
    assert.strictEqual(remainingProgress.size, 0);

    await assertFails(
      deleteDoc(doc(bobDb(), 'users/alice/library/old-a')),
    );
    await assertFails(
      deleteDoc(doc(bobDb(), 'users/alice/progress/old-p')),
    );
  });

  it('declares ascending single-field updatedAt indexes for cursor queries', () => {
    const raw = fs.readFileSync(path.join(__dirname, '..', 'firestore.indexes.json'), 'utf8');
    const config = JSON.parse(raw);
    assert.ok(Array.isArray(config.indexes));
    const publicIndexes = config.indexes.filter(
      (entry) => entry.collectionGroup === 'publicProfiles',
    );
    const hasFields = (fields) =>
      publicIndexes.some(
        (entry) =>
          fields.every(
            (field, index) =>
              entry.fields[index]?.fieldPath === field.fieldPath &&
              entry.fields[index]?.order === field.order,
          ) && entry.fields.length === fields.length,
      );
    assert.ok(
      hasFields([
        { fieldPath: 'visible', order: 'ASCENDING' },
        { fieldPath: 'hidden', order: 'ASCENDING' },
        { fieldPath: 'weekKey', order: 'ASCENDING' },
        { fieldPath: 'weeklySeconds', order: 'DESCENDING' },
        { fieldPath: 'weeklyEpisodes', order: 'DESCENDING' },
      ]),
      'weekly hours leaderboard index is declared',
    );
    assert.ok(
      hasFields([
        { fieldPath: 'visible', order: 'ASCENDING' },
        { fieldPath: 'hidden', order: 'ASCENDING' },
        { fieldPath: 'weekKey', order: 'ASCENDING' },
        { fieldPath: 'weeklyEpisodes', order: 'DESCENDING' },
        { fieldPath: 'weeklySeconds', order: 'DESCENDING' },
      ]),
      'weekly episodes leaderboard index is declared',
    );
    assert.ok(
      hasFields([
        { fieldPath: 'visible', order: 'ASCENDING' },
        { fieldPath: 'hidden', order: 'ASCENDING' },
        { fieldPath: 'totalSeconds', order: 'DESCENDING' },
        { fieldPath: 'totalEpisodes', order: 'DESCENDING' },
      ]),
      'all-time hours leaderboard index is declared',
    );
    assert.ok(
      hasFields([
        { fieldPath: 'visible', order: 'ASCENDING' },
        { fieldPath: 'hidden', order: 'ASCENDING' },
        { fieldPath: 'totalEpisodes', order: 'DESCENDING' },
        { fieldPath: 'totalSeconds', order: 'DESCENDING' },
      ]),
      'all-time episodes leaderboard index is declared',
    );
    const overrides = new Map(
      (config.fieldOverrides || []).map((entry) => [entry.collectionGroup, entry]),
    );
    for (const name of ['library', 'progress', 'stats']) {
      const entry = overrides.get(name);
      assert.ok(entry, `${name} has a field override`);
      assert.strictEqual(entry.fieldPath, 'updatedAt');
      const asc = (entry.indexes || []).some(
        (index) => index.order === 'ASCENDING' && index.queryScope === 'COLLECTION',
      );
      assert.ok(asc, `${name}.updatedAt has an ascending collection index`);
    }
  });
});

describe('public profiles, covers, favourites and weekly winners', () => {
  function publicProfileDoc(overrides = {}) {
    return {
      uid: 'alice',
      username: 'alice1',
      displayName: 'Alice',
      avatar: '',
      bio: 'Anime fan',
      joinedAt: Timestamp.fromDate(new Date(Date.now() - 30 * DAY_MS)),
      topGenres: ['Action'],
      totalSeconds: 1000,
      totalEpisodes: 2,
      weeklySeconds: 300,
      weeklyEpisodes: 1,
      prevWeekSeconds: 100,
      prevWeekEpisodes: 1,
      weekKey: '2026-12-26',
      prevWeekKey: '2026-12-19',
      visible: true,
      hidden: false,
      showLibrary: false,
      librarySections: ['watching'],
      schemaVersion: 1,
      updatedAt: serverTimestamp(),
      ...overrides,
    };
  }

  async function seedPublic(overrides = {}) {
    const db = aliceDb();
    await seedComplete(db);
    await setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc(overrides));
  }

  function favoriteDoc(overrides = {}) {
    return {
      title: 'One Piece',
      coverUrl: 'https://example.com/a.jpg',
      section: 'watching',
      ref: 'eyJzIjoicyIsImsiOiJrIn0',
      addedAt: 1766700000000,
      schemaVersion: 1,
      updatedAt: serverTimestamp(),
      ...overrides,
    };
  }

  function winnerDoc(overrides = {}) {
    return {
      uid: 'alice',
      username: 'alice1',
      displayName: 'Alice',
      avatar: '',
      weekKey: '2026-12-19',
      weeklySeconds: 3600,
      weeklyEpisodes: 2,
      createdAt: serverTimestamp(),
      ...overrides,
    };
  }

  it('accepts the owner profile and reads it for signed-in users only while public', async () => {
    await seedPublic();
    await assertSucceeds(getDoc(doc(aliceDb(), 'publicProfiles/alice')));
    await assertSucceeds(getDoc(doc(bobDb(), 'publicProfiles/alice')));
    await assertFails(getDoc(doc(anonymous().firestore(), 'publicProfiles/alice')));
    await assertFails(
      getDocs(
        query(
          collection(anonymous().firestore(), 'publicProfiles'),
          where('visible', '==', true),
          where('hidden', '==', false),
        ),
      ),
    );

    // Turning visibility off hides the document from other accounts.
    await assertSucceeds(
      updateDoc(doc(aliceDb(), 'publicProfiles/alice'), {
        visible: false,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(getDoc(doc(bobDb(), 'publicProfiles/alice')));
    await assertSucceeds(getDoc(doc(aliceDb(), 'publicProfiles/alice')));
    const visibleList = await assertSucceeds(
      getDocs(
        query(
          collection(bobDb(), 'publicProfiles'),
          where('visible', '==', true),
          where('hidden', '==', false),
        ),
      ),
    );
    assert.strictEqual(visibleList.size, 0);
  });

  it('never lets the owner write another profile or change hidden', async () => {
    await seedPublic();
    await assertFails(
      setDoc(doc(aliceDb(), 'publicProfiles/bob'), publicProfileDoc({ uid: 'bob', username: 'bob1' })),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'publicProfiles/alice'), publicProfileDoc({ uid: 'bob' })),
    );
    await assertFails(
      updateDoc(doc(aliceDb(), 'publicProfiles/alice'), {
        hidden: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(aliceDb(), 'publicProfiles/other'), publicProfileDoc({ uid: 'other', username: 'other1' })),
    );
  });

  it('rejects a hidden profile at creation and malformed shapes', async () => {
    await seedComplete(aliceDb());
    const db = aliceDb();
    await assertFails(setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ hidden: true })));
    await assertFails(setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ extra: true })));
    await assertFails(setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ weekKey: '12-26' })));
    await assertFails(setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ bio: 'x'.repeat(151) })));
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ topGenres: ['a', 'b', 'c', 'd'] })),
    );
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ avatar: 'x'.repeat(42001) })),
    );
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ librarySections: ['hidden'] })),
    );
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice'), publicProfileDoc({ updatedAt: clientTime() })),
    );
    // A profile claiming more hours than its account lifetime is refused.
    await assertFails(
      setDoc(
        doc(db, 'publicProfiles/alice'),
        publicProfileDoc({
          joinedAt: Timestamp.fromDate(new Date(Date.now() - 60 * 1000)),
          totalSeconds: 100000,
        }),
      ),
    );
  });

  it('caps stat jumps by the time elapsed since the last update', async () => {
    await seedPublic();
    const db = aliceDb();
    const ref = doc(db, 'publicProfiles/alice');
    // A large jump right away is refused for both hours and episodes.
    await assertFails(
      updateDoc(ref, { totalSeconds: 1000 + 3600, updatedAt: serverTimestamp() }),
    );
    await assertFails(
      updateDoc(ref, { totalEpisodes: 2 + 50, updatedAt: serverTimestamp() }),
    );
    // A small change inside the margin passes.
    await assertSucceeds(
      updateDoc(ref, { totalSeconds: 1000 + 600, updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(
      updateDoc(ref, { totalEpisodes: 2 + 5, updatedAt: serverTimestamp() }),
    );
    // Decreasing totals or same-week weekly values is refused.
    await assertFails(
      updateDoc(ref, { totalSeconds: 500, updatedAt: serverTimestamp() }),
    );
    await assertFails(
      updateDoc(ref, { weeklySeconds: 100, updatedAt: serverTimestamp() }),
    );
    // A new week may reset the weekly counters and move forward only.
    await assertSucceeds(
      updateDoc(ref, {
        weekKey: '2027-01-02',
        prevWeekKey: '2026-12-26',
        weeklySeconds: 0,
        weeklyEpisodes: 0,
        prevWeekSeconds: 300,
        prevWeekEpisodes: 1,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(ref, { weekKey: '2026-12-26', updatedAt: serverTimestamp() }),
    );
  });

  it('stores the cover separately with its size limit and visibility', async () => {
    await seedPublic();
    const db = aliceDb();
    const cover = doc(db, 'publicProfiles/alice/cover/main');
    await assertSucceeds(
      setDoc(cover, { data: 'data:image/jpeg;base64,AAAA', updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(getDoc(doc(bobDb(), 'publicProfiles/alice/cover/main')));
    await assertFails(
      setDoc(cover, { data: `data:image/jpeg;base64,${'x'.repeat(275001)}`, updatedAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(cover, { data: 'data:image/jpeg;base64,AAAA', updatedAt: serverTimestamp(), extra: true }),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'publicProfiles/alice/cover/main'), {
        data: 'data:image/jpeg;base64,AAAA',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(getDoc(doc(anonymous().firestore(), 'publicProfiles/alice/cover/main')));
    await assertSucceeds(
      updateDoc(doc(db, 'publicProfiles/alice'), { visible: false, updatedAt: serverTimestamp() }),
    );
    await assertFails(getDoc(doc(bobDb(), 'publicProfiles/alice/cover/main')));
    await assertSucceeds(deleteDoc(cover));
  });

  it('validates public favourites and hides them with the profile', async () => {
    await seedPublic({ showLibrary: true });
    const db = aliceDb();
    const ref = doc(db, 'publicProfiles/alice/favorites/fav1');
    await assertSucceeds(setDoc(ref, favoriteDoc()));
    await assertSucceeds(getDoc(doc(bobDb(), 'publicProfiles/alice/favorites/fav1')));
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice/favorites/bad1'), favoriteDoc({ section: 'hidden' })),
    );
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice/favorites/bad2'), favoriteDoc({ extra: true })),
    );
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice/favorites/bad3'), favoriteDoc({ title: '' })),
    );
    await assertFails(
      setDoc(doc(db, 'publicProfiles/alice/favorites/bad4'), favoriteDoc({ updatedAt: clientTime() })),
    );
    await assertFails(
      setDoc(doc(bobDb(), 'publicProfiles/alice/favorites/fav2'), favoriteDoc()),
    );
    await assertFails(
      getDoc(doc(anonymous().firestore(), 'publicProfiles/alice/favorites/fav1')),
    );
    await assertSucceeds(
      updateDoc(doc(db, 'publicProfiles/alice'), { visible: false, updatedAt: serverTimestamp() }),
    );
    await assertFails(getDoc(doc(bobDb(), 'publicProfiles/alice/favorites/fav1')));
    await assertSucceeds(deleteDoc(ref));
  });

  it('keeps admins console-only and lets only admins write a winner once', async () => {
    await seedComplete(aliceDb());
    // No client can create, update or delete an admin document; signed-in
    // accounts can read the list so the Admins page shows every admin live.
    await assertFails(
      setDoc(doc(aliceDb(), 'admins/alice'), { addedAt: serverTimestamp() }),
    );
    const ownMissing = await assertSucceeds(getDoc(doc(aliceDb(), 'admins/alice')));
    assert.strictEqual(ownMissing.exists(), false);
    await assertSucceeds(getDocs(collection(aliceDb(), 'admins')));
    await assertFails(getDoc(doc(anonymous().firestore(), 'admins/alice')));
    await assertFails(getDocs(collection(anonymous().firestore(), 'admins')));

    const winnerRef = doc(aliceDb(), 'weeklyWinners/2026-12-19');
    await assertFails(setDoc(winnerRef, winnerDoc()));

    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'admins/alice'), {
        addedAt: Timestamp.fromDate(new Date()),
      });
    });
    await assertSucceeds(getDoc(doc(aliceDb(), 'admins/alice')));
    await assertSucceeds(getDoc(doc(bobDb(), 'admins/alice')));

    await assertSucceeds(setDoc(winnerRef, winnerDoc()));
    await assertSucceeds(getDoc(doc(bobDb(), 'weeklyWinners/2026-12-19')));
    await assertSucceeds(getDocs(collection(bobDb(), 'weeklyWinners')));
    await assertFails(getDoc(doc(anonymous().firestore(), 'weeklyWinners/2026-12-19')));
    // The winner document is written once and never updated.
    await assertFails(updateDoc(winnerRef, { weeklySeconds: 9999 }));
    await assertFails(setDoc(winnerRef, winnerDoc({ weeklySeconds: 7200 })));
    // A non-admin can neither create nor delete it.
    await assertFails(
      setDoc(doc(bobDb(), 'weeklyWinners/2026-12-12'), winnerDoc({ weekKey: '2026-12-12' })),
    );
    await assertFails(deleteDoc(doc(bobDb(), 'weeklyWinners/2026-12-19')));
    // The winner can delete the badge with their account.
    await assertSucceeds(deleteDoc(winnerRef));
  });

  it('rejects malformed weekly winners even from an admin', async () => {
    await seedComplete(aliceDb());
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'admins/alice'), {
        addedAt: Timestamp.fromDate(new Date()),
      });
    });
    const db = aliceDb();
    await assertFails(
      setDoc(doc(db, 'weeklyWinners/bad-key'), winnerDoc({ weekKey: 'bad-key' })),
    );
    await assertFails(
      setDoc(doc(db, 'weeklyWinners/2026-12-19'), winnerDoc({ weekKey: '2026-12-12' })),
    );
    await assertFails(
      setDoc(doc(db, 'weeklyWinners/2026-12-19'), winnerDoc({ extra: true })),
    );
    await assertFails(
      setDoc(doc(db, 'weeklyWinners/2026-12-19'), winnerDoc({ createdAt: clientTime() })),
    );
    await assertFails(
      setDoc(doc(db, 'weeklyWinners/2026-12-19'), winnerDoc({ weeklySeconds: 900000 })),
    );
  });

  it('lets the owner delete the public profile and denies other accounts', async () => {
    await seedPublic();
    await assertFails(deleteDoc(doc(bobDb(), 'publicProfiles/alice')));
    await assertSucceeds(deleteDoc(doc(aliceDb(), 'publicProfiles/alice')));
    await assertSucceeds(getDoc(doc(aliceDb(), 'publicProfiles/alice')));
  });
});

describe('admin system, reports, moderation and audit', () => {
  async function setAdmin(uid) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `admins/${uid}`), {
        addedAt: Timestamp.fromDate(new Date()),
      });
    });
  }

  async function seedUser(uid, username, displayName = 'User') {
    const db = testEnv.authenticatedContext(uid, {
      email: `${uid}@example.com`,
      email_verified: true,
    }).firestore();
    await createMinimal(db, minimalProfile({ email: `${uid}@example.com` }), uid);
    await completeProfile(db, { uid, username, displayName });
    return db;
  }

  function moderationDoc(uid, overrides = {}) {
    return {
      uid,
      hidden: false,
      banned: false,
      banType: 'none',
      banReason: '',
      banUntil: null,
      avatarCleared: false,
      bioCleared: false,
      coverCleared: false,
      commentsBlocked: false,
      commentsBlockedUntil: null,
      updatedAt: serverTimestamp(),
      updatedBy: 'alice',
      ...overrides,
    };
  }

  function auditDoc(overrides = {}) {
    return {
      actorUid: 'alice',
      actorUsername: 'alice1',
      targetUid: 'bob',
      targetUsername: 'bob1',
      action: 'hide_user',
      reportId: '',
      details: '',
      createdAt: serverTimestamp(),
      ...overrides,
    };
  }

  function publicDoc(uid, username, overrides = {}) {
    return {
      uid,
      username,
      displayName: username,
      avatar: '',
      bio: 'Bio',
      joinedAt: Timestamp.fromDate(new Date(Date.now() - 30 * DAY_MS)),
      topGenres: ['Action'],
      totalSeconds: 1000,
      totalEpisodes: 2,
      weeklySeconds: 300,
      weeklyEpisodes: 1,
      prevWeekSeconds: 100,
      prevWeekEpisodes: 1,
      weekKey: '2026-12-26',
      prevWeekKey: '2026-12-19',
      visible: true,
      hidden: false,
      showLibrary: false,
      librarySections: ['watching'],
      schemaVersion: 1,
      updatedAt: serverTimestamp(),
      ...overrides,
    };
  }

  function reportDoc(reporterUid, reporterUsername, overrides = {}) {
    return {
      reporterUid,
      reporterUsername,
      reporterDisplayName: 'Bob',
      reporterAvatar: '',
      targetAdminUid: 'alice',
      targetAdminUsername: 'alice1',
      type: 'account',
      reason: '',
      text: 'Something is wrong',
      reportedUsername: '',
      reportedUid: '',
      appVersion: '1.0.0',
      startedSince: 'first_use',
      startedDetails: '',
      status: 'new',
      adminReply: '',
      repliedAt: null,
      repliedBy: '',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...overrides,
    };
  }

  function reportlessReply(_db, reply) {
    return reply;
  }

  function submitBatch(db, quota, report, reportId = 'r1') {
    const batch = writeBatch(db);
    batch.set(doc(db, 'reportQuota/bob'), quota);
    batch.set(doc(db, `userReports/${reportId}`), report);
    return batch;
  }

  it('denies every admin operation to a regular user', async () => {
    const aliceDb = await seedUser('alice', 'alice1', 'Alice');
    const bobDb = await seedUser('bob', 'bob1', 'Bob');
    await setAdmin('alice');
    await setDoc(doc(aliceDb, 'publicProfiles/alice'), publicDoc('alice', 'alice1'));
    await setDoc(doc(bobDb, 'publicProfiles/bob'), publicDoc('bob', 'bob1'));

    // Regular accounts cannot read moderation, reports or the audit log.
    await assertFails(getDoc(doc(bobDb, 'moderation/alice')));
    await assertFails(getDocs(collection(bobDb, 'moderation')));
    await assertSucceeds(getDoc(doc(bobDb, 'moderation/bob')));
    await assertFails(getDocs(collection(bobDb, 'userReports')));
    await assertFails(getDocs(collection(bobDb, 'adminActions')));
    await assertFails(getDoc(doc(anonymous().firestore(), 'admins/alice')));

    // No client can write moderation, the quota directly, reports or audit.
    await assertFails(setDoc(doc(bobDb, 'moderation/bob'), moderationDoc('bob', { updatedBy: 'bob' })));
    await assertFails(setDoc(doc(bobDb, 'moderation/alice'), moderationDoc('alice', { updatedBy: 'bob' })));
    await assertFails(
      setDoc(doc(bobDb, 'reportQuota/bob'), {
        uid: 'bob',
        windowStart: serverTimestamp(),
        count: 4,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(bobDb, 'userReports/forged'), reportDoc('bob', 'bob1')),
    );
    await assertFails(setDoc(doc(bobDb, 'adminActions/forged'), auditDoc({ actorUid: 'bob' })));

    // Regular accounts cannot use the admin profile update branch.
    await assertFails(
      updateDoc(doc(bobDb, 'publicProfiles/alice'), {
        hidden: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(bobDb, 'publicProfiles/alice'), {
        avatar: '',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(bobDb, 'users/alice'), { displayName: 'Hacked', updatedAt: serverTimestamp() }),
    );
  });

  it('lets an admin hide, clear and ban but never targets an admin and keeps the audit immutable', async () => {
    const aliceDb = await seedUser('alice', 'alice1', 'Alice');
    const bobDb = await seedUser('bob', 'bob1', 'Bob');
    await seedUser('carol', 'carol1', 'Carol');
    await setAdmin('alice');
    await setAdmin('carol');
    await setDoc(doc(aliceDb, 'publicProfiles/alice'), publicDoc('alice', 'alice1'));
    await setDoc(doc(bobDb, 'publicProfiles/bob'), publicDoc('bob', 'bob1'));
    await assertSucceeds(
      setDoc(doc(bobDb, 'publicProfiles/bob/cover/main'), {
        data: 'data:image/png;base64,AAAA',
        updatedAt: serverTimestamp(),
      }),
    );

    // Hide from the leaderboard and log it, in one commit.
    const hide = writeBatch(aliceDb);
    hide.set(doc(aliceDb, 'moderation/bob'), moderationDoc('bob', { hidden: true }));
    hide.update(doc(aliceDb, 'publicProfiles/bob'), {
      hidden: true,
      updatedAt: serverTimestamp(),
    });
    hide.set(doc(aliceDb, 'adminActions/hide1'), auditDoc());
    await assertSucceeds(hide.commit());
    await assertSucceeds(getDoc(doc(bobDb, 'publicProfiles/bob')));
    await assertFails(
      updateDoc(doc(bobDb, 'publicProfiles/bob'), {
        hidden: false,
        updatedAt: serverTimestamp(),
      }),
    );

    // Clear the public photo and bio; the owner can no longer restore them.
    const clear = writeBatch(aliceDb);
    clear.set(
      doc(aliceDb, 'moderation/bob'),
      moderationDoc('bob', { hidden: true, avatarCleared: true, bioCleared: true }),
    );
    clear.update(doc(aliceDb, 'publicProfiles/bob'), {
      avatar: '',
      bio: '',
      updatedAt: serverTimestamp(),
    });
    clear.set(
      doc(aliceDb, 'adminActions/clear1'),
      auditDoc({ action: 'clear_avatar' }),
    );
    await assertSucceeds(clear.commit());
    await assertFails(
      updateDoc(doc(bobDb, 'publicProfiles/bob'), {
        avatar: 'data:image/png;base64,AAAA',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(bobDb, 'publicProfiles/bob'), {
        bio: 'Back again',
        updatedAt: serverTimestamp(),
      }),
    );

    // Clear the cover and block restoring it.
    const coverClear = writeBatch(aliceDb);
    coverClear.set(
      doc(aliceDb, 'moderation/bob'),
      moderationDoc('bob', {
        hidden: true,
        avatarCleared: true,
        bioCleared: true,
        coverCleared: true,
      }),
    );
    coverClear.delete(doc(aliceDb, 'publicProfiles/bob/cover/main'));
    coverClear.set(
      doc(aliceDb, 'adminActions/cover1'),
      auditDoc({ action: 'clear_cover' }),
    );
    await assertSucceeds(coverClear.commit());
    await assertFails(
      setDoc(doc(bobDb, 'publicProfiles/bob/cover/main'), {
        data: 'data:image/png;base64,AAAA',
        updatedAt: serverTimestamp(),
      }),
    );

    // A temporary ban applies to every synced write at once.
    const ban = writeBatch(aliceDb);
    ban.set(
      doc(aliceDb, 'moderation/bob'),
      moderationDoc('bob', {
        hidden: true,
        avatarCleared: true,
        bioCleared: true,
        coverCleared: true,
        banned: true,
        banType: 'temporary',
        banReason: 'Spam',
        banUntil: Timestamp.fromMillis(Date.now() + DAY_MS),
      }),
    );
    ban.set(doc(aliceDb, 'adminActions/ban1'), auditDoc({ action: 'ban_user', details: '1d: Spam' }));
    await assertSucceeds(ban.commit());
    await assertFails(
      setDoc(doc(bobDb, 'users/bob/library/l1'), libraryEntry()),
    );
    await assertFails(
      setDoc(doc(bobDb, 'users/bob/progress/p1'), progressDoc()),
    );

    // Unban works and restores writes.
    const unban = writeBatch(aliceDb);
    unban.set(
      doc(aliceDb, 'moderation/bob'),
      moderationDoc('bob', {
        hidden: true,
        avatarCleared: true,
        bioCleared: true,
        coverCleared: true,
      }),
    );
    unban.set(doc(aliceDb, 'adminActions/unban1'), auditDoc({ action: 'unban_user' }));
    await assertSucceeds(unban.commit());
    await assertSucceeds(
      setDoc(doc(bobDb, 'users/bob/library/l1'), libraryEntry()),
    );

    // No admin can be targeted by moderation, hiding or clearing.
    await assertFails(
      setDoc(
        doc(aliceDb, 'moderation/carol'),
        moderationDoc('carol', { banned: true, banType: 'permanent', banReason: 'No' }),
      ),
    );
    await assertFails(
      updateDoc(doc(aliceDb, 'publicProfiles/alice'), {
        hidden: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(aliceDb, 'publicProfiles/carol'), {
        avatar: '',
        updatedAt: serverTimestamp(),
      }),
    );

    // The audit log cannot be changed or deleted from any client.
    await assertSucceeds(getDocs(collection(aliceDb, 'adminActions')));
    await assertFails(updateDoc(doc(aliceDb, 'adminActions/hide1'), { details: 'edited' }));
    await assertFails(deleteDoc(doc(aliceDb, 'adminActions/hide1')));
    await assertFails(
      setDoc(doc(bobDb, 'adminActions/forged'), auditDoc({ actorUid: 'bob' })),
    );
  });

  it('enforces three reports per 24 hours, validates unethical reports and lets the target admin reply', async () => {
    const aliceDb = await seedUser('alice', 'alice1', 'Alice');
    const bobDb = await seedUser('bob', 'bob1', 'Bob');
    const carolDb = await seedUser('carol', 'carol1', 'Carol');
    await setAdmin('alice');
    await setAdmin('carol');

    const quota = () => ({
      uid: 'bob',
      windowStart: serverTimestamp(),
      count: 1,
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(
      submitBatch(bobDb, quota(), reportDoc('bob', 'bob1')).commit(),
    );
    const second = writeBatch(bobDb);
    second.update(doc(bobDb, 'reportQuota/bob'), {
      count: 2,
      updatedAt: serverTimestamp(),
    });
    second.set(doc(bobDb, 'userReports/r2'), reportDoc('bob', 'bob1', { text: 'Second' }));
    await assertSucceeds(second.commit());
    const third = writeBatch(bobDb);
    third.update(doc(bobDb, 'reportQuota/bob'), {
      count: 3,
      updatedAt: serverTimestamp(),
    });
    third.set(doc(bobDb, 'userReports/r3'), reportDoc('bob', 'bob1', { text: 'Third' }));
    await assertSucceeds(third.commit());

    const fourth = writeBatch(bobDb);
    fourth.update(doc(bobDb, 'reportQuota/bob'), {
      count: 4,
      updatedAt: serverTimestamp(),
    });
    fourth.set(doc(bobDb, 'userReports/r4'), reportDoc('bob', 'bob1'));
    await assertFails(fourth.commit());

    // A report needs the quota update in the same commit, and a signed-in sender.
    await assertFails(setDoc(doc(bobDb, 'userReports/alone'), reportDoc('bob', 'bob1')));
    await assertFails(
      submitBatch(anonymous().firestore(), quota(), reportDoc('bob', 'bob1')).commit(),
    );

    // Reporting a nonexistent handle is rejected; an existing one is accepted.
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'reportQuota/bob'), {
        uid: 'bob',
        windowStart: Timestamp.fromMillis(Date.now() - DAY_MS - 60000),
        count: 3,
        updatedAt: Timestamp.fromMillis(Date.now() - DAY_MS - 60000),
      });
    });
    const resetOld = () => ({
      uid: 'bob',
      windowStart: serverTimestamp(),
      count: 1,
      updatedAt: serverTimestamp(),
    });
    await assertFails(
      submitBatch(
        bobDb,
        resetOld(),
        reportDoc('bob', 'bob1', { type: 'unethical_user', reason: 'photo', reportedUsername: 'ghost1' }),
        'r5',
      ).commit(),
    );
    await assertFails(
      submitBatch(
        bobDb,
        resetOld(),
        reportDoc('bob', 'bob1', {
          type: 'unethical_user',
          reason: 'photo',
          reportedUsername: 'alice1',
          reportedUid: 'alice',
        }),
        'r6',
      ).commit(),
    );
    await assertFails(
      submitBatch(
        bobDb,
        resetOld(),
        reportDoc('bob', 'bob1', {
          type: 'unethical_user',
          reason: 'photo',
          reportedUsername: 'bob1',
        }),
        'r6',
      ).commit(),
    );
    await assertSucceeds(
      submitBatch(
        bobDb,
        resetOld(),
        reportDoc('bob', 'bob1', {
          type: 'unethical_user',
          reason: 'photo',
          reportedUsername: 'alice1',
        }),
        'r7',
      ).commit(),
    );

    // Only the reporter and the targeted admin can read the report.
    await assertSucceeds(getDoc(doc(bobDb, 'userReports/r1')));
    await assertSucceeds(getDoc(doc(aliceDb, 'userReports/r1')));
    await assertFails(getDoc(doc(carolDb, 'userReports/r1')));
    await assertFails(
      getDocs(query(collection(carolDb, 'userReports'), where('targetAdminUid', '==', 'alice'))),
    );
    await assertSucceeds(
      getDocs(query(collection(bobDb, 'userReports'), where('reporterUid', '==', 'bob'), orderBy('createdAt', 'desc'))),
    );

    // A regular reporter cannot change status or reply.
    await assertFails(
      updateDoc(doc(bobDb, 'userReports/r1'), {
        status: 'resolved',
        updatedAt: serverTimestamp(),
      }),
    );
    // A non-target admin cannot answer either.
    await assertFails(
      updateDoc(doc(carolDb, 'userReports/r1'), {
        status: 'reviewing',
        updatedAt: serverTimestamp(),
      }),
    );
    // The target admin answers, and the reply is logged.
    const reply = writeBatch(aliceDb);
    reply.update(doc(aliceDb, 'userReports/r1'), {
      status: 'reviewing',
      adminReply: 'Thanks, we are checking.',
      repliedAt: serverTimestamp(),
      repliedBy: 'alice',
      updatedAt: serverTimestamp(),
    });
    reply.set(
      doc(aliceDb, 'adminActions/reply1'),
      auditDoc({ action: 'report_reply', targetUid: 'bob', reportId: 'r1', details: 'Thanks' }),
    );
    await assertSucceeds(reply.commit());
    await assertFails(
      updateDoc(doc(aliceDb, 'userReports/r1'), { text: 'rewritten', updatedAt: serverTimestamp() }),
    );
    await assertFails(deleteDoc(doc(aliceDb, 'userReports/r1')));
  });

  it('keeps admin profiles readable when hidden and declares report indexes', async () => {
    const aliceDb = await seedUser('alice', 'alice1', 'Alice');
    const bobDb = await seedUser('bob', 'bob1', 'Bob');
    await setAdmin('alice');
    await setDoc(doc(aliceDb, 'publicProfiles/alice'), publicDoc('alice', 'alice1'));
    await setDoc(doc(bobDb, 'publicProfiles/bob'), publicDoc('bob', 'bob1'));

    // The admin turns visibility off; the page stays readable to signed-in users.
    await assertSucceeds(
      updateDoc(doc(aliceDb, 'publicProfiles/alice'), {
        visible: false,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(getDoc(doc(bobDb, 'publicProfiles/alice')));
    await assertSucceeds(getDoc(doc(bobDb, 'publicProfiles/alice/cover/main')));

    // An admin can read every public profile, including hidden ones.
    await assertSucceeds(
      updateDoc(doc(bobDb, 'publicProfiles/bob'), {
        visible: false,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(getDoc(doc(aliceDb, 'publicProfiles/bob')));
    await assertSucceeds(getDocs(collection(aliceDb, 'publicProfiles')));

    const raw = fs.readFileSync(path.join(__dirname, '..', 'firestore.indexes.json'), 'utf8');
    const config = JSON.parse(raw);
    const reports = config.indexes.filter((entry) => entry.collectionGroup === 'userReports');
    const hasFields = (fields) =>
      reports.some(
        (entry) =>
          fields.every(
            (field, index) =>
              entry.fields[index]?.fieldPath === field.fieldPath &&
              entry.fields[index]?.order === field.order,
          ) && entry.fields.length === fields.length,
      );
    assert.ok(
      hasFields([
        { fieldPath: 'reporterUid', order: 'ASCENDING' },
        { fieldPath: 'createdAt', order: 'DESCENDING' },
      ]),
      'my reports index is declared',
    );
    assert.ok(
      hasFields([
        { fieldPath: 'targetAdminUid', order: 'ASCENDING' },
        { fieldPath: 'status', order: 'ASCENDING' },
        { fieldPath: 'createdAt', order: 'DESCENDING' },
      ]),
      'admin reports index is declared',
    );

    const leaderboardFields = [
      { fieldPath: 'visible', order: 'ASCENDING' },
      { fieldPath: 'hidden', order: 'ASCENDING' },
      { fieldPath: 'weeklySeconds', order: 'DESCENDING' },
      { fieldPath: 'weeklyEpisodes', order: 'DESCENDING' },
    ];
    const leaderboard = config.indexes.filter(
      (entry) => entry.collectionGroup === 'publicProfiles',
    );
    const hasPublic = (fields) =>
      leaderboard.some(
        (entry) =>
          fields.every(
            (field, index) =>
              entry.fields[index]?.fieldPath === field.fieldPath &&
              entry.fields[index]?.order === field.order,
          ) && entry.fields.length === fields.length,
      );
    assert.ok(hasPublic(leaderboardFields), 'weekly leaderboard index is declared');
    assert.ok(
      hasPublic([
        { fieldPath: 'visible', order: 'ASCENDING' },
        { fieldPath: 'hidden', order: 'ASCENDING' },
        { fieldPath: 'username', order: 'ASCENDING' },
      ]),
      'username search index is declared',
    );
  });

  it('guards badges, canned replies and report history, and validates the report reason', async () => {
    const aliceDb = await seedUser('alice', 'alice1', 'Alice');
    const bobDb = await seedUser('bob', 'bob1', 'Bob');
    const carolDb = await seedUser('carol', 'carol1', 'Carol');
    await setAdmin('alice');

    // Badges: admin writes with an audit row, everyone reads, users cannot write.
    const badge = () => ({
      uid: 'bob',
      ids: ['featured'],
      updatedAt: serverTimestamp(),
      updatedBy: 'alice',
    });
    await assertFails(setDoc(doc(bobDb, 'userBadges/bob'), badge()));
    await assertFails(
      setDoc(doc(aliceDb, 'userBadges/bob'), { ...badge(), ids: ['gold'] }),
    );
    const grant = writeBatch(aliceDb);
    grant.set(doc(aliceDb, 'userBadges/bob'), badge());
    grant.set(
      doc(aliceDb, 'adminActions/badge1'),
      auditDoc({ action: 'grant_badge', targetUid: 'bob', targetUsername: 'bob1', details: 'featured' }),
    );
    await assertSucceeds(grant.commit());
    await assertSucceeds(getDoc(doc(anonymous().firestore(), 'userBadges/bob')));
    await assertFails(deleteDoc(doc(bobDb, 'userBadges/bob')));
    const revoke = writeBatch(aliceDb);
    revoke.delete(doc(aliceDb, 'userBadges/bob'));
    revoke.set(
      doc(aliceDb, 'adminActions/badge2'),
      auditDoc({ action: 'revoke_badge', targetUid: 'bob', targetUsername: 'bob1', details: 'featured' }),
    );
    await assertSucceeds(revoke.commit());
    await assertFails(
      setDoc(doc(aliceDb, 'adminActions/badge3'), auditDoc({ action: 'not_allowed', targetUid: 'bob' })),
    );

    // Canned replies: admin only.
    const reply = () => ({
      text: 'We are checking this now.',
      createdBy: 'alice',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await assertFails(setDoc(doc(aliceDb, 'cannedReplies/c1'), { ...reply(), text: '' }));
    await assertFails(setDoc(doc(bobDb, 'cannedReplies/c1'), reportlessReply(bobDb, reply())));
    await assertSucceeds(setDoc(doc(aliceDb, 'cannedReplies/c1'), reply()));
    await assertFails(getDocs(collection(bobDb, 'cannedReplies')));
    await assertSucceeds(getDocs(collection(aliceDb, 'cannedReplies')));
    await assertFails(
      updateDoc(doc(aliceDb, 'cannedReplies/c1'), { text: '', updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(
      updateDoc(doc(aliceDb, 'cannedReplies/c1'), {
        text: 'Changed',
        createdBy: 'alice',
        createdAt: (await getDoc(doc(aliceDb, 'cannedReplies/c1'))).data().createdAt,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(bobDb, 'cannedReplies/c1')));
    await assertSucceeds(deleteDoc(doc(aliceDb, 'cannedReplies/c1')));

    // Report reason: required only for unethical reports.
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'usernames/alice1'), {
        uid: 'alice',
        username: 'alice1',
        updatedAt: Timestamp.now(),
      });
      await setDoc(doc(context.firestore(), 'reportQuota/bob'), {
        uid: 'bob',
        windowStart: Timestamp.fromMillis(Date.now() - DAY_MS - 60000),
        count: 3,
        updatedAt: Timestamp.fromMillis(Date.now() - DAY_MS - 60000),
      });
    });
    const quota = () => ({
      uid: 'bob',
      windowStart: serverTimestamp(),
      count: 1,
      updatedAt: serverTimestamp(),
    });
    await assertFails(
      submitBatch(
        bobDb,
        quota(),
        reportDoc('bob', 'bob1', { type: 'unethical_user', reason: '', reportedUsername: 'alice1' }),
        'bad-reason',
      ).commit(),
    );
    await assertFails(
      submitBatch(
        bobDb,
        quota(),
        reportDoc('bob', 'bob1', { type: 'unethical_user', reason: 'gold', reportedUsername: 'alice1' }),
        'bad-reason',
      ).commit(),
    );
    await assertFails(
      submitBatch(
        bobDb,
        quota(),
        reportDoc('bob', 'bob1', { type: 'account', reason: 'photo' }),
        'bad-reason',
      ).commit(),
    );
    await assertSucceeds(
      submitBatch(
        bobDb,
        quota(),
        reportDoc('bob', 'bob1', { type: 'unethical_user', reason: 'bio', reportedUsername: 'alice1' }),
        'good-reason',
      ).commit(),
    );

    // Report history: written by the target admin only.
    const history = (overrides = {}) => ({
      status: 'reviewing',
      by: 'alice',
      at: serverTimestamp(),
      ...overrides,
    });
    await assertFails(
      setDoc(doc(bobDb, 'userReports/good-reason/history/h1'), history({ by: 'bob' })),
    );
    await assertFails(
      setDoc(doc(aliceDb, 'userReports/bad-reason/history/h1'), history()),
    );
    await assertSucceeds(
      setDoc(doc(aliceDb, 'userReports/good-reason/history/h1'), history()),
    );
    await assertSucceeds(getDocs(collection(aliceDb, 'userReports/good-reason/history')));
    await assertSucceeds(getDocs(collection(bobDb, 'userReports/good-reason/history')));
    await assertFails(getDocs(collection(carolDb, 'userReports/good-reason/history')));
    await assertFails(
      updateDoc(doc(aliceDb, 'userReports/good-reason/history/h1'), { status: 'resolved' }),
    );
  });
});


describe('admin posts and forced update config', () => {
  async function setAdmin(uid) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `admins/${uid}`), {
        addedAt: Timestamp.fromDate(new Date()),
      });
    });
  }

  function postDoc(authorUid, overrides = {}) {
    return {
      authorUid,
      authorUsername: `${authorUid}1`,
      authorDisplayName: authorUid,
      authorAvatar: '',
      type: 'text',
      text: 'hello',
      pollOptions: [],
      pollEndsAt: null,
      pinned: false,
      notifyUsers: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      schemaVersion: 1,
      ...overrides,
    };
  }

  it('lets only an admin publish posts and change the minimum version', async () => {
    const aliceDb = testEnv.authenticatedContext('alice', {
      email: 'alice@example.com',
      email_verified: true,
    }).firestore();
    const bobDb = testEnv.authenticatedContext('bob', {
      email: 'bob@example.com',
      email_verified: true,
    }).firestore();
    await setAdmin('alice');

    await assertSucceeds(setDoc(doc(aliceDb, 'adminPosts/p1'), postDoc('alice')));
    await assertFails(setDoc(doc(bobDb, 'adminPosts/p2'), postDoc('bob')));
    await assertFails(
      updateDoc(doc(bobDb, 'adminPosts/p1'), { text: 'hacked', updatedAt: serverTimestamp() }),
    );
    await assertFails(deleteDoc(doc(bobDb, 'adminPosts/p1')));

    // Guests and signed-in users can read the forced-update floor.
    await assertSucceeds(getDoc(doc(testEnv.unauthenticatedContext().firestore(), 'config/app')));
    // A regular user cannot create or change it.
    await assertFails(
      setDoc(doc(bobDb, 'config/app'), {
        minimumVersion: '9.9.9',
        updatedAt: serverTimestamp(),
        updatedBy: 'bob',
      }),
    );
    await assertFails(
      updateDoc(doc(bobDb, 'config/app'), {
        minimumVersion: '9.9.9',
        updatedAt: serverTimestamp(),
        updatedBy: 'bob',
      }),
    );
    // An admin can write a valid floor.
    await assertSucceeds(
      setDoc(doc(aliceDb, 'config/app'), {
        minimumVersion: '1.2.3',
        updatedAt: serverTimestamp(),
        updatedBy: 'alice',
      }),
    );
  });
});


describe('everything else stays closed', () => {
  it('denies any other collection', async () => {
    const db = aliceDb();
    await assertFails(setDoc(doc(db, 'catalogue/one-piece'), { title: 'x' }));
    await assertFails(getDoc(doc(db, 'catalogue/one-piece')));
  });
});
