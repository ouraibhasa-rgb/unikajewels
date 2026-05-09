"use client";

import { useState } from "react";

interface Image {
  url: string;
  altText?: string;
}

export default function ProductGallery({ images, title }: { images: Image[]; title: string }) {
  const [active, setActive] = useState(0);

  if (!images.length) {
    return (
      <div className="aspect-square bg-[#f5f4f1] flex items-center justify-center rounded-sm">
        <span className="material-symbols-outlined text-[#d0d0d0]" style={{ fontSize: 72 }}>diamond</span>
      </div>
    );
  }

  return (
    <div className="flex flex-col-reverse md:flex-row gap-4">
      {/* Thumbnails */}
      {images.length > 1 && (
        <div className="flex md:flex-col gap-2 overflow-x-auto md:overflow-y-auto md:max-h-[580px] no-scrollbar">
          {images.map((img, i) => (
            <button
              key={i}
              onClick={() => setActive(i)}
              className={`flex-shrink-0 w-16 h-16 md:w-[72px] md:h-[72px] overflow-hidden border-2 rounded-sm transition-all duration-200 ${
                active === i
                  ? "border-[#1a1a1a]"
                  : "border-[#eaeaea] hover:border-[#9b9b9b]"
              }`}
            >
              <img
                src={img.url}
                alt={img.altText ?? `${title} ${i + 1}`}
                className="w-full h-full object-cover"
              />
            </button>
          ))}
        </div>
      )}

      {/* Main image */}
      <div className="flex-1 relative overflow-hidden bg-[#f5f4f1] aspect-square md:aspect-auto md:min-h-[500px] rounded-sm">
        <img
          src={images[active].url}
          alt={images[active].altText ?? title}
          className="w-full h-full object-cover"
        />

        {images.length > 1 && (
          <>
            <button
              onClick={() => setActive((a) => (a - 1 + images.length) % images.length)}
              className="absolute left-3 top-1/2 -translate-y-1/2 w-9 h-9 bg-white/90 shadow-sm rounded-full flex items-center justify-center hover:bg-white transition-colors"
            >
              <span className="material-symbols-outlined text-[#1a1a1a]" style={{ fontSize: 20 }}>chevron_left</span>
            </button>
            <button
              onClick={() => setActive((a) => (a + 1) % images.length)}
              className="absolute right-3 top-1/2 -translate-y-1/2 w-9 h-9 bg-white/90 shadow-sm rounded-full flex items-center justify-center hover:bg-white transition-colors"
            >
              <span className="material-symbols-outlined text-[#1a1a1a]" style={{ fontSize: 20 }}>chevron_right</span>
            </button>
          </>
        )}

        {/* Image counter */}
        {images.length > 1 && (
          <div className="absolute bottom-3 right-3 bg-black/50 text-white font-['Inter'] text-[11px] px-2 py-0.5 rounded-full">
            {active + 1} / {images.length}
          </div>
        )}
      </div>
    </div>
  );
}
