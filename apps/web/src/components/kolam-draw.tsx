export function KolamDraw({ className = "" }: { className?: string }) {
  return (
    <svg className={className} viewBox="0 0 600 600" fill="none" aria-hidden="true">
      <g stroke="currentColor" strokeWidth="1.2" strokeLinecap="round">
        <path className="kolam-path" d="M300 30c60 0 96 42 96 92 0 41-34 72-75 72-32 0-56-24-56-54 0-24 18-42 42-42 18 0 31 13 31 29 0 12-9 21-20 21" />
        <path className="kolam-path kolam-path-2" d="M300 570c-60 0-96-42-96-92 0-41 34-72 75-72 32 0 56 24 56 54 0 24-18 42-42 42-18 0-31-13-31-29 0-12 9-21 20-21" />
        <path className="kolam-path kolam-path-3" d="M30 300c0-60 42-96 92-96 41 0 72 34 72 75 0 32-24 56-54 56-24 0-42-18-42-42 0-18 13-31 29-31 12 0 21 9 21 20" />
        <path className="kolam-path kolam-path-4" d="M570 300c0 60-42 96-92 96-41 0-72-34-72-75 0-32 24-56 54-56 24 0 42 18 42 42 0 18-13 31-29 31-12 0-21-9-21-20" />
        <circle className="kolam-path kolam-path-5" cx="300" cy="300" r="118" />
        <circle className="kolam-path kolam-path-6" cx="300" cy="300" r="182" strokeDasharray="3 11" />
      </g>
    </svg>
  );
}
