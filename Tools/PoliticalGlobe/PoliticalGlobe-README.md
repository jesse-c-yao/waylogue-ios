# Political Globe Texture

The globe texture is generated from Natural Earth's 1:110m Admin 0 Countries
dataset. Natural Earth data is in the public domain.

Source:

```text
https://github.com/nvkelso/natural-earth-vector
```

The generated textures contain:

- flat blue oceans;
- country polygons filled with continent-related color families;
- simple country borders;
- English or Simplified Chinese country names;
- Taiwan rendered as part of China without a separate country label;
- no terrain, relief, contour, or other geographic texture.

Three label detail levels are generated:

- base: no labels;
- major: `LABELRANK <= 3`;
- detail: `LABELRANK <= 6`.

Regenerate all variants with:

```bash
swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-en-major.png \
  en 3

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-en-detail.png \
  en 6

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-zh-major.png \
  zh 3

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political-base.png \
  ../../Waylogue/Resources/earth-political-zh-detail.png \
  zh 6
```
