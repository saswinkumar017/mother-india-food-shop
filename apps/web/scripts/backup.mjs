import { writeFile } from "node:fs/promises";
import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";

const projectId = process.env.FIREBASE_PROJECT_ID ?? "mother-india-food-shop";
const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;
const privateKey = process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, "\n");

if (!clientEmail || !privateKey) {
  console.error("FIREBASE_CLIENT_EMAIL and FIREBASE_PRIVATE_KEY are required for backup");
  process.exit(1);
}

if (!getApps().length) {
  initializeApp({ credential: cert({ projectId, clientEmail, privateKey }) });
}

const db = getFirestore();
const collections = [
  "users", "products", "categories", "offers", "campaigns",
  "orders", "ledger", "auditLog", "settings", "content",
];

const snapshot = {};
for (const name of collections) {
  const docs = await db.collection(name).get();
  snapshot[name] = docs.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}

const stamp = new Date().toISOString().slice(0, 10);
const target = process.env.BACKUP_PATH ?? `backup-${stamp}.json`;
await writeFile(target, JSON.stringify(snapshot, null, 2));
console.log(`Wrote ${target} (${collections.length} collections)`);
