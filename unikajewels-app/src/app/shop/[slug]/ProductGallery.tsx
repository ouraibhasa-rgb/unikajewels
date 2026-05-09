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
      <div className="aspect-square bg-[#f7f3f1] flex items-center justify-center">
        <span className="material-symbols-outlined text-[#c8c7bd] text-8xl">diamond</span>
      </div>
    );
  }

  return (
    <div className="flex flex-col-reverse md:flex-row gap-4">
      {/* Thumbnails */}
      {images.length > 1 && (
        <div className="flex md:flex-col gap-2 overflow-x-auto md:overflow-y-auto md:max-h-[600px]">
          {images.map((img, i) => (
            <button
              key={i}
              onClick={() => setActive(i)}
              className={`flex-shrink-0 w-16 h-16 md:w-20 md:h-20 overflow-hidden border-2 transition-all duration-200 ${
                active === i ? "border-[#735c00]" : "border-[#e5e2e0] hover:border-[#c8c7bd]"
              }`}
            >
              <img src={img.url} alt={img.altText ?? `${title} ${i + 1}`} className="w-full h-full object-cover" />
            </button>
          ))}
        </div>
      )}

      {/* Main image */}
      <div className="flex-1 relative overflow-hidden bg-[#f7f3f1] aspect-square md:aspect-auto md:min-h-[500px]">
        <img
          src={images[active].url}
          alt={images[active].altText ?? title}
          className="w-full h-full object-cover"
        />
        {/* Nav arrows for single-thumbnail layout */}
        {images.length > 1 && (
          <>
            <button
              onClick={() => setActive((a) => (a - 1 + images.length) % images.length)}
              className="absolute left-3 top-1/2 -translate-y-1/2 w-10 h-10 bg-[#fcf9f6]/80 backdrop-blur-sm flex items-center justify-center hover:bg-[#fcf9f6] transition-colors"
            >
              <span className="material-symbols-outlined">chevron_left</span>
            </button>
            <button
              onClick={() => setActive((a) => (a + 1) % images.length)}
              className="absolute right-3 top-1/2 -translate-y-1/2 w-10 h-10 bg-[#fcf9f6]/80 backdrop-blur-sm flex items-center justify-center hover:bg-[#fcf9f6] transition-colors"
            >
              <span className="material-symbols-outlined">chevron_right</span>
            </button>
          </>
        )}
      </div>
    </div>
  );
}
