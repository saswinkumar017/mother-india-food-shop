export function WaveDivider({ fill, className = "" }: { fill: string; className?: string }) {
  return (
    <div className={`pointer-events-none relative -mb-px leading-none ${className}`} aria-hidden="true">
      <svg viewBox="0 0 1440 90" preserveAspectRatio="none" className="block h-[60px] w-full sm:h-[90px]">
        <path d="M0 44C180 8 360 8 540 40C720 72 900 88 1080 62C1260 36 1350 18 1440 32V90H0V44Z" fill={fill} />
      </svg>
    </div>
  );
}
