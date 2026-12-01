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
- no terrain, relief, labels, or geographic texture.

Regenerate the texture with:

```bash
swift generate_political_globe.swift \
  ne_110m_admin_0_countries.geojson \
  ../../Waylogue/Resources/earth-political.png
```
