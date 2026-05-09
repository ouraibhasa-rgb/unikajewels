"use client";

import Link from "next/link";
import { useState } from "react";
import { useCartStore } from "@/store/cart";
import { usePriceDisplay } from "@/hooks/usePriceDisplay";
import type { ProductCard as ProductCardType } from "@/types";

interface Props {
  product: ProductCardType;
}

export default function ProductCard({ product }: Props) {
  const [wishlisted, setWishlisted] = useState(false);
  const [added, setAdded] = useState(false);
  const addItem = useCartStore((s) => s.addItem);
  const { displayPrice } = usePriceDisplay();

  const discount = product.compareAtPrice
    ? Math.round(((product.compareAtPrice - product.basePrice) / product.compareAtPrice) * 100)
    : 0;

  function handleAddToCart(e: React.MouseEvent) {
    e.preventDefault();
    e.stopPropagation();
    addItem({
      productId: product.id,
      quantity: 1,
      title: product.title,
      price: product.basePrice,
      image: product.primaryImage,
      sku: product.sku,
    });
    setAdded(true);
    setTimeout(() => setAdded(false), 1500);
  }

  return (
    <Link href={`/shop/${product.slug}`} className="group block">
      {/* Image */}
      <div className="relative overflow-hidden bg-[#f5f4f1] aspect-square">
        {product.primaryImage ? (
          <img
            src={product.primaryImage}
            alt={product.title}
            className="w-full h-full object-cover transition-transform duration-500 ease-out group-hover:scale-[1.06]"
          />
        ) : (
          <div className="w-full h-full flex items-center justify-center">
            <span className="material-symbols-outlined text-[#ccc]" style={{ fontSize: 56 }}>diamond</span>
          </div>
        )}

        {/* Badges */}
        <div className="absolute top-3 left-3 flex flex-col gap-1.5">
          {product.isNewArrival && (
            <span className="bg-[#1a1a1a] text-white font-['Inter'] text-[9px] font-bold uppercase tracking-[0.12em] px-2 py-0.5 rounded-[2px]">
              New
            </span>
          )}
          {product.isBestSeller && (
            <span className="bg-[#c8960c] text-white font-['Inter'] text-[9px] font-bold uppercase tracking-[0.12em] px-2 py-0.5 rounded-[2px]">
              Best Seller
            </span>
          )}
          {discount > 0 && (
            <span className="bg-[#d32f2f] text-white font-['Inter'] text-[9px] font-bold uppercase tracking-[0.12em] px-2 py-0.5 rounded-[2px]">
              -{discount}%
            </span>
          )}
        </div>

        {/* Wishlist */}
        <button
          suppressHydrationWarning
          onClick={(e) => {
            e.preventDefault();
            e.stopPropagation();
            setWishlisted((w) => !w);
          }}
          className="absolute top-3 right-3 w-8 h-8 bg-white rounded-full flex items-center justify-center shadow opacity-0 group-hover:opacity-100 transition-opacity duration-200"
          aria-label={wishlisted ? "Remove from wishlist" : "Add to wishlist"}
        >
          <span
            className="material-symbols-outlined"
            style={{
              fontSize: 17,
              fontVariationSettings: wishlisted ? "'FILL' 1" : "'FILL' 0",
              color: wishlisted ? "#d32f2f" : "#6b6b6b",
            }}
          >
            favorite
          </span>
        </button>

        {/* Quick add — slides up on hover */}
        <div className="absolute bottom-0 left-0 right-0 translate-y-full group-hover:translate-y-0 transition-transform duration-300 ease-out">
          <button
            suppressHydrationWarning
            onClick={handleAddToCart}
            className={`w-full py-3 font-['Inter'] text-[11px] font-semibold uppercase tracking-[0.12em] transition-colors ${
              added ? "bg-[#2e7d32] text-white" : "bg-[#1a1a1a] text-white hover:bg-[#c8960c]"
            }`}
          >
            {added ? "Added to Cart ✓" : "Quick Add"}
          </button>
        </div>
      </div>

      {/* Info */}
      <div className="pt-3">
        {product.category && (
          <p className="font-['Inter'] text-[10px] font-semibold uppercase tracking-[0.14em] text-[#c8960c] mb-1">
            {product.category.name}
          </p>
        )}
        <h3 className="font-['Inter'] text-[14px] font-medium text-[#1a1a1a] leading-snug mb-2 line-clamp-2 group-hover:text-[#c8960c] transition-colors">
          {product.title}
        </h3>

        {/* Stars */}
        {product.rating && (
          <div className="flex items-center gap-1.5 mb-2">
            <div className="flex">
              {[1, 2, 3, 4, 5].map((s) => (
                <span
                  key={s}
                  className="material-symbols-outlined"
                  style={{
                    fontSize: 13,
                    fontVariationSettings: s <= Math.round(product.rating!) ? "'FILL' 1" : "'FILL' 0",
                    color: "#f5a623",
                  }}
                >
                  star
                </span>
              ))}
            </div>
            <span className="font-['Inter'] text-[10px] text-[#9b9b9b]">
              ({product.reviewCount})
            </span>
          </div>
        )}

        {/* Price */}
        <div className="flex items-baseline flex-wrap gap-x-2 gap-y-0.5">
          <span className="font-['Inter'] text-[15px] font-bold text-[#1a1a1a]">
            {displayPrice(product.basePrice)}
          </span>
          {product.compareAtPrice && (
            <span className="font-['Inter'] text-[12px] text-[#9b9b9b] line-through">
              {displayPrice(product.compareAtPrice)}
            </span>
          )}
          {discount > 0 && (
            <span className="font-['Inter'] text-[11px] font-semibold text-[#d32f2f]">
              {discount}% off
            </span>
          )}
        </div>
      </div>
    </Link>
  );
}
