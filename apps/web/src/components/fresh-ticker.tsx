export function FreshTicker() {
  const items = ["நெய் · GHEE", "FRESH HALWA", "முறுக்கு · MURUKKU", "MADE EVERY MORNING", "இனிப்பு · SWEETS", "SMALL BATCHES"];
  return (
    <div className="overflow-hidden border-y border-line bg-marigold py-3 text-ink" aria-label="Fresh from our counter">
      <div className="marquee-track">
        {[0, 1].map((copy) => (
          <div key={copy} className="flex shrink-0 items-center gap-8 pr-8 font-display text-sm tracking-[0.12em] sm:text-base" aria-hidden={copy === 1}>
            {items.map((item) => (
              <span key={`${copy}-${item}`} className="flex items-center gap-8">
                {item}<span className="text-brand">✦</span>
              </span>
            ))}
          </div>
        ))}
      </div>
    </div>
  );
}
