# Political Globe Texture

The globe texture is generated from Natural Earth's 1:110m Admin 0 Countries
dataset.

Source:

```text
https://github.com/nvkelso/natural-earth-vector
```

Natural Earth data is in the public domain.

The generated textures contain:

- flat blue oceans;
- country polygons filled with continent-related color families;
- simple country borders;
- English or Simplified Chinese country names with collision suppression;
- Taiwan rendered as part of China without a separate country label;
- no terrain, relief, contour, or other geographic texture.

Regenerate both language variants with:

```bash
swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png \
  ../../Waylogue/Resources/earth-political-en.png \
  en

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png \
  ../../Waylogue/Resources/earth-political-zh.png \
  zh
```
