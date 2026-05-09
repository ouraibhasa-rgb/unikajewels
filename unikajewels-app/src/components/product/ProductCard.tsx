"use client";

import Link from "next/link";
import { useState } from "react";
import { useCartStore } from "@/store/cart";
import { formatPrice } from "@/lib/currency";
import type { ProductCard as ProductCardType } from "@/types";

interface Props {
  product: ProductCardType;
  currency?: string;
}

export default function ProductCard({ product, currency = "INR" }: Props) {
  const [wishlisted, setWishlisted] = useState(false);
  const [adding, setAdding] = useState(false);
  const addItem = useCartStore((s) => s.addItem);

  const discount = product.compareAtPrice
    ? Math.round(((product.compareAtPrice - product.basePrice) / product.compareAtPrice) * 100)
    : 0;

  function handleAddToCart(e: React.MouseEvent) {
    e.preventDefault();
    setAdding(true);
    addItem({
      productId: product.id,
      quantity: 1,
      title: product.title,
      price: product.basePrice,
      image: product.primaryImage,
      sku: product.sku,
    });
    setTimeout(() => setAdding(false), 1200);
  }

  return (
    <Link href={`/shop/${product.slug}`} className="group block">
      {/* Image container */}
      <div className="relative overflow-hidden bg-[#f7f3f1] aspect-square mb-4">
        {product.primaryImage ? (
          <img
            src={product.primaryImage}
            alt={product.title}
            className="w-full h-full object-cover transition-transform duration-700 group-hover:scale-105"
          />
        ) : (
          <div className="w-full h-full flex items-center justify-center">
            <span className="material-symbols-outlined text-[#c8c7bd] text-6xl">diamond</span>
          </div>
        )}

        {/* Badges */}
        <div className="absolute top-3 left-3 flex flex-col gap-1.5">
          {product.isNewArrival && (
            <span className="bg-[#1c1b1a] text-[#fcf9f6] font-['Inter'] text-[9px] font-semibold uppercase tracking-widest px-2 py-0.5">
              New
            </span>
          )}
          {discount > 0 && (
            <span className="bg-[#735c00] text-[#fcf9f6] font-['Inter'] text-[9px] font-semibold uppercase tracking-widest px-2 py-0.5">
              -{discount}%
            </span>
          )}
        </div>

        {/* Wishlist */}
        <button
          onClick={(e) => {
            e.preventDefault();
            setWishlisted((w) => !w);
          }}
          className="absolute top-3 right-3 w-8 h-8 flex items-center justify-center bg-[#fcf9f6]/80 backdrop-blur-sm opacity-0 group-hover:opacity-100 transition-opacity duration-300"
          aria-label={wishlisted ? "Remove from wishlist" : "Add to wishlist"}
        >
          <span
            className="material-symbols-outlined text-lg"
            style={{ fontVariationSettings: wishlisted ? "'FILL' 1" : "'FILL' 0", color: wishlisted ? "#735c00" : "#1c1b1a" }}
          >
            favorite
          </span>
        </button>

        {/* Quick add — appears on hover */}
        <div className="absolute bottom-0 left-0 right-0 translate-y-full group-hover:translate-y-0 transition-transform duration-300">
          <button
            onClick={handleAddToCart}
            className="w-full py-3 bg-[#1c1b1a] text-[#fcf9f6] font-['Inter'] text-[11px] font-semibold uppercase tracking-widest hover:bg-[#735c00] transition-colors duration-300"
          >
            {adding ? "Added ✓" : "Quick Add"}
          </button>
        </div>
      </div>

      {/* Info */}
      <div className="space-y-1.5">
        {product.category && (
          <p className="font-['Inter'] text-[10px] font-semibold uppercase tracking-widest text-[#735c00]">
            {product.category.name}
          </p>
        )}
        <h3 className="font-['Playfair_Display'] text-[17px] leading-snug text-[#1c1b1a] group-hover:text-[#735c00] transition-colors duration-300 line-clamp-2">
          {product.title}
        </h3>

        {/* Rating */}
        {product.rating && (
          <div className="flex items-center gap-1.5">
            <div className="flex">
              {[1, 2, 3, 4, 5].map((s) => (
                <span
                  key={s}
                  className="material-symbols-outlined text-sm"
                  style={{
                    fontVariationSettings: s <= Math.round(product.rating!) ? "'FILL' 1" : "'FILL' 0",
                    color: "#735c00",
                    fontSize: "14px",
                  }}
                >
                  star
                </span>
              ))}
            </div>
            <span className="font-['Inter'] text-[10px] text-[#474740]">({product.reviewCount})</span>
          </div>
        )}

        {/* Price */}
        <div className="flex items-center gap-2 pt-0.5">
          <span className="font-['Inter'] text-[16px] font-semibold text-[#1c1b1a]">
            {formatPrice(product.basePrice, currency)}
          </span>
          {product.compareAtPrice && (
            <span className="font-['Inter'] text-[13px] text-[#77786f] line-through">
              {formatPrice(product.compareAtPrice, currency)}
            </span>
          )}
        </div>
      </div>
    </Link>
  );
}
