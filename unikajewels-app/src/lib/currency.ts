/**
 * Currency utilities — formatting, conversion, and display
 * Base currency is INR. All conversions go through INR.
 */

import currency from "currency.js";

// Currency configurations
export const CURRENCIES: Record<
  string,
  { code: string; symbol: string; locale: string; precision: number }
> = {
  INR: { code: "INR", symbol: "₹",   locale: "en-IN", precision: 0 },
  USD: { code: "USD", symbol: "$",   locale: "en-US", precision: 2 },
  GBP: { code: "GBP", symbol: "£",   locale: "en-GB", precision: 2 },
  EUR: { code: "EUR", symbol: "€",   locale: "de-DE", precision: 2 },
  AED: { code: "AED", symbol: "AED", locale: "en-AE", precision: 2 },
  SGD: { code: "SGD", symbol: "S$",  locale: "en-SG", precision: 2 },
  AUD: { code: "AUD", symbol: "A$",  locale: "en-AU", precision: 2 },
  CAD: { code: "CAD", symbol: "C$",  locale: "en-CA", precision: 2 },
};

/**
 * Format a price with the correct currency symbol and locale
 */
export function formatPrice(
  amount: number,
  currencyCode: string = "INR"
): string {
  const config = CURRENCIES[currencyCode] || CURRENCIES.INR;

  return new Intl.NumberFormat(config.locale, {
    style: "currency",
    currency: config.code,
    minimumFractionDigits: config.precision,
    maximumFractionDigits: config.precision,
  }).format(amount);
}

/**
 * Convert amount from INR to target currency
 */
export function convertFromINR(
  amountINR: number,
  exchangeRate: number
): number {
  return currency(amountINR).multiply(exchangeRate).value;
}

/**
 * Convert amount from source currency to INR
 */
export function convertToINR(amount: number, exchangeRate: number): number {
  return currency(amount).divide(exchangeRate).value;
}

/**
 * Get display price string with currency
 */
export function getDisplayPrice(
  basePriceINR: number,
  currencyCode: string,
  exchangeRate: number = 1
): string {
  if (currencyCode === "INR") {
    return formatPrice(basePriceINR, "INR");
  }

  const convertedAmount = convertFromINR(basePriceINR, exchangeRate);
  return formatPrice(convertedAmount, currencyCode);
}

/**
 * Calculate cart total with proper precision
 */
export function calculateTotal(
  items: Array<{ price: number; quantity: number }>
): number {
  return items.reduce((total, item) => {
    return currency(total).add(currency(item.price).multiply(item.quantity))
      .value;
  }, 0);
}

/**
 * Apply discount to an amount
 */
export function applyDiscount(
  amount: number,
  discountType: "flat" | "percentage",
  discountValue: number,
  maxDiscount?: number
): { discountedAmount: number; discountApplied: number } {
  let discount: number;

  if (discountType === "flat") {
    discount = Math.min(discountValue, amount);
  } else {
    discount = currency(amount).multiply(discountValue / 100).value;
    if (maxDiscount) {
      discount = Math.min(discount, maxDiscount);
    }
  }

  return {
    discountedAmount: currency(amount).subtract(discount).value,
    discountApplied: discount,
  };
}
