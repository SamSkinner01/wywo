# App icon

`AppIcon.svg` is the source: Walt, in his drawing from `App/Design/Drawings.swift`, on a postage stamp. To
rebuild the PNG in the asset catalog (App Store icons can't have transparency):

```sh
rsvg-convert -w 1024 -h 1024 docs/icon/AppIcon.svg \
  | magick - -background "#1B2C8F" -alpha remove -alpha off -define png:color-type=2 \
    App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
```
