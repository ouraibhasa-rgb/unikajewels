import type { Config } from "tailwindcss";

const config: Config = {
  content: [
    "./src/pages/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/components/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/app/**/*.{js,ts,jsx,tsx,mdx}",
  ],
  theme: {
    extend: {
      // ── Liquid Gold Luxury Color Palette ──
      colors: {
        // Primary — Liquid Gold
        gold: {
          50: "#FFF9E6",
          100: "#FFF0BF",
          200: "#FFE699",
          300: "#FFDA66",
          400: "#FFD040",
          500: "#D4AF37", // Primary gold
          600: "#B8960B", // Dark gold
          700: "#8B7209",
          800: "#5E4D06",
          900: "#312803",
        },
        // Surface — Ivory & Warm Whites
        ivory: {
          50: "#FFFFF0",
          100: "#FEFEF5",
          200: "#FDFCEB",
          300: "#FAF8F0",
          400: "#F5F2E8",
          500: "#EDE8DA",
          600: "#D5CFC0",
          700: "#B8B2A3",
          800: "#9A9486",
          900: "#7D776A",
        },
        // Accent — Charcoal & Rich Blacks
        charcoal: {
          50: "#F5F5F5",
          100: "#E0E0E0",
          200: "#BDBDBD",
          300: "#9E9E9E",
          400: "#757575",
          500: "#4A4A4A",
          600: "#3D3D3D",
          700: "#2C2C2C",
          800: "#1A1A1A",
          900: "#0D0D0D",
        },
        // Jewel tones for accents
        ruby: {
          500: "#9B1B30",
          600: "#7A1526",
        },
        emerald: {
          500: "#046307",
          600: "#034D05",
        },
        sapphire: {
          500: "#0F4C81",
          600: "#0C3A63",
        },
      },
      // ── Typography ──
      fontFamily: {
        heading: ['"Playfair Display"', "Georgia", "serif"],
        body: ['"Inter"', "system-ui", "sans-serif"],
        accent: ['"Cormorant Garamond"', "Georgia", "serif"],
      },
      fontSize: {
        // Display sizes for hero sections
        "display-xl": ["4.5rem", { lineHeight: "1.1", letterSpacing: "-0.02em" }],
        "display-lg": ["3.5rem", { lineHeight: "1.15", letterSpacing: "-0.02em" }],
        "display-md": ["2.75rem", { lineHeight: "1.2", letterSpacing: "-0.01em" }],
        "display-sm": ["2rem", { lineHeight: "1.25", letterSpacing: "-0.01em" }],
      },
      // ── Spacing & Sizing ──
      spacing: {
        "18": "4.5rem",
        "88": "22rem",
        "128": "32rem",
      },
      maxWidth: {
        "8xl": "88rem",
        "9xl": "96rem",
      },
      // ── Border Radius ──
      borderRadius: {
        "xl": "1rem",
        "2xl": "1.5rem",
        "3xl": "2rem",
      },
      // ── Shadows — Warm gold-tinted ──
      boxShadow: {
        "gold-sm": "0 1px 3px rgba(212, 175, 55, 0.08)",
        "gold-md": "0 4px 12px rgba(212, 175, 55, 0.1)",
        "gold-lg": "0 10px 30px rgba(212, 175, 55, 0.12)",
        "gold-xl": "0 20px 50px rgba(212, 175, 55, 0.15)",
        "luxury": "0 25px 60px -15px rgba(0, 0, 0, 0.15)",
        "card": "0 2px 8px rgba(0, 0, 0, 0.06), 0 0 0 1px rgba(212, 175, 55, 0.05)",
        "card-hover": "0 8px 24px rgba(0, 0, 0, 0.1), 0 0 0 1px rgba(212, 175, 55, 0.12)",
      },
      // ── Animations ──
      animation: {
        "fade-in": "fadeIn 0.6s ease-out",
        "fade-in-up": "fadeInUp 0.6s ease-out",
        "fade-in-down": "fadeInDown 0.4s ease-out",
        "slide-in-left": "slideInLeft 0.5s ease-out",
        "slide-in-right": "slideInRight 0.5s ease-out",
        "scale-in": "scaleIn 0.3s ease-out",
        "shimmer": "shimmer 2s linear infinite",
        "float": "float 6s ease-in-out infinite",
        "gold-pulse": "goldPulse 3s ease-in-out infinite",
        "liquid-flow": "liquidFlow 8s ease-in-out infinite",
      },
      keyframes: {
        fadeIn: {
          "0%": { opacity: "0" },
          "100%": { opacity: "1" },
        },
        fadeInUp: {
          "0%": { opacity: "0", transform: "translateY(20px)" },
          "100%": { opacity: "1", transform: "translateY(0)" },
        },
        fadeInDown: {
          "0%": { opacity: "0", transform: "translateY(-10px)" },
          "100%": { opacity: "1", transform: "translateY(0)" },
        },
        slideInLeft: {
          "0%": { opacity: "0", transform: "translateX(-30px)" },
          "100%": { opacity: "1", transform: "translateX(0)" },
        },
        slideInRight: {
          "0%": { opacity: "0", transform: "translateX(30px)" },
          "100%": { opacity: "1", transform: "translateX(0)" },
        },
        scaleIn: {
          "0%": { opacity: "0", transform: "scale(0.95)" },
          "100%": { opacity: "1", transform: "scale(1)" },
        },
        shimmer: {
          "0%": { backgroundPosition: "-200% 0" },
          "100%": { backgroundPosition: "200% 0" },
        },
        float: {
          "0%, 100%": { transform: "translateY(0)" },
          "50%": { transform: "translateY(-10px)" },
        },
        goldPulse: {
          "0%, 100%": { boxShadow: "0 0 0 0 rgba(212, 175, 55, 0.2)" },
          "50%": { boxShadow: "0 0 0 15px rgba(212, 175, 55, 0)" },
        },
        liquidFlow: {
          "0%": { backgroundPosition: "0% 50%" },
          "50%": { backgroundPosition: "100% 50%" },
          "100%": { backgroundPosition: "0% 50%" },
        },
      },
      // ── Background Images ──
      backgroundImage: {
        "gold-gradient": "linear-gradient(135deg, #D4AF37 0%, #FFE699 50%, #D4AF37 100%)",
        "gold-gradient-subtle": "linear-gradient(135deg, rgba(212,175,55,0.05) 0%, rgba(212,175,55,0.1) 50%, rgba(212,175,55,0.05) 100%)",
        "liquid-gold": "linear-gradient(-45deg, #D4AF37, #FFD040, #B8960B, #FFE699)",
        "dark-luxury": "linear-gradient(180deg, #0D0D0D 0%, #1A1A1A 50%, #2C2C2C 100%)",
        "ivory-gradient": "linear-gradient(180deg, #FFFFF0 0%, #FAF8F0 100%)",
        "shimmer-gold": "linear-gradient(90deg, transparent, rgba(212,175,55,0.1), transparent)",
      },
      // ── Transitions ──
      transitionDuration: {
        "400": "400ms",
        "600": "600ms",
      },
      transitionTimingFunction: {
        "luxury": "cubic-bezier(0.16, 1, 0.3, 1)",
      },
    },
  },
  plugins: [],
};

export default config;
