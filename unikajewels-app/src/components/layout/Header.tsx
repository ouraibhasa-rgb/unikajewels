"use client";
import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCartStore } from "@/store/cart";
import PreferencesSelector from "@/components/PreferencesSelector";

const NAV = [
  { label: "All Jewellery", href: "/shop" },
  { label: "Rings", href: "/shop?category=rings" },
  { label: "Earrings", href: "/shop?category=earrings" },
  { label: "Necklaces", href: "/shop?category=necklaces" },
  { label: "Bracelets", href: "/shop?category=bracelets" },
  { label: "Pendants", href: "/shop?category=pendants" },
];

export default function Header() {
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState("");
  const [mobileOpen, setMobileOpen] = useState(false);
  const router = useRouter();
  const itemCount = useCartStore((s) => s.items.reduce((t, i) => t + i.quantity, 0));

  function handleSearch(e: React.FormEvent) {
    e.preventDefault();
    const q = searchQuery.trim();
    if (!q) return;
    router.push(`/shop?search=${encodeURIComponent(q)}`);
    setSearchOpen(false);
    setSearchQuery("");
  }

  return (
    <>
      {/* Announcement bar */}
      <div className="bg-[#1a1a1a] text-white py-2.5 text-center">
        <p className="font-['Inter'] text-[11px] font-medium tracking-[0.18em] uppercase">
          Free Shipping on orders above ₹5,000 &nbsp;·&nbsp; 30-Day Returns &nbsp;·&nbsp; BIS Hallmarked
        </p>
      </div>

      {/* Main header */}
      <header className="sticky top-0 z-50 bg-white border-b border-[#eaeaea]">
        <div className="max-w-[1400px] mx-auto px-4 md:px-10 h-[68px] flex items-center justify-between gap-6">

          {/* Logo */}
          <Link href="/" className="flex-shrink-0 flex flex-col leading-none">
            <span className="font-['Cormorant_Garamond'] text-[22px] font-bold tracking-[0.08em] text-[#1a1a1a] uppercase">
              Unika Jewels
            </span>
            <span className="font-['Inter'] text-[8px] font-semibold tracking-[0.35em] text-[#c8960c] uppercase -mt-0.5">
              by Shreenath Global
            </span>
          </Link>

          {/* Nav — desktop */}
          <nav className="hidden lg:flex items-center gap-7 flex-1 justify-center">
            {NAV.map((l) => (
              <Link
                key={l.label}
                href={l.href}
                className="font-['Inter'] text-[13px] font-medium text-[#3a3a3a] hover:text-[#c8960c] transition-colors whitespace-nowrap"
              >
                {l.label}
              </Link>
            ))}
          </nav>

          {/* Icons */}
          <div className="flex items-center gap-3 flex-shrink-0">
            <PreferencesSelector />
            <button
              onClick={() => setSearchOpen((s) => !s)}
              className="w-9 h-9 flex items-center justify-center text-[#3a3a3a] hover:text-[#c8960c] transition-colors"
              aria-label="Search"
            >
              <span className="material-symbols-outlined" style={{ fontSize: 22 }}>
                {searchOpen ? "close" : "search"}
              </span>
            </button>

            <button
              className="hidden sm:flex w-9 h-9 items-center justify-center text-[#3a3a3a] hover:text-[#c8960c] transition-colors"
              aria-label="Wishlist"
            >
              <span className="material-symbols-outlined" style={{ fontSize: 22 }}>favorite_border</span>
            </button>

            <Link
              href="/cart"
              className="relative flex w-9 h-9 items-center justify-center text-[#3a3a3a] hover:text-[#c8960c] transition-colors"
              aria-label="Cart"
            >
              <span className="material-symbols-outlined" style={{ fontSize: 22 }}>shopping_bag</span>
              {itemCount > 0 && (
                <span className="absolute -top-0.5 -right-0.5 w-[18px] h-[18px] bg-[#c8960c] text-white text-[9px] font-bold rounded-full flex items-center justify-center">
                  {itemCount}
                </span>
              )}
            </Link>

            <button
              className="lg:hidden flex w-9 h-9 items-center justify-center text-[#3a3a3a]"
              onClick={() => setMobileOpen(true)}
              aria-label="Menu"
            >
              <span className="material-symbols-outlined" style={{ fontSize: 24 }}>menu</span>
            </button>
          </div>
        </div>

        {/* Search bar */}
        {searchOpen && (
          <div className="border-t border-[#eaeaea] bg-[#fafafa]">
            <form
              onSubmit={handleSearch}
              className="max-w-xl mx-auto px-4 py-4 flex gap-3 items-center"
            >
              <input
                autoFocus
                suppressHydrationWarning
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search rings, necklaces, earrings..."
                className="flex-1 border border-[#e0e0e0] rounded-sm px-4 py-2.5 font-['Inter'] text-[14px] focus:outline-none focus:border-[#c8960c] bg-white placeholder:text-[#b0b0b0]"
              />
              <button
                type="submit"
                className="btn-dark px-6 py-2.5 text-[12px] rounded-sm"
              >
                Search
              </button>
            </form>
          </div>
        )}
      </header>

      {/* Mobile drawer */}
      {mobileOpen && (
        <div className="fixed inset-0 z-[100] lg:hidden">
          <div className="absolute inset-0 bg-black/50" onClick={() => setMobileOpen(false)} />
          <div className="absolute left-0 top-0 bottom-0 w-[300px] bg-white flex flex-col">
            <div className="flex items-center justify-between px-5 py-4 border-b border-[#eaeaea]">
              <span className="font-['Cormorant_Garamond'] font-bold text-[20px] tracking-wider uppercase">
                Unika Jewels
              </span>
              <button onClick={() => setMobileOpen(false)}>
                <span className="material-symbols-outlined text-[#6b6b6b]">close</span>
              </button>
            </div>
            <nav className="flex-1 overflow-y-auto py-2">
              {NAV.map((l) => (
                <Link
                  key={l.label}
                  href={l.href}
                  onClick={() => setMobileOpen(false)}
                  className="flex items-center justify-between px-5 py-3.5 font-['Inter'] text-[14px] font-medium text-[#1a1a1a] hover:bg-[#f8f8f8] border-b border-[#f0f0f0]"
                >
                  {l.label}
                  <span className="material-symbols-outlined text-[#b0b0b0]" style={{ fontSize: 18 }}>
                    chevron_right
                  </span>
                </Link>
              ))}
              <Link
                href="/cart"
                onClick={() => setMobileOpen(false)}
                className="flex items-center justify-between px-5 py-3.5 font-['Inter'] text-[14px] font-medium text-[#1a1a1a] hover:bg-[#f8f8f8] border-b border-[#f0f0f0]"
              >
                Cart {itemCount > 0 && `(${itemCount})`}
                <span className="material-symbols-outlined text-[#b0b0b0]" style={{ fontSize: 18 }}>
                  chevron_right
                </span>
              </Link>
            </nav>
          </div>
        </div>
      )}
    </>
  );
}
