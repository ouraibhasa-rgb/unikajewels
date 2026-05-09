import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "Unika Jewels — Premium Handcrafted Jewellery | Shreenath Global",
    template: "%s | Unika Jewels",
  },
  description:
    "Discover exquisite handcrafted jewellery at Unika Jewels by Shreenath Global. Premium gold, silver, diamond, and gemstone jewellery for every occasion. Shop rings, earrings, necklaces, bracelets with worldwide shipping.",
  keywords: [
    "jewellery",
    "gold jewellery",
    "silver jewellery",
    "diamond jewellery",
    "handcrafted jewellery",
    "Unika Jewels",
    "Shreenath Global",
    "online jewellery store",
    "buy jewellery online",
    "bridal jewellery",
    "gemstone jewellery",
  ],
  authors: [{ name: "Shreenath Global" }],
  creator: "Shreenath Global",
  publisher: "Shreenath Global",
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      "max-video-preview": -1,
      "max-image-preview": "large",
      "max-snippet": -1,
    },
  },
  openGraph: {
    type: "website",
    locale: "en_IN",
    url: "https://unikajewels.com",
    siteName: "Unika Jewels",
    title: "Unika Jewels — Premium Handcrafted Jewellery",
    description:
      "Discover exquisite handcrafted jewellery. Premium gold, silver, diamond collections with worldwide shipping.",
    images: [
      {
        url: "/images/og-image.jpg",
        width: 1200,
        height: 630,
        alt: "Unika Jewels — Premium Handcrafted Jewellery",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "Unika Jewels — Premium Handcrafted Jewellery",
    description:
      "Discover exquisite handcrafted jewellery. Premium gold, silver, diamond collections.",
  },
  icons: {
    icon: "/favicon.ico",
    apple: "/apple-touch-icon.png",
  },
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        <link
          rel="stylesheet"
          href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700;800&family=Cormorant+Garamond:ital,wght@0,400;0,500;0,600;0,700;1,400;1,600&family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200&display=swap"
        />
      </head>
      <body suppressHydrationWarning className="min-h-screen flex flex-col bg-[#fcf9f6] text-[#1c1b1a]">
        {children}
      </body>
    </html>
  );
}
