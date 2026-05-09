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
      <main className="min-h-screen bg-white">
        {/* Page header */}
        <div className="bg-[#f9f8f6] border-b border-[#eaeaea] py-10 text-center">
          <nav className="flex justify-center gap-2 font-['Inter'] text-[12px] text-[#9b9b9b] mb-3">
            <a href="/" className="hover:text-[#c8960c] transition-colors">Home</a>
            <span>/</span>
            <span className="text-[#1a1a1a] font-medium">
              {category ? category.charAt(0).toUpperCase() + category.slice(1) : "All Jewellery"}
            </span>
          </nav>
          <h1 className="font-['Cormorant_Garamond'] text-[40px] md:text-[52px] font-semibold leading-tight text-[#1a1a1a]">
            {category
              ? category.charAt(0).toUpperCase() + category.slice(1)
              : "All Jewellery"}
          </h1>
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
    <div className="max-w-[1400px] mx-auto px-4 md:px-10 py-8">
      <div className="grid grid-cols-2 xl:grid-cols-3 gap-4 md:gap-6">
        {Array.from({ length: 6 }).map((_, i) => (
          <div key={i} className="animate-pulse">
            <div className="aspect-square bg-[#efefed] mb-3 rounded-sm" />
            <div className="h-2.5 bg-[#efefed] w-1/4 mb-2 rounded" />
            <div className="h-4 bg-[#efefed] w-3/4 mb-2 rounded" />
            <div className="h-3.5 bg-[#efefed] w-1/3 rounded" />
          </div>
        ))}
      </div>
    </div>
  );
}
