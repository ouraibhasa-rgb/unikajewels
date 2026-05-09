"use client";

import { useState } from "react";
import type { ReviewData } from "@/types";

interface Props {
  description?: string;
  specRows: { label: string; value: string | undefined }[];
  reviews: ReviewData[];
  occasions: string[];
}

const TABS = ["Description", "Specifications", "Reviews", "Shipping"] as const;
type Tab = (typeof TABS)[number];

export default function TabsSection({ description, specRows, reviews, occasions }: Props) {
  const [active, setActive] = useState<Tab>("Description");

  return (
    <div className="mt-20 border-t border-[#e5e2e0]" id="reviews">
      {/* Tab headers */}
      <div className="flex overflow-x-auto border-b border-[#e5e2e0]">
        {TABS.map((tab) => (
          <button
            key={tab}
            onClick={() => setActive(tab)}
            className={`px-6 py-4 font-['Inter'] text-[12px] font-semibold uppercase tracking-widest whitespace-nowrap transition-colors ${
              active === tab
                ? "text-[#735c00] border-b-2 border-[#735c00] -mb-px"
                : "text-[#474740] hover:text-[#1c1b1a]"
            }`}
          >
            {tab}
            {tab === "Reviews" && reviews.length > 0 && (
              <span className="ml-1.5 font-normal text-[10px] text-[#77786f]">({reviews.length})</span>
            )}
          </button>
        ))}
      </div>

      {/* Tab content */}
      <div className="py-10 max-w-3xl">
        {active === "Description" && (
          <div className="space-y-4">
            {description ? (
              <p className="font-['Inter'] text-[16px] leading-[1.8] text-[#474740]">{description}</p>
            ) : (
              <p className="font-['Inter'] text-[16px] leading-[1.8] text-[#474740]">
                Each Unika piece is crafted by master artisans using traditional techniques passed through generations. Every detail — from the setting to the finish — is refined for perfection.
              </p>
            )}
            {occasions.length > 0 && (
              <div>
                <p className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-2">Perfect for</p>
                <div className="flex flex-wrap gap-2">
                  {occasions.map((o) => (
                    <span key={o} className="px-3 py-1 border border-[#c8c7bd] font-['Inter'] text-[12px] text-[#474740]">
                      {o}
                    </span>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}

        {active === "Specifications" && (
          <div>
            {specRows.length === 0 ? (
              <p className="font-['Inter'] text-[15px] text-[#77786f]">Specifications not available for this product.</p>
            ) : (
              <table className="w-full">
                <tbody>
                  {specRows.map(({ label, value }) => (
                    <tr key={label} className="border-b border-[#e5e2e0]">
                      <td className="py-3 pr-6 font-['Inter'] text-[12px] font-semibold uppercase tracking-wide text-[#77786f] w-40">
                        {label}
                      </td>
                      <td className="py-3 font-['Inter'] text-[15px] text-[#1c1b1a]">{value}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        )}

        {active === "Reviews" && (
          <div className="space-y-8">
            {reviews.length === 0 ? (
              <p className="font-['Inter'] text-[15px] text-[#77786f]">No reviews yet. Be the first to share your experience.</p>
            ) : (
              reviews.map((review) => (
                <div key={review.id} className="border-b border-[#e5e2e0] pb-8 last:border-0">
                  <div className="flex items-center gap-3 mb-2">
                    <div className="flex">
                      {[1, 2, 3, 4, 5].map((s) => (
                        <span
                          key={s}
                          className="material-symbols-outlined"
                          style={{
                            fontVariationSettings: s <= review.rating ? "'FILL' 1" : "'FILL' 0",
                            color: "#735c00",
                            fontSize: "14px",
                          }}
                        >
                          star
                        </span>
                      ))}
                    </div>
                    {review.isVerified && (
                      <span className="font-['Inter'] text-[10px] text-[#046307] uppercase tracking-widest font-semibold flex items-center gap-1">
                        <span className="material-symbols-outlined text-sm">verified</span>
                        Verified Purchase
                      </span>
                    )}
                  </div>
                  {review.title && (
                    <h4 className="font-['Playfair_Display'] text-[18px] text-[#1c1b1a] mb-1">{review.title}</h4>
                  )}
                  {review.content && (
                    <p className="font-['Inter'] text-[15px] leading-[1.7] text-[#474740] mb-2">{review.content}</p>
                  )}
                  <p className="font-['Inter'] text-[11px] text-[#77786f] uppercase tracking-wider">
                    {review.userName} · {review.createdAt}
                  </p>
                </div>
              ))
            )}
          </div>
        )}

        {active === "Shipping" && (
          <div className="space-y-6 font-['Inter'] text-[15px] text-[#474740] leading-[1.7]">
            <div>
              <h4 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-2">Delivery</h4>
              <p>Standard delivery: 5–7 business days within India. Express delivery (2–3 days) available at checkout.</p>
              <p className="mt-1">International shipping: 7–14 business days depending on destination country.</p>
            </div>
            <div>
              <h4 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-2">Free Shipping</h4>
              <p>Complimentary shipping on all orders above ₹5,000 within India.</p>
            </div>
            <div>
              <h4 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-2">Returns</h4>
              <p>We accept returns within 30 days of delivery for eligible items. Jewellery must be unworn and in original packaging. Custom pieces are non-returnable.</p>
            </div>
            <div>
              <h4 className="font-['Inter'] text-[12px] font-semibold uppercase tracking-widest text-[#1c1b1a] mb-2">Packaging</h4>
              <p>All jewellery arrives in a premium Unika Jewels gift box with an authenticity certificate and care guide.</p>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
