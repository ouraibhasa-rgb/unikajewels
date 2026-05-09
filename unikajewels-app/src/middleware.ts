import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

// Routes that require authentication
const protectedRoutes = ["/dashboard", "/checkout"];
const adminRoutes = ["/admin"];

export default function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;
  
  // Check for session token (NextAuth sets this cookie)
  const sessionToken = request.cookies.get("authjs.session-token")?.value 
    || request.cookies.get("__Secure-authjs.session-token")?.value;
  
  // Check if accessing protected routes
  const isProtected = protectedRoutes.some((route) =>
    pathname.startsWith(route)
  );
  const isAdmin = adminRoutes.some((route) => pathname.startsWith(route));

  // Redirect to login if not authenticated
  if ((isProtected || isAdmin) && !sessionToken) {
    const loginUrl = new URL("/login", request.url);
    loginUrl.searchParams.set("callbackUrl", pathname);
    return NextResponse.redirect(loginUrl);
  }

  // For admin role check, we'll verify the role in the page component
  // since we can't decode JWT in edge middleware without additional deps

  return NextResponse.next();
}

export const config = {
  matcher: ["/dashboard/:path*", "/admin/:path*", "/checkout/:path*"],
};
