import { connect } from "cloudflare:sockets";
import type { Env } from "./db";
import { ApiError } from "./errors";

/**
 * Minimal SMTP client for Cloudflare Workers.
 *
 * Workers can open outbound TCP sockets on ports 465 (implicit TLS) and 587,
 * but not 25. Gmail accepts authenticated SMTP on smtp.gmail.com:465 with an
 * app password; the credentials live only in Worker secrets (SMTP_USER and
 * SMTP_PASS) and are never logged or returned.
 */

export interface SmtpMail {
  to: string;
  subject: string;
  text: string;
}

export interface SmtpConfig {
  host: string;
  port: number;
  user: string;
  pass: string;
  from: string;
}

export class SmtpNotConfiguredError extends Error {
  constructor() {
    super("smtp_not_configured");
    this.name = "SmtpNotConfiguredError";
  }
}

export function smtpConfigured(env: Env): boolean {
  return Boolean(env.SMTP_USER?.trim() && env.SMTP_PASS?.trim());
}

function smtpHost(env: Env): { host: string; port: number } {
  const parsedPort = Number(env.SMTP_PORT);
  return {
    host: env.SMTP_HOST?.trim() || "smtp.gmail.com",
    port: Number.isInteger(parsedPort) && parsedPort > 0 ? parsedPort : 465,
  };
}

function smtpConfigFromEnv(env: Env): SmtpConfig {
  const user = env.SMTP_USER?.trim() ?? "";
  const pass = env.SMTP_PASS?.trim() ?? "";
  if (!user || !pass) throw new SmtpNotConfiguredError();
  return {
    ...smtpHost(env),
    user,
    pass,
    from: env.SMTP_FROM?.trim() || `Mother India Food Shop <${user}>`,
  };
}

interface StoredSmtpRow {
  username: string;
  password_cipher: string;
  password_iv: string;
  updated_by: string;
  updated_at: number;
}

export interface EmailSettingsView {
  source: "developer" | "worker" | "none";
  username: string;
  hasPassword: boolean;
  updatedAt: number | null;
  updatedBy: string | null;
}

function bytesToBase64(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

function base64ToBytes(value: string): Uint8Array {
  const binary = atob(value);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

async function settingsKey(env: Env): Promise<CryptoKey> {
  // Reuse an existing Worker secret as key material so the encrypted App
  // Password is not recoverable from a D1 backup alone. A local-only fallback
  // keeps unit tests deterministic when no secrets are bound.
  const material = env.SMTP_SETTINGS_KEY?.trim() || env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim() || "mother-india-local-dev-smtp-key";
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`mifs-smtp-settings:${material}`));
  return crypto.subtle.importKey("raw", digest, "AES-GCM", false, ["encrypt", "decrypt"]);
}

async function encryptPassword(env: Env, plain: string): Promise<{ cipher: string; iv: string }> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await settingsKey(env);
  const encrypted = await crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, new TextEncoder().encode(plain));
  return { cipher: bytesToBase64(new Uint8Array(encrypted)), iv: bytesToBase64(iv) };
}

async function decryptPassword(env: Env, cipher: string, iv: string): Promise<string> {
  try {
    const key = await settingsKey(env);
    const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: base64ToBytes(iv) }, key, base64ToBytes(cipher));
    return new TextDecoder().decode(plain);
  } catch {
    throw new SmtpNotConfiguredError();
  }
}

async function getStoredSmtpRow(env: Env): Promise<StoredSmtpRow | null> {
  return env.DB.prepare(
    "SELECT username, password_cipher, password_iv, updated_by, updated_at FROM email_delivery_settings WHERE id = 'smtp'",
  ).first<StoredSmtpRow>();
}

/** Saved developer Gmail settings take priority over Worker secrets. */
export async function resolveSmtpConfig(env: Env): Promise<SmtpConfig> {
  const row = await getStoredSmtpRow(env);
  if (row) {
    const pass = await decryptPassword(env, row.password_cipher, row.password_iv);
    return {
      ...smtpHost(env),
      user: row.username,
      pass,
      from: env.SMTP_FROM?.trim() || `Mother India Food Shop <${row.username}>`,
    };
  }
  return smtpConfigFromEnv(env);
}

export async function emailDeliveryConfigured(env: Env): Promise<boolean> {
  try {
    await resolveSmtpConfig(env);
    return true;
  } catch {
    return false;
  }
}

export async function emailSettingsView(env: Env): Promise<EmailSettingsView> {
  const row = await getStoredSmtpRow(env);
  if (row) {
    let hasPassword = true;
    try {
      await decryptPassword(env, row.password_cipher, row.password_iv);
    } catch {
      hasPassword = false;
    }
    return {
      source: "developer",
      username: row.username,
      hasPassword,
      updatedAt: row.updated_at,
      updatedBy: row.updated_by,
    };
  }
  const user = env.SMTP_USER?.trim() ?? "";
  const hasEnvPassword = Boolean(env.SMTP_PASS?.trim());
  return {
    source: user && hasEnvPassword ? "worker" : "none",
    username: user,
    hasPassword: hasEnvPassword,
    updatedAt: null,
    updatedBy: null,
  };
}

export interface SaveEmailSettingsInput {
  username: string;
  appPassword?: string;
}

export async function saveEmailSettings(
  env: Env,
  actor: { uid: string },
  input: SaveEmailSettingsInput,
): Promise<EmailSettingsView> {
  const username = input.username.trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(username) || username.length > 254) {
    throw new ApiError(400, "invalid_email", "Enter a valid Gmail address.");
  }
  const cleanedPassword = input.appPassword?.replace(/\s+/g, "") ?? "";
  const existing = await getStoredSmtpRow(env);
  let cipher: string;
  let iv: string;
  if (cleanedPassword) {
    if (cleanedPassword.length < 8 || cleanedPassword.length > 100) {
      throw new ApiError(400, "invalid_app_password", "Enter the 16-character Gmail App Password.");
    }
    const encrypted = await encryptPassword(env, cleanedPassword);
    cipher = encrypted.cipher;
    iv = encrypted.iv;
  } else if (existing) {
    cipher = existing.password_cipher;
    iv = existing.password_iv;
  } else {
    throw new ApiError(400, "invalid_app_password", "Enter the 16-character Gmail App Password.");
  }
  const at = Date.now();
  await env.DB.prepare(
    `INSERT INTO email_delivery_settings (id, username, password_cipher, password_iv, updated_by, updated_at)
     VALUES ('smtp', ?, ?, ?, ?, ?)
     ON CONFLICT(id) DO UPDATE SET
       username = excluded.username,
       password_cipher = excluded.password_cipher,
       password_iv = excluded.password_iv,
       updated_by = excluded.updated_by,
       updated_at = excluded.updated_at`,
  )
    .bind(username, cipher, iv, actor.uid, at)
    .run();
  return emailSettingsView(env);
}

export async function resetEmailSettings(env: Env): Promise<EmailSettingsView> {
  await env.DB.prepare("DELETE FROM email_delivery_settings WHERE id = 'smtp'").run();
  return emailSettingsView(env);
}

export async function sendTestEmail(env: Env, to: string): Promise<void> {
  await sendSmtpMail(env, {
    to,
    subject: "Mother India Food Shop email test",
    text: [
      "This is a test email from the Mother India Food Shop app.",
      "",
      "If you received this, Gmail delivery for login codes is working.",
      "",
    ].join("\n"),
  });
}

/** Base64 for UTF-8 text without Node's Buffer. */
export function encodeBase64Utf8(value: string): string {
  const bytes = new TextEncoder().encode(value);
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

/** Strip CR/LF so caller-controlled text cannot inject SMTP commands or headers. */
export function sanitizeMailHeader(value: string): string {
  return value.replace(/[\r\n]+/g, " ").trim();
}

function sanitizeMailbox(value: string): string {
  return value.replace(/[\r\n<>]/g, "").trim();
}

function validMailbox(value: string): boolean {
  return /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(value);
}

function wrapBase64(value: string, width = 76): string {
  const lines: string[] = [];
  for (let i = 0; i < value.length; i += width) lines.push(value.slice(i, i + width));
  return lines.join("\r\n");
}

/** RFC 5322 plain-text message. Subject is ASCII so no encoded-word is needed. */
export function buildMimeMessage(mail: SmtpMail, from: string, date: Date = new Date()): string {
  const to = sanitizeMailbox(mail.to);
  const headers = [
    `From: ${sanitizeMailHeader(from)}`,
    `To: <${to}>`,
    `Subject: ${sanitizeMailHeader(mail.subject)}`,
    `Date: ${date.toUTCString()}`,
    `Message-ID: <${crypto.randomUUID()}@mother-india-food-shop.workers.dev>`,
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=UTF-8",
    "Content-Transfer-Encoding: base64",
  ];
  return `${headers.join("\r\n")}\r\n\r\n${wrapBase64(encodeBase64Utf8(mail.text))}\r\n`;
}

/** DATA payload with dot-stuffing and the terminating dot line. */
export function encodeSmtpData(message: string): string {
  const normalized = message.replace(/\r\n/g, "\n").replace(/\r/g, "\n").replace(/\n/g, "\r\n");
  const stuffed = normalized
    .split("\r\n")
    .map((line) => (line.startsWith(".") ? `.${line}` : line))
    .join("\r\n");
  return `${stuffed}\r\n.\r\n`;
}

const SMTP_TIMEOUT_MS = 12_000;

function withTimeout<T>(promise: Promise<T>, ms: number, label: string): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const timeout = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error(`SMTP ${label} timed out`)), ms);
  });
  return Promise.race([promise, timeout]).finally(() => {
    if (timer !== undefined) clearTimeout(timer);
  }) as Promise<T>;
}

export async function sendSmtpMail(env: Env, mail: SmtpMail): Promise<void> {
  const config = await resolveSmtpConfig(env);
  const to = sanitizeMailbox(mail.to);
  if (!validMailbox(to)) throw new Error("smtp_invalid_recipient");

  const socket = connect(
    { hostname: config.host, port: config.port },
    { secureTransport: "on", allowHalfOpen: false },
  );
  const reader = socket.readable.getReader();
  const writer = socket.writable.getWriter();
  const encoder = new TextEncoder();
  const decoder = new TextDecoder();
  let buffer = "";

  const readLine = async (): Promise<string> => {
    for (;;) {
      const newline = buffer.indexOf("\n");
      if (newline >= 0) {
        const line = buffer.slice(0, newline);
        buffer = buffer.slice(newline + 1);
        return line.endsWith("\r") ? line.slice(0, -1) : line;
      }
      const { value, done } = await reader.read();
      if (done) throw new Error("smtp_connection_closed");
      buffer += decoder.decode(value, { stream: true });
    }
  };

  const readReply = async (): Promise<{ code: number; text: string }> => {
    const lines: string[] = [];
    for (;;) {
      const line = await readLine();
      lines.push(line);
      const match = /^(\d{3})([ -])/.exec(line);
      if (!match) throw new Error("smtp_unexpected_reply");
      if (match[2] === " ") return { code: Number(match[1]), text: lines.join("\n") };
    }
  };

  const send = async (line: string): Promise<void> => {
    await writer.write(encoder.encode(`${line}\r\n`));
  };

  const expect = async (codes: number[], step: string): Promise<void> => {
    const reply = await readReply();
    if (!codes.includes(reply.code)) throw new Error(`smtp_${step}_rejected_${reply.code}`);
  };

  const session = (async () => {
    await socket.opened;
    await expect([220], "greeting");
    await send("EHLO mother-india-food-shop.workers.dev");
    await expect([250], "ehlo");
    await send("AUTH LOGIN");
    await expect([334], "auth_login");
    await send(encodeBase64Utf8(config.user));
    await expect([334], "username");
    await send(encodeBase64Utf8(config.pass));
    await expect([235], "password");
    await send(`MAIL FROM:<${sanitizeMailbox(config.user)}>`);
    await expect([250], "mail_from");
    await send(`RCPT TO:<${to}>`);
    await expect([250, 251], "rcpt_to");
    await send("DATA");
    await expect([354], "data");
    const mime = buildMimeMessage({ ...mail, to }, config.from);
    await writer.write(encoder.encode(encodeSmtpData(mime)));
    await expect([250], "message");
    try {
      await send("QUIT");
      await expect([221], "quit");
    } catch {
      // The message is already accepted; a failed QUIT must not fail delivery.
    }
  })();

  try {
    await withTimeout(session, SMTP_TIMEOUT_MS, "send");
  } finally {
    try {
      await reader.cancel();
    } catch {
      // Reader may already be closed.
    }
    try {
      await writer.close();
    } catch {
      // Writer may already be closed.
    }
    try {
      socket.close();
    } catch {
      // Socket may already be closed.
    }
  }
}
