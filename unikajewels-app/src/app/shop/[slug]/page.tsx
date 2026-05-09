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
    openGraph: { images: product.primaryImage ? [{ url: product.primaryImage }] : [] },
  };
}

export default async function ProductDetailPage({ params }: PageProps) {
  const { slug } = await params;

  const detail = MOCK_PRODUCT_DETAILS[slug];
  const card = MOCK_PRODUCTS.find((p) => p.slug === slug);

  if (!detail && !card) notFound();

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
      <main className="min-h-screen bg-white">

        {/* Breadcrumb */}
        <div className="bg-[#f9f8f6] border-b border-[#eaeaea]">
          <nav className="max-w-[1400px] mx-auto px-4 md:px-10 py-3 flex gap-2 items-center font-['Inter'] text-[12px] text-[#9b9b9b]">
            <Link href="/" className="hover:text-[#c8960c] transition-colors">Home</Link>
            <span className="material-symbols-outlined" style={{ fontSize: 14 }}>chevron_right</span>
            <Link href="/shop" className="hover:text-[#c8960c] transition-colors">Shop</Link>
            {product.category && (
              <>
                <span className="material-symbols-outlined" style={{ fontSize: 14 }}>chevron_right</span>
                <Link href={`/shop?category=${product.category.slug}`} className="hover:text-[#c8960c] transition-colors capitalize">
                  {product.category.name}
                </Link>
              </>
            )}
            <span className="material-symbols-outlined" style={{ fontSize: 14 }}>chevron_right</span>
            <span className="text-[#1a1a1a] font-medium line-clamp-1">{product.title}</span>
          </nav>
        </div>

        {/* Product layout */}
        <div className="max-w-[1400px] mx-auto px-4 md:px-10 py-10">
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-10 xl:gap-16">

            {/* Gallery */}
            <ProductGallery images={product.images} title={product.title} />

            {/* Info */}
            <div>
              {/* Category + badges */}
              <div className="flex items-center gap-3 mb-3">
                {product.category && (
                  <span className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.15em] text-[#c8960c]">
                    {product.category.name}
                  </span>
                )}
                {product.isBestSeller && (
                  <span className="bg-[#c8960c] text-white font-['Inter'] text-[9px] font-bold uppercase tracking-[0.12em] px-2 py-0.5 rounded-[2px]">
                    Best Seller
                  </span>
                )}
                {product.isNewArrival && (
                  <span className="bg-[#1a1a1a] text-white font-['Inter'] text-[9px] font-bold uppercase tracking-[0.12em] px-2 py-0.5 rounded-[2px]">
                    New Arrival
                  </span>
                )}
              </div>

              {/* Title */}
              <h1 className="font-['Cormorant_Garamond'] text-[32px] md:text-[40px] font-semibold leading-[1.1] text-[#1a1a1a] mb-4">
                {product.title}
              </h1>

              {/* Rating */}
              {product.rating && (
                <div className="flex items-center gap-2 mb-5">
                  <div className="flex">
                    {[1, 2, 3, 4, 5].map((s) => (
                      <span key={s} className="material-symbols-outlined" style={{
                        fontSize: 16,
                        fontVariationSettings: s <= Math.round(product.rating!) ? "'FILL' 1" : "'FILL' 0",
                        color: "#f5a623",
                      }}>star</span>
                    ))}
                  </div>
                  <span className="font-['Inter'] text-[13px] text-[#6b6b6b]">
                    {product.rating} ({product.reviewCount} reviews)
                  </span>
                  <a href="#reviews" className="font-['Inter'] text-[13px] text-[#c8960c] underline underline-offset-2 hover:no-underline">
                    Read reviews
                  </a>
                </div>
              )}

              {/* Short description */}
              {product.shortDescription && (
                <p className="font-['Inter'] text-[15px] leading-[1.7] text-[#5a5a5a] mb-5 pb-5 border-b border-[#eaeaea]">
                  {product.shortDescription}
                </p>
              )}

              {/* Add to cart */}
              <AddToCart product={product} />
            </div>
          </div>

          {/* Tabs */}
          <TabsSection
            description={product.description}
            specRows={specRows}
            reviews={product.reviews}
            occasions={product.occasion}
          />

          {/* Related */}
          {related.length > 0 && (
            <section className="mt-20 pt-12 border-t border-[#eaeaea]">
              <div className="flex items-center justify-between mb-8">
                <h2 className="font-['Cormorant_Garamond'] text-[28px] font-semibold text-[#1a1a1a]">
                  You May Also Love
                </h2>
                <Link href="/shop" className="hidden sm:inline-flex items-center gap-1 font-['Inter'] text-[13px] font-semibold text-[#c8960c] hover:text-[#a07808] transition-colors">
                  View All
                  <span className="material-symbols-outlined" style={{ fontSize: 18 }}>arrow_forward</span>
                </Link>
              </div>
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 md:gap-6">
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
