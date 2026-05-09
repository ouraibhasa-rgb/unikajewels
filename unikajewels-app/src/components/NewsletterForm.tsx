"use client";

export default function NewsletterForm() {
  return (
    <form className="flex gap-2" onSubmit={(e) => e.preventDefault()}>
      <input
        suppressHydrationWarning
        type="email"
        placeholder="Enter your email"
        className="flex-1 border border-[#e0e0e0] rounded-sm px-4 py-3 font-['Inter'] text-[13px] focus:outline-none focus:border-[#c8960c] bg-white placeholder:text-[#b0b0b0]"
      />
      <button suppressHydrationWarning type="submit" className="btn-gold px-5 py-3 text-[12px] rounded-sm whitespace-nowrap">
        Subscribe
      </button>
    </form>
  );
}
