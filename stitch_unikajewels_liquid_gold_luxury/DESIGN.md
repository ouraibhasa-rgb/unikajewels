---
name: Cinematic Luxury
colors:
  surface: '#fcf9f6'
  surface-dim: '#ddd9d7'
  surface-bright: '#fcf9f6'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f7f3f1'
  surface-container: '#f1edeb'
  surface-container-high: '#ebe7e5'
  surface-container-highest: '#e5e2e0'
  on-surface: '#1c1b1a'
  on-surface-variant: '#474740'
  inverse-surface: '#31302f'
  inverse-on-surface: '#f4f0ee'
  outline: '#77786f'
  outline-variant: '#c8c7bd'
  surface-tint: '#5e5f54'
  primary: '#5e5f54'
  on-primary: '#ffffff'
  primary-container: '#fffff0'
  on-primary-container: '#75766a'
  inverse-primary: '#c7c7ba'
  secondary: '#735c00'
  on-secondary: '#ffffff'
  secondary-container: '#fed65b'
  on-secondary-container: '#745c00'
  tertiary: '#5f5e5e'
  on-tertiary: '#ffffff'
  tertiary-container: '#fbfeff'
  on-tertiary-container: '#767574'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#e3e3d5'
  primary-fixed-dim: '#c7c7ba'
  on-primary-fixed: '#1b1c14'
  on-primary-fixed-variant: '#46483d'
  secondary-fixed: '#ffe088'
  secondary-fixed-dim: '#e9c349'
  on-secondary-fixed: '#241a00'
  on-secondary-fixed-variant: '#574500'
  tertiary-fixed: '#e5e2e1'
  tertiary-fixed-dim: '#c8c6c5'
  on-tertiary-fixed: '#1c1b1b'
  on-tertiary-fixed-variant: '#474746'
  background: '#fcf9f6'
  on-background: '#1c1b1a'
  surface-variant: '#e5e2e0'
typography:
  display-lg:
    fontFamily: Playfair Display
    fontSize: 72px
    fontWeight: '400'
    lineHeight: '1.1'
    letterSpacing: -0.02em
  display-lg-mobile:
    fontFamily: Playfair Display
    fontSize: 48px
    fontWeight: '400'
    lineHeight: '1.1'
  headline-lg:
    fontFamily: Playfair Display
    fontSize: 40px
    fontWeight: '400'
    lineHeight: '1.2'
  headline-lg-mobile:
    fontFamily: Playfair Display
    fontSize: 32px
    fontWeight: '400'
    lineHeight: '1.2'
  headline-md:
    fontFamily: Playfair Display
    fontSize: 28px
    fontWeight: '400'
    lineHeight: '1.3'
  body-lg:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '300'
    lineHeight: '1.8'
    letterSpacing: 0.01em
  body-md:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: '1.6'
  label-caps:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '600'
    lineHeight: '1.0'
    letterSpacing: 0.15em
spacing:
  unit: 8px
  container-max: 1440px
  gutter: 24px
  margin-desktop: 80px
  margin-mobile: 24px
  section-gap: 160px
---

## Brand & Style
This design system embodies the heritage and exclusivity of Unika Jewels. The brand personality is one of "Quiet Luxury"—it does not shout; it radiates. The target audience consists of discerning collectors who value craftsmanship and timelessness. 

The aesthetic style is a fusion of **Minimalism** and **Cinematic High-Contrast**. By utilizing generous whitespace (the "Ivory" canvas), the system allows the jewellery to remain the focal point. Liquid gold flow elements are integrated via subtle SVGs and motion paths, creating a sense of molten metal that guides the eye. Transitions are intentionally slow and parallax-driven, mimicking the deliberate, hushed atmosphere of a private boutique viewing.

## Colors
The palette is rooted in the "Ivory" base (#FFFFF0), which provides a warmer, more sophisticated foundation than pure white. "Charcoal" (#1A1A1A) is used for all primary typography and structural strokes to ensure legibility and a high-contrast editorial feel. 

"Gold" (#D4AF37) is reserved strictly for accents, interactive states, and thin decorative dividers. When used in larger areas, such as hero call-to-actions or special dividers, it should be applied as a "liquid gold" gradient to simulate the metallic luster of jewellery.

## Typography
Typography follows a classic editorial hierarchy. **Playfair Display** is the voice of the brand, used for large cinematic headlines. For maximum elegance, headlines should use a slightly tighter letter-spacing. 

**Inter** provides a modern, functional counterpoint for all body text and utility labels. Body text is intentionally set with a generous line height (1.8) to maintain the airy, premium feel of the layout. Navigational elements and small metadata use `label-caps` to provide a structured, architectural feel to the interface.

## Layout & Spacing
The system utilizes a **fixed grid** of 12 columns for desktop, centered within a maximum width of 1440px. The hallmark of this design system is the extreme vertical spacing between sections (160px), which forces a slower, more deliberate scrolling pace. 

Content should frequently break the grid using "asymmetrical balance"—for example, an image may occupy 7 columns while the descriptive text occupies 3 columns on the opposite side, leaving 2 columns of empty "Ivory" space. Mobile layouts transition to a single-column view with 24px side margins.

## Elevation & Depth
Depth is created through **Tonal Layers** and **Parallax** rather than heavy shadows. Most elements sit flat on the Ivory background. 

- **Surface depth:** Secondary layers or fly-out menus use a 2% darker tint of Ivory rather than a shadow.
- **Micro-elevation:** Product cards utilize a very faint, 40px blur shadow (3% opacity Charcoal) only on hover to simulate the product "lifting" toward the viewer.
- **Glassmorphism:** Navigation bars use a high-refraction backdrop blur (20px) with 80% opacity Ivory to maintain visibility of the "liquid gold" elements as they pass underneath.

## Shapes
To maintain a high-end boutique feel, the shape language is strictly **Sharp (0)**. Rectangular containers, crisp image edges, and hard-edged buttons reflect the precision of gemstone cutting and architectural design. Rounded corners are prohibited, except for circular decorative elements that represent pearls or rings.

## Components
- **Navigation:** A centered, minimal top bar. Links are `label-caps`. Active states are indicated by a 1px gold underline that expands from the center.
- **Buttons:** Ghost-style by default with a 1px Charcoal border. On hover, the background fills with the Gold gradient and the text shifts to Ivory. Transitions must be slow (400ms).
- **Product Cards:** Image-centric with no visible borders. The product name appears in `headline-md` Playfair Display only when the user interacts with the card.
- **Inputs:** A single 1px Charcoal bottom border. Label text floats above the line in `label-caps`. No side borders or background fills.
- **Storytelling Sections:** Full-bleed background images with centered `display-lg` typography. These sections use parallax scrolling where the text moves at a different speed than the background image.
- **Liquid Gold Dividers:** Custom SVG dividers that mimic the flow of molten gold, used sparingly to separate major storytelling beats.