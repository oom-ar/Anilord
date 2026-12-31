// Uploads build/game_catalog.json to gameCatalog/{tasks,shop,config}.
//
// One-time setup:
//   npm install --prefix tools firebase-admin
//   dart run tools/export_game_catalog.dart
//   GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json \
//     node tools/upload_game_catalog.mjs
//
// Run it again every week so the weekly offers and their expiry are refreshed.
// The rules read these three documents; clients can only read them.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(new URL('./package.json', import.meta.url));
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

const catalog = JSON.parse(readFileSync('build/game_catalog.json', 'utf8'));
initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GOOGLE_CLOUD_PROJECT || 'anilord281474',
});
const db = getFirestore();
await db.doc('gameCatalog/tasks').set(catalog.tasks);
const shop = { ...catalog.shop };
shop.offersUntil = Timestamp.fromDate(new Date(shop.offersUntil));
await db.doc('gameCatalog/shop').set(shop);
await db.doc('gameCatalog/config').set(catalog.config);
console.log('Uploaded gameCatalog/{tasks,shop,config}.');
