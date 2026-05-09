"use client";
import { useState } from "react";
import Link from "next/link";
import { useCartStore } from "@/store/cart";

const navLinks = [
  { label: "Shop", href: "/shop", active: true },
  { label: "Collections", href: "/collections" },
  { label: "Rings", href: "/shop?category=rings" },
  { label: "Earrings", href: "/shop?category=earrings" },
  { label: "Necklaces", href: "/shop?category=necklaces" },
  { label: "Bracelets", href: "/shop?category=bracelets" },
  { label: "Wholesale", href: "/wholesale" },
];

export default function Header() {
  const [mobileOpen, setMobileOpen] = useState(false);
  const totalItems = useCartStore((s) => s.totalItems);

  return (
    <>
      {/* Announcement Bar */}
      <div className="w-full bg-[#735c00] py-3 text-center z-[60] relative">
        <p className="font-['Inter'] text-[12px] font-semibold tracking-[0.2em] text-[#fcf9f6] uppercase">
          Complimentary shipping on orders above ₹5,000
        </p>
      </div>

      {/* Nav */}
      <nav className="sticky top-0 w-full z-50 flex justify-between items-center px-6 md:px-20 h-20 bg-[#fcf9f6]/80 backdrop-blur-[20px] border-b border-[#c8c7bd]/30">
        <div className="flex items-center gap-12">
          <Link href="/" className="text-[28px] font-['Playfair_Display'] tracking-widest text-[#1c1b1a] uppercase">
            Unika Jewels
          </Link>
          <div className="hidden lg:flex gap-8">
            {navLinks.map((l) => (
              <Link key={l.label} href={l.href}
                className={`font-['Inter'] text-[12px] font-semibold tracking-[0.15em] uppercase transition-colors duration-[400ms] ${
                  l.active ? "text-[#735c00] border-b border-[#735c00] pb-1" : "text-[#1c1b1a] hover:text-[#735c00]"
                }`}>
                {l.label}
              </Link>
            ))}
          </div>
        </div>
        <div className="flex items-center gap-6 text-[#1c1b1a]">
          <span className="material-symbols-outlined cursor-pointer hover:text-[#735c00] transition-colors">search</span>
          <span className="material-symbols-outlined cursor-pointer hover:text-[#735c00] transition-colors hidden sm:block">favorite</span>
          <span className="material-symbols-outlined cursor-pointer hover:text-[#735c00] transition-colors relative">
            shopping_bag
            {totalItems() > 0 && (
              <span className="absolute -top-1 -right-1 w-4 h-4 bg-[#735c00] text-[#fcf9f6] text-[9px] font-bold rounded-full flex items-center justify-center">
                {totalItems()}
              </span>
            )}
          </span>
          <button className="lg:hidden" onClick={() => setMobileOpen(!mobileOpen)}>
            <span className="material-symbols-outlined">menu</span>
          </button>
        </div>
      </nav>

      {/* Mobile Menu */}
      {mobileOpen && (
        <div className="fixed inset-0 z-[100] lg:hidden">
          <div className="absolute inset-0 bg-black/40" onClick={() => setMobileOpen(false)} />
          <div className="absolute left-0 top-0 bottom-0 w-80 bg-[#fcf9f6] p-8 overflow-y-auto">
            <div className="flex justify-between items-center mb-10">
              <span className="text-xl font-['Playfair_Display'] tracking-widest uppercase">Unika Jewels</span>
              <button onClick={() => setMobileOpen(false)}>
                <span className="material-symbols-outlined">close</span>
              </button>
            </div>
            <nav className="space-y-1">
              {navLinks.map((l) => (
                <Link key={l.label} href={l.href}
                  className="block py-3 font-['Inter'] text-[12px] font-semibold tracking-[0.15em] uppercase text-[#1c1b1a] hover:text-[#735c00] border-b border-[#c8c7bd]/40"
                  onClick={() => setMobileOpen(false)}>
                  {l.label}
                </Link>
              ))}
            </nav>
          </div>
        </div>
      )}
    </>
  );
}
