"use client";

import { useState } from "react";
import Link from "next/link";
import Header from "@/components/layout/Header";
import Footer from "@/components/layout/Footer";
import ProductCard from "@/components/product/ProductCard";
import { useCartStore } from "@/store/cart";
import { usePriceDisplay } from "@/hooks/usePriceDisplay";
import { MOCK_PRODUCTS } from "@/lib/mock-data";

const SHIPPING_THRESHOLD = 5000;
const STANDARD_SHIPPING = 299;

export default function CartPage() {
  const { items, removeItem, updateQuantity, couponCode, setCoupon, subtotal } = useCartStore();
  const { displayPrice } = usePriceDisplay();
  const [couponInput, setCouponInput] = useState(couponCode ?? "");
  const [couponError, setCouponError] = useState("");
  const [couponApplied, setCouponApplied] = useState<{ code: string; discount: number } | null>(null);

  const sub = subtotal();
  const shippingFee = sub >= SHIPPING_THRESHOLD ? 0 : STANDARD_SHIPPING;
  const couponDiscount = couponApplied?.discount ?? 0;
  const total = sub + shippingFee - couponDiscount;

  const suggested = MOCK_PRODUCTS.filter((p) => !items.some((i) => i.productId === p.id)).slice(0, 4);

  function applyCoupon() {
    const code = couponInput.trim().toUpperCase();
    if (!code) return;
    if (code === "UNIKA10") {
      const discount = Math.round(sub * 0.1);
      setCouponApplied({ code, discount });
      setCoupon(code);
      setCouponError("");
    } else if (code === "WELCOME500") {
      setCouponApplied({ code, discount: 500 });
      setCoupon(code);
      setCouponError("");
    } else {
      setCouponError("Invalid code. Try UNIKA10 or WELCOME500.");
      setCouponApplied(null);
    }
  }

  function removeCoupon() {
    setCouponApplied(null);
    setCoupon(null);
    setCouponInput("");
    setCouponError("");
  }

  if (items.length === 0) {
    return (
      <>
        <Header />
        <main className="min-h-screen bg-white flex flex-col items-center justify-center px-6 py-32">
          <div className="w-20 h-20 rounded-full bg-[#f5f4f1] flex items-center justify-center mb-6">
            <span className="material-symbols-outlined text-[#c0c0c0]" style={{ fontSize: 36 }}>shopping_bag</span>
          </div>
          <h1 className="font-['Cormorant_Garamond'] text-[40px] font-semibold text-[#1a1a1a] mb-3">
            Your cart is empty
          </h1>
          <p className="font-['Inter'] text-[15px] text-[#6b6b6b] mb-8 text-center max-w-sm">
            Discover our exquisite collection and find something you love.
          </p>
          <Link href="/shop" className="btn-dark px-12 py-4 text-[12px]">
            Continue Shopping
          </Link>

          {suggested.length > 0 && (
            <div className="w-full max-w-[1400px] mt-20 px-4 md:px-10">
              <h2 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-[#1a1a1a] text-center mb-8">
                You Might Love
              </h2>
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 md:gap-6">
                {suggested.map((p) => <ProductCard key={p.id} product={p} />)}
              </div>
            </div>
          )}
        </main>
        <Footer />
      </>
    );
  }

  return (
    <>
      <Header />
      <main className="min-h-screen bg-white">
        {/* Header */}
        <div className="bg-[#f9f8f6] border-b border-[#eaeaea] py-8 text-center">
          <h1 className="font-['Cormorant_Garamond'] text-[40px] md:text-[48px] font-semibold text-[#1a1a1a]">
            Shopping Cart
          </h1>
          <p className="font-['Inter'] text-[13px] text-[#6b6b6b] mt-1">
            {items.reduce((t, i) => t + i.quantity, 0)} {items.length === 1 ? "item" : "items"}
          </p>
        </div>

        <div className="max-w-[1400px] mx-auto px-4 md:px-10 py-10">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-10">

            {/* Items */}
            <div className="lg:col-span-7">
              {/* Column headers */}
              <div className="hidden md:grid grid-cols-12 pb-3 border-b border-[#eaeaea] font-['Inter'] text-[10px] font-bold uppercase tracking-[0.14em] text-[#9b9b9b]">
                <div className="col-span-6">Product</div>
                <div className="col-span-2 text-center">Price</div>
                <div className="col-span-2 text-center">Qty</div>
                <div className="col-span-2 text-right">Total</div>
              </div>

              {items.map((item) => (
                <div
                  key={`${item.productId}-${item.variantId ?? ""}`}
                  className="grid grid-cols-1 md:grid-cols-12 gap-4 py-6 border-b border-[#f0f0f0] items-center"
                >
                  {/* Product info */}
                  <div className="md:col-span-6 flex gap-4">
                    <div className="w-20 h-20 flex-shrink-0 bg-[#f5f4f1] rounded-sm overflow-hidden">
                      {item.image ? (
                        <img src={item.image} alt={item.title} className="w-full h-full object-cover" />
                      ) : (
                        <div className="w-full h-full flex items-center justify-center">
                          <span className="material-symbols-outlined text-[#c0c0c0]" style={{ fontSize: 24 }}>diamond</span>
                        </div>
                      )}
                    </div>
                    <div className="flex-1 min-w-0">
                      <h3 className="font-['Inter'] text-[14px] font-semibold leading-snug text-[#1a1a1a] line-clamp-2 mb-1">
                        {item.title}
                      </h3>
                      <p className="font-['Inter'] text-[10px] font-bold text-[#9b9b9b] uppercase tracking-wider mb-2">
                        {item.sku}
                      </p>
                      <button
                        onClick={() => removeItem(item.productId, item.variantId)}
                        className="font-['Inter'] text-[11px] text-[#9b9b9b] hover:text-[#d32f2f] transition-colors flex items-center gap-1"
                      >
                        <span className="material-symbols-outlined" style={{ fontSize: 14 }}>delete_outline</span>
                        Remove
                      </button>
                    </div>
                  </div>

                  {/* Price */}
                  <div className="md:col-span-2 md:text-center">
                    <span className="font-['Inter'] text-[13px] font-bold text-[#9b9b9b] md:hidden">Price: </span>
                    <span className="font-['Inter'] text-[14px] text-[#1a1a1a]">{displayPrice(item.price)}</span>
                  </div>

                  {/* Qty */}
                  <div className="md:col-span-2 md:flex md:justify-center">
                    <div className="flex items-center border border-[#e0e0e0] rounded-sm w-28">
                      <button
                        onClick={() => updateQuantity(item.productId, item.quantity - 1, item.variantId)}
                        className="w-9 h-9 flex items-center justify-center hover:bg-[#f5f5f5] transition-colors"
                      >
                        <span className="material-symbols-outlined" style={{ fontSize: 16 }}>remove</span>
                      </button>
                      <span className="flex-1 text-center font-['Inter'] text-[13px] font-semibold">{item.quantity}</span>
                      <button
                        onClick={() => updateQuantity(item.productId, item.quantity + 1, item.variantId)}
                        className="w-9 h-9 flex items-center justify-center hover:bg-[#f5f5f5] transition-colors"
                      >
                        <span className="material-symbols-outlined" style={{ fontSize: 16 }}>add</span>
                      </button>
                    </div>
                  </div>

                  {/* Total */}
                  <div className="md:col-span-2 md:text-right">
                    <span className="font-['Inter'] text-[13px] font-bold text-[#9b9b9b] md:hidden">Total: </span>
                    <span className="font-['Inter'] text-[15px] font-bold text-[#1a1a1a]">
                      {displayPrice(item.price * item.quantity)}
                    </span>
                  </div>
                </div>
              ))}

              <div className="pt-5">
                <Link
                  href="/shop"
                  className="inline-flex items-center gap-2 font-['Inter'] text-[12px] font-semibold uppercase tracking-[0.1em] text-[#6b6b6b] hover:text-[#c8960c] transition-colors"
                >
                  <span className="material-symbols-outlined" style={{ fontSize: 16 }}>arrow_back</span>
                  Continue Shopping
                </Link>
              </div>
            </div>

            {/* Order summary */}
            <div className="lg:col-span-5">
              <div className="bg-[#f9f8f6] border border-[#eaeaea] p-7 rounded-sm sticky top-24">
                <h2 className="font-['Cormorant_Garamond'] text-[24px] font-semibold text-[#1a1a1a] mb-6">
                  Order Summary
                </h2>

                <div className="space-y-3 mb-5">
                  <div className="flex justify-between font-['Inter'] text-[14px] text-[#5a5a5a]">
                    <span>Subtotal</span>
                    <span>{displayPrice(sub)}</span>
                  </div>
                  {couponApplied && (
                    <div className="flex justify-between font-['Inter'] text-[14px] text-[#2e7d32] font-medium">
                      <span>Coupon ({couponApplied.code})</span>
                      <span>−{displayPrice(couponApplied.discount)}</span>
                    </div>
                  )}
                  <div className="flex justify-between font-['Inter'] text-[14px] text-[#5a5a5a]">
                    <span>Shipping</span>
                    {shippingFee === 0 ? (
                      <span className="text-[#2e7d32] font-semibold">Free</span>
                    ) : (
                      <span>{displayPrice(shippingFee)}</span>
                    )}
                  </div>
                  {shippingFee > 0 && (
                    <p className="font-['Inter'] text-[11px] text-[#c8960c] bg-[#fdf5e0] px-3 py-2 rounded-sm">
                      Add {displayPrice(SHIPPING_THRESHOLD - sub)} more to get free shipping
                    </p>
                  )}
                </div>

                <div className="border-t border-[#eaeaea] pt-4 mb-6">
                  <div className="flex justify-between font-['Cormorant_Garamond'] text-[24px] font-semibold text-[#1a1a1a]">
                    <span>Total</span>
                    <span>{displayPrice(total)}</span>
                  </div>
                  <p className="font-['Inter'] text-[11px] text-[#9b9b9b] mt-1">Inclusive of all taxes</p>
                </div>

                {/* Coupon */}
                <div className="mb-5">
                  {couponApplied ? (
                    <div className="flex items-center justify-between bg-[#f5fbf5] border border-[#c8e6c9] px-4 py-3 rounded-sm">
                      <div className="flex items-center gap-2">
                        <span className="material-symbols-outlined text-[#2e7d32]" style={{ fontSize: 16, fontVariationSettings: "'FILL' 1" }}>check_circle</span>
                        <span className="font-['Inter'] text-[13px] font-semibold text-[#2e7d32]">
                          {couponApplied.code} — saving {displayPrice(couponApplied.discount)}
                        </span>
                      </div>
                      <button onClick={removeCoupon} className="text-[#2e7d32] hover:text-[#1a5c1c]">
                        <span className="material-symbols-outlined" style={{ fontSize: 18 }}>close</span>
                      </button>
                    </div>
                  ) : (
                    <div>
                      <div className="flex gap-2">
                        <input
                          suppressHydrationWarning
                          type="text"
                          placeholder="Enter coupon code"
                          value={couponInput}
                          onChange={(e) => { setCouponInput(e.target.value); setCouponError(""); }}
                          onKeyDown={(e) => e.key === "Enter" && applyCoupon()}
                          className="flex-1 border border-[#e0e0e0] rounded-sm px-3 py-2.5 font-['Inter'] text-[13px] focus:outline-none focus:border-[#c8960c] uppercase tracking-widest placeholder:normal-case placeholder:tracking-normal bg-white"
                        />
                        <button
                          onClick={applyCoupon}
                          className="px-4 py-2.5 bg-[#1a1a1a] text-white font-['Inter'] text-[11px] font-semibold uppercase tracking-[0.1em] rounded-sm hover:bg-[#c8960c] transition-colors"
                        >
                          Apply
                        </button>
                      </div>
                      {couponError && (
                        <p className="font-['Inter'] text-[11px] text-[#d32f2f] mt-2">{couponError}</p>
                      )}
                    </div>
                  )}
                </div>

                <Link
                  href="/checkout"
                  className="block w-full py-4 bg-[#c8960c] text-white font-['Inter'] text-[13px] font-semibold uppercase tracking-[0.1em] text-center rounded-sm hover:bg-[#a07808] transition-colors"
                >
                  Proceed to Checkout
                </Link>

                {/* Payment methods */}
                <div className="mt-4 flex flex-wrap justify-center gap-2">
                  {["Visa", "Mastercard", "UPI", "Razorpay"].map((m) => (
                    <span key={m} className="border border-[#e0e0e0] px-2 py-0.5 font-['Inter'] text-[9px] font-bold text-[#9b9b9b] uppercase tracking-wider rounded-[2px]">
                      {m}
                    </span>
                  ))}
                </div>

                <p className="font-['Inter'] text-[11px] text-[#9b9b9b] text-center mt-3 flex items-center justify-center gap-1">
                  <span className="material-symbols-outlined" style={{ fontSize: 14 }}>lock</span>
                  Secure, encrypted checkout
                </p>
              </div>
            </div>
          </div>

          {/* Suggested */}
          {suggested.length > 0 && (
            <section className="mt-20 pt-12 border-t border-[#eaeaea]">
              <h2 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-[#1a1a1a] text-center mb-8">
                Complete Your Look
              </h2>
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 md:gap-6">
                {suggested.map((p) => <ProductCard key={p.id} product={p} />)}
              </div>
            </section>
          )}
        </div>
      </main>
      <Footer />
    </>
  );
}
