/**
 * Shiprocket API Integration
 * Server-side only — handles authentication, serviceability, shipments, and tracking
 */

const SHIPROCKET_API_URL =
  process.env.SHIPROCKET_API_URL || "https://apiv2.shiprocket.in/v1/external";

let cachedToken: { token: string; expiresAt: number } | null = null;

/**
 * Authenticate with Shiprocket and cache the token
 */
async function getAuthToken(): Promise<string> {
  if (cachedToken && cachedToken.expiresAt > Date.now()) {
    return cachedToken.token;
  }

  const response = await fetch(`${SHIPROCKET_API_URL}/auth/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      email: process.env.SHIPROCKET_EMAIL,
      password: process.env.SHIPROCKET_PASSWORD,
    }),
  });

  if (!response.ok) {
    throw new Error(`Shiprocket auth failed: ${response.statusText}`);
  }

  const data = await response.json();
  // Cache token for 9 days (Shiprocket tokens last 10 days)
  cachedToken = {
    token: data.token,
    expiresAt: Date.now() + 9 * 24 * 60 * 60 * 1000,
  };

  return data.token;
}

/**
 * Make an authenticated request to Shiprocket API
 */
async function shiprocketFetch(
  endpoint: string,
  options: RequestInit = {}
): Promise<Response> {
  const token = await getAuthToken();

  return fetch(`${SHIPROCKET_API_URL}${endpoint}`, {
    ...options,
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`,
      ...options.headers,
    },
  });
}

/**
 * Check pincode serviceability
 */
export async function checkServiceability(params: {
  pickupPostcode: string;
  deliveryPostcode: string;
  weight: number; // in kg
  cod: boolean;
}) {
  const queryParams = new URLSearchParams({
    pickup_postcode: params.pickupPostcode,
    delivery_postcode: params.deliveryPostcode,
    weight: params.weight.toString(),
    cod: params.cod ? "1" : "0",
  });

  const response = await shiprocketFetch(
    `/courier/serviceability/?${queryParams}`
  );
  return response.json();
}

/**
 * Create a Shiprocket order
 */
export async function createShiprocketOrder(params: {
  orderNumber: string;
  orderDate: string;
  pickupLocation: string;
  billingName: string;
  billingAddress: string;
  billingCity: string;
  billingState: string;
  billingPostcode: string;
  billingCountry: string;
  billingPhone: string;
  billingEmail: string;
  shippingIsBilling: boolean;
  shippingName?: string;
  shippingAddress?: string;
  shippingCity?: string;
  shippingState?: string;
  shippingPostcode?: string;
  shippingCountry?: string;
  shippingPhone?: string;
  items: Array<{
    name: string;
    sku: string;
    units: number;
    sellingPrice: number;
  }>;
  paymentMethod: "Prepaid" | "COD";
  subTotal: number;
  weight: number; // in kg
  length: number; // in cm
  breadth: number;
  height: number;
}) {
  const response = await shiprocketFetch("/orders/create/adhoc", {
    method: "POST",
    body: JSON.stringify({
      order_id: params.orderNumber,
      order_date: params.orderDate,
      pickup_location: params.pickupLocation,
      billing_customer_name: params.billingName,
      billing_address: params.billingAddress,
      billing_city: params.billingCity,
      billing_state: params.billingState,
      billing_pincode: params.billingPostcode,
      billing_country: params.billingCountry,
      billing_phone: params.billingPhone,
      billing_email: params.billingEmail,
      shipping_is_billing: params.shippingIsBilling,
      shipping_customer_name: params.shippingName,
      shipping_address: params.shippingAddress,
      shipping_city: params.shippingCity,
      shipping_state: params.shippingState,
      shipping_pincode: params.shippingPostcode,
      shipping_country: params.shippingCountry,
      shipping_phone: params.shippingPhone,
      order_items: params.items.map((item) => ({
        name: item.name,
        sku: item.sku,
        units: item.units,
        selling_price: item.sellingPrice.toString(),
      })),
      payment_method: params.paymentMethod,
      sub_total: params.subTotal,
      weight: params.weight,
      length: params.length,
      breadth: params.breadth,
      height: params.height,
    }),
  });

  return response.json();
}

/**
 * Generate AWB (Air Waybill) for a shipment
 */
export async function generateAWB(shipmentId: string, courierId: number) {
  const response = await shiprocketFetch("/courier/assign/awb", {
    method: "POST",
    body: JSON.stringify({
      shipment_id: shipmentId,
      courier_id: courierId,
    }),
  });

  return response.json();
}

/**
 * Schedule pickup for a shipment
 */
export async function schedulePickup(shipmentId: string) {
  const response = await shiprocketFetch(
    "/courier/generate/pickup",
    {
      method: "POST",
      body: JSON.stringify({
        shipment_id: [shipmentId],
      }),
    }
  );

  return response.json();
}

/**
 * Track a shipment by AWB number
 */
export async function trackShipment(awbNumber: string) {
  const response = await shiprocketFetch(
    `/courier/track/awb/${awbNumber}`
  );
  return response.json();
}

/**
 * Track by Shiprocket order ID
 */
export async function trackByOrderId(orderId: string) {
  const response = await shiprocketFetch(
    `/courier/track?order_id=${orderId}`
  );
  return response.json();
}

/**
 * Cancel a shipment
 */
export async function cancelShipment(awbs: string[]) {
  const response = await shiprocketFetch("/orders/cancel", {
    method: "POST",
    body: JSON.stringify({ awbs }),
  });

  return response.json();
}

/**
 * Create a return order
 */
export async function createReturnOrder(params: {
  orderId: string;
  orderDate: string;
  pickupName: string;
  pickupAddress: string;
  pickupCity: string;
  pickupState: string;
  pickupPostcode: string;
  pickupCountry: string;
  pickupPhone: string;
  items: Array<{
    name: string;
    sku: string;
    units: number;
    sellingPrice: number;
  }>;
  subTotal: number;
  weight: number;
  length: number;
  breadth: number;
  height: number;
}) {
  const response = await shiprocketFetch("/orders/create/return", {
    method: "POST",
    body: JSON.stringify({
      order_id: params.orderId,
      order_date: params.orderDate,
      channel_id: "",
      pickup_customer_name: params.pickupName,
      pickup_address: params.pickupAddress,
      pickup_city: params.pickupCity,
      pickup_state: params.pickupState,
      pickup_pincode: params.pickupPostcode,
      pickup_country: params.pickupCountry,
      pickup_phone: params.pickupPhone,
      order_items: params.items.map((item) => ({
        name: item.name,
        sku: item.sku,
        units: item.units,
        selling_price: item.sellingPrice.toString(),
      })),
      sub_total: params.subTotal,
      weight: params.weight,
      length: params.length,
      breadth: params.breadth,
      height: params.height,
    }),
  });

  return response.json();
}
