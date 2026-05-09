import Link from "next/link";
import { Mail, Phone, MapPin } from "lucide-react";

const footerLinks = {
  shop: [
    { label: "All Jewellery", href: "/shop" },
    { label: "Rings", href: "/shop?category=rings" },
    { label: "Earrings", href: "/shop?category=earrings" },
    { label: "Necklaces", href: "/shop?category=necklaces" },
    { label: "Bracelets", href: "/shop?category=bracelets" },
    { label: "Men's Jewellery", href: "/shop?category=mens" },
    { label: "Gift Sets", href: "/collections/gifts" },
  ],
  about: [
    { label: "Our Story", href: "/about" },
    { label: "Craftsmanship", href: "/about/craftsmanship" },
    { label: "Certification", href: "/about/certification" },
    { label: "Wholesale", href: "/wholesale" },
    { label: "Blog", href: "/blog" },
    { label: "Contact Us", href: "/contact" },
  ],
  support: [
    { label: "Track Order", href: "/track-order" },
    { label: "Shipping Policy", href: "/shipping-policy" },
    { label: "Returns & Refunds", href: "/refund" },
    { label: "Size Guide", href: "/size-guide" },
    { label: "Jewellery Care", href: "/blog/jewellery-care" },
    { label: "FAQ", href: "/faq" },
  ],
  legal: [
    { label: "Terms & Conditions", href: "/terms" },
    { label: "Privacy Policy", href: "/privacy" },
    { label: "Cookie Policy", href: "/cookie-policy" },
    { label: "Cancellation Policy", href: "/cancellation" },
    { label: "Warranty Policy", href: "/warranty" },
    { label: "Grievance Officer", href: "/grievance" },
  ],
};

export default function Footer() {
  return (
    <footer className="bg-charcoal-800 text-ivory-200">
      {/* Newsletter Section */}
      <div className="border-b border-charcoal-700">
        <div className="container-luxury py-12 md:py-16">
          <div className="max-w-2xl mx-auto text-center">
            <h3 className="font-heading text-2xl md:text-3xl text-ivory-50 mb-3">
              Join the Unika Family
            </h3>
            <p className="text-ivory-400 text-sm mb-6">
              Be the first to discover new collections, exclusive offers, and
              jewellery styling tips.
            </p>
            <form className="flex flex-col sm:flex-row gap-3 max-w-md mx-auto">
              <input
                type="email"
                placeholder="Your email address"
                className="flex-1 px-4 py-3 bg-charcoal-700 border border-charcoal-600 rounded-sm text-sm text-ivory-100 placeholder:text-charcoal-400 focus:outline-none focus:border-gold-500"
                required
              />
              <button
                type="submit"
                className="btn-gold whitespace-nowrap px-6"
              >
                Subscribe
              </button>
            </form>
          </div>
        </div>
      </div>

      {/* Main Footer */}
      <div className="container-luxury py-12 md:py-16">
        <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-5 gap-8 md:gap-10">
          {/* Brand Column */}
          <div className="col-span-2 md:col-span-4 lg:col-span-1 mb-4 lg:mb-0">
            <Link href="/" className="inline-block mb-4">
              <span className="font-heading text-2xl font-bold tracking-wider text-ivory-50">
                UNIKA
              </span>
              <span className="block text-[0.6rem] tracking-[0.35em] text-gold-500 uppercase -mt-1">
                Jewels
              </span>
            </Link>
            <p className="text-ivory-400 text-sm leading-relaxed mb-5">
              Exquisite handcrafted jewellery by Shreenath Global. Each piece
              tells a story of artistry, heritage, and modern elegance.
            </p>
            <div className="space-y-2.5 text-sm text-ivory-400">
              <div className="flex items-center gap-2">
                <Mail className="w-4 h-4 text-gold-500 flex-shrink-0" />
                <a
                  href="mailto:hello@unikajewels.com"
                  className="hover:text-gold-400 transition-colors"
                >
                  hello@unikajewels.com
                </a>
              </div>
              <div className="flex items-center gap-2">
                <Phone className="w-4 h-4 text-gold-500 flex-shrink-0" />
                <a
                  href="tel:+919876543210"
                  className="hover:text-gold-400 transition-colors"
                >
                  +91 98765 43210
                </a>
              </div>
              <div className="flex items-start gap-2">
                <MapPin className="w-4 h-4 text-gold-500 flex-shrink-0 mt-0.5" />
                <span>Shreenath Global, India</span>
              </div>
            </div>
          </div>

          {/* Shop */}
          <div>
            <h4 className="font-heading text-sm font-semibold uppercase tracking-wider text-ivory-50 mb-4">
              Shop
            </h4>
            <ul className="space-y-2.5">
              {footerLinks.shop.map((link) => (
                <li key={link.label}>
                  <Link
                    href={link.href}
                    className="text-sm text-ivory-400 hover:text-gold-400 transition-colors"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* About */}
          <div>
            <h4 className="font-heading text-sm font-semibold uppercase tracking-wider text-ivory-50 mb-4">
              About
            </h4>
            <ul className="space-y-2.5">
              {footerLinks.about.map((link) => (
                <li key={link.label}>
                  <Link
                    href={link.href}
                    className="text-sm text-ivory-400 hover:text-gold-400 transition-colors"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Support */}
          <div>
            <h4 className="font-heading text-sm font-semibold uppercase tracking-wider text-ivory-50 mb-4">
              Support
            </h4>
            <ul className="space-y-2.5">
              {footerLinks.support.map((link) => (
                <li key={link.label}>
                  <Link
                    href={link.href}
                    className="text-sm text-ivory-400 hover:text-gold-400 transition-colors"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Legal */}
          <div className="hidden lg:block">
            <h4 className="font-heading text-sm font-semibold uppercase tracking-wider text-ivory-50 mb-4">
              Legal
            </h4>
            <ul className="space-y-2.5">
              {footerLinks.legal.map((link) => (
                <li key={link.label}>
                  <Link
                    href={link.href}
                    className="text-sm text-ivory-400 hover:text-gold-400 transition-colors"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </div>
        </div>
      </div>

      {/* Trust Badges */}
      <div className="border-t border-charcoal-700">
        <div className="container-luxury py-6">
          <div className="flex flex-wrap items-center justify-center gap-6 md:gap-10 text-xs text-ivory-500 uppercase tracking-wider">
            <span className="flex items-center gap-2">
              <span className="w-2 h-2 bg-gold-500 rounded-full" />
              Certified Authentic
            </span>
            <span className="flex items-center gap-2">
              <span className="w-2 h-2 bg-gold-500 rounded-full" />
              Secure Payments
            </span>
            <span className="flex items-center gap-2">
              <span className="w-2 h-2 bg-gold-500 rounded-full" />
              Free Shipping
            </span>
            <span className="flex items-center gap-2">
              <span className="w-2 h-2 bg-gold-500 rounded-full" />
              Easy Returns
            </span>
            <span className="flex items-center gap-2">
              <span className="w-2 h-2 bg-gold-500 rounded-full" />
              Lifetime Warranty
            </span>
          </div>
        </div>
      </div>

      {/* Bottom Bar */}
      <div className="border-t border-charcoal-700">
        <div className="container-luxury py-4">
          <div className="flex flex-col md:flex-row items-center justify-between gap-3 text-xs text-ivory-500">
            <p>
              © {new Date().getFullYear()} Unika Jewels by Shreenath Global.
              All rights reserved.
            </p>
            <div className="flex items-center gap-4">
              <span>We accept:</span>
              <div className="flex items-center gap-2 text-ivory-400">
                <span className="px-1.5 py-0.5 border border-charcoal-600 rounded text-[10px]">
                  VISA
                </span>
                <span className="px-1.5 py-0.5 border border-charcoal-600 rounded text-[10px]">
                  MASTERCARD
                </span>
                <span className="px-1.5 py-0.5 border border-charcoal-600 rounded text-[10px]">
                  UPI
                </span>
                <span className="px-1.5 py-0.5 border border-charcoal-600 rounded text-[10px]">
                  RAZORPAY
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </footer>
  );
}
