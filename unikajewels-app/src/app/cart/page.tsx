"use client";

import { useState } from "react";
import Link from "next/link";
import Header from "@/components/layout/Header";
import Footer from "@/components/layout/Footer";
import ProductCard from "@/components/product/ProductCard";
import { useCartStore } from "@/store/cart";
import { formatPrice } from "@/lib/currency";
import { MOCK_PRODUCTS } from "@/lib/mock-data";

const SHIPPING_THRESHOLD = 5000; // free shipping above ₹5,000
const STANDARD_SHIPPING = 299;

export default function CartPage() {
  const { items, removeItem, updateQuantity, couponCode, setCoupon, subtotal } = useCartStore();
  const [couponInput, setCouponInput] = useState(couponCode ?? "");
  const [couponError, setCouponError] = useState("");
  const [couponApplied, setCouponApplied] = useState<{ code: string; discount: number } | null>(null);

  const sub = subtotal();
  const shippingFee = sub >= SHIPPING_THRESHOLD ? 0 : STANDARD_SHIPPING;
  const couponDiscount = couponApplied?.discount ?? 0;
  const total = sub + shippingFee - couponDiscount;

  const suggested = MOCK_PRODUCTS.filter(
    (p) => !items.some((i) => i.productId === p.id)
  ).slice(0, 4);

  function applyCoupon() {
    const code = couponInput.trim().toUpperCase();
    if (!code) return;
    // Mock coupon logic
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
      setCouponError("Invalid coupon code. Try UNIKA10 or WELCOME500.");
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
        <main className="min-h-screen bg-[#fcf9f6] flex flex-col items-center justify-center px-6 py-32">
          <span className="material-symbols-outlined text-[#c8c7bd] text-8xl mb-6">shopping_bag</span>
          <h1 className="font-['Playfair_Display'] text-[40px] text-[#1c1b1a] mb-3">Your cart is empty</h1>
          <p className="font-['Inter'] text-[16px] text-[#474740] mb-10 text-center max-w-sm">
            Discover our exquisite collection and add pieces you love.
          </p>
          <Link href="/shop" className="ghost-button px-12 py-4 font-['Inter'] text-[12px] font-semibold uppercase tracking-widest">
            Continue Shopping
          </Link>

          {/* Suggested products */}
          {suggested.length > 0 && (
            <div className="w-full max-w-[1440px] mt-24 px-6 md:px-20">
              <div className="flex flex-col items-center mb-10">
                <h2 className="font-['Playfair_Display'] text-[28px] text-[#1c1b1a] mb-3">You Might Love</h2>
                <div className="w-12 h-[1px] bg-[#735c00]" />
              </div>
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-6">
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
      <main className="min-h-screen bg-[#fcf9f6]">
        {/* Page header */}
        <div className="border-b border-[#e5e2e0] py-10 text-center">
          <h1 className="font-['Playfair_Display'] text-[40px] md:text-[52px] text-[#1c1b1a]">Your Cart</h1>
          <p className="font-['Inter'] text-[13px] text-[#474740] mt-2">
            {items.reduce((t, i) => t + i.quantity, 0)} {items.length === 1 ? "item" : "items"}
          </p>
        </div>

        <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-12">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-12">

            {/* ── Cart items ── */}
            <div className="lg:col-span-7 space-y-0">
              {/* Column headers */}
              <div className="hidden md:grid grid-cols-12 pb-4 border-b border-[#e5e2e0] font-['Inter'] text-[10px] font-semibold uppercase tracking-widest text-[#77786f]">
                <div className="col-span-6">Product</div>
                <div className="col-span-2 text-center">Price</div>
                <div className="col-span-2 text-center">Qty</div>
                <div className="col-span-2 text-right">Total</div>
              </div>

              {items.map((item) => (
                <div
                  key={`${item.productId}-${item.variantId ?? ""}`}
                  className="grid grid-cols-1 md:grid-cols-12 gap-4 md:gap-0 py-6 border-b border-[#e5e2e0] items-center"
                >
                  {/* Product info */}
                  <div className="md:col-span-6 flex gap-4">
                    <div className="w-20 h-20 flex-shrink-0 bg-[#f7f3f1] overflow-hidden">
                      {item.image ? (
                        <img src={item.image} alt={item.title} className="w-full h-full object-cover" />
                      ) : (
                        <div className="w-full h-full flex items-center justify-center">
                          <span className="material-symbols-outlined text-[#c8c7bd]">diamond</span>
                        </div>
                      )}
                    </div>
                    <div className="flex-1 min-w-0">
                      <h3 className="font-['Playfair_Display'] text-[16px] leading-snug text-[#1c1b1a] line-clamp-2 mb-1">
                        {item.title}
                      </h3>
                      <p className="font-['Inter'] text-[10px] text-[#77786f] uppercase tracking-wider">{item.sku}</p>
                      <button
                        onClick={() => removeItem(item.productId, item.variantId)}
                        className="mt-2 font-['Inter'] text-[11px] text-[#77786f] hover:text-[#ba1a1a] transition-colors flex items-center gap-1"
                      >
                        <span className="material-symbols-outlined text-sm">delete_outline</span>
                        Remove
                      </button>
                    </div>
                  </div>

                  {/* Price */}
                  <div className="md:col-span-2 md:text-center">
                    <span className="font-['Inter'] text-[14px] text-[#474740] md:hidden font-semibold">Price: </span>
                    <span className="font-['Inter'] text-[15px] text-[#1c1b1a]">{formatPrice(item.price)}</span>
                  </div>

                  {/* Qty */}
                  <div className="md:col-span-2 md:flex md:justify-center">
                    <div className="flex items-center border border-[#c8c7bd] w-28">
                      <button
                        onClick={() => updateQuantity(item.productId, item.quantity - 1, item.variantId)}
                        className="w-9 h-9 flex items-center justify-center hover:bg-[#f7f3f1] transition-colors"
                      >
                        <span className="material-symbols-outlined text-sm">remove</span>
                      </button>
                      <span className="flex-1 text-center font-['Inter'] text-[13px] font-semibold">{item.quantity}</span>
                      <button
                        onClick={() => updateQuantity(item.productId, item.quantity + 1, item.variantId)}
                        className="w-9 h-9 flex items-center justify-center hover:bg-[#f7f3f1] transition-colors"
                      >
                        <span className="material-symbols-outlined text-sm">add</span>
                      </button>
                    </div>
                  </div>

                  {/* Line total */}
                  <div className="md:col-span-2 md:text-right">
                    <span className="font-['Inter'] text-[14px] text-[#474740] md:hidden font-semibold">Total: </span>
                    <span className="font-['Inter'] text-[15px] font-semibold text-[#1c1b1a]">
                      {formatPrice(item.price * item.quantity)}
                    </span>
                  </div>
                </div>
              ))}

              {/* Continue shopping */}
              <div className="pt-6">
                <Link
                  href="/shop"
                  className="inline-flex items-center gap-2 font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#474740] hover:text-[#735c00] transition-colors"
                >
                  <span className="material-symbols-outlined text-base">arrow_back</span>
                  Continue Shopping
                </Link>
              </div>
            </div>

            {/* ── Order summary ── */}
            <div className="lg:col-span-5">
              <div className="bg-[#f7f3f1] p-8 sticky top-24">
                <h2 className="font-['Playfair_Display'] text-[24px] text-[#1c1b1a] mb-6">Order Summary</h2>

                <div className="space-y-3 mb-6">
                  <div className="flex justify-between font-['Inter'] text-[14px] text-[#474740]">
                    <span>Subtotal</span>
                    <span>{formatPrice(sub)}</span>
                  </div>
                  {couponApplied && (
                    <div className="flex justify-between font-['Inter'] text-[14px] text-[#046307]">
                      <span>Coupon ({couponApplied.code})</span>
                      <span>−{formatPrice(couponApplied.discount)}</span>
                    </div>
                  )}
                  <div className="flex justify-between font-['Inter'] text-[14px] text-[#474740]">
                    <span>Shipping</span>
                    {shippingFee === 0 ? (
                      <span className="text-[#046307] font-semibold">Free</span>
                    ) : (
                      <span>{formatPrice(shippingFee)}</span>
                    )}
                  </div>
                  {shippingFee > 0 && (
                    <p className="font-['Inter'] text-[11px] text-[#735c00]">
                      Add {formatPrice(SHIPPING_THRESHOLD - sub)} more for free shipping
                    </p>
                  )}
                </div>

                {/* Divider */}
                <div className="border-t border-[#e5e2e0] mb-4" />

                <div className="flex justify-between font-['Playfair_Display'] text-[22px] text-[#1c1b1a] mb-6">
                  <span>Total</span>
                  <span>{formatPrice(total)}</span>
                </div>

                {/* Coupon */}
                <div className="mb-6">
                  {couponApplied ? (
                    <div className="flex items-center justify-between bg-[#046307]/10 border border-[#046307]/20 px-4 py-3">
                      <span className="font-['Inter'] text-[13px] text-[#046307] font-semibold">
                        {couponApplied.code} applied — saving {formatPrice(couponApplied.discount)}
                      </span>
                      <button onClick={removeCoupon} className="material-symbols-outlined text-[#046307] text-lg">
                        close
                      </button>
                    </div>
                  ) : (
                    <div>
                      <div className="flex gap-0">
                        <input
                          type="text"
                          placeholder="Coupon code"
                          value={couponInput}
                          onChange={(e) => {
                            setCouponInput(e.target.value);
                            setCouponError("");
                          }}
                          onKeyDown={(e) => e.key === "Enter" && applyCoupon()}
                          className="flex-1 border-b border-[#1c1b1a] bg-transparent px-3 py-3 font-['Inter'] text-[13px] focus:outline-none focus:border-[#735c00] placeholder:text-[#c8c7bd] uppercase tracking-widest"
                        />
                        <button
                          onClick={applyCoupon}
                          className="px-4 py-3 bg-[#1c1b1a] text-[#fcf9f6] font-['Inter'] text-[11px] font-semibold uppercase tracking-widest hover:bg-[#735c00] transition-colors"
                        >
                          Apply
                        </button>
                      </div>
                      {couponError && (
                        <p className="font-['Inter'] text-[11px] text-[#ba1a1a] mt-2">{couponError}</p>
                      )}
                    </div>
                  )}
                </div>

                {/* Checkout CTA */}
                <Link
                  href="/checkout"
                  className="block w-full py-4 bg-[#735c00] text-[#fcf9f6] font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-center hover:bg-[#1c1b1a] transition-colors duration-300"
                >
                  Proceed to Checkout
                </Link>

                {/* Payment icons */}
                <div className="mt-4 flex flex-wrap justify-center gap-2">
                  {["Visa", "Mastercard", "UPI", "Razorpay"].map((method) => (
                    <span
                      key={method}
                      className="border border-[#c8c7bd] px-2 py-0.5 font-['Inter'] text-[9px] font-semibold text-[#77786f] uppercase tracking-wider"
                    >
                      {method}
                    </span>
                  ))}
                </div>

                {/* Trust */}
                <p className="font-['Inter'] text-[11px] text-[#77786f] text-center mt-3 flex items-center justify-center gap-1">
                  <span className="material-symbols-outlined text-sm">lock</span>
                  Secure, encrypted checkout
                </p>
              </div>
            </div>

          </div>

          {/* Suggested products */}
          {suggested.length > 0 && (
            <section className="mt-20 border-t border-[#e5e2e0] pt-16">
              <div className="flex flex-col items-center mb-10">
                <h2 className="font-['Playfair_Display'] text-[28px] text-[#1c1b1a] mb-3">Complete Your Look</h2>
                <div className="w-12 h-[1px] bg-[#735c00]" />
              </div>
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-6">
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
