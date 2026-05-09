"use client";

import { useState } from "react";
import { usePreferencesStore } from "@/store/preferences";
import { REGIONS, getRegion } from "@/lib/regions";

const DEFAULT_COUNTRY = "US";
const DEFAULT_CURRENCY = "USD";

function detectFromBrowser(): { country: string; currency: string } {
  if (typeof navigator === "undefined") {
    return { country: DEFAULT_COUNTRY, currency: DEFAULT_CURRENCY };
  }
  const locale = navigator.language || "en-US";
  const regionPart = locale.split("-")[1]?.toUpperCase();
  const match = regionPart ? REGIONS.find((r) => r.code === regionPart) : null;
  if (match) {
    return { country: match.code, currency: match.currency };
  }
  // Fallback: try to infer from full language tag
  try {
    const intlRegion = new Intl.Locale(locale).maximize().region;
    if (intlRegion) {
      const r = REGIONS.find((x) => x.code === intlRegion);
      if (r) return { country: r.code, currency: r.currency };
    }
  } catch {}
  return { country: DEFAULT_COUNTRY, currency: DEFAULT_CURRENCY };
}

export default function PreferencesSelector() {
  const [open, setOpen] = useState(false);
  const { country, currency, setAll } = usePreferencesStore();

  const [tempCountry, setTempCountry] = useState(country);
  const [tempCurrency, setTempCurrency] = useState(currency);

  const currentRegion = getRegion(country);

  // Deduplicate currencies (multiple EU countries share EUR)
  const uniqueCurrencies = REGIONS.filter(
    (r, i, arr) => arr.findIndex((x) => x.currency === r.currency) === i
  );

  function handleOpen() {
    setTempCountry(country);
    setTempCurrency(currency);
    setOpen(true);
  }

  function handleCountryChange(code: string) {
    const region = getRegion(code);
    setTempCountry(code);
    setTempCurrency(region.currency);
  }

  function handleSave() {
    setAll(tempCountry, tempCurrency);
    setOpen(false);
  }

  function handleResetDefault() {
    setTempCountry(DEFAULT_COUNTRY);
    setTempCurrency(DEFAULT_CURRENCY);
  }

  function handleDetectBrowser() {
    const detected = detectFromBrowser();
    setTempCountry(detected.country);
    setTempCurrency(detected.currency);
  }

  return (
    <>
      {/* Trigger pill */}
      <button
        suppressHydrationWarning
        onClick={handleOpen}
        className="hidden sm:flex items-center gap-1.5 px-2.5 py-1.5 border border-[#e0e0e0] rounded-sm hover:border-[#c8960c] transition-colors"
        aria-label="Change region or currency"
        title="Region / Currency"
      >
        <span className="text-[15px] leading-none">{currentRegion.flag}</span>
        <span className="font-['Inter'] text-[11px] font-semibold text-[#3a3a3a]">
          {currency}
        </span>
      </button>

      {/* Modal */}
      {open && (
        <div className="fixed inset-0 z-[300] flex items-center justify-center p-4">
          <div
            className="absolute inset-0 bg-black/50"
            onClick={() => setOpen(false)}
          />
          <div className="relative bg-white w-full max-w-md shadow-2xl rounded-sm">
            {/* Header */}
            <div className="flex items-center justify-between px-6 py-5 border-b border-[#eaeaea]">
              <div>
                <h2 className="font-['Cormorant_Garamond'] text-[22px] font-semibold text-[#1a1a1a]">
                  Your Preferences
                </h2>
                <p className="font-['Inter'] text-[12px] text-[#9b9b9b] mt-0.5">
                  Choose your region and preferred currency
                </p>
              </div>
              <button
                suppressHydrationWarning
                onClick={() => setOpen(false)}
                className="w-8 h-8 flex items-center justify-center text-[#9b9b9b] hover:text-[#1a1a1a] transition-colors"
              >
                <span className="material-symbols-outlined" style={{ fontSize: 20 }}>close</span>
              </button>
            </div>

            <div className="px-6 py-6 space-y-5">
              {/* Quick actions */}
              <div className="flex flex-wrap gap-2">
                <button
                  suppressHydrationWarning
                  onClick={handleDetectBrowser}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 border border-[#e0e0e0] rounded-sm font-['Inter'] text-[11px] font-semibold text-[#3a3a3a] hover:border-[#c8960c] hover:text-[#c8960c] transition-colors"
                >
                  <span className="material-symbols-outlined" style={{ fontSize: 14 }}>my_location</span>
                  Detect from Browser
                </button>
                <button
                  suppressHydrationWarning
                  onClick={handleResetDefault}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 border border-[#e0e0e0] rounded-sm font-['Inter'] text-[11px] font-semibold text-[#3a3a3a] hover:border-[#c8960c] hover:text-[#c8960c] transition-colors"
                >
                  <span className="material-symbols-outlined" style={{ fontSize: 14 }}>restart_alt</span>
                  Set US as Default
                </button>
              </div>

              {/* Country */}
              <div>
                <label className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] block mb-2">
                  Country / Region
                </label>
                <select
                  suppressHydrationWarning
                  value={tempCountry}
                  onChange={(e) => handleCountryChange(e.target.value)}
                  className="w-full border border-[#e0e0e0] rounded-sm px-3 py-2.5 font-['Inter'] text-[14px] text-[#1a1a1a] focus:outline-none focus:border-[#c8960c] bg-white"
                >
                  {REGIONS.map((r) => (
                    <option key={r.code} value={r.code}>
                      {r.flag}  {r.name}
                    </option>
                  ))}
                </select>
                <p className="font-['Inter'] text-[11px] text-[#9b9b9b] mt-1.5">
                  Occasions shown reflect your region's festivals and events.
                </p>
              </div>

              {/* Currency */}
              <div>
                <label className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] block mb-2">
                  Preferred Currency
                </label>
                <select
                  suppressHydrationWarning
                  value={tempCurrency}
                  onChange={(e) => setTempCurrency(e.target.value)}
                  className="w-full border border-[#e0e0e0] rounded-sm px-3 py-2.5 font-['Inter'] text-[14px] text-[#1a1a1a] focus:outline-none focus:border-[#c8960c] bg-white"
                >
                  {uniqueCurrencies.map((r) => (
                    <option key={r.currency} value={r.currency}>
                      {r.currencySymbol}  {r.currency}
                    </option>
                  ))}
                </select>
                <p className="font-['Inter'] text-[11px] text-[#9b9b9b] mt-1.5">
                  Displayed prices are indicative. All transactions are processed in INR.
                </p>
              </div>
            </div>

            {/* Footer */}
            <div className="px-6 py-4 border-t border-[#eaeaea] flex gap-3">
              <button
                suppressHydrationWarning
                onClick={() => setOpen(false)}
                className="flex-1 py-3 border border-[#e0e0e0] font-['Inter'] text-[12px] font-semibold text-[#6b6b6b] hover:border-[#1a1a1a] hover:text-[#1a1a1a] transition-colors rounded-sm"
              >
                Cancel
              </button>
              <button
                suppressHydrationWarning
                onClick={handleSave}
                className="flex-1 py-3 bg-[#1a1a1a] text-white font-['Inter'] text-[12px] font-semibold hover:bg-[#c8960c] transition-colors rounded-sm"
              >
                Save Preferences
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
