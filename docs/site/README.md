# Product page and user guide

`user/index.html` is one hand-written page with two views: the product page, and the "Need help?" guide at `#help`
(any guide section's link, such as `#early`, opens that view too). Screenshots are in `user/img/`. Open it in a
browser; nothing needs a server.

- The product page's claims must stay true: check them against the app before changing it. The comparison with a
  "typical app blocker" is hedged on purpose and dated; revisit it when the market changes.
- Add the App Store link once the app is live. Until then the page says only "For iPhone with iOS 18 or later".

The developer docs are built with Swift-DocC from `docs/dev/Guides.docc` and the code's doc comments. Run
`scripts/build-docs.sh --serve`, and see "Write documentation" in the guides.

## Keeping them current

- Screenshots come from the simulator's sample screens (see "See any screen" in the developer guides). Take them on an
  iPhone simulator with `xcrun simctl status_bar booted override --time 9:41`, then make 560-pixel-wide WebP files:
  `magick shot.png -resize 560x -quality 80 user/img/name.webp`.
