# UnikaJewels.com

**Premium Handcrafted Jewellery E-commerce Platform**

Built by [Shreenath Global](https://shreenathglobal.com) | Powered by Next.js 15

---

## Overview

UnikaJewels.com is a production-grade global jewellery e-commerce platform supporting retail and wholesale customers across multiple countries. Features include multi-language storefront, multi-currency pricing, Razorpay payments, Shiprocket shipping, and a full admin dashboard.

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Next.js 15 (App Router) |
| Language | TypeScript |
| Styling | Tailwind CSS v4 + Custom Design System |
| Animation | Framer Motion |
| Database | PostgreSQL |
| ORM | Prisma |
| Auth | NextAuth v5 (Email + Google OAuth) |
| State | Zustand |
| Payments | Razorpay |
| Shipping | Shiprocket |
| Images | Cloudinary |
| Email | Resend |
| Error Tracking | Sentry |
| Testing | Vitest + Playwright |

## Getting Started

### Prerequisites

- Node.js 18+
- PostgreSQL database (or use [Neon](https://neon.tech) free tier)
- npm or pnpm

### Installation

```bash
# Clone the repository
git clone https://github.com/your-org/unikajewels.git
cd unikajewels/unikajewels-app

# Install dependencies
npm install

# Copy environment file
cp .env.example .env.local

# Edit .env.local with your credentials
# See "Environment Variables" section below

# Generate Prisma client
npx prisma generate

# Run database migrations
npx prisma migrate dev

# Seed the database (optional)
npx tsx prisma/seed.ts

# Start development server
npm run dev
```

Visit [http://localhost:3000](http://localhost:3000)

### Environment Variables

Copy `.env.example` to `.env.local` and fill in:

| Variable | Required | Description |
|---|---|---|
| `DATABASE_URL` | ✅ | PostgreSQL connection string |
| `NEXTAUTH_URL` | ✅ | App URL (http://localhost:3000 for dev) |
| `NEXTAUTH_SECRET` | ✅ | Random secret (`openssl rand -base64 32`) |
| `GOOGLE_CLIENT_ID` | For Google login | Google OAuth Client ID |
| `GOOGLE_CLIENT_SECRET` | For Google login | Google OAuth Client Secret |
| `RAZORPAY_KEY_ID` | For payments | Razorpay Key ID |
| `RAZORPAY_KEY_SECRET` | For payments | Razorpay Key Secret |
| `RAZORPAY_WEBHOOK_SECRET` | For payment webhooks | Razorpay Webhook Secret |
| `NEXT_PUBLIC_RAZORPAY_KEY_ID` | For payments | Client-side Razorpay Key ID |
| `SHIPROCKET_EMAIL` | For shipping | Shiprocket account email |
| `SHIPROCKET_PASSWORD` | For shipping | Shiprocket account password |
| `CLOUDINARY_CLOUD_NAME` | For media | Cloudinary cloud name |
| `CLOUDINARY_API_KEY` | For media | Cloudinary API key |
| `CLOUDINARY_API_SECRET` | For media | Cloudinary API secret |
| `RESEND_API_KEY` | For emails | Resend API key |
| `SENTRY_DSN` | For error tracking | Sentry DSN |

> ⚠️ **Never commit `.env.local`** — it contains secrets. Only `.env.example` is committed.

## Project Structure

```
src/
├── app/                 # Next.js App Router pages & API routes
│   ├── (storefront)/    # Public pages
│   ├── (auth)/          # Authentication pages
│   ├── (legal)/         # Legal pages
│   ├── dashboard/       # User dashboard
│   ├── admin/           # Admin panel
│   └── api/             # API routes
├── components/          # React components
│   ├── ui/              # Design system primitives
│   ├── layout/          # Header, Footer
│   ├── product/         # Product cards, gallery
│   ├── cart/            # Cart components
│   └── admin/           # Admin components
├── lib/                 # Server utilities
│   ├── prisma.ts        # Database client
│   ├── auth.ts          # NextAuth config
│   ├── razorpay.ts      # Payment helpers
│   ├── shiprocket.ts    # Shipping API
│   ├── currency.ts      # Currency utilities
│   └── audit.ts         # Audit logging
├── store/               # Zustand stores
├── types/               # TypeScript types
├── hooks/               # Custom hooks
└── i18n/                # Translations
```

## Scripts

```bash
npm run dev          # Start development server
npm run build        # Production build
npm run start        # Start production server
npm run lint         # Run ESLint
npm run test         # Run unit tests (Vitest)
npm run test:e2e     # Run E2E tests (Playwright)
npx prisma studio    # Open Prisma Studio (DB GUI)
npx prisma migrate dev  # Run database migrations
```

## Deployment

### Vercel (Staging)

1. Push to GitHub
2. Connect repo in [Vercel Dashboard](https://vercel.com)
3. Set environment variables in Vercel project settings
4. Auto-deploys on push to `main`

### Hostinger (Production)

1. Use Hostinger VPS or Cloud hosting
2. Install Node.js 18+, PostgreSQL, Nginx
3. Clone repo and run `npm run build`
4. Use PM2 for process management
5. Configure Nginx reverse proxy
6. Set up SSL via Let's Encrypt

## Security Notes

- Payment order creation is **server-side only**
- Razorpay signature is verified via HMAC-SHA256 before marking orders as paid
- No card data is stored — Razorpay handles all sensitive payment data
- Admin routes are protected by role-based middleware
- All admin mutations are logged in `audit_logs` table
- Passwords are hashed with bcryptjs
- Environment variables for all secrets — zero hardcoded keys

## License

Proprietary — © 2026 Shreenath Global. All rights reserved.
