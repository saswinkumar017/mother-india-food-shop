import { GoogleAuth } from "google-auth-library";

const keyFile = "N:/Projects/freelancing/mother-india-food-shop/secrets/mother-india-food-shop-firebase-adminsdk-fbsvc-4391db71cd.json";
const appId = "1:267283807316:android:66dec82ce6e6ca09cd81c1";
const sha = "59:48:8F:88:20:A9:A1:9B:72:3A:D1:99:3E:7F:95:00:11:71:FD:56";

const auth = new GoogleAuth({ keyFilename: keyFile, scopes: ["https://www.googleapis.com/auth/cloud-platform"] });
const client = await auth.getClient();
const token = await client.getAccessToken();
const url = `https://firebase.googleapis.com/v1beta1/projects/-/androidApps/${appId}/sha`;
const response = await fetch(url, {
  method: "POST",
  headers: { Authorization: `Bearer ${token.token}`, "Content-Type": "application/json" },
  body: JSON.stringify({ shaHash: sha, certType: "SHA_1" }),
});
console.log(response.status, await response.text());
