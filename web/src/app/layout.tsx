import type { Metadata } from "next";
import { Cairo, JetBrains_Mono, Space_Grotesk } from "next/font/google";
import "./globals.css";

const spaceGrotesk = Space_Grotesk({
  subsets: ["latin"],
  variable: "--font-sans",
  display: "swap",
});

const cairo = Cairo({
  subsets: ["arabic", "latin"],
  variable: "--font-arabic",
  display: "swap",
});

const jetbrainsMono = JetBrains_Mono({
  subsets: ["latin"],
  variable: "--font-mono",
  display: "swap",
});

export const metadata: Metadata = {
  metadataBase: new URL("https://imhotep-francoarab.vercel.app"),
  title: "Imhotep FrancoArab — Write Arabic Without an Arabic Keyboard or Stickers",
  description:
    "Built for people without an Arabic keyboard who hate laptop stickers. 100% offline, native macOS Franco-Arab transliteration powered by a sub-2ms Rust engine + macOS built-in Arabic dictionary.",
  openGraph: {
    title: "Imhotep FrancoArab — Write Arabic Without an Arabic Keyboard or Stickers",
    description:
      "No Arabic keyboard? No stickers needed. Type Franco-Arab anywhere on macOS and see live Arabic candidates directly under your cursor. 100% offline, open source (MIT).",
    images: ["/logo.jpg"],
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      className={`${spaceGrotesk.variable} ${cairo.variable} ${jetbrainsMono.variable}`}
    >
      <body>{children}</body>
    </html>
  );
}
