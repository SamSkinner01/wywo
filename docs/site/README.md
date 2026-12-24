# Documentation site

Two static pages, each published on its own:

- `user/`: the user guide, for people using the app. Screenshots in `user/img/`.
- `dev/`: the developer docs. `dev/api.js` is the Core API reference, generated from the compiler's symbol graph.

Open either `index.html` in a browser; nothing needs a server.

## Keeping them current

- After changing Core's public API, run `scripts/build-docs.sh` and commit `dev/api.js`.
- Screenshots come from the simulator's sample screens (see "See any screen" in the developer docs). Take them on an
  iPhone simulator with `xcrun simctl status_bar booted override --time 9:41`, then make 560-pixel-wide WebP files:
  `magick shot.png -resize 560x -quality 80 user/img/name.webp`.
- The developer docs' Decisions table lists every product decision that differs from the handoff's spec. Add new
  ones there.
