import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { readFileSync } from "node:fs";

const keyFile = "N:/Projects/freelancing/mother-india-food-shop/secrets/mother-india-food-shop-firebase-adminsdk-fbsvc-4391db71cd.json";
const api = process.env.API_BASE_URL ?? "http://127.0.0.1:3000/api/v1";
const account = JSON.parse(readFileSync(keyFile, "utf8"));

if (!getApps().length) {
  initializeApp({
    credential: cert({ projectId: account.project_id, clientEmail: account.client_email, privateKey: account.private_key.replace(/\\n/g, "\n") }),
  });
}

const db = getFirestore();
async function fetchJson(path) {
  const response = await fetch(`${api}${path}`);
  if (!response.ok) throw new Error(`${path} returned ${response.status}`);
  return response.json();
}

const [menu, offers, shop, campaign, prices] = await Promise.all([
  fetchJson("/content/menu"),
  fetchJson("/content/offers"),
  fetchJson("/content/shop"),
  fetchJson("/content/campaign"),
  fetchJson("/prices"),
]);

const batch = db.batch();
batch.set(db.doc("content/menu"), menu);
batch.set(db.doc("content/offers"), offers);
batch.set(db.doc("content/shop"), shop);
batch.set(db.doc("content/campaign"), campaign);
batch.set(db.doc("content/prices_public"), prices);
await batch.commit();
console.log("Wrote content snapshots to Firestore:", ["menu", "offers", "shop", "campaign", "prices_public"].join(", "));

const login = await fetch(`${api}/auth/login`, {
  method: "POST",
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({ email: "dummy.tester@example.com", password: "Test12345" }),
});
if (login.ok) {
  const auth = await login.json();
  await db.doc(`users/${auth.uid}`).set({
    name: auth.name,
    email: auth.email,
    phone: "",
    role: "regular",
    isActive: false,
    balancePaise: 0,
    hasBalance: false,
    oldestUnpaidAt: null,
    mustChangePassword: false,
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
  }, { merge: true });
  console.log("Wrote user doc", auth.uid);
}
