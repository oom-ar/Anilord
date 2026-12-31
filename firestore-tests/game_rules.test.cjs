// Firestore rules tests for the game wallet, tasks claims, purchases, badges
// and equipped cosmetics. Runs against the emulator with the rest of the
// rules tests (see package.json).
'use strict';

const { after, before, describe, it } = require('node:test');
const assert = require('node:assert');

const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const {
  Timestamp,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  writeBatch,
} = require('firebase/firestore');

const PROJECT_ID = 'demo-anilord';
let testEnv;

const dbFor = (uid) =>
  testEnv
    .authenticatedContext(uid, {
      email: `${uid}@example.com`,
      email_verified: true,
    })
    .firestore();

const utcDayStart = () => {
  const n = new Date();
  return Timestamp.fromDate(
    new Date(Date.UTC(n.getUTCFullYear(), n.getUTCMonth(), n.getUTCDate())),
  );
};
const dayKey = () => new Date().toISOString().slice(0, 10);

const walletDoc = (over = {}) => ({
  balance: 0,
  lifetimeEarned: 0,
  lifetimeSpent: 0,
  earnedToday: 0,
  dayStart: Timestamp.fromDate(new Date(0)),
  lastClaimId: '',
  lastOrderId: '',
  updatedAt: serverTimestamp(),
  ...over,
});

const statsDoc = (over = {}) => ({
  totalSeconds: 0,
  totalEpisodes: 0,
  totalMovies: 0,
  nightEpisodes: 0,
  totalSeasons: 0,
  totalCompleted: 0,
  libraryCount: 0,
  totalComments: 0,
  totalVotes: 0,
  purchases: 0,
  badges: 0,
  weeklyClaims: 0,
  bestRank: 0,
  genres: {},
  days: {},
  weeks: {},
  months: {},
  years: {},
  updatedAt: serverTimestamp(),
  ...over,
});

const newWallet = (db, uid) =>
  setDoc(doc(db, `users/${uid}/wallet/coins`), walletDoc());

const emptyWallet = { balance: 0, lifetimeEarned: 0, lifetimeSpent: 0, earnedToday: 0 };

/** A claim plus the matching wallet update, both in one batch. */
const claimCommit = (db, uid, { taskId, periodKey, amount, wallet, claimId }) => {
  const id = claimId || `${taskId}_${periodKey}`;
  const sameDay =
    wallet.dayStart && wallet.dayStart.toMillis() === utcDayStart().toMillis();
  const b = writeBatch(db);
  b.set(doc(db, `users/${uid}/gameClaims/${id}`), {
    taskId,
    periodKey,
    amount,
    dayKey: dayKey(),
    dayStart: utcDayStart(),
    createdAt: serverTimestamp(),
  });
  b.set(
    doc(db, `users/${uid}/wallet/coins`),
    walletDoc({
      balance: wallet.balance + amount,
      lifetimeEarned: wallet.lifetimeEarned + amount,
      lifetimeSpent: wallet.lifetimeSpent,
      earnedToday: (sameDay ? wallet.earnedToday : 0) + amount,
      dayStart: utcDayStart(),
      lastClaimId: id,
      lastOrderId: wallet.lastOrderId || '',
    }),
  );
  return b.commit();
};

const readWallet = async (db, uid) =>
  (await getDoc(doc(db, `users/${uid}/wallet/coins`))).data();

const buyBatch = (db, uid, { orderId, itemId, price, kind, wallet, ownedId }) => {
  const b = writeBatch(db);
  b.set(doc(db, `users/${uid}/gameOrders/${orderId}`), {
    itemId,
    price,
    kind,
    createdAt: serverTimestamp(),
  });
  b.set(doc(db, `users/${uid}/ownedItems/${ownedId || itemId}`), {
    itemId,
    price,
    orderId,
    acquiredAt: serverTimestamp(),
  });
  b.set(
    doc(db, `users/${uid}/wallet/coins`),
    walletDoc({
      balance: wallet.balance - price,
      lifetimeEarned: wallet.lifetimeEarned,
      lifetimeSpent: wallet.lifetimeSpent + price,
      earnedToday: wallet.earnedToday,
      dayStart: wallet.dayStart,
      lastClaimId: wallet.lastClaimId || '',
      lastOrderId: orderId,
    }),
  );
  return b.commit();
};

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: require('node:fs').readFileSync(
        require('node:path').join(__dirname, '..', 'firestore.rules'),
        'utf8',
      ),
    },
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'gameCatalog/tasks'), {
      rewards: { dailyloginDays: 5, dailyEpisodes: 5, bigTask: 400 },
      periods: {
        dailyloginDays: 'daily',
        dailyEpisodes: 'daily',
        bigTask: 'once',
        dailyBonus: 'daily',
      },
      dailyBonusReward: 40,
    });
    await setDoc(doc(db, 'gameCatalog/shop'), {
      prices: { frame_0_0: 300, frame_0_1: 300, title_0: 400 },
      kinds: { frame_0_0: 'frame', frame_0_1: 'frame', title_0: 'title' },
      offers: { title_0: 320 },
      offersUntil: Timestamp.fromDate(
        new Date(Date.now() + 7 * 24 * 60 * 60 * 1000),
      ),
    });
    await setDoc(doc(db, 'gameCatalog/config'), {
      maxDailyEarn: 405,
      badges: { explorer: true, century: true },
    });
  });
});

after(async () => {
  await testEnv?.cleanup();
});

describe('game catalog', () => {
  it('is readable by a signed-in account and never writable', async () => {
    const db = dbFor('cat1');
    await assertSucceeds(getDoc(doc(db, 'gameCatalog/tasks')));
    await assertFails(
      setDoc(doc(db, 'gameCatalog/tasks'), {
        rewards: { hacked: 5000 },
        periods: {},
        dailyBonusReward: 0,
      }),
    );
  });
});

describe('task claims and wallet', () => {
  it('accepts claiming a task with the catalog reward', async () => {
    const db = dbFor('g1');
    await assertSucceeds(newWallet(db, 'g1'));
    await assertSucceeds(
      claimCommit(db, 'g1', {
        taskId: 'dailyloginDays',
        periodKey: dayKey(),
        amount: 5,
        wallet: emptyWallet,
      }),
    );
    const w = await readWallet(db, 'g1');
    assert.equal(w.balance, 5);
    assert.equal(w.earnedToday, 5);
  });

  it('refuses a claim whose amount differs from the catalog', async () => {
    const db = dbFor('g2');
    await assertSucceeds(newWallet(db, 'g2'));
    await assertFails(
      claimCommit(db, 'g2', {
        taskId: 'dailyloginDays',
        periodKey: dayKey(),
        amount: 6,
        wallet: emptyWallet,
      }),
    );
  });

  it('refuses a wallet increase without a claim', async () => {
    const db = dbFor('g3');
    await assertSucceeds(newWallet(db, 'g3'));
    await assertFails(
      setDoc(
        doc(db, 'users/g3/wallet/coins'),
        walletDoc({
          balance: 50,
          lifetimeEarned: 50,
          earnedToday: 50,
          dayStart: utcDayStart(),
          lastClaimId: '',
        }),
      ),
    );
  });

  it('refuses claiming the same task twice in one period', async () => {
    const db = dbFor('g4');
    await assertSucceeds(newWallet(db, 'g4'));
    await assertSucceeds(
      claimCommit(db, 'g4', {
        taskId: 'dailyloginDays',
        periodKey: dayKey(),
        amount: 5,
        wallet: emptyWallet,
      }),
    );
    const w = await readWallet(db, 'g4');
    await assertFails(
      claimCommit(db, 'g4', {
        taskId: 'dailyloginDays',
        periodKey: dayKey(),
        amount: 5,
        wallet: w,
      }),
    );
  });

  it('enforces the daily earning cap from the catalog config', async () => {
    const db = dbFor('g5');
    await assertSucceeds(newWallet(db, 'g5'));
    await assertSucceeds(
      claimCommit(db, 'g5', {
        taskId: 'bigTask',
        periodKey: 'once',
        amount: 400,
        wallet: emptyWallet,
      }),
    );
    let w = await readWallet(db, 'g5');
    await assertSucceeds(
      claimCommit(db, 'g5', {
        taskId: 'dailyloginDays',
        periodKey: dayKey(),
        amount: 5,
        wallet: w,
      }),
    );
    w = await readWallet(db, 'g5');
    assert.equal(w.earnedToday, 405);
    await assertFails(
      claimCommit(db, 'g5', {
        taskId: 'dailyEpisodes',
        periodKey: dayKey(),
        amount: 5,
        wallet: w,
      }),
    );
  });

  it('refuses a negative balance and edits to the claim document', async () => {
    const db = dbFor('g6');
    await assertSucceeds(newWallet(db, 'g6'));
    await assertFails(
      setDoc(
        doc(db, 'users/g6/wallet/coins'),
        walletDoc({
          balance: -10,
          lifetimeSpent: 10,
          lastOrderId: 'nope',
        }),
      ),
    );
    await assertSucceeds(
      claimCommit(db, 'g6', {
        taskId: 'dailyloginDays',
        periodKey: dayKey(),
        amount: 5,
        wallet: emptyWallet,
      }),
    );
    await assertFails(
      setDoc(
        doc(db, `users/g6/gameClaims/dailyloginDays_${dayKey()}`),
        { taskId: 'dailyloginDays', periodKey: dayKey(), amount: 5 },
        { merge: true },
      ),
    );
  });
});

describe('purchases', () => {
  const fundedWallet = async (db, uid) => {
    await newWallet(db, uid);
    await assertSucceeds(
      claimCommit(db, uid, {
        taskId: 'bigTask',
        periodKey: 'once',
        amount: 400,
        wallet: emptyWallet,
      }),
    );
    return readWallet(db, uid);
  };

  it('accepts buying an item, then refuses buying it again', async () => {
    const db = dbFor('p1');
    const wallet = await fundedWallet(db, 'p1');
    await assertSucceeds(
      buyBatch(db, 'p1', {
        orderId: 'order1',
        itemId: 'frame_0_0',
        price: 300,
        kind: 'frame',
        wallet,
      }),
    );
    const w = await readWallet(db, 'p1');
    assert.equal(w.balance, 100);
    assert.equal(w.lifetimeSpent, 300);
    const owned = await getDoc(doc(db, 'users/p1/ownedItems/frame_0_0'));
    assert.equal(owned.data().price, 300);
    await assertFails(
      buyBatch(db, 'p1', {
        orderId: 'order2',
        itemId: 'frame_0_0',
        price: 300,
        kind: 'frame',
        wallet: w,
      }),
    );
  });

  it('accepts the weekly offer price while the offer is active', async () => {
    const db = dbFor('p2');
    const wallet = await fundedWallet(db, 'p2');
    await assertSucceeds(
      buyBatch(db, 'p2', {
        orderId: 'orderOffer',
        itemId: 'title_0',
        price: 320,
        kind: 'title',
        wallet,
      }),
    );
  });

  it('refuses a tampered price and an overdraft', async () => {
    const db = dbFor('p3');
    const wallet = await fundedWallet(db, 'p3');
    await assertFails(
      buyBatch(db, 'p3', {
        orderId: 'cheap',
        itemId: 'frame_0_0',
        price: 1,
        kind: 'frame',
        wallet,
      }),
    );
    await assertFails(
      buyBatch(db, 'p3', {
        orderId: 'double',
        itemId: 'frame_0_0',
        price: 300,
        kind: 'frame',
        wallet: { ...wallet, balance: 100 },
      }),
    );
    const w = await readWallet(db, 'p3');
    assert.equal(w.balance, 400);
  });
});

describe('badges, equipped items and stats', () => {
  it('lets the owner claim a catalog badge and refuses an unknown one', async () => {
    const db = dbFor('b1');
    await assertSucceeds(newWallet(db, 'b1'));
    await assertSucceeds(
      setDoc(doc(db, 'users/b1/gameStats/main'), statsDoc()),
    );
    const b = writeBatch(db);
    b.set(doc(db, 'users/b1/gameBadges/explorer'), {
      badgeId: 'explorer',
      createdAt: serverTimestamp(),
    });
    b.set(
      doc(db, 'users/b1/gameStats/main'),
      statsDoc({ badges: 1 }),
    );
    await assertSucceeds(b.commit());
    await assertFails(
      setDoc(doc(db, 'users/b1/gameBadges/notABadge'), {
        badgeId: 'notABadge',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('equips only owned items and mirrors a valid showcase', async () => {
    const uid = 'e1';
    const db = dbFor(uid);
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `users/${uid}/ownedItems/frame_0_0`), {
        itemId: 'frame_0_0',
        price: 300,
        orderId: 'seed',
        acquiredAt: Timestamp.now(),
      });
      await setDoc(doc(context.firestore(), `users/${uid}/gameBadges/explorer`), {
        badgeId: 'explorer',
        createdAt: Timestamp.now(),
      });
    });
    const profile = (frame) => ({
      avatarFrame: frame,
      title: '',
      nameColor: '',
      cover: '',
      profileBackground: '',
      entryEffect: '',
      leaderboardFrame: '',
      commentSticker: '',
      pinnedBadge: '',
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(
      setDoc(doc(db, `users/${uid}/gameProfile/main`), profile('frame_0_0')),
    );
    await assertFails(
      setDoc(doc(db, `users/${uid}/gameProfile/main`), profile('frame_9_9')),
    );
    await assertSucceeds(
      setDoc(doc(db, 'gameShowcase/e1'), {
        avatarFrame: 'frame_0_0',
        title: '',
        nameColor: '',
        cover: '',
        profileBackground: '',
        entryEffect: '',
        leaderboardFrame: '',
        commentSticker: '',
        pinnedBadge: 'explorer',
        badges: ['explorer'],
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'gameShowcase/e1'), {
        avatarFrame: '',
        title: 'title_99',
        nameColor: '',
        cover: '',
        profileBackground: '',
        entryEffect: '',
        leaderboardFrame: '',
        commentSticker: '',
        pinnedBadge: '',
        badges: [],
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('accepts increasing stats and refuses a decrease or another user', async () => {
    const db = dbFor('s1');
    await assertSucceeds(setDoc(doc(db, 'users/s1/gameStats/main'), statsDoc()));
    await assertSucceeds(
      setDoc(
        doc(db, 'users/s1/gameStats/main'),
        statsDoc({ totalEpisodes: 3, totalSeconds: 1800 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(db, 'users/s1/gameStats/main'),
        statsDoc({ totalEpisodes: 2, totalSeconds: 1800 }),
      ),
    );
    await assertFails(
      setDoc(doc(db, 'users/s1/gameStats/main'), statsDoc({ days: [] })),
    );
    const other = dbFor('s2');
    await assertFails(getDoc(doc(other, 'users/s1/gameStats/main')));
  });

  it('counts one episode log per deterministic id and no updates', async () => {
    const db = dbFor('l1');
    const log = () =>
      setDoc(doc(db, 'users/l1/gameLogs/ep_abc'), {
        kind: 'episode',
        dayKey: dayKey(),
        at: serverTimestamp(),
      });
    await assertSucceeds(log());
    await assertFails(log());
    await assertFails(
      setDoc(
        doc(db, 'users/l1/gameLogs/ep_abc'),
        { kind: 'episode', dayKey: dayKey(), at: serverTimestamp() },
        { merge: true },
      ),
    );
  });
});
