"use client";

import { useRouter, useSearchParams, usePathname } from "next/navigation";
import { useCallback, useState } from "react";
import ProductCard from "@/components/product/ProductCard";
import { FILTER_OPTIONS } from "@/lib/mock-data";
import type { ProductCard as ProductCardType } from "@/types";

interface Props {
  products: ProductCardType[];
  total: number;
}

export default function ShopClient({ products, total }: Props) {
  const router = useRouter();
  const pathname = usePathname();
  const searchParams = useSearchParams();
  const [mobileFiltersOpen, setMobileFiltersOpen] = useState(false);

  const updateParam = useCallback(
    (key: string, value: string | null) => {
      const params = new URLSearchParams(searchParams.toString());
      if (value === null || value === "") {
        params.delete(key);
      } else {
        params.set(key, value);
      }
      params.delete("page");
      router.push(`${pathname}?${params.toString()}`);
    },
    [router, pathname, searchParams]
  );

  const currentCategory = searchParams.get("category") ?? "";
  const currentMetal = searchParams.get("metal") ?? "";
  const currentSort = searchParams.get("sort") ?? "recommended";
  const currentSearch = searchParams.get("search") ?? "";
  const currentMin = searchParams.get("min") ?? "";
  const currentMax = searchParams.get("max") ?? "";

  const activeFilterCount = [currentCategory, currentMetal, currentMin, currentMax].filter(Boolean).length;

  return (
    <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-12">
      {/* Search + Sort bar */}
      <div className="flex flex-col sm:flex-row gap-4 items-stretch sm:items-center justify-between mb-8">
        <div className="flex items-center gap-3">
          <div className="relative flex-1 sm:w-72">
            <span className="material-symbols-outlined absolute left-3 top-1/2 -translate-y-1/2 text-[#77786f] text-xl">
              search
            </span>
            <input
              type="text"
              placeholder="Search jewellery..."
              defaultValue={currentSearch}
              onKeyDown={(e) => {
                if (e.key === "Enter") updateParam("search", (e.target as HTMLInputElement).value);
              }}
              className="w-full pl-10 pr-4 py-2.5 border-b border-[#1c1b1a] bg-transparent font-['Inter'] text-[14px] focus:outline-none focus:border-[#735c00] placeholder:text-[#77786f]"
            />
          </div>
          <button
            onClick={() => setMobileFiltersOpen(true)}
            className="lg:hidden flex items-center gap-1.5 ghost-button px-4 py-2.5 font-['Inter'] text-[11px] font-semibold uppercase tracking-widest"
          >
            <span className="material-symbols-outlined text-base">tune</span>
            Filters {activeFilterCount > 0 && `(${activeFilterCount})`}
          </button>
        </div>

        <div className="flex items-center gap-4">
          <span className="font-['Inter'] text-[12px] text-[#474740] hidden sm:block">
            {total} {total === 1 ? "piece" : "pieces"}
          </span>
          <select
            value={currentSort}
            onChange={(e) => updateParam("sort", e.target.value)}
            className="border-b border-[#1c1b1a] bg-transparent font-['Inter'] text-[12px] font-semibold uppercase tracking-widest py-2 pr-6 focus:outline-none focus:border-[#735c00] cursor-pointer"
          >
            {FILTER_OPTIONS.sortOptions.map((o) => (
              <option key={o.value} value={o.value}>{o.label}</option>
            ))}
          </select>
        </div>
      </div>

      <div className="flex gap-10">
        {/* Sidebar — desktop */}
        <aside className="hidden lg:block w-56 flex-shrink-0">
          <FilterPanel
            currentCategory={currentCategory}
            currentMetal={currentMetal}
            currentMin={currentMin}
            currentMax={currentMax}
            updateParam={updateParam}
          />
        </aside>

        {/* Product grid */}
        <div className="flex-1 min-w-0">
          {products.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-32 text-center">
              <span className="material-symbols-outlined text-[#c8c7bd] text-6xl mb-4">diamond</span>
              <h3 className="font-['Playfair_Display'] text-[28px] text-[#1c1b1a] mb-2">No pieces found</h3>
              <p className="font-['Inter'] text-[14px] text-[#474740] mb-6">Try adjusting your filters or search terms.</p>
              <button
                onClick={() => router.push(pathname)}
                className="ghost-button px-8 py-3 font-['Inter'] text-[11px] font-semibold uppercase tracking-widest"
              >
                Clear Filters
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-x-6 gap-y-12">
              {products.map((p) => (
                <ProductCard key={p.id} product={p} />
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Mobile filter drawer */}
      {mobileFiltersOpen && (
        <div className="fixed inset-0 z-[100] lg:hidden">
          <div className="absolute inset-0 bg-black/40" onClick={() => setMobileFiltersOpen(false)} />
          <div className="absolute right-0 top-0 bottom-0 w-80 bg-[#fcf9f6] p-8 overflow-y-auto">
            <div className="flex justify-between items-center mb-8">
              <span className="font-['Playfair_Display'] text-[22px]">Filters</span>
              <button onClick={() => setMobileFiltersOpen(false)}>
                <span className="material-symbols-outlined">close</span>
              </button>
            </div>
            <FilterPanel
              currentCategory={currentCategory}
              currentMetal={currentMetal}
              currentMin={currentMin}
              currentMax={currentMax}
              updateParam={updateParam}
            />
          </div>
        </div>
      )}
    </div>
  );
}

// ─── Filter Panel (shared between sidebar and drawer) ───────────────────────

interface FilterPanelProps {
  currentCategory: string;
  currentMetal: string;
  currentMin: string;
  currentMax: string;
  updateParam: (key: string, value: string | null) => void;
}

function FilterPanel({ currentCategory, currentMetal, currentMin, currentMax, updateParam }: FilterPanelProps) {
  return (
    <div className="space-y-8">
      {/* Category */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-4">
          Category
        </h4>
        <div className="space-y-2">
          {FILTER_OPTIONS.categories.map((cat) => {
            const slug = cat.toLowerCase().replace(/\s+/g, "-").replace("'", "");
            const active = currentCategory === slug || currentCategory === cat.toLowerCase();
            return (
              <button
                key={cat}
                onClick={() => updateParam("category", active ? null : slug)}
                className={`block w-full text-left font-['Inter'] text-[13px] py-1 transition-colors ${
                  active ? "text-[#735c00] font-semibold" : "text-[#474740] hover:text-[#735c00]"
                }`}
              >
                {active && <span className="mr-1.5">›</span>}
                {cat}
              </button>
            );
          })}
        </div>
      </div>

      {/* Metal */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-4">
          Metal
        </h4>
        <div className="flex flex-wrap gap-2">
          {FILTER_OPTIONS.metals.map((metal) => {
            const active = currentMetal.toLowerCase() === metal.toLowerCase();
            return (
              <button
                key={metal}
                onClick={() => updateParam("metal", active ? null : metal)}
                className={`px-3 py-1 border font-['Inter'] text-[11px] font-semibold uppercase tracking-wide transition-all ${
                  active
                    ? "border-[#735c00] bg-[#735c00] text-[#fcf9f6]"
                    : "border-[#c8c7bd] text-[#474740] hover:border-[#735c00] hover:text-[#735c00]"
                }`}
              >
                {metal}
              </button>
            );
          })}
        </div>
      </div>

      {/* Price range */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-4">
          Price (₹)
        </h4>
        <div className="flex gap-3 items-center">
          <input
            type="number"
            placeholder="Min"
            defaultValue={currentMin}
            onBlur={(e) => updateParam("min", e.target.value || null)}
            className="w-full border-b border-[#c8c7bd] bg-transparent font-['Inter'] text-[13px] py-1 focus:outline-none focus:border-[#735c00] placeholder:text-[#c8c7bd]"
          />
          <span className="text-[#c8c7bd]">—</span>
          <input
            type="number"
            placeholder="Max"
            defaultValue={currentMax}
            onBlur={(e) => updateParam("max", e.target.value || null)}
            className="w-full border-b border-[#c8c7bd] bg-transparent font-['Inter'] text-[13px] py-1 focus:outline-none focus:border-[#735c00] placeholder:text-[#c8c7bd]"
          />
        </div>
        {/* Quick price presets */}
        <div className="flex flex-wrap gap-1.5 mt-3">
          {[
            { label: "Under ₹25K", min: "", max: "25000" },
            { label: "₹25K–₹75K", min: "25000", max: "75000" },
            { label: "₹75K+", min: "75000", max: "" },
          ].map((p) => (
            <button
              key={p.label}
              onClick={() => {
                updateParam("min", p.min || null);
                updateParam("max", p.max || null);
              }}
              className="font-['Inter'] text-[10px] text-[#735c00] underline underline-offset-2 hover:no-underline"
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>

      {/* Quick toggles */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-4">
          Filter By
        </h4>
        <div className="space-y-2">
          {[
            { label: "New Arrivals", key: "isNew" },
            { label: "Best Sellers", key: "isBestSeller" },
            { label: "Featured", key: "isFeatured" },
          ].map(({ label, key }) => (
            <label key={key} className="flex items-center gap-3 cursor-pointer group">
              <input
                type="checkbox"
                className="sr-only peer"
                defaultChecked={false}
                onChange={(e) => updateParam(key, e.target.checked ? "true" : null)}
              />
              <div className="w-4 h-4 border border-[#c8c7bd] peer-checked:bg-[#735c00] peer-checked:border-[#735c00] transition-colors flex items-center justify-center">
                <span className="material-symbols-outlined text-[#fcf9f6] text-[10px] hidden peer-checked:block">check</span>
              </div>
              <span className="font-['Inter'] text-[13px] text-[#474740] group-hover:text-[#735c00] transition-colors">
                {label}
              </span>
            </label>
          ))}
        </div>
      </div>
    </div>
  );
}
