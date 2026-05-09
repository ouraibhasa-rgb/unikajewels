import type { ProductCard, ProductDetail } from "@/types";

// Shared image pool from design reference
const CDN = "https://lh3.googleusercontent.com/aida-public";
const IMG = {
  rings:     `${CDN}/AB6AXuB5QxU9qm_C90t3RQj4azjqRZ3kNJX-xJhSvk62M-ZNnxjQStTgeLiasMBEaaYYJ86RuPzAgIOEAseICfrguPlTOYTQn8CvONb7M-W-38FFDhy9WrsMmikRt0CTsnYPHXO_ZHiO9m-9PL0vHTHirMy3Ro-d0EE18CPuEX0jua60APLymhHkzZ6w_V3arqK1FCId02nJb6r1HbFBcm4K9KeHsIgA2LV_-NYHVpPU3hfxs0FnQFwfZgTnS1oDGaBEXT3YWG42sGIeEHE`,
  earrings:  `${CDN}/AB6AXuBrvUFB816tLNBrLWD9xU37UJfE4WAMGwKen3PVE3izlw__HV_Xzt0cL31kmGk8V2IVInMrfU9pae5sAvKA3LmJ1dFlSYQgbhyMdhimXSJtlSxJsIsZq5So5wpIzcSBZuRh6LLJ5YpHXg5oEnGYx1RGccdDPG9-w_qRlJ6iPUvGikdEMhqHrxIznEV-yjWNQy2Rbjct_k_AFBA9Nbi1rPZfXcNaBFcm5AoMhPMGOK2FPc1OgaDURggfVsi_3nNk-TFQWpYAzYk93AU`,
  necklaces: `${CDN}/AB6AXuCvUaCXtTDbaz5r5jwP5MmLyw-E60YQ0EnX2eeP6kOV5tLdwwRM1i0FaYxze2gvTCUD8x0KO4KO2KcFL35F8ppREosyYFVGuqmnxeAxQXKmMwz2f9pVnWjm_a-hfe7k6ptUpCXqvUdSheWEGtBPm1cBULASo1sC9-MqnXb9p__3YB4KS1gwmKsj2S79OEOJjbbn3VFRbNA2RBQgXDCRieNBY5owSfTpD9wndqs_ZjQHI8D6UngMGAzxON6dJTTqfF5E5HeewZyiiRs`,
  bracelets: `${CDN}/AB6AXuBBHTPReVEzm1uz0jdvsEEE7sfy_3YsJ37S_T7oP-pS_th6NVC2u1W4loz-BzZAiZPh5OK41az6faz2LXbvAyATmnasSlohDvaUUVoakg097TXIOdlMjAmbQ4FJ0RV1QmOPWDlkeCrk1jCO1rimWqO_e94kr2jJXUpCXK3L4hF4N4j46WNU7ZCYSoM6_EsHjZUp2NmcSgN3hY9yt7AWQD8NNCu3eAVEgzKy91O6CF0Am3mqBJFZMgxryTaWmvoB5P2VIbMON_afWPk`,
  pendants:  `${CDN}/AB6AXuChZJ3LdM-MaTrTMAejwjF7ETttvmFFpeLv6_zvV2eHHIOwOpa3YvzUwTwoev2dArF8qS2CzJUnNONO8BHRWUQ8F2T751ALtL_kRx0GUysavfVjtu5m4FFncvIQrfEK4zke4WCTi7mFYs_s94ui97UwE0r4Z8SD6_wqUiGWDGnRw2aPrJ-Y11nopV64sM6BUlV_dyGLVx5NOmRQuGnd8VcAQ6IdH3KjfhFo4QonzgucBz8j2IIpS45NdziQwYNL5jmHpK6IX7LOxIE`,
  bridal:    `${CDN}/AB6AXuBNIpCVTWHU0X18ISV-J8v0G6syWZiSuRj63G_oEYwXv2MT_9TGbU5fRAsNzJYQySBJBYvBKJQURWXqZSJMBGPtzcKn3le8qWu_HzKgxAK4Xp_vCmyDoNbhlD-eeMNbbHn22fgDfpmJ3gGMTl5mxUEiC9HNEwPyKnCDfpzQ-IeWDJkrLvXqTRCwyul4qO9Qii_UanpRBBZn0MlQ52_uxvQrtKDOwta9YkDt1-TZXe-MEskk0ja81FNkbDFlMNgpoC3cVqdzov_tYiQ`,
  everyday:  `${CDN}/AB6AXuC_kPymtzGk88egUNw4lzcyiQfA59t526Xxof-5Ppu3WGkS2bFj93Y3rWFC7qGJznkY-ncZZTCFjfzOnqR8XLb5cYo3nsMWaxRlKxiaSCNHk6I6eSRyLdXlAPLm5aQI_ucN6DsMe6D5zS0hW53Ozuw7Mpo8fCJwPv3ntS8K7A-Xe8Ypcb104oCSULpJKt2BLx5YqiEIF6DIuKJ1quLNmOSv9byv2qLbY2d3gbVd5n7OLKRu9J9CWxDX_da63kw1D2qaAePIw8iatAo`,
  statement: `${CDN}/AB6AXuBGsy3JubZp0e9i2pryq4qw-8EImD9WhbB_SAfYO0ObWUvzSLnM11gOwV_WPzGLEpu0c6mt2c-78PLmLzDgBb9sa7nFGrJIeMpTRhlf_J1MoQ887OqjHg9tsDdiT-w4YkQET6u-jIHzotKPb4Rr-DKrCJKw-26vdCpSg-Lo8GjR53bH_tCL-EXX7cIgpj2BOc6Fcy006crMV_1foviW_CpthvEpkPEhTUg1Xp0mbEGaHujn8_EIf1GKPgLxOjdTXG9khzmsolTenEU`,
};

export const MOCK_PRODUCTS: ProductCard[] = [
  {
    id: "prod_001",
    slug: "solitaire-diamond-ring-18k-gold",
    title: "Solitaire Diamond Ring — 18K Gold",
    sku: "UNK-RNG-001",
    basePrice: 85000,
    compareAtPrice: 95000,
    primaryImage: IMG.rings,
    images: [{ url: IMG.rings, altText: "Solitaire Diamond Ring" }],
    metalType: "Gold",
    purity: "18K",
    stoneType: "Diamond",
    category: { name: "Rings", slug: "rings" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: true,
    rating: 4.9,
    reviewCount: 124,
    tags: ["diamond", "solitaire", "wedding", "18k"],
  },
  {
    id: "prod_002",
    slug: "emerald-cut-diamond-engagement-ring",
    title: "Emerald Cut Diamond Engagement Ring",
    sku: "UNK-RNG-002",
    basePrice: 125000,
    primaryImage: IMG.rings,
    images: [{ url: IMG.rings, altText: "Emerald Cut Diamond Ring" }],
    metalType: "Gold",
    purity: "22K",
    stoneType: "Diamond",
    category: { name: "Rings", slug: "rings" },
    collection: { name: "Bridal", slug: "bridal" },
    isFeatured: true,
    isNewArrival: true,
    isBestSeller: false,
    rating: 4.8,
    reviewCount: 87,
    tags: ["diamond", "engagement", "bridal", "22k"],
  },
  {
    id: "prod_003",
    slug: "gold-band-ring-everyday",
    title: "Slim Gold Band Ring",
    sku: "UNK-RNG-003",
    basePrice: 18500,
    compareAtPrice: 22000,
    primaryImage: IMG.everyday,
    images: [{ url: IMG.everyday, altText: "Slim Gold Band Ring" }],
    metalType: "Gold",
    purity: "14K",
    category: { name: "Rings", slug: "rings" },
    collection: { name: "Everyday Elegance", slug: "everyday" },
    isFeatured: false,
    isNewArrival: true,
    isBestSeller: false,
    rating: 4.6,
    reviewCount: 43,
    tags: ["band", "everyday", "14k", "minimalist"],
  },
  {
    id: "prod_004",
    slug: "diamond-chandelier-earrings",
    title: "Diamond Chandelier Earrings",
    sku: "UNK-EAR-001",
    basePrice: 67000,
    compareAtPrice: 75000,
    primaryImage: IMG.earrings,
    images: [{ url: IMG.earrings, altText: "Diamond Chandelier Earrings" }],
    metalType: "Gold",
    purity: "18K",
    stoneType: "Diamond",
    category: { name: "Earrings", slug: "earrings" },
    collection: { name: "Statement Pieces", slug: "statement" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: true,
    rating: 4.9,
    reviewCount: 201,
    tags: ["diamond", "chandelier", "statement", "bridal"],
  },
  {
    id: "prod_005",
    slug: "gold-hoop-earrings-cz",
    title: "Gold Hoop Earrings with CZ",
    sku: "UNK-EAR-002",
    basePrice: 12500,
    primaryImage: IMG.earrings,
    images: [{ url: IMG.earrings, altText: "Gold Hoop Earrings" }],
    metalType: "Gold",
    purity: "22K",
    stoneType: "CZ",
    category: { name: "Earrings", slug: "earrings" },
    collection: { name: "Everyday Elegance", slug: "everyday" },
    isFeatured: false,
    isNewArrival: true,
    isBestSeller: true,
    rating: 4.7,
    reviewCount: 156,
    tags: ["hoop", "everyday", "cz", "gold"],
  },
  {
    id: "prod_006",
    slug: "statement-drop-earrings-ruby",
    title: "Statement Ruby Drop Earrings",
    sku: "UNK-EAR-003",
    basePrice: 42000,
    primaryImage: IMG.statement,
    images: [{ url: IMG.statement, altText: "Ruby Drop Earrings" }],
    metalType: "Gold",
    purity: "18K",
    stoneType: "Ruby",
    category: { name: "Earrings", slug: "earrings" },
    collection: { name: "Statement Pieces", slug: "statement" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: false,
    rating: 4.5,
    reviewCount: 38,
    tags: ["ruby", "statement", "drop", "18k"],
  },
  {
    id: "prod_007",
    slug: "diamond-pendant-necklace-18k",
    title: "Diamond Pendant Necklace — 18K",
    sku: "UNK-NCK-001",
    basePrice: 55000,
    compareAtPrice: 62000,
    primaryImage: IMG.necklaces,
    images: [{ url: IMG.necklaces, altText: "Diamond Pendant Necklace" }],
    metalType: "Gold",
    purity: "18K",
    stoneType: "Diamond",
    category: { name: "Necklaces", slug: "necklaces" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: true,
    rating: 4.8,
    reviewCount: 92,
    tags: ["diamond", "pendant", "necklace", "18k"],
  },
  {
    id: "prod_008",
    slug: "bridal-choker-necklace-kundan",
    title: "Bridal Kundan Choker Necklace",
    sku: "UNK-NCK-002",
    basePrice: 95000,
    primaryImage: IMG.bridal,
    images: [{ url: IMG.bridal, altText: "Bridal Kundan Choker" }],
    metalType: "Gold",
    purity: "22K",
    category: { name: "Necklaces", slug: "necklaces" },
    collection: { name: "Bridal", slug: "bridal" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: true,
    rating: 5.0,
    reviewCount: 47,
    tags: ["bridal", "kundan", "choker", "22k"],
  },
  {
    id: "prod_009",
    slug: "gold-link-bracelet-everyday",
    title: "Gold Link Bracelet",
    sku: "UNK-BRC-001",
    basePrice: 28000,
    primaryImage: IMG.bracelets,
    images: [{ url: IMG.bracelets, altText: "Gold Link Bracelet" }],
    metalType: "Gold",
    purity: "18K",
    category: { name: "Bracelets", slug: "bracelets" },
    collection: { name: "Everyday Elegance", slug: "everyday" },
    isFeatured: false,
    isNewArrival: true,
    isBestSeller: false,
    rating: 4.6,
    reviewCount: 61,
    tags: ["bracelet", "link", "everyday", "18k"],
  },
  {
    id: "prod_010",
    slug: "diamond-tennis-bracelet",
    title: "Diamond Tennis Bracelet",
    sku: "UNK-BRC-002",
    basePrice: 145000,
    primaryImage: IMG.bracelets,
    images: [{ url: IMG.bracelets, altText: "Diamond Tennis Bracelet" }],
    metalType: "Gold",
    purity: "18K",
    stoneType: "Diamond",
    category: { name: "Bracelets", slug: "bracelets" },
    collection: { name: "Statement Pieces", slug: "statement" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: true,
    rating: 4.9,
    reviewCount: 33,
    tags: ["diamond", "tennis", "statement", "luxury"],
  },
  {
    id: "prod_011",
    slug: "gold-om-pendant",
    title: "Gold Om Pendant",
    sku: "UNK-PND-001",
    basePrice: 9800,
    primaryImage: IMG.pendants,
    images: [{ url: IMG.pendants, altText: "Gold Om Pendant" }],
    metalType: "Gold",
    purity: "22K",
    category: { name: "Pendants", slug: "pendants" },
    isFeatured: false,
    isNewArrival: false,
    isBestSeller: true,
    rating: 4.7,
    reviewCount: 188,
    tags: ["pendant", "om", "religious", "22k"],
  },
  {
    id: "prod_012",
    slug: "bridal-jewellery-set-complete",
    title: "Bridal Jewellery Set — Complete",
    sku: "UNK-SET-001",
    basePrice: 285000,
    compareAtPrice: 320000,
    primaryImage: IMG.bridal,
    images: [{ url: IMG.bridal, altText: "Bridal Jewellery Set" }],
    metalType: "Gold",
    purity: "22K",
    stoneType: "Diamond",
    category: { name: "Gift Sets", slug: "gifts" },
    collection: { name: "Bridal", slug: "bridal" },
    isFeatured: true,
    isNewArrival: false,
    isBestSeller: true,
    rating: 5.0,
    reviewCount: 29,
    tags: ["bridal", "set", "complete", "gift", "diamond"],
  },
];

export const MOCK_PRODUCT_DETAILS: Record<string, ProductDetail> = {
  "solitaire-diamond-ring-18k-gold": {
    ...MOCK_PRODUCTS[0],
    description:
      "A timeless solitaire diamond ring set in 18K gold. The round brilliant-cut diamond is held in a classic four-prong setting that maximizes light reflection, creating an extraordinary sparkle. Each stone is hand-selected by our master gemologists for exceptional clarity and cut.",
    shortDescription:
      "Classic round brilliant solitaire in a four-prong 18K gold setting.",
    grossWeight: 4.2,
    netWeight: 3.8,
    stoneWeight: 0.5,
    dimensions: "Size 7 US / 17.3mm diameter",
    certificateUrl: "/certificates/unk-rng-001.pdf",
    countryOfOrigin: "India",
    warranty: "Lifetime craftsmanship warranty",
    returnEligible: true,
    isWholesaleEnabled: false,
    gender: "Women",
    occasion: ["Wedding", "Engagement", "Anniversary"],
    color: "Yellow Gold",
    videos: [],
    variants: [
      { id: "v1", name: "Size 6", sku: "UNK-RNG-001-S6", stock: 3, isActive: true },
      { id: "v2", name: "Size 7", sku: "UNK-RNG-001-S7", stock: 5, isActive: true },
      { id: "v3", name: "Size 8", sku: "UNK-RNG-001-S8", stock: 2, isActive: true },
      { id: "v4", name: "Size 9", sku: "UNK-RNG-001-S9", stock: 0, isActive: true },
    ],
    reviews: [
      {
        id: "r1",
        rating: 5,
        title: "Absolutely breathtaking",
        content:
          "The craftsmanship is unlike anything I've seen. The diamond catches the light beautifully. My fiancée was in tears when she saw it.",
        userName: "Arjun M.",
        isVerified: true,
        createdAt: "2024-03-15",
      },
      {
        id: "r2",
        rating: 5,
        title: "Perfect in every way",
        content:
          "Unika delivered exactly what they promised. The packaging was exquisite and the ring fits perfectly. Highly recommend.",
        userName: "Priya S.",
        isVerified: true,
        createdAt: "2024-02-28",
      },
      {
        id: "r3",
        rating: 4,
        title: "Beautiful quality",
        content:
          "Gorgeous ring. Delivery was slightly delayed but the customer service team kept me informed throughout.",
        userName: "Neha R.",
        isVerified: false,
        createdAt: "2024-01-10",
      },
    ],
    inventory: { quantity: 10, lowStockThreshold: 3 },
  },
};

// Filter options for the shop page
export const FILTER_OPTIONS = {
  categories: ["Rings", "Earrings", "Necklaces", "Bracelets", "Pendants", "Gift Sets"],
  metals: ["Gold", "Silver", "Platinum", "Rose Gold"],
  purities: ["14K", "18K", "22K", "925 Silver"],
  stones: ["Diamond", "Ruby", "Emerald", "Sapphire", "CZ", "Moissanite", "Pearl"],
  collections: ["Bridal", "Everyday Elegance", "Statement Pieces", "Gift Sets"],
  occasions: ["Wedding", "Anniversary", "Birthday", "Diwali", "Everyday"],
  sortOptions: [
    { value: "recommended", label: "Recommended" },
    { value: "newest", label: "Newest First" },
    { value: "price_asc", label: "Price: Low to High" },
    { value: "price_desc", label: "Price: High to Low" },
    { value: "best_selling", label: "Best Selling" },
    { value: "highest_rated", label: "Highest Rated" },
  ],
};

export function filterProducts(
  products: ProductCard[],
  params: {
    category?: string;
    metal?: string;
    sort?: string;
    search?: string;
    min?: string;
    max?: string;
    collection?: string;
    isFeatured?: string;
    isNew?: string;
    isBestSeller?: string;
  }
): ProductCard[] {
  let result = [...products];

  if (params.search) {
    const q = params.search.toLowerCase();
    result = result.filter(
      (p) =>
        p.title.toLowerCase().includes(q) ||
        p.sku.toLowerCase().includes(q) ||
        p.tags.some((t) => t.includes(q))
    );
  }
  if (params.category) {
    result = result.filter(
      (p) => p.category?.slug === params.category || p.category?.name.toLowerCase() === params.category?.toLowerCase()
    );
  }
  if (params.collection) {
    result = result.filter((p) => p.collection?.slug === params.collection);
  }
  if (params.metal) {
    result = result.filter(
      (p) => p.metalType?.toLowerCase() === params.metal?.toLowerCase()
    );
  }
  if (params.min) {
    result = result.filter((p) => p.basePrice >= Number(params.min));
  }
  if (params.max) {
    result = result.filter((p) => p.basePrice <= Number(params.max));
  }
  if (params.isFeatured === "true") {
    result = result.filter((p) => p.isFeatured);
  }
  if (params.isNew === "true") {
    result = result.filter((p) => p.isNewArrival);
  }
  if (params.isBestSeller === "true") {
    result = result.filter((p) => p.isBestSeller);
  }

  switch (params.sort) {
    case "price_asc":
      result.sort((a, b) => a.basePrice - b.basePrice);
      break;
    case "price_desc":
      result.sort((a, b) => b.basePrice - a.basePrice);
      break;
    case "newest":
      result.sort((a, b) => (b.isNewArrival ? 1 : 0) - (a.isNewArrival ? 1 : 0));
      break;
    case "best_selling":
      result.sort((a, b) => (b.isBestSeller ? 1 : 0) - (a.isBestSeller ? 1 : 0));
      break;
    case "highest_rated":
      result.sort((a, b) => (b.rating ?? 0) - (a.rating ?? 0));
      break;
  }

  return result;
}
