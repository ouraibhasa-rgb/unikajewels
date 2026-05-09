"use client";

import { useState } from "react";
import Link from "next/link";
import { useCartStore } from "@/store/cart";
import { usePriceDisplay } from "@/hooks/usePriceDisplay";
import type { ProductDetail, ProductVariant } from "@/types";

interface Props {
  product: ProductDetail;
}

export default function AddToCart({ product }: Props) {
  const { displayPrice } = usePriceDisplay();
  const [selectedVariant, setSelectedVariant] = useState<ProductVariant | null>(
    product.variants.find((v) => v.isActive && v.stock > 0) ?? null
  );
  const [qty, setQty] = useState(1);
  const [wishlisted, setWishlisted] = useState(false);
  const [added, setAdded] = useState(false);
  const addItem = useCartStore((s) => s.addItem);

  const price = selectedVariant?.price ?? product.basePrice;
  const inStock = selectedVariant ? selectedVariant.stock > 0 : (product.inventory?.quantity ?? 1) > 0;
  const discount = product.compareAtPrice
    ? Math.round(((product.compareAtPrice - price) / product.compareAtPrice) * 100)
    : 0;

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
    <div className="space-y-5">
      {/* Price */}
      <div className="flex items-baseline gap-3 flex-wrap">
        <span className="font-['Cormorant_Garamond'] text-[38px] font-semibold leading-none text-[#1a1a1a]">
          {displayPrice(price)}
        </span>
        {product.compareAtPrice && (
          <span className="font-['Inter'] text-[16px] text-[#9b9b9b] line-through">
            {displayPrice(product.compareAtPrice)}
          </span>
        )}
        {discount > 0 && (
          <span className="bg-[#d32f2f] text-white font-['Inter'] text-[11px] font-bold uppercase tracking-wide px-2 py-0.5 rounded-[2px]">
            {discount}% off
          </span>
        )}
      </div>
      <p className="font-['Inter'] text-[12px] text-[#6b6b6b]">Inclusive of all taxes</p>

      {/* Variants */}
      {product.variants.length > 0 && (
        <div className="border-t border-[#eaeaea] pt-5">
          <div className="flex justify-between items-center mb-3">
            <span className="font-['Inter'] text-[12px] font-bold uppercase tracking-[0.12em] text-[#1a1a1a]">
              Select Size
            </span>
            <a href="/size-guide" className="font-['Inter'] text-[12px] text-[#c8960c] underline underline-offset-2 hover:no-underline">
              Size Guide
            </a>
          </div>
          <div className="flex flex-wrap gap-2">
            {product.variants.map((v) => (
              <button
                key={v.id}
                disabled={!v.isActive || v.stock === 0}
                onClick={() => setSelectedVariant(v)}
                className={`relative px-4 py-2 border rounded-sm font-['Inter'] text-[13px] font-medium transition-all ${
                  !v.isActive || v.stock === 0
                    ? "border-[#e0e0e0] text-[#c0c0c0] cursor-not-allowed line-through"
                    : selectedVariant?.id === v.id
                    ? "border-[#1a1a1a] bg-[#1a1a1a] text-white"
                    : "border-[#d0d0d0] text-[#3a3a3a] hover:border-[#1a1a1a]"
                }`}
              >
                {v.name}
                {v.stock > 0 && v.stock <= 3 && (
                  <span className="absolute -top-1 -right-1 w-2.5 h-2.5 bg-[#d32f2f] rounded-full" />
                )}
              </button>
            ))}
          </div>
          {selectedVariant && selectedVariant.stock <= 3 && selectedVariant.stock > 0 && (
            <p className="font-['Inter'] text-[12px] text-[#d32f2f] mt-2">
              Only {selectedVariant.stock} left — order soon!
            </p>
          )}
        </div>
      )}

      {/* Quantity */}
      <div className="border-t border-[#eaeaea] pt-5">
        <span className="font-['Inter'] text-[12px] font-bold uppercase tracking-[0.12em] text-[#1a1a1a] block mb-3">
          Quantity
        </span>
        <div className="flex items-center border border-[#d0d0d0] rounded-sm w-32">
          <button
            onClick={() => setQty((q) => Math.max(1, q - 1))}
            className="w-10 h-10 flex items-center justify-center hover:bg-[#f5f5f5] transition-colors text-[#3a3a3a]"
          >
            <span className="material-symbols-outlined" style={{ fontSize: 18 }}>remove</span>
          </button>
          <span className="flex-1 text-center font-['Inter'] text-[14px] font-semibold text-[#1a1a1a]">{qty}</span>
          <button
            onClick={() => setQty((q) => q + 1)}
            className="w-10 h-10 flex items-center justify-center hover:bg-[#f5f5f5] transition-colors text-[#3a3a3a]"
          >
            <span className="material-symbols-outlined" style={{ fontSize: 18 }}>add</span>
          </button>
        </div>
      </div>

      {/* CTA */}
      <div className="flex gap-3 pt-1">
        <button
          onClick={handleAdd}
          disabled={!inStock}
          className={`flex-1 py-4 font-['Inter'] text-[13px] font-semibold uppercase tracking-[0.1em] rounded-sm transition-all duration-300 ${
            !inStock
              ? "bg-[#e0e0e0] text-[#9b9b9b] cursor-not-allowed"
              : added
              ? "bg-[#2e7d32] text-white"
              : "bg-[#1a1a1a] text-white hover:bg-[#c8960c]"
          }`}
        >
          {!inStock ? "Out of Stock" : added ? "Added to Cart ✓" : "Add to Cart"}
        </button>
        <button
          onClick={() => setWishlisted((w) => !w)}
          className="w-14 h-14 border border-[#d0d0d0] rounded-sm flex items-center justify-center hover:border-[#c8960c] transition-colors"
          aria-label="Add to wishlist"
        >
          <span
            className="material-symbols-outlined"
            style={{
              fontSize: 20,
              fontVariationSettings: wishlisted ? "'FILL' 1" : "'FILL' 0",
              color: wishlisted ? "#d32f2f" : "#6b6b6b",
            }}
          >
            favorite
          </span>
        </button>
      </div>

      {/* Added confirmation */}
      {added && (
        <div className="flex items-center justify-between bg-[#f5fbf5] border border-[#c8e6c9] px-4 py-3 rounded-sm">
          <div className="flex items-center gap-2">
            <span className="material-symbols-outlined text-[#2e7d32]" style={{ fontSize: 18, fontVariationSettings: "'FILL' 1" }}>check_circle</span>
            <span className="font-['Inter'] text-[13px] font-medium text-[#2e7d32]">Added to cart!</span>
          </div>
          <Link href="/cart" className="font-['Inter'] text-[12px] font-bold text-[#1a1a1a] underline underline-offset-2 hover:no-underline">
            View Cart →
          </Link>
        </div>
      )}

      {/* Trust signals */}
      <div className="border-t border-[#eaeaea] pt-5 space-y-3">
        {[
          { icon: "verified", text: "BIS Hallmarked with certificate of authenticity" },
          { icon: "assignment_return", text: product.returnEligible ? "30-day hassle-free returns" : "Exchange only" },
          { icon: "local_shipping", text: "Free shipping on orders above ₹5,000" },
          { icon: "workspace_premium", text: product.warranty ?? "Lifetime craftsmanship warranty" },
        ].map(({ icon, text }) => (
          <div key={icon} className="flex items-start gap-3">
            <span className="material-symbols-outlined text-[#c8960c] flex-shrink-0" style={{ fontSize: 18 }}>{icon}</span>
            <span className="font-['Inter'] text-[13px] text-[#5a5a5a] leading-snug">{text}</span>
          </div>
        ))}
      </div>
    </div>
  );
}
