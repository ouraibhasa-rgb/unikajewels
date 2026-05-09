import { Suspense } from "react";
import Header from "@/components/layout/Header";
import Footer from "@/components/layout/Footer";
import ShopClient from "./ShopClient";
import { MOCK_PRODUCTS, filterProducts } from "@/lib/mock-data";

export const metadata = {
  title: "Shop All Jewellery",
  description: "Browse the complete Unika Jewels collection — rings, earrings, necklaces, bracelets, and more. Premium handcrafted jewellery.",
};

interface PageProps {
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
}

export default async function ShopPage({ searchParams }: PageProps) {
  const params = await searchParams;

  const getString = (key: string) => {
    const v = params[key];
    return Array.isArray(v) ? v[0] : v ?? "";
  };

  const filtered = filterProducts(MOCK_PRODUCTS, {
    category: getString("category"),
    metal: getString("metal"),
    sort: getString("sort"),
    search: getString("search"),
    min: getString("min"),
    max: getString("max"),
    collection: getString("collection"),
    isFeatured: getString("isFeatured"),
    isNew: getString("isNew"),
    isBestSeller: getString("isBestSeller"),
  });

  const category = getString("category");

  return (
    <>
      <Header />
      <main className="min-h-screen bg-[#fcf9f6]">
        {/* Page header */}
        <div className="border-b border-[#e5e2e0] bg-[#fcf9f6] py-12 text-center">
          <p className="font-['Inter'] text-[11px] font-semibold uppercase tracking-[0.3em] text-[#735c00] mb-3">
            Unika Jewels
          </p>
          <h1 className="font-['Playfair_Display'] text-[40px] md:text-[56px] leading-[1.1] text-[#1c1b1a]">
            {category
              ? category.charAt(0).toUpperCase() + category.slice(1)
              : "All Jewellery"}
          </h1>
          {/* Breadcrumb */}
          <nav className="flex justify-center gap-2 mt-4 font-['Inter'] text-[11px] text-[#77786f]">
            <a href="/" className="hover:text-[#735c00] transition-colors">Home</a>
            <span>/</span>
            <span className="text-[#1c1b1a]">
              {category ? category.charAt(0).toUpperCase() + category.slice(1) : "Shop"}
            </span>
          </nav>
        </div>

        <Suspense fallback={<ShopSkeleton />}>
          <ShopClient products={filtered} total={filtered.length} />
        </Suspense>
      </main>
      <Footer />
    </>
  );
}

function ShopSkeleton() {
  return (
    <div className="max-w-[1440px] mx-auto px-6 md:px-20 py-12">
      <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-x-6 gap-y-12">
        {Array.from({ length: 6 }).map((_, i) => (
          <div key={i} className="animate-pulse">
            <div className="aspect-square bg-[#e5e2e0] mb-4" />
            <div className="h-3 bg-[#e5e2e0] w-1/3 mb-2" />
            <div className="h-5 bg-[#e5e2e0] w-3/4 mb-2" />
            <div className="h-4 bg-[#e5e2e0] w-1/4" />
          </div>
        ))}
      </div>
    </div>
  );
}
