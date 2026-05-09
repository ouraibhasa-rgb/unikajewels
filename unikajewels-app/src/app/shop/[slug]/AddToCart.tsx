"use client";

import { useState } from "react";
import Link from "next/link";
import { useCartStore } from "@/store/cart";
import { formatPrice } from "@/lib/currency";
import type { ProductDetail, ProductVariant } from "@/types";

interface Props {
  product: ProductDetail;
  currency?: string;
}

export default function AddToCart({ product, currency = "INR" }: Props) {
  const [selectedVariant, setSelectedVariant] = useState<ProductVariant | null>(
    product.variants.find((v) => v.isActive && v.stock > 0) ?? null
  );
  const [qty, setQty] = useState(1);
  const [wishlisted, setWishlisted] = useState(false);
  const [added, setAdded] = useState(false);
  const addItem = useCartStore((s) => s.addItem);

  const price = selectedVariant?.price ?? product.basePrice;
  const inStock = selectedVariant ? selectedVariant.stock > 0 : (product.inventory?.quantity ?? 1) > 0;

  function handleAdd() {
    if (!inStock) return;
    addItem({
      productId: product.id,
      variantId: selectedVariant?.id,
      quantity: qty,
      title: product.title + (selectedVariant ? ` — ${selectedVariant.name}` : ""),
      price,
      image: product.primaryImage,
      sku: selectedVariant?.sku ?? product.sku,
    });
    setAdded(true);
    setTimeout(() => setAdded(false), 2500);
  }

  return (
    <div className="space-y-6">
      {/* Price */}
      <div className="flex items-end gap-3">
        <span className="font-['Playfair_Display'] text-[36px] leading-none text-[#1c1b1a]">
          {formatPrice(price, currency)}
        </span>
        {product.compareAtPrice && (
          <span className="font-['Inter'] text-[16px] text-[#77786f] line-through mb-1">
            {formatPrice(product.compareAtPrice, currency)}
          </span>
        )}
        {product.compareAtPrice && (
          <span className="bg-[#735c00] text-[#fcf9f6] font-['Inter'] text-[10px] font-semibold uppercase tracking-widest px-2 py-1 mb-1">
            Save {Math.round(((product.compareAtPrice - price) / product.compareAtPrice) * 100)}%
          </span>
        )}
      </div>

      {/* Variants (size) */}
      {product.variants.length > 0 && (
        <div>
          <div className="flex justify-between items-center mb-3">
            <span className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#1c1b1a]">
              Size
            </span>
            <a href="/size-guide" className="font-['Inter'] text-[11px] text-[#735c00] underline underline-offset-2 hover:no-underline">
              Size Guide
            </a>
          </div>
          <div className="flex flex-wrap gap-2">
            {product.variants.map((v) => (
              <button
                key={v.id}
                disabled={!v.isActive || v.stock === 0}
                onClick={() => setSelectedVariant(v)}
                className={`px-4 py-2 border font-['Inter'] text-[12px] font-semibold transition-all relative ${
                  !v.isActive || v.stock === 0
                    ? "border-[#e5e2e0] text-[#c8c7bd] cursor-not-allowed line-through"
                    : selectedVariant?.id === v.id
                    ? "border-[#735c00] bg-[#735c00] text-[#fcf9f6]"
                    : "border-[#c8c7bd] text-[#474740] hover:border-[#735c00] hover:text-[#735c00]"
                }`}
              >
                {v.name}
                {v.stock > 0 && v.stock <= 3 && (
                  <span className="absolute -top-1.5 -right-1.5 w-3 h-3 bg-[#ba1a1a] rounded-full" title="Low stock" />
                )}
              </button>
            ))}
          </div>
          {selectedVariant && selectedVariant.stock <= 3 && selectedVariant.stock > 0 && (
            <p className="font-['Inter'] text-[11px] text-[#ba1a1a] mt-2">
              Only {selectedVariant.stock} left in stock
            </p>
          )}
        </div>
      )}

      {/* Qty */}
      <div>
        <span className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#1c1b1a] block mb-3">
          Quantity
        </span>
        <div className="flex items-center border border-[#c8c7bd] w-32">
          <button
            onClick={() => setQty((q) => Math.max(1, q - 1))}
            className="w-10 h-10 flex items-center justify-center hover:bg-[#f7f3f1] transition-colors"
          >
            <span className="material-symbols-outlined text-base">remove</span>
          </button>
          <span className="flex-1 text-center font-['Inter'] text-[14px] font-semibold">{qty}</span>
          <button
            onClick={() => setQty((q) => q + 1)}
            className="w-10 h-10 flex items-center justify-center hover:bg-[#f7f3f1] transition-colors"
          >
            <span className="material-symbols-outlined text-base">add</span>
          </button>
        </div>
      </div>

      {/* CTA buttons */}
      <div className="flex gap-3">
        <button
          onClick={handleAdd}
          disabled={!inStock}
          className={`flex-1 py-4 font-['Inter'] text-[12px] font-semibold uppercase tracking-widest transition-all duration-300 ${
            !inStock
              ? "bg-[#e5e2e0] text-[#77786f] cursor-not-allowed"
              : added
              ? "bg-[#046307] text-[#fcf9f6]"
              : "bg-[#1c1b1a] text-[#fcf9f6] hover:bg-[#735c00]"
          }`}
        >
          {!inStock ? "Out of Stock" : added ? "Added to Cart ✓" : "Add to Cart"}
        </button>
        <button
          onClick={() => setWishlisted((w) => !w)}
          className="w-14 h-14 border border-[#c8c7bd] flex items-center justify-center hover:border-[#735c00] transition-colors"
          aria-label="Add to wishlist"
        >
          <span
            className="material-symbols-outlined text-xl"
            style={{ fontVariationSettings: wishlisted ? "'FILL' 1" : "'FILL' 0", color: wishlisted ? "#735c00" : "#1c1b1a" }}
          >
            favorite
          </span>
        </button>
      </div>

      {added && (
        <div className="flex items-center justify-between bg-[#f7f3f1] border border-[#c8c7bd] px-4 py-3">
          <span className="font-['Inter'] text-[13px] text-[#1c1b1a]">Item added to your cart</span>
          <Link href="/cart" className="font-['Inter'] text-[12px] font-semibold text-[#735c00] underline underline-offset-2 hover:no-underline">
            View Cart →
          </Link>
        </div>
      )}

      {/* Trust signals */}
      <div className="border-t border-[#e5e2e0] pt-6 space-y-3">
        {[
          { icon: "verified", text: "Certified authentic with certificate of authenticity" },
          { icon: "assignment_return", text: `${product.returnEligible ? "30-day" : "Exchange only"} return policy` },
          { icon: "local_shipping", text: "Free shipping on orders above ₹5,000" },
          { icon: "workspace_premium", text: product.warranty ?? "Lifetime craftsmanship warranty" },
        ].map(({ icon, text }) => (
          <div key={icon} className="flex items-start gap-3">
            <span className="material-symbols-outlined text-[#735c00] text-xl flex-shrink-0 mt-0.5">{icon}</span>
            <span className="font-['Inter'] text-[13px] text-[#474740] leading-snug">{text}</span>
          </div>
        ))}
      </div>
    </div>
  );
}
