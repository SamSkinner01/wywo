# Add or change a place

Places ship with the app in `App/Places/places.json` and are read by ``/Core/PlaceCatalog``. Only places with `"status": "ready"` ever appear.

## The format

```json
{
  "version": 1,
  "places": [
    {
      "id": "cape-hatteras",
      "name": "Cape Hatteras",
      "country": "USA",
      "status": "ready",
      "drawing": "light",
      "fact": "The park runs full moon climbs of the lighthouse.",
      "factSource": { "label": "Commons", "url": "https://commons.wikimedia.org/wiki/File:…" },
      "photo": {
        "title": "Lighthouse at night",
        "pageUrl": "https://commons.wikimedia.org/wiki/File:…",
        "photographer": "National Park Service",
        "license": "Public domain"
      },
      "letters": {
        "penny": "I climbed the lighthouse under a full moon. I waved. The moon was busy.",
        "walt": "Took a shortcut to the lighthouse. It goes past the bakery. All my shortcuts go past the bakery.",
        "dot": "I can see the lighthouse from here. I should arrive by spring. The grass is very good on the way."
      }
    }
  ]
}
```

| Field | Notes |
|---|---|
| `id` | Up to 40 lowercase letters, digits and hyphens. Also the photo's asset name. Never change it once shipped: users' place orders and visits refer to it. |
| `name`, `country` | Up to 40 characters each. |
| `status` | `ready`, `check_photo` or `incomplete`. |
| `drawing` | Which stamp drawing to use, such as `light` or `book`. |
| `fact` | One checked fact, up to 200 characters. Letters may not add any other. |
| `factSource`, `photo` | Shown on the postcard and in Credits. |
| `letters` | One per traveler. ``/Core/Place/letter(from:)`` reads them. |

## Steps

1. **Photo.** Add it as `App/Assets.xcassets/Photos/<id>.imageset`. Use public domain, CC0 or CC BY photos. Anything else, including CC BY-SA, needs the product owner's approval. Record the photographer and license exactly as the source states them.
2. **Fact.** One sentence, checked against its source. It's the only fact about the place the app may show.
3. **Letters.** One from each traveler, as short as the others (generated letters must stay under 160 characters, which is a good guide), in their voice: Penny is earnest and counts things, Walt always passes a bakery, Dot is slow and content. Never guilt the user. Never add a fact about the place that isn't in `fact`.
4. **Test.** Run `swift test`. `StampTests` checks that every ready place has a fact, a source, a photo and all three letters, and ``/Core/Place/isWellFormed`` checks lengths and content.

New places join the end of each user's order on the next launch (``/Core/Itinerary/extend(_:with:seed:)``), so they arrive after the places a user hasn't reached yet.
