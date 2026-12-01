# Political Globe Texture

The globe texture is generated from Natural Earth's 1:110m Admin 0 Countries
dataset.

Source:

```text
https://github.com/nvkelso/natural-earth-vector
```

Natural Earth data is in the public domain.

The generated texture contains:

- flat blue oceans;
- country polygons filled with continent-related color families;
- simple country borders;
- English country names with collision suppression;
- Taiwan is rendered as part of China and does not receive a separate country label;
- no terrain, relief, contour, or other geographic texture.

Regenerate the texture with:

```bash
swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png

swift add_country_labels.swift \
  ne_110m_admin_0_countries.geojson \
  earth-political-base.png \
  ../../Waylogue/Resources/earth-political.png
```
