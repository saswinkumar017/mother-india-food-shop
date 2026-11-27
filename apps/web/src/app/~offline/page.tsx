import Link from "next/link";

export const metadata = { title: "Offline" };

export default function OfflinePage() {
  return (
    <div className="mx-auto flex min-h-[70vh] max-w-xl flex-col items-center justify-center px-6 text-center">
      <p className="eyebrow text-brand">Showing saved data</p>
      <h1 className="font-display mt-4 text-5xl leading-none text-ink">You are offline.</h1>
      <p className="mt-4 text-muted">
        The menu and your card are saved on this device. New orders need a connection.
      </p>
      <Link href="/menu" className="button-primary mt-8">Browse the saved menu</Link>
    </div>
  );
}
