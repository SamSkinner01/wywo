#!/bin/zsh
# Renders the App Store screenshots from shots.html with headless Chrome, at the two iPhone sizes App Store
# Connect takes, and flattens them (App Store Connect refuses an alpha channel). Then the social posts and the
# link preview from ../social/posts.html, and the App Store's product page header and search results image from
# ../creative/creative.html. Run capture.sh first.
#
#   marketing/screenshots/render.sh   → build/marketing/screenshots/{6.3,6.9}/01-out.png …
#                                       build/marketing/social/post-out.png …, link.png
#                                       build/marketing/creative/header.png, search.png
set -euo pipefail
cd "$(dirname "$0")/../.."

chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
page="file://$PWD/marketing/screenshots/shots.html"
names=(out letter postcard stamped passport back-tag goout who)
out=build/marketing/screenshots
profile=$(mktemp -d)
trap 'rm -rf $profile' EXIT

for size in 6.3:1206x2622 6.9:1320x2868; do
  folder=$out/${size%%:*}; dims=${size#*:}
  mkdir -p $folder
  for i in {1..${#names}}; do
    file=$folder/$(printf %02d $i)-${names[$i]}.png
    "$chrome" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
      --allow-file-access-from-files --user-data-dir=$profile --virtual-time-budget=3000 \
      --window-size=${dims/x/,} --screenshot=$file "$page?n=$i" 2>/dev/null
    magick $file -alpha off -strip $file
    print "  $file $(magick identify -format '%wx%h' $file)"
  done
done

# render <page> <query> <size> <file>
render() {
  "$chrome" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --allow-file-access-from-files --user-data-dir=$profile --virtual-time-budget=3000 \
    --window-size=$3 --screenshot=$4 "file://$PWD/marketing/$1?$2" 2>/dev/null
  magick $4 -alpha off -strip $4
  print "  $4 $(magick identify -format '%wx%h' $4)"
}
social=build/marketing/social
mkdir -p $social
for post in out letter walk; do
  render social/posts.html post=$post 1080,1350 $social/post-$post.png
done
render social/posts.html post=link 1200,630 $social/link.png

creative=build/marketing/creative
mkdir -p $creative
render creative/creative.html asset=header 3840,1646 $creative/header.png
render creative/creative.html asset=search 3840,2560 $creative/search.png
