import { useSyncExternalStore } from "react";
import type { Product } from "@/lib/types";

export interface CartLine {
  productId: string;
  name: string;
  imageUrl: string;
  pricePaise: number;
  qty: number;
}

const KEY = "mifs-cart";
const EMPTY: CartLine[] = [];
const listeners = new Set<() => void>();
let cache: CartLine[] = [];
let cachedRaw: string | null = null;

function subscribe(listener: () => void) {
  listeners.add(listener);
  if (typeof window !== "undefined") window.addEventListener("storage", listener);
  return () => {
    listeners.delete(listener);
    if (typeof window !== "undefined") window.removeEventListener("storage", listener);
  };
}

function getSnapshot(): CartLine[] {
  if (typeof window === "undefined") return EMPTY;
  const raw = window.localStorage.getItem(KEY);
  if (raw !== cachedRaw) {
    cachedRaw = raw;
    try { cache = raw ? (JSON.parse(raw) as CartLine[]) : []; }
    catch { cache = []; }
  }
  return cache;
}

function getServerSnapshot(): CartLine[] {
  return EMPTY;
}

function publish(next: CartLine[]) {
  cache = next;
  cachedRaw = JSON.stringify(next);
  if (typeof window !== "undefined") window.localStorage.setItem(KEY, cachedRaw);
  listeners.forEach((listener) => listener());
}

export function useCart() {
  return useSyncExternalStore(subscribe, getSnapshot, getServerSnapshot);
}

export function addToCart(product: Product, pricePaise: number, qty = 1) {
  const lines = [...getSnapshot()];
  const existing = lines.find((line) => line.productId === product.id);
  if (existing) {
    existing.qty += qty;
    existing.pricePaise = pricePaise;
  } else {
    lines.push({ productId: product.id, name: product.name, imageUrl: product.imageUrl, pricePaise, qty });
  }
  publish(lines);
}

export function setQty(productId: string, qty: number) {
  const lines = getSnapshot()
    .filter((line) => qty > 0 || line.productId !== productId)
    .map((line) => line.productId === productId ? { ...line, qty } : line);
  publish(lines);
}

export function clearCart() {
  publish([]);
}
