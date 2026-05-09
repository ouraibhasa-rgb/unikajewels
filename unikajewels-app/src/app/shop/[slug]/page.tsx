import { notFound } from "next/navigation";
import Link from "next/link";
import Header from "@/components/layout/Header";
import Footer from "@/components/layout/Footer";
import ProductCard from "@/components/product/ProductCard";
import ProductGallery from "./ProductGallery";
import AddToCart from "./AddToCart";
import TabsSection from "./TabsSection";
import { MOCK_PRODUCTS, MOCK_PRODUCT_DETAILS } from "@/lib/mock-data";
import type { Metadata } from "next";

interface PageProps {
  params: Promise<{ slug: string }>;
}

export async function generateMetadata({ params }: PageProps): Promise<Metadata> {
  const { slug } = await params;
  const detail = MOCK_PRODUCT_DETAILS[slug];
  const card = MOCK_PRODUCTS.find((p) => p.slug === slug);
  const product = detail ?? card;
  if (!product) return { title: "Product not found" };

  return {
    title: product.title,
    description: detail?.shortDescription ?? `${product.title} — premium handcrafted jewellery by Unika Jewels.`,
    openGraph: {
      images: product.primaryImage ? [{ url: product.primaryImage }] : [],
    },
  };
}

export default async function ProductDetailPage({ params }: PageProps) {
  const { slug } = await params;

  const detail = MOCK_PRODUCT_DETAILS[slug];
  const card = MOCK_PRODUCTS.find((p) => p.slug === slug);

  if (!detail && !card) notFound();

  // Fall back to a minimal detail view if full detail isn't mocked
  const product = detail ?? {
    ...card!,
    description: undefined,
    shortDescription: undefined,
    grossWeight: undefined,
    netWeight: undefined,
    stoneWeight: undefined,
    dimensions: undefined,
    certificateUrl: undefined,
    countryOfOrigin: "India",
    warranty: "Lifetime craftsmanship warranty",
    returnEligible: true,
    isWholesaleEnabled: false,
    gender: undefined,
    occasion: [],
    color: undefined,
    videos: [],
    variants: [],
    reviews: [],
    inventory: undefined,
  };

  const related = MOCK_PRODUCTS.filter(
    (p) => p.id !== product.id && p.category?.slug === product.category?.slug
  ).slice(0, 4);

  const specRows = [
    { label: "SKU", value: product.sku },
    { label: "Metal", value: product.metalType },
    { label: "Purity", value: product.purity },
    { label: "Stone", value: product.stoneType },
    { label: "Gross Weight", value: product.grossWeight ? `${product.grossWeight}g` : undefined },
    { label: "Net Weight", value: product.netWeight ? `${product.netWeight}g` : undefined },
    { label: "Stone Weight", value: product.stoneWeight ? `${product.stoneWeight}ct` : undefined },
    { label: "Dimensions", value: product.dimensions },
    { label: "Country of Origin", value: product.countryOfOrigin },
  ].filter((r) => r.value);

  return (
    <>
      <Header />
      <main className="min-h-screen bg-[#fcf9f6]">
        {/* Breadcrumb */}
        <nav className="max-w-[1440px] mx-auto px-6 md:px-20 pt-6 pb-2 flex gap-2 font-['Inter'] text-[11px] text-[#77786f]">
          <Link href="/" className="hover:text-[#735c00] transition-colors">Home</Link>
          <span>/</span>
          <Link href="/shop" className="hover:text-[#735c00] transition-colors">Shop</Link>
          {product.category && (
            <>
              <span>/</span>
              <Link href={`/shop?category=${product.category.slug}`} className="hover:text-[#735c00] transition-colors">
                {product.category.name}
              </Link>
            </>
          )}
          <span>/</span>
          <span className="text-[#1c1b1a] line-clamp-1">{product.title}</span>
        </nav>

        {/* Main product layout */}
        <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-10">
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-12 xl:gap-20">
            {/* Left — Gallery */}
            <ProductGallery images={product.images} title={product.title} />

            {/* Right — Info + CTA */}
            <div>
              {/* Badges */}
              <div className="flex gap-2 mb-4">
                {product.isBestSeller && (
                  <span className="bg-[#735c00] text-[#fcf9f6] font-['Inter'] text-[9px] font-semibold uppercase tracking-widest px-2 py-1">
                    Best Seller
                  </span>
                )}
                {product.isNewArrival && (
                  <span className="bg-[#1c1b1a] text-[#fcf9f6] font-['Inter'] text-[9px] font-semibold uppercase tracking-widest px-2 py-1">
                    New Arrival
                  </span>
                )}
              </div>

              {/* Category */}
              {product.category && (
                <p className="font-['Inter'] text-[11px] font-semibold uppercase tracking-widest text-[#735c00] mb-2">
                  {product.category.name}
                </p>
              )}

              {/* Title */}
              <h1 className="font-['Playfair_Display'] text-[32px] md:text-[40px] leading-[1.15] text-[#1c1b1a] mb-4">
                {product.title}
              </h1>

              {/* Rating */}
              {product.rating && (
                <div className="flex items-center gap-2 mb-6">
                  <div className="flex">
                    {[1, 2, 3, 4, 5].map((s) => (
                      <span
                        key={s}
                        className="material-symbols-outlined"
                        style={{
                          fontVariationSettings: s <= Math.round(product.rating!) ? "'FILL' 1" : "'FILL' 0",
                          color: "#735c00",
                          fontSize: "16px",
                        }}
                      >
                        star
                      </span>
                    ))}
                  </div>
                  <span className="font-['Inter'] text-[13px] text-[#474740]">
                    {product.rating} ({product.reviewCount} reviews)
                  </span>
                  <a href="#reviews" className="font-['Inter'] text-[13px] text-[#735c00] underline underline-offset-2 hover:no-underline">
                    Read reviews
                  </a>
                </div>
              )}

              {/* Short description */}
              {product.shortDescription && (
                <p className="font-['Inter'] text-[15px] leading-[1.7] text-[#474740] mb-6 border-b border-[#e5e2e0] pb-6">
                  {product.shortDescription}
                </p>
              )}

              {/* Add to cart */}
              <AddToCart product={product} />
            </div>
          </div>

          {/* ── TABS: Description / Specs / Reviews / Shipping ── */}
          <TabsSection
            description={product.description}
            specRows={specRows}
            reviews={product.reviews}
            occasions={product.occasion}
          />

          {/* ── RELATED PRODUCTS ── */}
          {related.length > 0 && (
            <section className="mt-24 border-t border-[#e5e2e0] pt-16">
              <div className="flex flex-col items-center mb-12">
                <h2 className="font-['Playfair_Display'] text-[32px] text-[#1c1b1a] mb-3">You May Also Love</h2>
                <div className="w-16 h-[1px] bg-[#735c00]" />
              </div>
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-6">
                {related.map((p) => (
                  <ProductCard key={p.id} product={p} />
                ))}
              </div>
            </section>
          )}
        </div>
      </main>
      <Footer />
    </>
  );
}
