# External data

All sources are free and were called without an account. Responses are parsed, checked and stored with their URL and retrieval time. A refresh replaces the stored copy in one transaction; a failure keeps the previous copy and says so. Requests carry the generic User-Agent `4D-desktop-demo/1.0` and no personal data.

| Source | Endpoint | Used for | Terms |
|---|---|---|---|
| Elexon Insights | `data.elexon.co.uk/bmrs/api/v1/balancing/pricing/market-index` | wholesale price, last 48 h | [BMRS data licence](https://www.elexon.co.uk/data/balancing-mechanism-reporting-agent/copyright-licence-bmrs-data/) |
| Carbon Intensity (NESO) | `api.carbonintensity.org.uk/regional/intensity/{from}/fw48h/regionid/11` | cleanest charging window, South West England | CC BY 4.0 |
| Open-Meteo | `api.open-meteo.com/v1/forecast` | wind and rain on the dispatch day | CC BY 4.0, non-commercial free tier |
| OpenStreetMap (Overpass) | `overpass-api.de/api/interpreter` | other public chargers | © OpenStreetMap contributors, ODbL 1.0 |

**Electricity Maps**, suggested in the brief "where a suitable free allowance is available", needs an account token. The two public GB services above cover the same need without one.

**Base map.** `Resources/geo/peninsula.json` was simplified by [Scripts/build_geo.py](../Scripts/build_geo.py) from these Overpass queries:

```
[out:json];way[natural=coastline](49.93,-5.78,51.27,-2.95);out geom;
[out:json];way[highway~"^(motorway|trunk)$"](49.93,-5.78,51.27,-2.95);out geom;
```

**Handling.** 25-second timeout; HTTP errors, unexpected shapes and empty results are reported. Half-hour UTC stamps are converted to UK time, including summer time. Automated tests use real responses saved in `Resources/fixtures`; [api-run.json](../Evidence/api-run.json) records a live run. No rule in billing, tariffs or dispatch depends on a service being reachable.
