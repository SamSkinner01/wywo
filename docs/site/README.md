# Product page and user guide

`user/index.html` is one hand-written page with two views: the product page, and the "Need help?" guide at `#help`
(any guide section's link, such as `#early`, opens that view too). Beside it, `privacy.html` is the app's privacy
policy and `support.html` the support page; App Store Connect links to both. Screenshots are in `user/img/`. Open
the pages in a browser; nothing needs a server.

`.github/workflows/pages.yml` publishes `user/` to GitHub Pages whenever it changes on `main`. The site's address is
https://whileyouwereout.app/: the domain's DNS is on Cloudflare, with GitHub Pages' A and AAAA records on the apex and `www` as a CNAME
to `samskinner01.github.io`, all DNS only (not proxied), so GitHub can issue the HTTPS certificate that `.app`
domains require. The custom domain is set in the repository's Pages settings, not by a `CNAME` file: a site
published by a workflow ignores one.

- The pages load nothing from other sites: the app's fonts are in `user/fonts/` (SIL Open Font License, licence
  files beside them), and the privacy policy says so. Keep it that way: no analytics, embeds or font services.
- The contact on `privacy.html` and `support.html` is support@whileyouwereout.app, which Cloudflare Email Routing
  forwards. Apple requires real contact details on the support page.
- `privacy.html` must stay true of the app: change it, and its date, when the app starts keeping or sending
  anything new.

- The product page's claims must stay true: check them against the app before changing it. The comparison with a
  "typical app blocker" is hedged on purpose and dated; revisit it when the market changes.
- Add the App Store link once the app is live: set `appStore` at the top of the page's script, and its two "View on
  the App Store" buttons appear. Apple's marketing guidelines ask for its official "Download on the App Store" badge
  in place of a button of our own, so swap the badge in then. Until then the page says only "For iPhone with iOS 18
  or later".

The developer docs are built with Swift-DocC from `docs/dev/Guides.docc` and the code's doc comments. Run
`scripts/build-docs.sh --serve`, and see "Write documentation" in the guides.

## Keeping them current

- Screenshots come from the simulator's sample screens (see "See any screen" in the developer guides). Take them on an
  iPhone simulator with `xcrun simctl status_bar booted override --time 9:41`, then make 560-pixel-wide WebP files:
  `magick shot.png -resize 560x -quality 80 user/img/name.webp`.
