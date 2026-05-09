"use client";

import Link from "next/link";
import { usePreferencesStore } from "@/store/preferences";
import { getRegion } from "@/lib/regions";

export default function OccasionsSection() {
  const country = usePreferencesStore((s) => s.country);
  const region = getRegion(country);

  return (
    <div className="flex flex-wrap justify-center gap-3">
      {region.occasions.map((occasion) => (
        <Link
          key={occasion}
          href={`/shop?occasion=${encodeURIComponent(occasion.toLowerCase().replace(/[\s']/g, "-"))}`}
          className="px-6 py-2.5 rounded-full border border-[#e0e0e0] font-['Inter'] text-[13px] font-medium text-[#3a3a3a] hover:border-[#c8960c] hover:text-[#c8960c] hover:bg-[#fdf5e0] transition-all duration-200"
        >
          {occasion}
        </Link>
      ))}
    </div>
  );
}
