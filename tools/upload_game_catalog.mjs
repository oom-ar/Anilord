// Uploads build/game_catalog.json to gameCatalog/{tasks,shop,config}.
//
// Used by .github/workflows/upload-catalog.yml, which runs it on catalog
// changes and every Saturday after midnight UTC to refresh weekly offers.
//
// Local run:
//   npm install --prefix tools firebase-admin
//   dart run tools/export_game_catalog.dart
//   GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json \
//     node tools/upload_game_catalog.mjs
//
// The rules read these three documents; clients can only read them.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(new URL('./package.json', import.meta.url));
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

const catalog = JSON.parse(readFileSync('build/game_catalog.json', 'utf8'));
const projectId = process.env.GOOGLE_CLOUD_PROJECT || 'anilord281474';
initializeApp({
  credential: applicationDefault(),
  projectId,
});
const db = getFirestore();

const tasks = catalog.tasks;
const shop = { ...catalog.shop };
if (typeof shop.offersUntil !== 'string') {
  throw new Error('The exported catalog has no offersUntil value.');
}
shop.offersUntil = Timestamp.fromDate(new Date(shop.offersUntil));

await db.doc('gameCatalog/tasks').set(tasks);
await db.doc('gameCatalog/shop').set(shop);
await db.doc('gameCatalog/config').set(catalog.config);

// Verify that all three documents are readable, and print counts only.
const [tasksSnap, shopSnap, configSnap] = await Promise.all([
  db.doc('gameCatalog/tasks').get(),
  db.doc('gameCatalog/shop').get(),
  db.doc('gameCatalog/config').get(),
]);
if (!tasksSnap.exists || !shopSnap.exists || !configSnap.exists) {
  throw new Error('Catalog verification failed: a document is missing.');
}
const taskData = tasksSnap.data() || {};
const shopData = shopSnap.data() || {};
const configData = configSnap.data() || {};
const counts = {
  rewards: Object.keys(taskData.rewards || {}).length,
  periods: Object.keys(taskData.periods || {}).length,
  prices: Object.keys(shopData.prices || {}).length,
  kinds: Object.keys(shopData.kinds || {}).length,
  weeklyOffers: Object.keys(shopData.offers || {}).length,
  badges: Object.keys(configData.badges || {}).length,
};
console.log(
  `Catalog verified in project ${projectId}: rewards=${counts.rewards}, ` +
    `periods=${counts.periods}, prices=${counts.prices}, kinds=${counts.kinds}, ` +
    `weeklyOffers=${counts.weeklyOffers}, badges=${counts.badges}.`,
);
