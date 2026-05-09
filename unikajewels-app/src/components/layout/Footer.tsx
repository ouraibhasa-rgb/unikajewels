"use client";
import Link from "next/link";

const shopLinks = [
  { label: "All Jewellery", href: "/shop" },
  { label: "Rings", href: "/shop?category=rings" },
  { label: "Earrings", href: "/shop?category=earrings" },
  { label: "Necklaces", href: "/shop?category=necklaces" },
  { label: "Bracelets", href: "/shop?category=bracelets" },
  { label: "Men's Jewellery", href: "/shop?category=mens" },
];

const supportLinks = [
  { label: "Shipping Policy", href: "/shipping-policy" },
  { label: "Returns & Refunds", href: "/refund" },
  { label: "Contact Us", href: "/contact" },
];

export default function Footer() {
  return (
    <footer className="bg-[#1c1b1a] text-[#e5e2e0]">
      {/* Newsletter */}
      <div className="border-b border-[#333330]">
        <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-14">
          <div className="max-w-xl mx-auto text-center">
            <h3 className="font-['Playfair_Display'] text-[26px] text-[#fcf9f6] mb-2">
              Join the Unika Family
            </h3>
            <p className="font-['Inter'] text-[14px] text-[#77786f] mb-6">
              Be the first to discover new collections, exclusive offers, and styling tips.
            </p>
            <form
              className="flex gap-0"
              onSubmit={(e) => e.preventDefault()}
            >
              <input
                suppressHydrationWarning
                type="email"
                placeholder="Your email address"
                className="flex-1 px-4 py-3 bg-[#2a2927] border border-[#333330] font-['Inter'] text-[13px] text-[#fcf9f6] placeholder:text-[#77786f] focus:outline-none focus:border-[#735c00]"
                required
              />
              <button
                suppressHydrationWarning
                type="submit"
                className="px-6 py-3 bg-[#735c00] text-[#fcf9f6] font-['Inter'] text-[11px] font-semibold uppercase tracking-widest hover:bg-[#5c4900] transition-colors whitespace-nowrap"
              >
                Subscribe
              </button>
            </form>
          </div>
        </div>
      </div>

      {/* Main columns */}
      <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-14">
        <div className="grid grid-cols-2 md:grid-cols-4 gap-10">
          {/* Brand */}
          <div className="col-span-2 md:col-span-1">
            <Link href="/" className="block mb-4">
              <span className="font-['Playfair_Display'] text-[22px] tracking-widest text-[#fcf9f6] uppercase">
                Unika Jewels
              </span>
            </Link>
            <p className="font-['Inter'] text-[13px] text-[#77786f] leading-[1.7] mb-5">
              Exquisite handcrafted jewellery by Shreenath Global. Each piece tells a story of artistry, heritage, and modern elegance.
            </p>
            <div className="space-y-2 font-['Inter'] text-[13px] text-[#77786f]">
              <a href="mailto:hello@unikajewels.com" className="flex items-center gap-2 hover:text-[#e9c349] transition-colors">
                <span className="material-symbols-outlined text-[#735c00] text-base">mail</span>
                hello@unikajewels.com
              </a>
              <a href="tel:+919876543210" className="flex items-center gap-2 hover:text-[#e9c349] transition-colors">
                <span className="material-symbols-outlined text-[#735c00] text-base">phone</span>
                +91 98765 43210
              </a>
              <span className="flex items-start gap-2">
                <span className="material-symbols-outlined text-[#735c00] text-base mt-0.5">location_on</span>
                Shreenath Global, India
              </span>
            </div>
          </div>

          {/* Shop */}
          <div>
            <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#fcf9f6] mb-5">
              Shop
            </h4>
            <ul className="space-y-3">
              {shopLinks.map((link) => (
                <li key={link.label}>
                  <Link
                    href={link.href}
                    className="font-['Inter'] text-[13px] text-[#77786f] hover:text-[#e9c349] transition-colors"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Support */}
          <div>
            <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#fcf9f6] mb-5">
              Support
            </h4>
            <ul className="space-y-3">
              {supportLinks.map((link) => (
                <li key={link.label}>
                  <Link
                    href={link.href}
                    className="font-['Inter'] text-[13px] text-[#77786f] hover:text-[#e9c349] transition-colors"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Trust */}
          <div>
            <h4 className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#fcf9f6] mb-5">
              We Guarantee
            </h4>
            <ul className="space-y-3">
              {[
                { icon: "verified", text: "Certified Authentic" },
                { icon: "lock", text: "Secure Payments" },
                { icon: "local_shipping", text: "Free Shipping ₹5,000+" },
                { icon: "assignment_return", text: "30-Day Returns" },
                { icon: "workspace_premium", text: "Lifetime Warranty" },
              ].map(({ icon, text }) => (
                <li key={text} className="flex items-center gap-2 font-['Inter'] text-[13px] text-[#77786f]">
                  <span className="material-symbols-outlined text-[#735c00] text-base">{icon}</span>
                  {text}
                </li>
              ))}
            </ul>
          </div>
        </div>
      </div>

      {/* Bottom bar */}
      <div className="border-t border-[#333330]">
        <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-5 flex flex-col md:flex-row items-center justify-between gap-3">
          <p className="font-['Inter'] text-[12px] text-[#77786f]">
            © {new Date().getFullYear()} Unika Jewels by Shreenath Global. All rights reserved.
          </p>
          <div className="flex items-center gap-2">
            {["Visa", "Mastercard", "UPI", "Razorpay"].map((m) => (
              <span
                key={m}
                className="border border-[#333330] px-2 py-0.5 font-['Inter'] text-[9px] font-semibold text-[#77786f] uppercase tracking-wider"
              >
                {m}
              </span>
            ))}
          </div>
        </div>
      </div>
    </footer>
  );
}
