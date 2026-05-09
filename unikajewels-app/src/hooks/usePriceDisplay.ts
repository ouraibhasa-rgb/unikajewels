"use client";

import { usePreferencesStore } from "@/store/preferences";
import { REGIONS } from "@/lib/regions";
import { formatPrice } from "@/lib/currency";

export function usePriceDisplay() {
  const currency = usePreferencesStore((s) => s.currency);
  const region = REGIONS.find((r) => r.currency === currency) ?? REGIONS[0];

  function displayPrice(priceINR: number): string {
    if (currency === "INR") return formatPrice(priceINR, "INR");
    const converted = Math.round(priceINR * region.rateFromINR * 100) / 100;
    return formatPrice(converted, currency);
  }

  return { displayPrice, currency, symbol: region.currencySymbol };
}
