import { create } from "zustand";
import { persist } from "zustand/middleware";

interface PreferencesStore {
  country: string;
  currency: string;
  setCountry: (country: string) => void;
  setCurrency: (currency: string) => void;
  setAll: (country: string, currency: string) => void;
}

export const usePreferencesStore = create<PreferencesStore>()(
  persist(
    (set) => ({
      country: "IN",
      currency: "INR",
      setCountry: (country) => set({ country }),
      setCurrency: (currency) => set({ currency }),
      setAll: (country, currency) => set({ country, currency }),
    }),
    { name: "unikajewels-prefs" }
  )
);
