import Image from "next/image";
import Link from "next/link";
import { ArrowUpRight } from "lucide-react";

export type BatchNote = {
  slug: string;
  name: string;
  categoryName: string;
  description: string;
};

type BatchStoryProps = {
  notes: BatchNote[];
  headline?: string;
};

export function BatchStory({ notes, headline }: BatchStoryProps) {
  return (
    <section className="relative overflow-hidden bg-pine text-cream" aria-labelledby="batch-heading">
      <div className="grid lg:grid-cols-[0.92fr_1.08fr]">
        <div className="relative min-h-[260px] sm:min-h-[340px] lg:min-h-[660px]">
          <Image
            src="/images/wide-kadai.jpg"
            alt="A kadai of halwa at the Mother India counter, steam rising"
            fill
            sizes="(min-width: 1024px) 46vw, 100vw"
            className="object-cover object-[50%_55%]"
          />
          <span aria-hidden className="absolute inset-0 bg-gradient-to-t from-pine via-pine/10 to-transparent lg:bg-gradient-to-r lg:from-transparent lg:via-transparent lg:to-pine/60" />
          <p className="absolute bottom-4 left-4 right-4 font-mono text-[9.5px] uppercase leading-relaxed tracking-[0.18em] text-cream/70 sm:bottom-6 sm:left-6 lg:right-16">
            Kadai at the counter <span className="mx-1 text-marigold">/</span> halwa, slow-cooked
          </p>
        </div>

        <div className="px-5 py-12 sm:px-8 lg:px-14 lg:py-20">
          <p className="eyebrow text-marigold">The batch list</p>
          <h2
            id="batch-heading"
            className="font-display mt-3 max-w-[15ch] text-[clamp(2.1rem,4vw,3.8rem)] font-black leading-[0.96] tracking-[-0.02em]"
          >
            {headline ?? "The kadai sets the pace."}
          </h2>
          <p className="mt-4 max-w-lg text-sm leading-relaxed text-cream/65">
            Start with the three lines that set the pace: slow-cooked halwa, hand-twisted murukku
            and jalebi made through the day.
          </p>

          <ol className="mt-8 border-t border-cream/20">
            {notes.map((note, index) => (
              <li key={note.slug}>
                <Link
                  href={`/menu/${note.slug}`}
                  className="group grid grid-cols-[2rem_minmax(0,1fr)_auto] items-start gap-3 border-b border-cream/15 py-4 transition-colors hover:bg-cream/[0.04]"
                >
                  <span className="font-mono text-[10px] text-marigold/80">0{index + 1}</span>
                  <span className="min-w-0">
                    <span className="font-mono text-[9px] uppercase tracking-[0.16em] text-cream/40">{note.categoryName}</span>
                    <span className="font-display mt-0.5 block text-lg font-bold leading-tight text-cream transition-colors group-hover:text-marigold">
                      {note.name}
                    </span>
                    <span className="mt-1 block max-w-[42ch] text-[12.5px] leading-relaxed text-cream/55">{note.description}</span>
                  </span>
                  <ArrowUpRight
                    size={16}
                    aria-hidden
                    className="mt-1 shrink-0 text-marigold/70 transition-transform duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5 group-hover:text-marigold"
                  />
                </Link>
              </li>
            ))}
          </ol>

          <Link
            href="/menu"
            className="group mt-7 inline-flex min-h-11 items-center gap-2 font-mono text-[11px] uppercase tracking-[0.16em] text-marigold"
          >
            See what is on the counter
            <span aria-hidden className="h-px w-8 bg-marigold transition-all duration-300 group-hover:w-12" />
          </Link>
        </div>
      </div>
    </section>
  );
}
