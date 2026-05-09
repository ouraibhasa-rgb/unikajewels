import Link from "next/link";
import Header from "@/components/layout/Header";
import Footer from "@/components/layout/Footer";

const images = {
  hero: "https://lh3.googleusercontent.com/aida-public/AB6AXuA86eZx-uT4AP3r3G4sVD4MLgfmmbRXQNMKnRcMS7YH_Dv7WbP-GNnEs--5vXiDYpDH5ciU958o5Zry9q9l4VgTPNmLWebcHxbWcoIjxwB1EsC591Y4WSNzj6YsNxNBhCRIq9YtWySs8R44z5IDBr1ARB7PY_Hw1WyuLFMxAGt2Q1oZv2fO-LGtz1Nc8HZ8GrE9NC0yGYJO5AXBpO2YyWHK5Q4-UnzcogFLES6slzrN4KoFmylcQ39MoT-3RKkiieCBj0RCoFIaQVQ",
  bridal: "https://lh3.googleusercontent.com/aida-public/AB6AXuBNIpCVTWHU0X18ISV-J8v0G6syWZiSuRj63G_oEYwXv2MT_9TGbU5fRAsNzJYQySBJBYvBKJQURWXqZSJMBGPtzcKn3le8qWu_HzKgxAK4Xp_vCmyDoNbhlD-eeMNbbHn22fgDfpmJ3gGMTl5mxUEiC9HNEwPyKnCDfpzQ-IeWDJkrLvXqTRCwyul4qO9Qii_UanpRBBZn0MlQ52_uxvQrtKDOwta9YkDt1-TZXe-MEskk0ja81FNkbDFlMNgpoC3cVqdzov_tYiQ",
  everyday: "https://lh3.googleusercontent.com/aida-public/AB6AXuC_kPymtzGk88egUNw4lzcyiQfA59t526Xxof-5Ppu3WGkS2bFj93Y3rWFC7qGJznkY-ncZZTCFjfzOnqR8XLb5cYo3nsMWaxRlKxiaSCNHk6I6eSRyLdXlAPLm5aQI_ucN6DsMe6D5zS0hW53Ozuw7Mpo8fCJwPv3ntS8K7A-Xe8Ypcb104oCSULpJKt2BLx5YqiEIF6DIuKJ1quLNmOSv9byv2qLbY2d3gbVd5n7OLKRu9J9CWxDX_da63kw1D2qaAePIw8iatAo",
  statement: "https://lh3.googleusercontent.com/aida-public/AB6AXuBGsy3JubZp0e9i2pryq4qw-8EImD9WhbB_SAfYO0ObWUvzSLnM11gOwV_WPzGLEpu0c6mt2c-78PLmLzDgBb9sa7nFGrJIeMpTRhlf_J1MoQ887OqjHg9tsDdiT-w4YkQET6u-jIHzotKPb4Rr-DKrCJKw-26vdCpSg-Lo8GjR53bH_tCL-EXX7cIgpj2BOc6Fcy006crMV_1foviW_CpthvEpkPEhTUg1Xp0mbEGaHujn8_EIf1GKPgLxOjdTXG9khzmsolTenEU",
  giftSets: "https://lh3.googleusercontent.com/aida-public/AB6AXuAAtajPMaAu0w0l6m9T1aKLte3gCtxCVsmJGU1PmCKLeBlW86knKL9nRn0SbVPfn6Z2WeYFhOayOEiPdecaoMyzbHe4hkvZ22W1ysN4tfW7rh9EzBme8chL1n0vFyO-JZTrjxMxIG-6C0LxkVrngF9qVZqPV9drnbO6d0eoNdWK3km7JKAsW2XXu7zotJHOYAPB-AhGm35c1fut-HtECIS5ocmsihTlCCXIHPqd_xSXYett4eBiWLiYPVZNocrvaRFfSTWW7M2oXvU",
  rings: "https://lh3.googleusercontent.com/aida-public/AB6AXuB5QxU9qm_C90t3RQj4azjqRZ3kNJX-xJhSvk62M-ZNnxjQStTgeLiasMBEaaYYJ86RuPzAgIOEAseICfrguPlTOYTQn8CvONb7M-W-38FFDhy9WrsMmikRt0CTsnYPHXO_ZHiO9m-9PL0vHTHirMy3Ro-d0EE18CPuEX0jua60APLymhHkzZ6w_V3arqK1FCId02nJb6r1HbFBcm4K9KeHsIgA2LV_-NYHVpPU3hfxs0FnQFwfZgTnS1oDGaBEXT3YWG42sGIeEHE",
  earrings: "https://lh3.googleusercontent.com/aida-public/AB6AXuBrvUFB816tLNBrLWD9xU37UJfE4WAMGwKen3PVE3izlw__HV_Xzt0cL31kmGk8V2IVInMrfU9pae5sAvKA3LmJ1dFlSYQgbhyMdhimXSJtlSxJsIsZq5So5wpIzcSBZuRh6LLJ5YpHXg5oEnGYx1RGccdDPG9-w_qRlJ6iPUvGikdEMhqHrxIznEV-yjWNQy2Rbjct_k_AFBA9Nbi1rPZfXcNaBFcm5AoMhPMGOK2FPc1OgaDURggfVsi_3nNk-TFQWpYAzYk93AU",
  necklaces: "https://lh3.googleusercontent.com/aida-public/AB6AXuCvUaCXtTDbaz5r5jwP5MmLyw-E60YQ0EnX2eeP6kOV5tLdwwRM1i0FaYxze2gvTCUD8x0KO4KO2KcFL35F8ppREosyYFVGuqmnxeAxQXKmMwz2f9pVnWjm_a-hfe7k6ptUpCXqvUdSheWEGtBPm1cBULASo1sC9-MqnXb9p__3YB4KS1gwmKsj2S79OEOJjbbn3VFRbNA2RBQgXDCRieNBY5owSfTpD9wndqs_ZjQHI8D6UngMGAzxON6dJTTqfF5E5HeewZyiiRs",
  bracelets: "https://lh3.googleusercontent.com/aida-public/AB6AXuBBHTPReVEzm1uz0jdvsEEE7sfy_3YsJ37S_T7oP-pS_th6NVC2u1W4loz-BzZAiZPh5OK41az6faz2LXbvAyATmnasSlohDvaUUVoakg097TXIOdlMjAmbQ4FJ0RV1QmOPWDlkeCrk1jCO1rimWqO_e94kr2jJXUpCXK3L4hF4N4j46WNU7ZCYSoM6_EsHjZUp2NmcSgN3hY9yt7AWQD8NNCu3eAVEgzKy91O6CF0Am3mqBJFZMgxryTaWmvoB5P2VIbMON_afWPk",
  pendants: "https://lh3.googleusercontent.com/aida-public/AB6AXuChZJ3LdM-MaTrTMAejwjF7ETttvmFFpeLv6_zvV2eHHIOwOpa3YvzUwTwoev2dArF8qS2CzJUnNONO8BHRWUQ8F2T751ALtL_kRx0GUysavfVjtu5m4FFncvIQrfEK4zke4WCTi7mFYs_s94ui97UwE0r4Z8SD6_wqUiGWDGnRw2aPrJ-Y11nopV64sM6BUlV_dyGLVx5NOmRQuGnd8VcAQ6IdH3KjfhFo4QonzgucBz8j2IIpS45NdziQwYNL5jmHpK6IX7LOxIE",
  mens: "https://lh3.googleusercontent.com/aida-public/AB6AXuBjvOFVc_hHFARu9hhHmhKBc05wipNI4wUu095VxS1Cjy2N7PLlTMVlQf4gBxt4En7_lAX2b4S86httiAR76Hc8SJk_7egPjdbSo2ubRkp6XaTwrUw55bHlS_VBJDKDyhNvTYjWA5UtarQQv7XCot8bDaI3L2P6vGSz_3WBkudvlXHlRTij0cNtCH4Se3AgwX50Tpj_r_LXgTNtG1Vwy5DEe2tFao-UOPRjEirRz7__lBMlf59b0xJvwViS5NxwjYDZSI0jYjY0S-4",
  artisan: "https://lh3.googleusercontent.com/aida-public/AB6AXuCxpavHSr7ZQFULPRrJQnFP6wuSVptPPYWn7TYRu3ewQIwe_fd2gqJUO3Az10MSx7K-oTr2TmCPvcmtUHJiw8_AoiQ-4qpL2Xlgy2nmZxN92Pr5URt2E-aLAPIKRzr6tN5RaHRL1Z8EnHjWTD_RnZgZ3t0RVuSsZC1AnQ23myTukSztCAWu_aHI_4bDGEGkSC8d3gJNmVGStUcpEY1AqHNkPZ5ispghnCHQA5O0x8Jw_GDbThDQCMDukZll_kHt6c5BzAdlLABU9Ig",
  blog1: "https://lh3.googleusercontent.com/aida-public/AB6AXuCbNJ7LyNeu3zdnnfk0AUvzzu3b9Vxv9Mev1LI5A4TmsjI0IAiOvHP6FNTPiECDfX8RFUEM9MksVCEYhy98qQM4H4en6stNN1hvuS9oQmFJY-U1N7hOXermlhlWGUlUps7lHYKR4Ht_JZKUxbQbmWFtKnAtcsM1jKHgh9Tax0l-GGIiEzgRs1nFoO1UOWAesZvQRhvTSZmuzqdpHMFWvawIprH7AhH8LPsnj0kINU7JfDyeCsr7JB1xHawAK7_6VI3iIVYzTEA97_I",
  blog2: "https://lh3.googleusercontent.com/aida-public/AB6AXuBSO6GWRf7NAF0Q5PdxD_Vn2u4RH2gIuvBZHnGbEj7cRzO2p-pLFpel6mxDlHnfwcwCa0067FURq_XLXR5_ADSBtBBHTCVQFnaIv2z40iTpCt_jysOthN9JmpAY8_jgE3NWbmuvDjKLQAbPhEV7Ld34oH153X144Sd34FOIrjbokFx7zf4moN-2xHZa573j-fpoZ5f_O1NN1eHu8w94t2GOjEPS1jYj75Bb9MdLI__nm7lB3COoAmgcs",
};

const categories = [
  { name: "Rings", href: "/shop?category=rings", image: images.rings },
  { name: "Earrings", href: "/shop?category=earrings", image: images.earrings },
  { name: "Necklaces", href: "/shop?category=necklaces", image: images.necklaces },
  { name: "Bracelets", href: "/shop?category=bracelets", image: images.bracelets },
  { name: "Pendants", href: "/shop?category=pendants", image: images.pendants },
  { name: "Men's", href: "/shop?category=mens", image: images.mens },
];

const occasions = ["Wedding", "Anniversary", "Birthday", "Valentine's Day", "Diwali", "Everyday"];

export default function HomePage() {
  return (
    <>
      <Header />
      <main className="overflow-x-hidden">
        {/* ── HERO SECTION ── */}
        <section className="relative h-screen w-full flex items-center justify-center overflow-hidden">
          <div className="absolute inset-0 z-0">
            <img
              className="w-full h-full object-cover opacity-80"
              src={images.hero}
              alt="Cinematic shot of molten gold liquid flowing over ivory marble"
            />
            <div className="absolute inset-0 bg-gradient-to-b from-transparent via-[#fcf9f6]/30 to-[#fcf9f6]" />
          </div>
          <div className="relative z-10 text-center px-6 md:px-0">
            <h1 className="font-['Playfair_Display'] text-[48px] md:text-[72px] leading-[1.1] tracking-[-0.02em] gold-gradient-text mb-6">
              Where Artistry Meets Elegance
            </h1>
            <p className="font-['Inter'] text-[18px] font-light leading-[1.8] tracking-[0.01em] text-[#474740] max-w-xl mx-auto mb-10">
              Exquisite jewellery for the modern connoisseur, crafted with a heritage of precision and a vision of timeless beauty.
            </p>
            <Link
              href="/shop"
              className="ghost-button font-['Inter'] text-[12px] font-semibold px-12 py-5 uppercase tracking-widest"
            >
              Discover the Collection
            </Link>
          </div>
        </section>

        {/* ── TRUST BADGES BAR ── */}
        <section className="w-full py-12 bg-[#f7f3f1]">
          <div className="max-w-[1440px] mx-auto px-6 md:px-20 grid grid-cols-2 md:grid-cols-4 gap-6 text-center">
            {[
              { icon: "verified", label: "Certified Authentic" },
              { icon: "local_shipping", label: "Free Shipping" },
              { icon: "assignment_return", label: "30-Day Returns" },
              { icon: "workspace_premium", label: "Lifetime Warranty" },
            ].map(({ icon, label }) => (
              <div key={label} className="flex flex-col items-center gap-2">
                <span className="material-symbols-outlined text-[#735c00] text-3xl">{icon}</span>
                <span className="font-['Inter'] text-[10px] font-semibold uppercase tracking-widest text-[#474740]">
                  {label}
                </span>
              </div>
            ))}
          </div>
        </section>

        {/* ── FEATURED COLLECTIONS ── */}
        <section className="py-[160px] max-w-[1440px] mx-auto px-6 md:px-20">
          <div className="flex flex-col items-center mb-20">
            <h2 className="font-['Playfair_Display'] text-[40px] leading-[1.2] text-[#1c1b1a] mb-4">
              Curated Collections
            </h2>
            <div className="w-24 h-[1px] bg-[#735c00]" />
          </div>
          <div className="grid grid-cols-1 md:grid-cols-12 gap-6 md:h-[1200px]">
            {/* Bridal — large left column */}
            <Link
              href="/collections/bridal"
              className="md:col-span-7 group relative overflow-hidden cursor-pointer h-[400px] md:h-full"
            >
              <img
                className="w-full h-full object-cover transition-transform duration-1000 group-hover:scale-105"
                src={images.bridal}
                alt="Bridal jewellery collection"
              />
              <div className="absolute inset-0 bg-black/20 group-hover:bg-black/40 transition-colors flex items-center justify-center opacity-0 group-hover:opacity-100 duration-500">
                <h3 className="font-['Playfair_Display'] text-[28px] text-white italic">Bridal</h3>
              </div>
            </Link>
            {/* Right column — stacked */}
            <div className="md:col-span-5 flex flex-col gap-6">
              <Link
                href="/collections/everyday"
                className="h-[300px] md:h-1/2 group relative overflow-hidden cursor-pointer"
              >
                <img
                  className="w-full h-full object-cover transition-transform duration-1000 group-hover:scale-105"
                  src={images.everyday}
                  alt="Everyday elegance collection"
                />
                <div className="absolute inset-0 bg-black/20 group-hover:bg-black/40 transition-colors flex items-center justify-center opacity-0 group-hover:opacity-100 duration-500">
                  <h3 className="font-['Playfair_Display'] text-[28px] text-white italic">Everyday Elegance</h3>
                </div>
              </Link>
              <Link
                href="/collections/statement"
                className="h-[300px] md:h-1/2 group relative overflow-hidden cursor-pointer"
              >
                <img
                  className="w-full h-full object-cover transition-transform duration-1000 group-hover:scale-105"
                  src={images.statement}
                  alt="Statement pieces collection"
                />
                <div className="absolute inset-0 bg-black/20 group-hover:bg-black/40 transition-colors flex items-center justify-center opacity-0 group-hover:opacity-100 duration-500">
                  <h3 className="font-['Playfair_Display'] text-[28px] text-white italic">Statement Pieces</h3>
                </div>
              </Link>
            </div>
            {/* Gift sets — full width bottom */}
            <Link
              href="/collections/gifts"
              className="md:col-span-12 group relative overflow-hidden cursor-pointer h-[400px]"
            >
              <img
                className="w-full h-full object-cover transition-transform duration-1000 group-hover:scale-105"
                src={images.giftSets}
                alt="Gift sets collection"
              />
              <div className="absolute inset-0 bg-black/20 group-hover:bg-black/40 transition-colors flex items-center justify-center opacity-0 group-hover:opacity-100 duration-500">
                <h3 className="font-['Playfair_Display'] text-[28px] text-white italic">Gift Sets</h3>
              </div>
            </Link>
          </div>
        </section>

        {/* ── SHOP BY CATEGORY ── */}
        <section className="py-[160px] bg-[#f7f3f1]">
          <div className="max-w-[1440px] mx-auto px-6 md:px-20">
            <h2 className="font-['Playfair_Display'] text-[28px] leading-[1.3] text-center mb-16 uppercase tracking-widest">
              Shop by Category
            </h2>
            <div className="flex flex-wrap justify-center gap-12">
              {categories.map(({ name, href, image }) => (
                <Link key={name} href={href} className="flex flex-col items-center group">
                  <div className="w-40 h-40 rounded-full overflow-hidden mb-6 border border-[#c8c7bd] group-hover:border-[#735c00] transition-colors duration-[400ms]">
                    <img
                      className="w-full h-full object-cover group-hover:scale-110 transition-transform duration-700"
                      src={image}
                      alt={name}
                    />
                  </div>
                  <span className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest group-hover:text-[#735c00] transition-colors">
                    {name}
                  </span>
                </Link>
              ))}
            </div>
          </div>
        </section>

        {/* ── SHOP BY OCCASION ── */}
        <section className="py-24 max-w-[1440px] mx-auto px-6 md:px-20 text-center">
          <h2 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-[0.3em] text-[#474740] mb-10">
            Shop by Occasion
          </h2>
          <div className="flex flex-wrap justify-center gap-4">
            {occasions.map((occasion) => (
              <Link
                key={occasion}
                href={`/shop?occasion=${occasion.toLowerCase().replace(/[' ]/g, "-")}`}
                className="px-8 py-3 rounded-full border border-[#c8c7bd] hover:border-[#735c00] hover:text-[#735c00] transition-all font-['Inter'] text-[12px] font-semibold uppercase tracking-widest"
              >
                {occasion}
              </Link>
            ))}
          </div>
        </section>

        {/* ── CRAFTSMANSHIP STORYTELLING ── */}
        <section className="w-full bg-[#1A1A1A] py-[160px] overflow-hidden">
          <div className="max-w-[1440px] mx-auto px-6 md:px-20 grid grid-cols-1 md:grid-cols-12 gap-6 items-center">
            <div className="md:col-span-5 text-white">
              <p className="font-['Inter'] text-[12px] font-semibold text-[#e9c349] mb-6 uppercase tracking-widest">
                Heritage &amp; Artistry
              </p>
              <h2 className="font-['Playfair_Display'] text-[40px] leading-[1.2] mb-8 leading-tight">
                The Art of Unika: Where every piece tells a story of heritage and precision.
              </h2>
              <p className="font-['Inter'] text-[18px] font-light leading-[1.8] text-[#c8c6c5] mb-12">
                Our master artisans spend hundreds of hours hand-crafting each design, ensuring that every curve and setting reflects the peak of human skill and artistic expression.
              </p>
              <Link
                href="/about"
                className="inline-flex items-center gap-4 font-['Inter'] text-[12px] font-semibold text-white group"
              >
                Read Our Story
                <span className="w-8 h-[1px] bg-[#e9c349] group-hover:w-16 transition-all duration-500" />
              </Link>
            </div>
            <div className="md:col-span-7 relative h-[600px] mt-12 md:mt-0">
              <img
                className="w-full h-full object-cover"
                src={images.artisan}
                alt="Artisan setting a diamond into a gold ring"
              />
              <div className="absolute -bottom-10 -left-10 w-40 h-40 border border-[#e9c349] opacity-30" />
            </div>
          </div>
        </section>

        {/* ── WHOLESALE CTA ── */}
        <section className="py-[160px] relative">
          <div className="max-w-[1440px] mx-auto px-6 md:px-20 bg-[#f1edeb] py-20 px-6 md:px-32 text-center overflow-hidden relative">
            <div className="relative z-10">
              <h2 className="font-['Playfair_Display'] text-[28px] leading-[1.3] mb-6 uppercase tracking-widest">
                Wholesale Partnerships
              </h2>
              <p className="font-['Inter'] text-[16px] leading-[1.6] text-[#474740] max-w-2xl mx-auto mb-10">
                Join our global network of boutiques. We offer exclusive collections and personalized support for our retail partners.
              </p>
              <Link href="/wholesale" className="ghost-button inline-block px-10 py-4 font-['Inter'] text-[12px] font-semibold tracking-widest uppercase">
                Partner with Us
              </Link>
            </div>
            {/* Decorative SVG */}
            <div className="absolute top-0 right-0 w-64 h-64 opacity-10 pointer-events-none">
              <svg viewBox="0 0 200 200" xmlns="http://www.w3.org/2000/svg">
                <path
                  d="M44.7,-76.4C58.2,-69.2,70.1,-58.5,78.2,-45.5C86.3,-32.5,90.6,-16.3,88.7,-0.9C86.9,14.5,78.8,28.9,69.5,41.4C60.2,53.9,49.6,64.4,36.9,71.2C24.1,78,9.2,81,-5.5,83.9C-20.2,86.8,-34.7,89.5,-48.5,85.1C-62.3,80.7,-75.4,69.2,-83.4,55C-91.4,40.8,-94.3,23.9,-93,7.5C-91.8,-8.9,-86.3,-24.8,-77.4,-38.7C-68.5,-52.6,-56.3,-64.5,-42.2,-71.4C-28.1,-78.3,-12,-80.2,2.1,-83.8C16.2,-87.4,28.2,-83.6,44.7,-76.4Z"
                  fill="#735c00"
                  transform="translate(100 100)"
                />
              </svg>
            </div>
          </div>
        </section>

        {/* ── BLOG & TESTIMONIALS ── */}
        <section className="py-[160px]">
          <div className="max-w-[1440px] mx-auto px-6 md:px-20">
            <div className="grid grid-cols-1 md:grid-cols-12 gap-6">
              {/* Testimonials */}
              <div className="md:col-span-4 border-r border-[#c8c7bd] pr-6">
                <h2 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#735c00] mb-12">
                  Voices of Excellence
                </h2>
                <div className="space-y-12">
                  <div className="relative">
                    <span className="material-symbols-outlined text-[#c8c7bd] text-5xl absolute -top-6 -left-4 opacity-50">
                      format_quote
                    </span>
                    <p className="font-['Inter'] text-[16px] leading-[1.6] italic text-[#1c1b1a] relative z-10 mb-4">
                      &ldquo;The craftsmanship is unparalleled. My Unika necklace isn&apos;t just a piece of jewellery; it&apos;s a work of art that I&apos;ll cherish forever.&rdquo;
                    </p>
                    <p className="font-['Inter'] text-[10px] font-semibold uppercase tracking-widest">— Sophia R., London</p>
                  </div>
                  <div className="relative">
                    <p className="font-['Inter'] text-[16px] leading-[1.6] italic text-[#1c1b1a] mb-4">
                      &ldquo;Buying our wedding rings from Unika was a personalized experience that felt as special as the day itself. The attention to detail is remarkable.&rdquo;
                    </p>
                    <p className="font-['Inter'] text-[10px] font-semibold uppercase tracking-widest">— James &amp; Elena, Mumbai</p>
                  </div>
                </div>
              </div>

              {/* Blog */}
              <div className="md:col-span-8">
                <h2 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-12">
                  The Journal
                </h2>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-12">
                  <Link href="/blog/spring-trends" className="group cursor-pointer">
                    <div className="aspect-video overflow-hidden mb-6">
                      <img
                        className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-700"
                        src={images.blog1}
                        alt="Spring gold jewelry trends"
                      />
                    </div>
                    <h3 className="font-['Playfair_Display'] text-[28px] leading-[1.3] mb-2 group-hover:text-[#735c00] transition-colors">
                      Spring Trends: The Return of Bold Gold
                    </h3>
                    <p className="font-['Inter'] text-[10px] font-semibold uppercase tracking-widest text-[#474740]">March 15, 2024</p>
                  </Link>
                  <Link href="/blog/diamond-clarity" className="group cursor-pointer">
                    <div className="aspect-video overflow-hidden mb-6">
                      <img
                        className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-700"
                        src={images.blog2}
                        alt="Understanding diamond clarity and cut"
                      />
                    </div>
                    <h3 className="font-['Playfair_Display'] text-[28px] leading-[1.3] mb-2 group-hover:text-[#735c00] transition-colors">
                      Understanding Diamond Clarity &amp; Cut
                    </h3>
                    <p className="font-['Inter'] text-[10px] font-semibold uppercase tracking-widest text-[#474740]">February 28, 2024</p>
                  </Link>
                </div>
              </div>
            </div>
          </div>
        </section>
      </main>
      <Footer />
    </>
  );
}
