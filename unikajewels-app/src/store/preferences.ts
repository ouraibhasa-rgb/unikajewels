/**
 * UI Preferences Store — Language, Currency, Country
 */

import { create } from "zustand";
import { persist } from "zustand/middleware";

interface PreferencesStore {
  country: string;
  language: string;
  currency: string;

  setCountry: (country: string) => void;
  setLanguage: (language: string) => void;
  setCurrency: (currency: string) => void;
  setAll: (prefs: { country: string; language: string; currency: string }) => void;
}

// Country to default currency mapping
const COUNTRY_CURRENCY: Record<string, string> = {
  IN: "INR",
  US: "USD",
  GB: "GBP",
  AE: "AED",
  DE: "EUR",
  FR: "EUR",
  IT: "EUR",
  ES: "EUR",
};

export const usePreferencesStore = create<PreferencesStore>()(
  persist(
    (set) => ({
      country: "IN",
      language: "en",
      currency: "INR",

      setCountry: (country) =>
        set({
          country,
          currency: COUNTRY_CURRENCY[country] || "USD",
        }),

      setLanguage: (language) => set({ language }),

      setCurrency: (currency) => set({ currency }),

      setAll: (prefs) => set(prefs),
    }),
    {
      name: "unikajewels-preferences",
    }
  )
);
