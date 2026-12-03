# ALISHAMS Mobile App Plan

## Product direction
Build ALISHAMS as a premium Persian RTL digital-studio application, not as a thin website wrapper. Keep account, AI assistant, commerce, orders, projects, and primary navigation native in Flutter. Open interactive public website experiences inside an embedded WebView so users do not leave the app.

## Visual system
- Estedad typography and Persian-first RTL layouts.
- Deep navy surfaces with controlled lime, violet, and cyan accents.
- Refined motion, clear hierarchy, consistent spacing, and responsive layouts.
- Icons8 artwork for feature and navigation iconography, with local Material fallbacks when remote icon artwork is unavailable.
- Avoid decorative overload and avoid fabricating account, purchase, or service data.

## Website parity scope
### Embedded website experiences
- Persian font library: https://alishams.ir/persian-fonts.html
- Website demo gallery: https://alishams.ir/website-demos.html
- Color Studio: https://alishams.ir/color-studio.html
- Online tools: https://alishams.ir/tools.html
- FAQ: https://alishams.ir/#faq
- Baladi case study: https://alishams.ir/case-studies/baladi.html
- Baladi coins and diamonds: https://alishams.ir/game-coins.html
- Call of Duty Mobile CP: https://alishams.ir/codm-cp.html
- Studio support: https://alishams.ir/support.html

### Native product areas
- Account dashboard and all website account capabilities.
- Alishams AI, including authenticated conversation history.
- Native commerce/payment flows where backend contracts permit.
- Native home, service discovery, orders, projects, notifications, and account navigation.
- FAQ and legal content may be native where this improves usability and policy compliance.

## Integration requirements
- Reuse the website's existing Supabase project and approved server-side functions.
- Never expose service-role credentials or trust client-supplied prices, balances, entitlements, or payment status.
- Before enabling authenticated WebView pages, implement a short-lived, one-time server-side website session handoff. Do not copy Supabase access or refresh tokens into URLs, logs, or JavaScript.
- Keep payment gateway redirects and return URLs inside the WebView where supported; verify callback status server-side.
- Do not claim a feature is connected until its live API contract and end-to-end behavior are verified.

## Current implementation on feat/studio-expansion
- Added a native Studio Explore hub with search and categorized website destinations.
- Added a native Alishams AI chat screen using the production chat endpoint, authenticated Supabase conversation persistence, streaming responses, selected-conversation restore, and the website's VPN-status rule.
- Expanded the native account menu with finance, documents, credentials, referrals, website care, wheel discounts, Baladi game stats, AI history, account activity, and saved site-builder projects, all sourced from existing account APIs or user-scoped Supabase data.
- Updated the mobile privacy policy for AI conversation storage and the shared website/app services; the terms screen now displays the website's canonical terms page in-app.
- Corrected a literal escaped newline in the Android manifest permission list.
- Added a reusable in-app WebView with loading progress, retry state, back navigation, JavaScript support, and safe handling of telephone/email links.
- Added Icons8 glyph rendering with Material icon fallbacks for offline/error states.
- Added an Explore destination to the native bottom navigation.
- Changed service detail page links to open in-app rather than an external browser.

## Remaining rollout
1. Verify all native account modules against production account data and complete missing actions such as credential rotation and document downloads.
2. Implement secure one-time website session handoff for authenticated embedded commerce pages; never place Supabase tokens in URLs or JavaScript.
3. Complete native AI UX, including multi-conversation browsing, message rendering, and robust network recovery.
4. Add remaining store, support, and community workflows with server-verified payment states.
5. Verify the legal policy text with the current website terms and applicable privacy requirements before release.
6. Run Flutter analysis, widget tests, Android build, payment tests, and end-to-end account tests before a release candidate.

## Release safety
All work is isolated on the feature branch. Do not merge to main or publish a market build until the branch passes automated checks and a signed APK has been tested on-device.
