/**
 * Shared TypeScript types for UnikaJewels
 */

// Product types for frontend
export interface ProductCard {
  id: string;
  slug: string;
  title: string;
  sku: string;
  basePrice: number;
  compareAtPrice?: number;
  primaryImage?: string;
  images: { url: string; altText?: string }[];
  metalType?: string;
  purity?: string;
  stoneType?: string;
  category?: { name: string; slug: string };
  collection?: { name: string; slug: string };
  isFeatured: boolean;
  isNewArrival: boolean;
  isBestSeller: boolean;
  rating?: number;
  reviewCount?: number;
  tags: string[];
}

export interface ProductDetail extends ProductCard {
  description?: string;
  shortDescription?: string;
  grossWeight?: number;
  netWeight?: number;
  stoneWeight?: number;
  dimensions?: string;
  certificateUrl?: string;
  countryOfOrigin?: string;
  warranty?: string;
  returnEligible: boolean;
  isWholesaleEnabled: boolean;
  wholesalePrice?: number;
  wholesaleMinQty?: number;
  gender?: string;
  occasion: string[];
  size?: string;
  color?: string;
  videos: { url: string; type: string; thumbnail?: string }[];
  variants: ProductVariant[];
  reviews: ReviewData[];
  inventory?: { quantity: number; lowStockThreshold: number };
}

export interface ProductVariant {
  id: string;
  name: string;
  sku: string;
  price?: number;
  stock: number;
  attributes?: Record<string, string>;
  isActive: boolean;
}

export interface ReviewData {
  id: string;
  rating: number;
  title?: string;
  content?: string;
  userName: string;
  userImage?: string;
  isVerified: boolean;
  createdAt: string;
}

// Cart types
export interface CartItemData {
  id: string;
  productId: string;
  variantId?: string;
  quantity: number;
  product: ProductCard;
  variant?: ProductVariant;
}

// Order types
export interface OrderSummary {
  id: string;
  orderNumber: string;
  total: number;
  currency: string;
  paymentStatus: string;
  orderStatus: string;
  shippingStatus: string;
  itemCount: number;
  createdAt: string;
}

// Filter types
export interface ProductFilters {
  category?: string;
  collection?: string;
  metalType?: string;
  purity?: string;
  stoneType?: string;
  gender?: string;
  occasion?: string;
  priceMin?: number;
  priceMax?: number;
  color?: string;
  size?: string;
  availability?: "in_stock" | "out_of_stock";
  discount?: boolean;
  isWholesale?: boolean;
  isNewArrival?: boolean;
  isBestSeller?: boolean;
  isFeatured?: boolean;
  search?: string;
  sort?: "recommended" | "newest" | "price_asc" | "price_desc" | "best_selling" | "highest_rated" | "discount";
  page?: number;
  limit?: number;
}

// API response types
export interface ApiResponse<T> {
  success: boolean;
  data?: T;
  error?: string;
  message?: string;
}

export interface PaginatedResponse<T> {
  items: T[];
  total: number;
  page: number;
  totalPages: number;
  hasMore: boolean;
}
