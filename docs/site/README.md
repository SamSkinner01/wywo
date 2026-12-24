# User guide

`user/` is the user guide, for people using the app: one hand-written page with screenshots in `user/img/`. Open
`user/index.html` in a browser; nothing needs a server.

The developer docs are built with Swift-DocC from `docs/dev/Guides.docc` and the code's doc comments. Run
`scripts/build-docs.sh --serve`, and see "Write documentation" in the guides.

## Keeping it current

- Screenshots come from the simulator's sample screens (see "See any screen" in the developer guides). Take them on an
  iPhone simulator with `xcrun simctl status_bar booted override --time 9:41`, then make 560-pixel-wide WebP files:
  `magick shot.png -resize 560x -quality 80 user/img/name.webp`.
