import Link from "next/link";
import Header from "@/components/layout/Header";
import Footer from "@/components/layout/Footer";
import ProductCard from "@/components/product/ProductCard";
import NewsletterForm from "@/components/NewsletterForm";
import OccasionsSection from "@/components/OccasionsSection";
import { MOCK_PRODUCTS } from "@/lib/mock-data";

const IMGS = {
  hero: "https://lh3.googleusercontent.com/aida-public/AB6AXuA86eZx-uT4AP3r3G4sVD4MLgfmmbRXQNMKnRcMS7YH_Dv7WbP-GNnEs--5vXiDYpDH5ciU958o5Zry9q9l4VgTPNmLWebcHxbWcoIjxwB1EsC591Y4WSNzj6YsNxNBhCRIq9YtWySs8R44z5IDBr1ARB7PY_Hw1WyuLFMxAGt2Q1oZv2fO-LGtz1Nc8HZ8GrE9NC0yGYJO5AXBpO2YyWHK5Q4-UnzcogFLES6slzrN4KoFmylcQ39MoT-3RKkiieCBj0RCoFIaQVQ",
  bridal: "https://lh3.googleusercontent.com/aida-public/AB6AXuBNIpCVTWHU0X18ISV-J8v0G6syWZiSuRj63G_oEYwXv2MT_9TGbU5fRAsNzJYQySBJBYvBKJQURWXqZSJMBGPtzcKn3le8qWu_HzKgxAK4Xp_vCmyDoNbhlD-eeMNbbHn22fgDfpmJ3gGMTl5mxUEiC9HNEwPyKnCDfpzQ-IeWDJkrLvXqTRCwyul4qO9Qii_UanpRBBZn0MlQ52_uxvQrtKDOwta9YkDt1-TZXe-MEskk0ja81FNkbDFlMNgpoC3cVqdzov_tYiQ",
  everyday: "https://lh3.googleusercontent.com/aida-public/AB6AXuC_kPymtzGk88egUNw4lzcyiQfA59t526Xxof-5Ppu3WGkS2bFj93Y3rWFC7qGJznkY-ncZZTCFjfzOnqR8XLb5cYo3nsMWaxRlKxiaSCNHk6I6eSRyLdXlAPLm5aQI_ucN6DsMe6D5zS0hW53Ozuw7Mpo8fCJwPv3ntS8K7A-Xe8Ypcb104oCSULpJKt2BLx5YqiEIF6DIuKJ1quLNmOSv9byv2qLbY2d3gbVd5n7OLKRu9J9CWxDX_da63kw1D2qaAePIw8iatAo",
  statement: "https://lh3.googleusercontent.com/aida-public/AB6AXuBGsy3JubZp0e9i2pryq4qw-8EImD9WhbB_SAfYO0ObWUvzSLnM11gOwV_WPzGLEpu0c6mt2c-78PLmLzDgBb9sa7nFGrJIeMpTRhlf_J1MoQ887OqjHg9tsDdiT-w4YkQET6u-jIHzotKPb4Rr-DKrCJKw-26vdCpSg-Lo8GjR53bH_tCL-EXX7cIgpj2BOc6Fcy006crMV_1foviW_CpthvEpkPEhTUg1Xp0mbEGaHujn8_EIf1GKPgLxOjdTXG9khzmsolTenEU",
  rings: "https://lh3.googleusercontent.com/aida-public/AB6AXuB5QxU9qm_C90t3RQj4azjqRZ3kNJX-xJhSvk62M-ZNnxjQStTgeLiasMBEaaYYJ86RuPzAgIOEAseICfrguPlTOYTQn8CvONb7M-W-38FFDhy9WrsMmikRt0CTsnYPHXO_ZHiO9m-9PL0vHTHirMy3Ro-d0EE18CPuEX0jua60APLymhHkzZ6w_V3arqK1FCId02nJb6r1HbFBcm4K9KeHsIgA2LV_-NYHVpPU3hfxs0FnQFwfZgTnS1oDGaBEXT3YWG42sGIeEHE",
  earrings: "https://lh3.googleusercontent.com/aida-public/AB6AXuBrvUFB816tLNBrLWD9xU37UJfE4WAMGwKen3PVE3izlw__HV_Xzt0cL31kmGk8V2IVInMrfU9pae5sAvKA3LmJ1dFlSYQgbhyMdhimXSJtlSxJsIsZq5So5wpIzcSBZuRh6LLJ5YpHXg5oEnGYx1RGccdDPG9-w_qRlJ6iPUvGikdEMhqHrxIznEV-yjWNQy2Rbjct_k_AFBA9Nbi1rPZfXcNaBFcm5AoMhPMGOK2FPc1OgaDURggfVsi_3nNk-TFQWpYAzYk93AU",
  necklaces: "https://lh3.googleusercontent.com/aida-public/AB6AXuCvUaCXtTDbaz5r5jwP5MmLyw-E60YQ0EnX2eeP6kOV5tLdwwRM1i0FaYxze2gvTCUD8x0KO4KO2KcFL35F8ppREosyYFVGuqmnxeAxQXKmMwz2f9pVnWjm_a-hfe7k6ptUpCXqvUdSheWEGtBPm1cBULASo1sC9-MqnXb9p__3YB4KS1gwmKsj2S79OEOJjbbn3VFRbNA2RBQgXDCRieNBY5owSfTpD9wndqs_ZjQHI8D6UngMGAzxON6dJTTqfF5E5HeewZyiiRs",
  bracelets: "https://lh3.googleusercontent.com/aida-public/AB6AXuBBHTPReVEzm1uz0jdvsEEE7sfy_3YsJ37S_T7oP-pS_th6NVC2u1W4loz-BzZAiZPh5OK41az6faz2LXbvAyATmnasSlohDvaUUVoakg097TXIOdlMjAmbQ4FJ0RV1QmOPWDlkeCrk1jCO1rimWqO_e94kr2jJXUpCXK3L4hF4N4j46WNU7ZCYSoM6_EsHjZUp2NmcSgN3hY9yt7AWQD8NNCu3eAVEgzKy91O6CF0Am3mqBJFZMgxryTaWmvoB5P2VIbMON_afWPk",
  pendants: "https://lh3.googleusercontent.com/aida-public/AB6AXuChZJ3LdM-MaTrTMAejwjF7ETttvmFFpeLv6_zvV2eHHIOwOpa3YvzUwTwoev2dArF8qS2CzJUnNONO8BHRWUQ8F2T751ALtL_kRx0GUysavfVjtu5m4FFncvIQrfEK4zke4WCTi7mFYs_s94ui97UwE0r4Z8SD6_wqUiGWDGnRw2aPrJ-Y11nopV64sM6BUlV_dyGLVx5NOmRQuGnd8VcAQ6IdH3KjfhFo4QonzgucBz8j2IIpS45NdziQwYNL5jmHpK6IX7LOxIE",
  mens: "https://lh3.googleusercontent.com/aida-public/AB6AXuBjvOFVc_hHFARu9hhHmhKBc05wipNI4wUu095VxS1Cjy2N7PLlTMVlQf4gBxt4En7_lAX2b4S86httiAR76Hc8SJk_7egPjdbSo2ubRkp6XaTwrUw55bHlS_VBJDKDyhNvTYjWA5UtarQQv7XCot8bDaI3L2P6vGSz_3WBkudvlXHlRTij0cNtCH4Se3AgwX50Tpj_r_LXgTNtG1Vwy5DEe2tFao-UOPRjEirRz7__lBMlf59b0xJvwViS5NxwjYDZSI0jYjY0S-4",
  artisan: "https://lh3.googleusercontent.com/aida-public/AB6AXuCxpavHSr7ZQFULPRrJQnFP6wuSVptPPYWn7TYRu3ewQIwe_fd2gqJUO3Az10MSx7K-oTr2TmCPvcmtUHJiw8_AoiQ-4qpL2Xlgy2nmZxN92Pr5URt2E-aLAPIKRzr6tN5RaHRL1Z8EnHjWTD_RnZgZ3t0RVuSsZC1AnQ23myTukSztCAWu_aHI_4bDGEGkSC8d3gJNmVGStUcpEY1AqHNkPZ5ispghnCHQA5O0x8Jw_GDbThDQCMDukZll_kHt6c5BzAdlLABU9Ig",
  giftSets: "https://lh3.googleusercontent.com/aida-public/AB6AXuAAtajPMaAu0w0l6m9T1aKLte3gCtxCVsmJGU1PmCKLeBlW86knKL9nRn0SbVPfn6Z2WeYFhOayOEiPdecaoMyzbHe4hkvZ22W1ysN4tfW7rh9EzBme8chL1n0vFyO-JZTrjxMxIG-6C0LxkVrngF9qVZqPV9drnbO6d0eoNdWK3km7JKAsW2XXu7zotJHOYAPB-AhGm35c1fut-HtECIS5ocmsihTlCCXIHPqd_xSXYett4eBiWLiYPVZNocrvaRFfSTWW7M2oXvU",
};

const CATEGORIES = [
  { name: "Rings", slug: "rings", image: IMGS.rings },
  { name: "Earrings", slug: "earrings", image: IMGS.earrings },
  { name: "Necklaces", slug: "necklaces", image: IMGS.necklaces },
  { name: "Bracelets", slug: "bracelets", image: IMGS.bracelets },
  { name: "Pendants", slug: "pendants", image: IMGS.pendants },
  { name: "Men's", slug: "mens", image: IMGS.mens },
];

const TRUST = [
  { icon: "verified", title: "BIS Hallmarked", desc: "100% certified & authentic" },
  { icon: "local_shipping", title: "Free Shipping", desc: "On orders above ₹5,000" },
  { icon: "assignment_return", title: "30-Day Returns", desc: "Hassle-free returns" },
  { icon: "workspace_premium", title: "Lifetime Warranty", desc: "On craftsmanship" },
];

const COLLECTIONS = [
  { title: "Bridal Collection", sub: "Timeless pieces for your special day", href: "/shop?collection=bridal", image: IMGS.bridal, span: "lg:col-span-2 lg:row-span-2" },
  { title: "Everyday Elegance", sub: "Light, wearable luxury", href: "/shop?collection=everyday", image: IMGS.everyday, span: "" },
  { title: "Statement Pieces", sub: "Bold, unforgettable designs", href: "/shop?collection=statement", image: IMGS.statement, span: "" },
];

export default function HomePage() {
  const newArrivals = MOCK_PRODUCTS.filter((p) => p.isNewArrival).slice(0, 4);
  const bestSellers = MOCK_PRODUCTS.filter((p) => p.isBestSeller).slice(0, 4);

  return (
    <>
      <Header />
      <main className="bg-white">

        {/* ── HERO ── */}
        <section className="relative h-[92vh] min-h-[560px] w-full overflow-hidden">
          <img
            src={IMGS.hero}
            alt="Unika Jewels hero"
            className="absolute inset-0 w-full h-full object-cover"
          />
          <div className="absolute inset-0 bg-gradient-to-r from-black/60 via-black/30 to-transparent" />
          <div className="relative z-10 h-full flex items-center">
            <div className="max-w-[1400px] mx-auto w-full px-6 md:px-16">
              <div className="max-w-lg">
                <p className="font-['Inter'] text-[11px] font-semibold tracking-[0.3em] uppercase text-[#c8960c] mb-5">
                  New Collection 2024
                </p>
                <h1 className="font-['Cormorant_Garamond'] text-[52px] md:text-[68px] font-semibold leading-[1.05] text-white mb-6">
                  Jewellery That Tells Your Story
                </h1>
                <p className="font-['Inter'] text-[16px] font-light leading-[1.7] text-white/80 mb-10 max-w-md">
                  Handcrafted in India by master artisans. Each piece certified, each moment eternal.
                </p>
                <div className="flex flex-wrap gap-4">
                  <Link href="/shop" className="btn-gold text-[12px] px-10 py-4">
                    Shop Now
                  </Link>
                  <Link href="/shop?collection=bridal" className="btn-outline text-[12px] px-10 py-4 border-white text-white hover:bg-white hover:text-[#1a1a1a]">
                    View Collections
                  </Link>
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* ── SHOP BY CATEGORY (circles) ── */}
        <section className="py-14 bg-white">
          <div className="max-w-[1400px] mx-auto px-6 md:px-16">
            <h2 className="font-['Cormorant_Garamond'] text-[32px] font-semibold text-[#1a1a1a] text-center mb-10">
              Shop by Category
            </h2>
            <div className="flex gap-8 justify-center flex-wrap md:flex-nowrap overflow-x-auto no-scrollbar pb-2">
              {CATEGORIES.map((cat) => (
                <Link
                  key={cat.slug}
                  href={`/shop?category=${cat.slug}`}
                  className="flex flex-col items-center gap-3 flex-shrink-0 group"
                >
                  <div className="w-[100px] h-[100px] md:w-[120px] md:h-[120px] rounded-full overflow-hidden border-2 border-[#eaeaea] group-hover:border-[#c8960c] transition-colors duration-300">
                    <img
                      src={cat.image}
                      alt={cat.name}
                      className="w-full h-full object-cover group-hover:scale-110 transition-transform duration-500"
                    />
                  </div>
                  <span className="font-['Inter'] text-[13px] font-semibold text-[#1a1a1a] group-hover:text-[#c8960c] transition-colors">
                    {cat.name}
                  </span>
                </Link>
              ))}
            </div>
          </div>
        </section>

        {/* ── NEW ARRIVALS ── */}
        <section className="py-14 bg-[#f9f8f6]">
          <div className="max-w-[1400px] mx-auto px-6 md:px-16">
            <div className="flex items-center justify-between mb-8">
              <div>
                <h2 className="font-['Cormorant_Garamond'] text-[32px] font-semibold text-[#1a1a1a]">
                  New Arrivals
                </h2>
                <p className="font-['Inter'] text-[13px] text-[#6b6b6b] mt-1">Fresh pieces added to our collection</p>
              </div>
              <Link
                href="/shop?sort=newest"
                className="hidden sm:inline-flex items-center gap-1 font-['Inter'] text-[13px] font-semibold text-[#c8960c] hover:text-[#a07808] transition-colors"
              >
                View All
                <span className="material-symbols-outlined" style={{ fontSize: 18 }}>arrow_forward</span>
              </Link>
            </div>
            <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 md:gap-6">
              {newArrivals.map((p) => (
                <ProductCard key={p.id} product={p} />
              ))}
            </div>
            <div className="mt-8 text-center sm:hidden">
              <Link href="/shop?sort=newest" className="btn-outline text-[11px] px-8 py-3">
                View All New Arrivals
              </Link>
            </div>
          </div>
        </section>

        {/* ── TRUST BADGES ── */}
        <section className="py-10 bg-white border-y border-[#eaeaea]">
          <div className="max-w-[1400px] mx-auto px-6 md:px-16">
            <div className="grid grid-cols-2 md:grid-cols-4 gap-8">
              {TRUST.map(({ icon, title, desc }) => (
                <div key={title} className="flex flex-col sm:flex-row items-center sm:items-start gap-4 text-center sm:text-left">
                  <div className="w-12 h-12 rounded-full bg-[#fdf5e0] flex items-center justify-center flex-shrink-0">
                    <span className="material-symbols-outlined text-[#c8960c]" style={{ fontSize: 22 }}>
                      {icon}
                    </span>
                  </div>
                  <div>
                    <p className="font-['Inter'] text-[14px] font-bold text-[#1a1a1a]">{title}</p>
                    <p className="font-['Inter'] text-[12px] text-[#6b6b6b] mt-0.5">{desc}</p>
                  </div>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* ── CURATED COLLECTIONS ── */}
        <section className="py-14 bg-white">
          <div className="max-w-[1400px] mx-auto px-6 md:px-16">
            <h2 className="font-['Cormorant_Garamond'] text-[32px] font-semibold text-[#1a1a1a] text-center mb-10">
              Curated Collections
            </h2>
            <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
              {/* Bridal — tall left */}
              <Link
                href={COLLECTIONS[0].href}
                className="md:row-span-2 relative overflow-hidden group h-[340px] md:h-auto"
              >
                <img
                  src={COLLECTIONS[0].image}
                  alt={COLLECTIONS[0].title}
                  className="absolute inset-0 w-full h-full object-cover transition-transform duration-700 group-hover:scale-105"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-black/70 via-black/20 to-transparent" />
                <div className="absolute bottom-6 left-6 right-6">
                  <p className="font-['Inter'] text-[10px] font-semibold tracking-[0.2em] uppercase text-[#c8960c] mb-1">
                    Featured
                  </p>
                  <h3 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-white leading-tight">
                    {COLLECTIONS[0].title}
                  </h3>
                  <p className="font-['Inter'] text-[13px] text-white/70 mt-1">{COLLECTIONS[0].sub}</p>
                  <span className="inline-flex items-center gap-1 mt-3 font-['Inter'] text-[12px] font-semibold text-white border-b border-white/50 pb-0.5 group-hover:border-white transition-colors">
                    Explore
                    <span className="material-symbols-outlined" style={{ fontSize: 16 }}>arrow_forward</span>
                  </span>
                </div>
              </Link>

              {/* Everyday + Statement stacked */}
              {COLLECTIONS.slice(1).map((col) => (
                <Link
                  key={col.href}
                  href={col.href}
                  className="relative overflow-hidden group h-[220px]"
                >
                  <img
                    src={col.image}
                    alt={col.title}
                    className="absolute inset-0 w-full h-full object-cover transition-transform duration-700 group-hover:scale-105"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-black/60 to-transparent" />
                  <div className="absolute bottom-5 left-5 right-5">
                    <h3 className="font-['Cormorant_Garamond'] text-[22px] font-semibold text-white">
                      {col.title}
                    </h3>
                    <p className="font-['Inter'] text-[12px] text-white/70 mt-0.5">{col.sub}</p>
                  </div>
                </Link>
              ))}

              {/* Gift Sets — full width */}
              <Link
                href="/shop?category=gift-sets"
                className="md:col-span-2 relative overflow-hidden group h-[200px]"
              >
                <img
                  src={IMGS.giftSets}
                  alt="Gift Sets"
                  className="absolute inset-0 w-full h-full object-cover transition-transform duration-700 group-hover:scale-105"
                />
                <div className="absolute inset-0 bg-gradient-to-r from-black/60 to-transparent" />
                <div className="absolute left-8 top-1/2 -translate-y-1/2">
                  <h3 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-white">Gift Sets</h3>
                  <p className="font-['Inter'] text-[13px] text-white/70 mt-1">Perfect for every occasion</p>
                  <span className="inline-flex items-center gap-1 mt-3 font-['Inter'] text-[12px] font-semibold text-white border-b border-white/50 pb-0.5">
                    Shop Gifts
                    <span className="material-symbols-outlined" style={{ fontSize: 16 }}>arrow_forward</span>
                  </span>
                </div>
              </Link>
            </div>
          </div>
        </section>

        {/* ── BEST SELLERS ── */}
        <section className="py-14 bg-[#f9f8f6]">
          <div className="max-w-[1400px] mx-auto px-6 md:px-16">
            <div className="flex items-center justify-between mb-8">
              <div>
                <h2 className="font-['Cormorant_Garamond'] text-[32px] font-semibold text-[#1a1a1a]">
                  Best Sellers
                </h2>
                <p className="font-['Inter'] text-[13px] text-[#6b6b6b] mt-1">Our most loved pieces</p>
              </div>
              <Link
                href="/shop?sort=best-selling"
                className="hidden sm:inline-flex items-center gap-1 font-['Inter'] text-[13px] font-semibold text-[#c8960c] hover:text-[#a07808] transition-colors"
              >
                View All
                <span className="material-symbols-outlined" style={{ fontSize: 18 }}>arrow_forward</span>
              </Link>
            </div>
            <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 md:gap-6">
              {bestSellers.map((p) => (
                <ProductCard key={p.id} product={p} />
              ))}
            </div>
          </div>
        </section>

        {/* ── CRAFTSMANSHIP BANNER ── */}
        <section className="bg-[#1a1a1a] overflow-hidden">
          <div className="max-w-[1400px] mx-auto">
            <div className="grid grid-cols-1 md:grid-cols-2 min-h-[420px]">
              <div className="flex flex-col justify-center px-10 md:px-16 py-16">
                <p className="font-['Inter'] text-[10px] font-semibold tracking-[0.3em] uppercase text-[#c8960c] mb-4">
                  Our Heritage
                </p>
                <h2 className="font-['Cormorant_Garamond'] text-[42px] md:text-[52px] font-semibold text-white leading-tight mb-5">
                  Crafted by Masters, Worn by You
                </h2>
                <p className="font-['Inter'] text-[15px] leading-[1.7] text-white/60 mb-8 max-w-md">
                  Each Unika piece passes through the hands of skilled artisans trained in generations-old techniques. We combine heritage craftsmanship with contemporary design to create jewellery that lasts a lifetime.
                </p>
                <div className="flex flex-wrap gap-8 mb-10">
                  {[
                    { num: "10+", label: "Years of Excellence" },
                    { num: "50K+", label: "Happy Customers" },
                    { num: "100%", label: "BIS Certified" },
                  ].map(({ num, label }) => (
                    <div key={label}>
                      <p className="font-['Cormorant_Garamond'] text-[36px] font-bold text-[#c8960c] leading-none">{num}</p>
                      <p className="font-['Inter'] text-[11px] text-white/50 mt-1 uppercase tracking-wider">{label}</p>
                    </div>
                  ))}
                </div>
                <Link href="/shop" className="btn-gold self-start text-[12px] px-10 py-4">
                  Explore All Jewellery
                </Link>
              </div>
              <div className="relative min-h-[320px] md:min-h-0">
                <img
                  src={IMGS.artisan}
                  alt="Artisan crafting jewellery"
                  className="absolute inset-0 w-full h-full object-cover opacity-70"
                />
                <div className="absolute inset-0 bg-gradient-to-r from-[#1a1a1a] via-transparent to-transparent md:hidden" />
              </div>
            </div>
          </div>
        </section>

        {/* ── OCCASIONS ── */}
        <section className="py-14 bg-white">
          <div className="max-w-[1400px] mx-auto px-6 md:px-16 text-center">
            <h2 className="font-['Cormorant_Garamond'] text-[32px] font-semibold text-[#1a1a1a] mb-2">
              Shop by Occasion
            </h2>
            <p className="font-['Inter'] text-[13px] text-[#6b6b6b] mb-8">Find the perfect piece for every milestone</p>
            <OccasionsSection />
          </div>
        </section>

        {/* ── NEWSLETTER ── */}
        <section className="py-14 bg-[#f9f8f6] border-t border-[#eaeaea]">
          <div className="max-w-[480px] mx-auto px-6 text-center">
            <div className="w-10 h-10 rounded-full bg-[#fdf5e0] flex items-center justify-center mx-auto mb-5">
              <span className="material-symbols-outlined text-[#c8960c]" style={{ fontSize: 20 }}>mail</span>
            </div>
            <h2 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-[#1a1a1a] mb-2">
              Join the Unika Family
            </h2>
            <p className="font-['Inter'] text-[13px] text-[#6b6b6b] mb-6">
              New collections, exclusive offers, and styling inspiration — straight to your inbox.
            </p>
            <NewsletterForm />
            <p className="font-['Inter'] text-[11px] text-[#b0b0b0] mt-3">No spam. Unsubscribe anytime.</p>
          </div>
        </section>

      </main>
      <Footer />
    </>
  );
}
