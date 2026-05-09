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
    <div className="mt-16 border-t border-[#eaeaea]" id="reviews">
      {/* Tab headers */}
      <div className="flex overflow-x-auto border-b border-[#eaeaea] no-scrollbar">
        {TABS.map((tab) => (
          <button
            key={tab}
            onClick={() => setActive(tab)}
            className={`px-6 py-4 font-['Inter'] text-[12px] font-semibold uppercase tracking-[0.12em] whitespace-nowrap transition-colors ${
              active === tab
                ? "text-[#c8960c] border-b-2 border-[#c8960c] -mb-px"
                : "text-[#6b6b6b] hover:text-[#1a1a1a]"
            }`}
          >
            {tab}
            {tab === "Reviews" && reviews.length > 0 && (
              <span className="ml-1.5 font-normal text-[10px] text-[#9b9b9b]">({reviews.length})</span>
            )}
          </button>
        ))}
      </div>

      {/* Content */}
      <div className="py-10 max-w-3xl">
        {active === "Description" && (
          <div className="space-y-5">
            <p className="font-['Inter'] text-[15px] leading-[1.8] text-[#5a5a5a]">
              {description ?? "Each Unika piece is crafted by master artisans using traditional techniques passed through generations. Every detail — from the setting to the finish — is refined for perfection."}
            </p>
            {occasions.length > 0 && (
              <div>
                <p className="font-['Inter'] text-[11px] font-bold uppercase tracking-[0.14em] text-[#1a1a1a] mb-3">Perfect for</p>
                <div className="flex flex-wrap gap-2">
                  {occasions.map((o) => (
                    <span key={o} className="px-3 py-1.5 border border-[#e0e0e0] rounded-full font-['Inter'] text-[12px] font-medium text-[#5a5a5a]">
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
              <p className="font-['Inter'] text-[14px] text-[#9b9b9b]">Specifications not available for this product.</p>
            ) : (
              <table className="w-full">
                <tbody>
                  {specRows.map(({ label, value }) => (
                    <tr key={label} className="border-b border-[#f0f0f0]">
                      <td className="py-3 pr-8 font-['Inter'] text-[11px] font-bold uppercase tracking-[0.12em] text-[#9b9b9b] w-40">
                        {label}
                      </td>
                      <td className="py-3 font-['Inter'] text-[14px] text-[#1a1a1a]">{value}</td>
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
              <p className="font-['Inter'] text-[14px] text-[#9b9b9b]">No reviews yet. Be the first to share your experience.</p>
            ) : (
              reviews.map((review) => (
                <div key={review.id} className="border-b border-[#f0f0f0] pb-8 last:border-0">
                  <div className="flex items-center gap-3 mb-2">
                    <div className="flex">
                      {[1, 2, 3, 4, 5].map((s) => (
                        <span key={s} className="material-symbols-outlined" style={{
                          fontSize: 14,
                          fontVariationSettings: s <= review.rating ? "'FILL' 1" : "'FILL' 0",
                          color: "#f5a623",
                        }}>star</span>
                      ))}
                    </div>
                    {review.isVerified && (
                      <span className="font-['Inter'] text-[10px] font-bold uppercase tracking-[0.12em] text-[#2e7d32] flex items-center gap-1">
                        <span className="material-symbols-outlined" style={{ fontSize: 14, fontVariationSettings: "'FILL' 1" }}>verified</span>
                        Verified Purchase
                      </span>
                    )}
                  </div>
                  {review.title && (
                    <h4 className="font-['Cormorant_Garamond'] text-[18px] font-semibold text-[#1a1a1a] mb-1">{review.title}</h4>
                  )}
                  {review.content && (
                    <p className="font-['Inter'] text-[14px] leading-[1.7] text-[#5a5a5a] mb-2">{review.content}</p>
                  )}
                  <p className="font-['Inter'] text-[11px] text-[#9b9b9b] uppercase tracking-wider">
                    {review.userName} · {review.createdAt}
                  </p>
                </div>
              ))
            )}
          </div>
        )}

        {active === "Shipping" && (
          <div className="space-y-6">
            {[
              {
                title: "Delivery",
                content: "Standard delivery: 5–7 business days within India. Express delivery (2–3 days) available at checkout. International shipping: 7–14 business days.",
              },
              {
                title: "Free Shipping",
                content: "Complimentary shipping on all orders above ₹5,000 within India.",
              },
              {
                title: "Returns",
                content: "We accept returns within 30 days of delivery for eligible items. Jewellery must be unworn and in original packaging. Custom pieces are non-returnable.",
              },
              {
                title: "Packaging",
                content: "All jewellery arrives in a premium Unika Jewels gift box with an authenticity certificate and care guide.",
              },
            ].map(({ title, content }) => (
              <div key={title} className="flex gap-4">
                <div className="w-1.5 flex-shrink-0 mt-1">
                  <div className="w-1.5 h-1.5 rounded-full bg-[#c8960c] mt-1" />
                </div>
                <div>
                  <h4 className="font-['Inter'] text-[12px] font-bold uppercase tracking-[0.12em] text-[#1a1a1a] mb-1">{title}</h4>
                  <p className="font-['Inter'] text-[14px] leading-[1.7] text-[#5a5a5a]">{content}</p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
