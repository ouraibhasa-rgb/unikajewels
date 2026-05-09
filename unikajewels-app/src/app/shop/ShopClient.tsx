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
    <div className="max-w-[1400px] mx-auto px-4 md:px-10 py-8">
      {/* Toolbar */}
      <div className="flex items-center justify-between gap-4 mb-6 pb-4 border-b border-[#eaeaea]">
        <div className="flex items-center gap-3">
          <button
            onClick={() => setMobileFiltersOpen(true)}
            className="lg:hidden flex items-center gap-2 border border-[#e0e0e0] px-4 py-2 rounded-sm font-['Inter'] text-[12px] font-semibold text-[#3a3a3a] hover:border-[#c8960c] transition-colors"
          >
            <span className="material-symbols-outlined" style={{ fontSize: 16 }}>tune</span>
            Filters {activeFilterCount > 0 && `(${activeFilterCount})`}
          </button>
          <span className="font-['Inter'] text-[13px] text-[#6b6b6b]">
            {total} {total === 1 ? "result" : "results"}
            {currentSearch && <> for &ldquo;<strong className="text-[#1a1a1a]">{currentSearch}</strong>&rdquo;</>}
          </span>
        </div>

        <div className="flex items-center gap-3">
          <label className="font-['Inter'] text-[12px] text-[#6b6b6b] hidden sm:block">Sort by:</label>
          <select
            value={currentSort}
            onChange={(e) => updateParam("sort", e.target.value)}
            className="border border-[#e0e0e0] rounded-sm font-['Inter'] text-[13px] font-medium text-[#1a1a1a] py-2 pl-3 pr-8 focus:outline-none focus:border-[#c8960c] bg-white cursor-pointer"
          >
            {FILTER_OPTIONS.sortOptions.map((o) => (
              <option key={o.value} value={o.value}>{o.label}</option>
            ))}
          </select>
        </div>
      </div>

      <div className="flex gap-8">
        {/* Sidebar — desktop */}
        <aside className="hidden lg:block w-52 flex-shrink-0">
          {activeFilterCount > 0 && (
            <button
              onClick={() => router.push(pathname)}
              className="flex items-center gap-1.5 text-[12px] font-semibold text-[#c8960c] hover:text-[#a07808] transition-colors mb-5 font-['Inter']"
            >
              <span className="material-symbols-outlined" style={{ fontSize: 15 }}>close</span>
              Clear all filters
            </button>
          )}
          <FilterPanel
            currentCategory={currentCategory}
            currentMetal={currentMetal}
            currentMin={currentMin}
            currentMax={currentMax}
            updateParam={updateParam}
          />
        </aside>

        {/* Grid */}
        <div className="flex-1 min-w-0">
          {products.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-32 text-center">
              <span className="material-symbols-outlined text-[#d0d0d0]" style={{ fontSize: 56 }}>diamond</span>
              <h3 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-[#1a1a1a] mt-4 mb-2">
                No results found
              </h3>
              <p className="font-['Inter'] text-[14px] text-[#6b6b6b] mb-6">
                Try adjusting your filters or search terms.
              </p>
              <button
                onClick={() => router.push(pathname)}
                className="btn-outline text-[11px] px-8 py-3"
              >
                Clear Filters
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-2 xl:grid-cols-3 gap-4 md:gap-6">
              {products.map((p) => (
                <ProductCard key={p.id} product={p} />
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Mobile drawer */}
      {mobileFiltersOpen && (
        <div className="fixed inset-0 z-[100] lg:hidden">
          <div className="absolute inset-0 bg-black/50" onClick={() => setMobileFiltersOpen(false)} />
          <div className="absolute right-0 top-0 bottom-0 w-[300px] bg-white overflow-y-auto">
            <div className="flex justify-between items-center px-5 py-4 border-b border-[#eaeaea]">
              <span className="font-['Cormorant_Garamond'] text-[22px] font-semibold">Filters</span>
              <button onClick={() => setMobileFiltersOpen(false)}>
                <span className="material-symbols-outlined text-[#6b6b6b]">close</span>
              </button>
            </div>
            <div className="p-5">
              {activeFilterCount > 0 && (
                <button
                  onClick={() => { router.push(pathname); setMobileFiltersOpen(false); }}
                  className="flex items-center gap-1.5 text-[12px] font-semibold text-[#c8960c] mb-5 font-['Inter']"
                >
                  <span className="material-symbols-outlined" style={{ fontSize: 15 }}>close</span>
                  Clear all filters
                </button>
              )}
              <FilterPanel
                currentCategory={currentCategory}
                currentMetal={currentMetal}
                currentMin={currentMin}
                currentMax={currentMax}
                updateParam={updateParam}
              />
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

interface FilterPanelProps {
  currentCategory: string;
  currentMetal: string;
  currentMin: string;
  currentMax: string;
  updateParam: (key: string, value: string | null) => void;
}

function FilterPanel({ currentCategory, currentMetal, currentMin, currentMax, updateParam }: FilterPanelProps) {
  return (
    <div className="space-y-7">
      {/* Category */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] mb-3">
          Category
        </h4>
        <ul className="space-y-1">
          {FILTER_OPTIONS.categories.map((cat) => {
            const slug = cat.toLowerCase().replace(/\s+/g, "-").replace(/'/g, "");
            const active = currentCategory === slug || currentCategory === cat.toLowerCase();
            return (
              <li key={cat}>
                <button
                  onClick={() => updateParam("category", active ? null : slug)}
                  className={`w-full text-left font-['Inter'] text-[13px] py-1.5 px-2 rounded-sm transition-colors ${
                    active
                      ? "text-[#c8960c] font-semibold bg-[#fdf5e0]"
                      : "text-[#3a3a3a] hover:text-[#c8960c] hover:bg-[#fafafa]"
                  }`}
                >
                  {cat}
                </button>
              </li>
            );
          })}
        </ul>
      </div>

      {/* Divider */}
      <div className="border-t border-[#eaeaea]" />

      {/* Metal */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] mb-3">
          Metal
        </h4>
        <div className="flex flex-wrap gap-2">
          {FILTER_OPTIONS.metals.map((metal) => {
            const active = currentMetal.toLowerCase() === metal.toLowerCase();
            return (
              <button
                key={metal}
                onClick={() => updateParam("metal", active ? null : metal)}
                className={`px-3 py-1.5 border rounded-sm font-['Inter'] text-[11px] font-semibold transition-all ${
                  active
                    ? "border-[#c8960c] bg-[#c8960c] text-white"
                    : "border-[#e0e0e0] text-[#3a3a3a] hover:border-[#c8960c] hover:text-[#c8960c]"
                }`}
              >
                {metal}
              </button>
            );
          })}
        </div>
      </div>

      {/* Divider */}
      <div className="border-t border-[#eaeaea]" />

      {/* Price */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] mb-3">
          Price Range (₹)
        </h4>
        <div className="flex gap-2 items-center">
          <input
            type="number"
            placeholder="Min"
            defaultValue={currentMin}
            onBlur={(e) => updateParam("min", e.target.value || null)}
            className="w-full border border-[#e0e0e0] rounded-sm px-3 py-2 font-['Inter'] text-[13px] focus:outline-none focus:border-[#c8960c] placeholder:text-[#c0c0c0]"
          />
          <span className="text-[#c0c0c0] font-['Inter']">—</span>
          <input
            type="number"
            placeholder="Max"
            defaultValue={currentMax}
            onBlur={(e) => updateParam("max", e.target.value || null)}
            className="w-full border border-[#e0e0e0] rounded-sm px-3 py-2 font-['Inter'] text-[13px] focus:outline-none focus:border-[#c8960c] placeholder:text-[#c0c0c0]"
          />
        </div>
        <div className="flex flex-wrap gap-2 mt-3">
          {[
            { label: "Under ₹25K", min: "", max: "25000" },
            { label: "₹25K–75K", min: "25000", max: "75000" },
            { label: "₹75K+", min: "75000", max: "" },
          ].map((p) => (
            <button
              key={p.label}
              onClick={() => { updateParam("min", p.min || null); updateParam("max", p.max || null); }}
              className="font-['Inter'] text-[11px] font-medium text-[#c8960c] hover:text-[#a07808] underline underline-offset-2 transition-colors"
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>

      {/* Divider */}
      <div className="border-t border-[#eaeaea]" />

      {/* Toggles */}
      <div>
        <h4 className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] mb-3">
          Filter By
        </h4>
        <div className="space-y-2.5">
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
              <div className="w-4 h-4 border border-[#d0d0d0] rounded-sm peer-checked:bg-[#c8960c] peer-checked:border-[#c8960c] transition-colors" />
              <span className="font-['Inter'] text-[13px] text-[#3a3a3a] group-hover:text-[#c8960c] transition-colors">
                {label}
              </span>
            </label>
          ))}
        </div>
      </div>
    </div>
  );
}
