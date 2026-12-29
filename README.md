# sparkta2

**Interactive D3 maps + native non-map chart types from Stata, with chart pass-through to `sparkta` for anything else.**

`sparkta2` is a thin Stata dispatcher around these engines:

- A bundled **D3 v7 map engine** for `type(bivariate | choropleth | hexbin | points)`.
- A bundled **D3 v7 chart engine** for `type(donut | bar2 | line2 | divbar | barrace)`.
- Forwarding to **`sparkta`** by Fahad Mirza ([fahad-mirza/sparkta_stata](https://github.com/fahad-mirza/sparkta_stata)) for every other chart type (`bar`, `line`, `scatter`, `pie`, `violin`, `histogram`, ...). Install `sparkta` separately if you intend to use those.

> **Why `bar2` / `line2` and not `bar` / `line`?** sparkta draws `type(bar)` and `type(line)` with Chart.js and has its own multi-variable / `stat()` / `fit()` syntax. `sparkta2` passes those two names to sparkta, so do-files written for sparkta work unchanged. The versions drawn by the bundled D3 engine are named `bar2` and `line2`. They have the Export menu, `datatable`, and `animate`, and they take simpler input: `bar2` takes one numeric variable with `name()`, `line2` takes two (`y x`), and both accept an optional `over()`.

Map design borrows from Mike Bostock's Observable notebooks ([d3/bivariate-choropleth](https://observablehq.com/@d3/bivariate-choropleth), [mbostock/methods-of-comparison-compared](https://observablehq.com/@mbostock/methods-of-comparison-compared), [d3/zoom-to-bounding-box](https://observablehq.com/@d3/zoom-to-bounding-box)) and the D3 Graph Gallery ([hexbin map](https://d3-graph-gallery.com/graph/hexbinmap_geo_label.html), [background map](https://d3-graph-gallery.com/graph/backgroundmap_country.html)). `d3-hexbin` v0.2.2 is bundled (BSD 3-Clause, © Mike Bostock).

<img width="900" alt="Bivariate choropleth of 254 Texas counties: poverty rate against uninsured rate, with the 3x3 bivariate legend" src="assets/01_bivariate_choropleth.png" />

*The rates are random numbers for demonstration, not real county rates.*


## Status

Current version: **v0.8.19** (2026-12-27). Live demo gallery: https://ericabooth.github.io/Sparkta2_Example_Site/

Jump to [Install](#install), [Quick start](#quick-start), or the [Version history](#version-history) table at the end of this page. If you are upgrading from before v0.8.11, note that pages and charts now use a neutral look by default; see [Colors](#colors).

Bundled Texas geographies: 254 counties (with the 50 US states, DC, five territories, and a national outline as backdrop layers) and 1,018 NCES EDGE SY2025-26 school districts. The engine also accepts any TopoJSON or GeoJSON FeatureCollection you drop next to the ado files.


## Install

`sparkta2` requires Stata 17 or newer.

```stata
net install sparkta2, from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/") replace
discard
which sparkta2
help sparkta2
```

Note that Stata's `net install` only copies recognised extensions (`.ado`, `.sthlp`, and friends); the bundled D3 / TopoJSON / d3-hexbin assets need to be next to the ado files for `findfile` to find them.  The package handles this automatically: on the first map **or chart** call, `sparkta2_findfile` checks `adopath` for the assets and, if any are missing, downloads them from this repository into `sysdir PLUS/s/sparkta2/`.  Subsequent calls reuse the cached copies. Override the source with `global sparkta2_remote_base "<your URL or local path, with trailing slash>"` before the first call.

After an upgrade, `sparkta2` also checks that the two engine files belong to the installed version and replaces them if they do not. If you copied the assets into a project folder with `net get` under an earlier version, run `net get` there again with `replace`, or delete the old `.js` files; until then `sparkta2` uses the current copies in `sysdir PLUS/s/sparkta2/` and prints a note.

From v0.8.19, `sparkta2` also refreshes the geography files it downloaded. When a map uses a geography file (such as `texas_districts.geojson`) that `sparkta2` downloaded into `sysdir PLUS/s/sparkta2/` under an earlier release, `sparkta2` downloads that file once more and replaces the cached copy. A small stamp file next to the cached copy, named after it with `.version` added (`texas_districts.geojson.version`), records the release that downloaded it. A map file that you put in that folder yourself is left alone, unless it is the 1,016-district file that earlier releases downloaded. If the download fails, `sparkta2` keeps using the cached copy, prints a note, and tries again on the next map. A geography file in your working folder or anywhere else on the `adopath` is never replaced. To refresh the cache by hand instead, delete the files from `sysdir PLUS/s/sparkta2/`; the next map or chart downloads them again.

To place the assets yourself instead of waiting for the first-call download (on an air-gapped machine, say, or to pre-seed a shared install), `net get` them into the current directory:

```stata
net get sparkta2, from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/")
```

### For chart pass-through, also install `sparkta`

```stata
net install sparkta, from("https://raw.githubusercontent.com/fahad-mirza/sparkta_stata/master/ado") replace
```

Without `sparkta`, the map types (`bivariate`, `choropleth`, `hexbin`, `points`, `map`) and the sparkta2-native chart types (`donut`, `bar2`, `line2`, `divbar`, `barrace`) all work out of the box; only pass-through types (`bar`, `line`, `scatter`, ...) stop with an error that gives the address of the `sparkta` repository. Credit: `sparkta` is by [Fahad Mirza](https://github.com/fahad-mirza/sparkta_stata); `sparkta2` extends and builds on it.

### Verify

```stata
which sparkta2
help sparkta2
do https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/test_helpfile_examples.do
```

Run `net get` (above) first, so that the demo data are in the current folder. The third command then runs most of the examples in `help sparkta2` (1 to 7, 9a, 9b, 9d to 9j, and 10) and writes the pages to `sparkta2_helpfile_out/`. It skips examples 8 and 9, which need a school-district file that is not included, and example 10 if `sparkta` is not installed.

## Quick start

`net install` does not copy the county demo file, so read it from the repository. Its poverty and uninsured rates are random numbers for demonstration, not real rates.

```stata
import delimited using "https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/texas_county_demo.csv", varnames(1) clear stringcols(2)
destring fips poverty_rate uninsured_rate, replace force
label variable poverty_rate   "Poverty rate (%)"
label variable uninsured_rate "Uninsured rate (%)"

* Synthetic region and urban/rural variables for the filter dropdowns
* (the same ones test_helpfile_examples.do builds)
generate int region_n = mod(fips - 48000, 5)
label define regL 0 "North" 1 "East" 2 "South" 3 "West" 4 "Central"
label values region_n regL
generate byte urban = (poverty_rate < 18 & uninsured_rate < 18)
label define urbanL 0 "Rural" 1 "Urban"
label values urban urbanL

* Bivariate choropleth with the full UI
sparkta2 poverty_rate uninsured_rate,                       ///
    id(fips) name(county) type(bivariate) scheme(rdbu)      ///
    modes(bivariate|x|y|diff|ratio) comparable              ///
    filters(region_n urban) sliders(poverty_rate uninsured_rate) ///
    swapbutton download search offline                      ///
    title("Texas counties: poverty vs uninsured")           ///
    export("texas_bivariate.html")
```

The other examples below also use `median_income`, `life_expect`, and `pop_thou`; `test_helpfile_examples.do` in this repository builds them as synthetic demo variables. `help sparkta2` lists every option, including the border styling options `linecolor()`, `linewidth()`, `basemapcolor()`, and `basemapwidth()`.

## Colors

Every default is neutral. Pages use neutral ink, link, and background colors and the system font stack. Colors come from `scheme()`:

- Maps: `blues` by default (`rdbu` for `type(bivariate)`). Sequential, diverging, and bivariate names are listed in `help sparkta2`.
- Native charts: `type(donut)` defaults to `tableau10`, a neutral categorical palette of ten colors that is extended by interpolation past ten categories. `type(divbar)` defaults to `rdbu` and the other charts to `blues`. Pass `scheme(tableau10)` to `bar2`, `line2`, or `barrace` when the colors should mark categories.
- An unknown `scheme()` prints a note and the default is used.

`help sparkta2` also lists an internal house style (`tx2036style`). It is off by default, and you do not need it.

## Browser interactions: how each control maps back to Stata options

| In the browser | Stata option that produced it | What happens |
|---|---|---|
| Row of buttons at the top of the controls panel | `mode() modes()` | Click to switch the active mode among `bivariate / x / y / y - x (diff) / y / x (ratio)`. Only the active mode renders. |
| Multiple panels in a grid | `multiples` + `modes(…)` | Mode toggle is replaced by one SVG per allowed mode. Filters/sliders update all panels together. |
| Diverging diff palette | `comparable` (paired with `mode(diff)` or `modes(…|diff|…)`) | By default the difference map first rescales each measure to 0 to 1 over its range (the legend calls this a rank). `comparable` shows y minus x in the original units; use it only when x and y share units. |
| Dropdown(s) on the side panel | `filters(varlist)` | Each variable becomes a dropdown. Selecting a value dims (greys out) every county whose value differs. |
| Dual-handle slider(s) on the side panel | `sliders(varlist)` (numeric) | Each variable becomes a slider. Drag handles to dim counties whose value is outside the range. |
| Text input "Filter by name…" | `search` | Typing dims counties whose `name()` doesn't contain the substring (case-insensitive). |
| Map shows the data of a chosen set only | `counties(fips_list)` **or** `[if] [in]` | The data of excluded counties are not embedded; their shapes are drawn in light grey. Add `zoomto()` to fill the view with the chosen set. |
| Map auto-zooms to a region on load | `zoomto(fips_list)` | Auto-fits the projection to the bounding box of the listed features. |
| Drag to pan, wheel to zoom, click-a-county zooms in (choropleth and bivariate maps), dblclick resets | *default (no `nozoom`)* | On by default; a "Reset zoom" button also appears in the controls panel. |
| All zoom/pan disabled | `nozoom` | Useful for static slide exports. |
| "Swap axes (X ⇄ Y)" button | `swapbutton` | Flips X and Y in the bivariate / diff / ratio palettes. |
| Export menu (PNG, SVG, print to PDF) | `download` | The PNG is drawn at 2x and includes every panel in multiples mode. |
| Tooltip shows a labelled table of extra fields | `tooltipvars(varlist)` | Each listed variable becomes a row in the tooltip table; uses `variable label` if set. |
| Faded states/nation outline behind the focused features | `basemap` | Drawn underneath and stays visible at every zoom level. |
| Hex polygons over the map | `type(hexbin) hexradius() hexstat()` | Aggregates feature centroids or lat/lon points into hexagons; hover shows the bin's contents. |
| Circle marks at lat/lon | `type(points) lat() lon() pointsize()` | Each row becomes one circle. Used for ZIP centroids, addresses, or any point-level data. |
| Tab strip (or pill buttons) above the whole figure | `dashtab(varname)` + `dashtabstyle()` | One full figure per level of the variable; clicking a tab re-renders the entire map/chart with that tab's data and, with `dashtabgeo()`, its own geography. |
| "Layers" checkbox section | `overlays()` / `maplabels` / `rasterimage()` | Each overlay, the name labels, and the raster image get an independent on/off checkbox. |
| Labelled group outlines on top of the choropleth | `overlays(varname)` | The focused features are dissolved by the variable's value in the browser (topojson.merge) and drawn as named boundaries. |
| Image under the choropleth | `rasterimage() rasterbounds() rasteropacity()` | Georeferenced raster stretched between its projected corner coordinates; base64-embedded, offline-safe. |

## Data prep: getting your data into the right shape

Every map needs an `id` and at least one numeric measure to color by. Add a `name` variable for readable tooltips. Beyond that, prep needs differ by map type.

### Choropleth / bivariate (polygon types)

- `id()` must match the topojson's feature ids exactly after zero-padding to `idwidth()`. For Texas counties that's 5-digit FIPS; pass the numeric var and sparkta2 zero-pads, or pre-format with `tostring fips, replace force format("%05.0f")`.
- One row per feature. A duplicate id stops the command with r(459). Pre-aggregate with `collapse (mean) value, by(fips)`.
- Missing values render as grey (no data). Use `[if] !missing(value)` to drop them.

### Points (graduated symbols at lat/lon)

- `lat()` and `lon()` are required, in decimal degrees (WGS84). Drop missing-coord rows first: `drop if missing(lat) | missing(lon)`.
- `id()` can be ZIP, parcel id, or anything unique. Tooltips and the search box use `name()`, or `id()` if there is no `name()`.
- The chosen `layer()` (default `counties`) still renders underneath as a faded outline so points are drawn on top of a recognisable backdrop.

### Hexbin

Two modes:

- **With** `lat()` / `lon()`: each row is one point and the hex aggregation runs over the lat/lon set. Used for ZIP-level data.
- **Without** `lat()` / `lon()`: the engine uses the centroid of each `layer()` feature, joined to the data row by `id()`. Used for county-level hex maps.

`hexstat()` chooses the aggregator: `mean` (default), `sum`, `median`, `count`, `min`, `max`. `count` is useful for pure-density maps.

### Categorical filters and labelled numerics

`filters(varlist)` accepts a string variable or a numeric variable with a value label. Apply `label define` + `label values` to your category codes BEFORE calling sparkta2; the dropdown displays the value label, not the raw number. Unlabelled numerics show as raw integers.

### Sliders

`sliders(varlist)` requires numeric variables. Range is auto-set from the variable's min/max. Constant variables (span 0) produce a single-point slider; cap and clip beforehand if needed.

### Tooltipvars

`tooltipvars(varlist)` accepts string, labelled-numeric, or plain numeric. Set a `variable label` on each var so the tooltip row gets a readable left column. Plain numerics are auto-formatted as comma-separated with 2 decimal places (0 decimals when abs ≥ 1000, and two significant digits below 0.01).

### Sanity checks before plotting

```stata
assert !missing(fips)            // every row has an id
isid fips                        // one row per feature for choropleth/bivariate
tab region_n, missing            // verify filter categories aren't all missing
summarize lat lon                // decimal degrees, not radians
```

## Working outside Texas

`sparkta2` is Texas-centric in defaults, but the engine is geography-agnostic. To map other places, use another layer of the bundled file or add a new geography.

### 1. Use the bundled topojson at a different layer

`texas_counties.topojson` contains these layers:

| `layer()` | Features | Id format | `idwidth()` |
|---|---|---|---|
| `counties` (default) | 254 Texas counties | 5-digit FIPS | 5 |
| `states` | 56 features: the 50 states, DC, and five territories | 2-digit FIPS | 2 |
| `nation` | 1 US outline (no data attached) | — | — |

So an all-US 50-state choropleth needs **no new data file**: supply 2-digit state FIPS in `id()` and pass `layer(states) idwidth(2)`. Examples 6 and 7 in the help file (and #19, #20 in `test_sparkta2_map.do`) do exactly this.

### 2. Add a new geography

Put a `<geo>_counties.topojson` (TopoJSON) or a `<geo>.geojson` (GeoJSON FeatureCollection) in the working folder, in a folder on the adopath, or in `PLUS/s/sparkta2/`, where sparkta2 keeps its map files, and pass `geo(<geo>)`. Standard pipeline for a TopoJSON file:

1. Source a shapefile (US Census TIGER for US geographies; [Natural Earth](https://www.naturalearthdata.com/) or [GADM](https://gadm.org/) for international).
2. Convert to TopoJSON with [mapshaper](https://mapshaper.org) (has a GUI: drop the shapefile, "Export" as TopoJSON, pick quantization 1e5) or [topojson-server](https://github.com/topojson/topojson-server).
3. In mapshaper, set the **id** attribute on each feature to whatever you'll pass in `id()` (e.g., `GEOID` for US Census features). Pre-pad it to the width you'll use with `idwidth()`.
4. Save as `<geo>_counties.topojson` next to `sparkta2_engine.js`, then re-run `adopath ++ "<that dir>"`.

If you want a custom basemap, include `states` (admin1/regions) and `nation` (country outline) objects in the same topojson; `basemap` will pick them up automatically.

## Projection: Texas-tuned Albers and how to override it

sparkta2 picks one of three projection presets by default and exposes the d3 projection settings (`rotate`, `parallels`, `center`) for fine control. The Texas preset draws the top edge of the panhandle flat. The tilt you see can differ with `geo()`, `layer()`, and the sparkta2 version. This section explains why and how to change it.

### Defaults and what they look like

| `geo()` / `layer()` | preset | rotate | parallels | center |
|---|---|---|---|---|
| `geo(texas)`, `geo(texas_districts)`, and other files whose name starts with `texas_` or `tx_` | **albers_tx** | `[101.5, 0]` | `[27.5, 36.5]` | `[0, 31.5]` |
| `geo(us)` *or any* `layer(states\|nation)` | **albers_usa** | composite (AK/HI insets) | composite | composite |
| any other `geo()` | an Albers projection centered on the file's own features; **albers_usa** if the file spans 40 degrees of longitude or 25 of latitude or more | from the file | from the file | from the file |

`albers_tx` is a Texas-tuned d3.geoAlbers: a single non-composite Albers conic with parameters chosen so the panhandle top edge renders horizontally flat. `albers_usa` is d3's composite that draws AK and HI as insets and centers CONUS near Kansas; it's the right call for multi-state maps but renders Texas-only viewports with a noticeable downward lean on the panhandle's top edge.

### Settings and the lean of the panhandle

| Settings | Rotate | Parallels | Lean of the panhandle's top edge |
|---|---|---|---|
| `projection(albers_usa)` | composite, `[96, 0]` for the contiguous states | `[29.5, 45.5]` | about 3.3° |
| `projection(albers_tx) rotate(99) parallels(27.5 35.5)` | `[99, 0]` | `[27.5, 35.5]` | about 1.3° |
| `projection(albers_tx)`, the default for Texas files | `[101.5, 0]` | `[27.5, 36.5]` | 0.0° |

### The geometry

In an Albers conic, lines of constant latitude render as **circular arcs centered on the cone apex**, not as straight horizontal lines. Two settings control whether any given latitude line slopes on the rendered map:

1. The **central meridian** (set by `rotate(λ)`) determines where the arc peaks. For the arc between two endpoints to render as a horizontal chord, the central meridian must be at the **longitudinal midpoint** of those endpoints.
2. The **standard parallels** (set by `parallels(φ1 φ2)`) mark where the projection is conformal (zero N-S distortion). Placing a parallel exactly at the latitude you want to render flat makes that latitude line conformal.

The Texas panhandle's top edge runs from `103°W` to `100°W` at `36.5°N`. Midpoint: **`101.5°W`**. Latitude: **`36.5°N`**. Those are the `albers_tx` values, which is why the panhandle renders flat.

### Trade-off

With the central meridian at `101.5°W`, longitude lines in **East Texas** tilt slightly more from vertical than with `rotate(99)`: Sabine Pass (`93.5°W`) is 8° east of the central meridian instead of 5.5°. At Texas scale this is visually negligible, but if you place an `albers_usa` map of Texas next to an `albers_tx` one, East Texas counties look slightly rotated.

If a flat panhandle isn't important to your use case (you want minimal shear across the whole state, or you're matching another atlas), use one of the settings below.

### Other settings

```stata
* Less shear in East Texas; the panhandle leans about 1.3° (the default in v0.6.1 to v0.7.7):
sparkta2 ..., geo(texas) projection(albers_tx) rotate(99) parallels(27.5 35.5)

* The d3 composite with AK/HI insets; the panhandle leans about 3.3° (the default before v0.6.1):
sparkta2 ..., geo(texas) projection(albers_usa)

* Use plain Albers with your own tuning (no Texas-specific defaults):
sparkta2 ..., projection(albers) rotate(99) parallels(27.5 35.5) center(0 31.5)

* Use Mercator (web-tile interop; Texas gets a slight upward bulge above ~30°N):
sparkta2 ..., projection(mercator)
```

### Why your map might look tilted differently

If your panhandle top is not flat, or is tilted differently from what's shown here, check in order:

1. **`geo()` value.** `geo(texas)` and other Texas files (`texas_districts`, or any name starting `texas_` or `tx_`) pick `albers_tx`; `geo(us)` picks `albers_usa`; any other geography picks an Albers projection centered on its own features (`albers_usa` in versions before v0.8.13).
2. **`layer()` value.** `layer(states|nation)` overrides the geo default and forces `albers_usa`, so `geo(texas) layer(states)` is using the composite, not the Texas-tuned preset.
3. **Explicit `projection() / rotate() / parallels() / center()`** you've passed. These take precedence over the preset defaults.
4. **Installed version.** Versions before v0.6.1 used `albers_usa` for every map, and v0.6.1 to v0.7.7 used `albers_tx` with `rotate(99) parallels(27.5 35.5)`. Every sparkta2 map call prints a line like `[sparkta2 v0.8.19]` in the Stata Results window; that is the running version.

## More examples

### County bivariate, full UI

```stata
sparkta2 poverty_rate uninsured_rate,                          ///
    id(fips) name(county) type(bivariate) scheme(rdbu)         ///
    modes(bivariate|x|y|diff|ratio) comparable                 ///
    filters(region_n urban) sliders(poverty_rate uninsured_rate) ///
    tooltipvars(median_income life_expect)                     ///
    swapbutton download search offline                         ///
    title("Texas counties: poverty vs uninsured")              ///
    export("01_bivariate.html")
```

### Small multiples: three modes side by side

```stata
sparkta2 poverty_rate uninsured_rate,                          ///
    id(fips) name(county) type(bivariate)                      ///
    modes(bivariate|diff|ratio) multiples comparable           ///
    filters(region_n) width(1300) height(620) offline          ///
    export("02_multiples.html")
```

### Subset to specific counties + auto-zoom

```stata
local big8 "48201 48029 48113 48439 48453 48141 48215 48085"
sparkta2 poverty_rate uninsured_rate,                          ///
    id(fips) name(county) type(bivariate)                      ///
    counties("`big8'") zoomto("`big8'")                         ///
    tooltipvars(median_income pop_thou) download offline       ///
    export("03_big8.html")
```

### Hexbin

```stata
sparkta2 poverty_rate,                                         ///
    id(fips) name(county) type(hexbin) scheme(viridis)         ///
    hexradius(22) hexstat(mean) download offline               ///
    title("Mean poverty rate per hex")                         ///
    export("04_hexbin.html")
```

<img width="900" alt="Hexbin aggregation of Texas counties, shading each hex by the mean poverty rate of the counties it covers" src="assets/03_hexbin.png" />

*The rates are random numbers for demonstration, not real county rates.*

### Basemap

```stata
sparkta2 poverty_rate uninsured_rate,                          ///
    id(fips) name(county) type(bivariate) basemap              ///
    modes(bivariate|x|y|diff|ratio) comparable offline         ///
    export("05_basemap.html")
```

### US 50-state choropleth (works outside Texas)

```stata
* user data: 2-digit string state_fips + numeric value pop_mil
sparkta2 pop_mil,                                              ///
    id(state_fips) name(state_name) geo(texas)                 ///
    layer(states) idwidth(2)                                   ///
    type(choropleth) scheme(blues) download                    ///
    tooltipvars(gdp_thou)                                      ///
    title("US state population")                               ///
    width(1200) height(720) offline                            ///
    export("06_us_states.html")
```

### US 50-state bivariate (same layer, two measures)

```stata
sparkta2 pop_mil gdp_thou,                                     ///
    id(state_fips) name(state_name) geo(texas)                 ///
    layer(states) idwidth(2)                                   ///
    type(bivariate) scheme(rdbu)                               ///
    modes(bivariate|x|y|diff|ratio) swapbutton download        ///
    width(1200) height(720) offline                            ///
    export("07_us_states_bivariate.html")
```

### District choropleth on the bundled NCES boundaries

The package includes the district boundaries; the district data file (`NCES_EDGE_Texas_District_Map.dta`) is not included, so bring your own district-level data keyed on the 7-digit NCES LEAID.

```stata
use "NCES_EDGE_Texas_District_Map.dta", clear
destring intptlat intptlon, replace force
generate float frpl_pct100 = frpl_pct * 100
sparkta2 frpl_pct100 students_per_teacher,                     ///
    id(leaid) name(name) geo(texas_districts) idwidth(7)       ///
    type(bivariate) scheme(rdbu)                                ///
    filters(sdtyp) sliders(frpl_pct100 student_count)          ///
    tooltipvars(student_count teacher_fte school_count)        ///
    download search offline                                     ///
    export("08_districts_bivariate.html")
```

### District hexbin (centroids from `intptlat` / `intptlon`)

```stata
sparkta2 frpl_pct100,                                          ///
    id(leaid) name(name) geo(texas_districts) idwidth(7)       ///
    type(hexbin) lat(intptlat) lon(intptlon)                   ///
    hexradius(20) hexstat(mean) scheme(viridis) offline        ///
    export("09_districts_hexbin.html")
```

### Chart pass-through to sparkta

```stata
* sparkta 3.6.1 style: the chart type first
sparkta2 scatter poverty_rate uninsured_rate, fit(lfit) fitci
sparkta2 bar poverty_rate uninsured_rate, over(region_n) stat(mean)

* classic style: type() as an option (still works)
sparkta2 poverty_rate uninsured_rate, type(scatter) fit(lfit) fitci
```

`type(coefplot)`, `type(eventstudy)`, and `type(marginsplot)` need sparkta 3.6.0 or later. sparkta 3.6.1 (GitHub, October 2026) changed its syntax so the chart type is the first word (`sparkta scatter y x`); the SSC release and earlier versions use `type()`. `sparkta2` accepts either form for every type, reads the installed sparkta's version, and writes the call the way that version expects, so one do-file runs with both. It also translates the renamed box and violin types (`hbox` and `hboxplot`, `hviolin` and `hviolinplot`). A call with no type goes to sparkta's default bar chart. `type(donut)` stays the sparkta2 D3 donut unless you add a sparkta-only donut option (`cutout()`, `rotation()`, `circumference()`, `sliceborder()`, `hoveroffset()`, `pielabels`) or `over()` without `name()`. To force one syntax: `global sparkta2_sparkta_syntax new` (or `old`).

## Features in detail

Each part below describes one feature. `help sparkta2` lists every option, and the [Version history](#version-history) table shows the release in which each feature first appeared.

![Jenks-classified county choropleth with variable-label legend, north arrow, zoom-aware miles scale bar, and independently styled overlay layers (navy regions, gray state lines, dashed orange key-county spotlight)](assets/sparkta2_v081_preview.png)

*One map with several of these options: `classes(jenks)` sets the cuts in the legend, which takes its title from the variable label. `northarrow` and `scalebar` add the arrow and the miles bar. The three overlay layers have their own `overlaycolors()`, `overlaywidths()`, and `overlaydash()`. `linecolor()` and `linewidth()` draw the slate county borders over a backdrop styled with `basemapcolor()`, and `downloadpos(below)` places the Export menu at the bottom right. The rates are random numbers for demonstration, not real county rates.*

### Native chart types

The bundled D3 chart engine (`sparkta2_chart_engine.js`, called by `sparkta2_chart.ado`) draws these chart types:

- `type(donut)`: a ring chart with one slice per row. The center label shows the total. The slices are shares of a total, so the values must be non-negative with a positive sum.
- `type(bar2)`: vertical or horizontal bars, with an optional `over()` for grouped or `stacked` (plus `normalize`) variants. Negative values are drawn from a zero line; in a stack, positive values go up (or right) and negative values down (or left). With `normalize`, each value is a share of the sum of the absolute values in its stack. Without `over()`, a diverging `scheme()` such as `rdbu` colors the bars by sign. `directlabels` prints the value on each bar in every layout. The `over()` legend wraps onto extra rows; after six rows it ends with the number of groups left, such as "+4 more".
- `type(line2)`: one line per level of `over()`, with `y x` input and a smoothed (monotone) curve. The vertical axis includes zero, and a zero line is drawn when the values have both signs. `xlabel()` titles the horizontal axis and `ylabel()` the vertical axis. Years on an axis are shown without a thousands separator.
- `type(divbar)`: a Pew-style diverging stacked bar for Likert and other survey items. The bars are horizontal, long item text wraps in the left margin, a zero line marks the center, percentages are printed inside the segments, a net favorability column stands on the right, and there is no bottom axis by default. The input is long: `name(item) level(response) <share>`, with `levelorder()` to fix the order of the responses.
- `type(barrace)`: an animated bar chart race over `time()`, with a play, pause, and replay button.

To draw a chart with the bundled engine in place of sparkta, change `type(bar)` to `type(bar2)` or `type(line)` to `type(line2)` and give the simpler input described at the top of this page. Example 9i in `help sparkta2` draws the same nine Likert items three ways: a `divbar` with the full distribution, a `bar2` with the share who agree, and a `bar2` with net favorability.

<img width="900" alt="A sparkta2-native line2 chart of three series over time, drawn by the bundled D3 chart engine" src="assets/04_line2_chart.png" />

*The three series are made-up numbers for demonstration.*

### Class breaks: `classes()` and `breaks()`

`classes(quantile|jenks|equal|std)` picks how map values are grouped: quantiles (the default), Fisher-Jenks natural breaks, equal intervals, or steps of one standard deviation centered on the mean. `breaks(12 16 20 24)` sets the cutpoints yourself on a map of one measure; the number of classes is the number of cuts plus one. Both apply to the x and y modes of a choropleth and to hexbin values, and `classes()` also sets both axes of a bivariate map. The diff and ratio modes keep their symmetric diverging scales. The legend shows the cut values, so readers can see where each class starts and ends.

### Zeros and missing values: `zeroneutral` and `zerolabel()`

For a variable where an exact zero means "none" (installed capacity, say), `zeroneutral` draws zeros in neutral grey, computes the class breaks from the positive values, and adds a legend key labeled by `zerolabel()` (default `Zero`, or `Zero in both` on a bivariate map). Use it for a variable that is never negative, because negative values all fall in the lowest class. It is off by default, so zeros and negative values are classified like any other value.

Missing values draw in grey as no data and are left out of the class breaks. On a hexbin map, points with a missing value are left out of the hexagons.

`nodatalabel(text)` adds a key with that text to the sequential legend while the map shows a grey shape or point (missing value) or, with no filter, slider, or search active, a pale shape that has no data row. A label too long for the space beside the map is shortened, with the full text on hover. Without the option the legend has no such key. When `zeroneutral` is on, its key comes first, directly below the color classes.

### Labels and titles

`xlabel()` and `ylabel()` default to the variable label, and to the variable name if there is no label, so legends, mode buttons, and tooltips show "Poverty rate (%)" without extra options. Among the native charts, only `line2` draws axis titles. Category, group, level, and tab labels, and `title()`, `subtitle()`, and `note()`, show text exactly as typed, including `$`, `&`, and `<`. In a do-file, type a dollar sign that stands before a letter as `\$`, as in `title("Revenue (\$M)")`, because Stata reads `$M` as a global macro.

### Scale bar, north arrow, and borders

`scalebar` draws a miles bar with a round length (1, 2, or 5 times a power of 10) at the bottom left of the map and recomputes it as you zoom. `northarrow` adds an arrow at the top left. Under a rotated conic projection, north is exact only at the central meridian.

`linecolor()` and `linewidth()` set the borders between features, and `basemapcolor()` and `basemapwidth()` set the outline that `basemap` draws. Any CSS color works.

### `overlays()`: layers with checkboxes

```stata
* Comptroller-region outlines + state lines on top of a county choropleth
sparkta2 poverty_rate, id(fips) name(county) type(choropleth) ///
    overlays(region_n states) maplabels export(overlay.html) offline
```

Each token becomes a checkbox in the **Layers** section of the controls panel. A token that names a TopoJSON *object* (`states`, `nation`, or any object in a custom file) draws that object's boundaries above the data layer. Upper and lower case do not matter unless two objects differ only in case. A token that is neither a variable nor an object in the file prints a note. A token that names a *variable in your data* dissolves the focused features by the variable's value in the browser (`topojson.merge`) and draws the outline of each group with the group name at its centroid. This works like a dissolve in QGIS, without an extra shapefile or GIS software. The checkbox label is the variable label. A variable that is filled in for only a few features outlines just those features, which marks a set of key counties, for example.

`overlaycolors()`, `overlaywidths()`, and `overlaydash(solid|dashed|dotted)` take one value for all overlays or one per `overlays()` token, in order. Line widths and dash patterns keep their on-screen size while you zoom, and group labels take the color of their overlay.

On a GeoJSON geography such as `texas_districts.geojson`, a variable token works too. The file has no shared arcs to merge, so the outline is made with an SVG mask in place of a dissolve. An object token (`states`, `nation`) needs a TopoJSON file that has that object; on a GeoJSON geography `sparkta2` prints a note and leaves the token out.

### `maplabels`: feature name labels

`maplabels` prints each feature's `name()` at its centroid with a white halo. A checkbox in the Layers section turns the labels on and off, and they keep the same on-screen size while the map zooms, as in most web maps. `labelsize(#)` sets the size (default 9). The labels are practical for up to a few hundred features; for the 1,018-district layer, leave them off or draw a subset.

### `rasterimage()`: an image under the data layer

Give `rasterimage()` a PNG, JPG, GIF, or WebP file and `rasterbounds(west south east north)` in decimal degrees. The image is embedded in the HTML as base64 text, so the page is still one self-contained file. It is drawn under the data layer at the opacity in `rasteropacity()` (default 0.75) and has its own Layers checkbox, named by `rasterlabel()`. Use it for satellite composites, scanned maps, and model surfaces, such as a Google Earth Engine export for the counties you are mapping.

1. **Projection.** The image is stretched between its projected northwest and southeast corners. Under `projection(mercator)` that is exact, because web imagery is Web-Mercator. Under the default Texas-tuned Albers the lines of latitude bend while the image pixels stay straight, so the alignment drifts toward the edges of a large map (a few km at Texas scale). Use `projection(mercator)` when the alignment matters. `sparkta2` does not reproject the image itself.
2. **Tile basemaps (the leaflet look) are a different feature.** Tiles need a tile server when the page is viewed, so the page would not work offline, and they also need a Web-Mercator projection, zoom-level tile math (d3-tile), and an attribution line. An opt-in `basemap(tiles)` mode is on the [roadmap](#roadmap-where-sparkta2-goes-next-vs-leaflet--qgis-style-web-mapping) and is not part of the current version.
3. **File size.** Base64 text is about 4/3 the size of the image. `sparkta2` prints a note above 2 MB and stops with an error above 20 MB. Reduce the image first; a JPEG 1,200 pixels wide at quality 70 is typically 150 to 400 KB, which is enough under a choropleth.
4. **Python.** Stata's built-in Python encodes the image (standard library only), and only for calls with `rasterimage()`. The rest of the package does not use Python.

### `dashtab()`: one full figure per tab

```stata
* One HTML file: a Counties tab and a School-districts tab, each its own geography
sparkta2 poverty_rate, id(geoid) name(name) type(choropleth)      ///
    dashtab(level) dashtabgeo(texas|texas_districts) dashtabidwidth(5 7) ///
    export(county_vs_district.html) offline
```

Stack your aggregation levels long (one `level` variable, one id column), and `dashtab(level)` splits them into tabs. The whole figure is drawn again for each tab, with its own data, geography, class breaks, and filters. `over()` makes subgroups inside one chart, `by()` in sparkta makes small multiples, and `dashtab()` puts entirely different figures behind tabs.

The `dashtab()` variable is a string or a labeled numeric variable with 2 to 10 levels. The tabs follow `levelsof` order and take their names from the value labels. `dashtabstyle(buttons)` draws the tab bar as pill buttons. A geography that several tabs use is embedded once.

For chart types passed to sparkta, `dashtab()` stops with an error, because sparkta draws those pages itself. Draw one file per level and combine the files with a tabbed dashboard: `sparkta2_dashboard, files(...) titles(...) tabs export(...)`. It shows a tab bar and one section at a time in place of one long page. Each iframe loads when it is first needed and keeps its state when you switch tabs.

### Export menu, data table, and animation

- `download` adds an Export menu with **PNG**, **SVG**, and **Print to PDF…** (the browser's print dialog, with a print style that hides the controls panel and the tooltip).
- `downloadpos(side | below | none)` keeps the menu in the side panel, moves it to a right-aligned footer under the chart, or hides it. With `below` and no other controls, the page leaves out the 240-pixel side panel. On a map, also add `nozoom`. This is useful for narrow embeds and single figures.
- `datatable` adds **Download CSV** (every row of the map or of the open tab, including `tooltipvars()`; the `id()`, `name()`, `lat()`, and `lon()` columns are named id, name, lat, and lon, and the others keep their Stata names) and **View data table** (a scrollable table under the chart with the rows that pass the active filters, sliders, and search).
- `animate` fades the features in over about 450 ms, with a small delay from one feature to the next, when the chart scrolls into view. It runs once.

### Long category labels: `wraplabel()` and `gutterwidth()`

`wraplabel(auto | on | off)` sets how category names are shown on horizontal `bar2` charts and on `divbar`; `wrap` and `truncate` are synonyms for `on` and `off`. `auto` (the default for `bar2`) wraps the names when the longest has more than about 28 characters, `on` (the default for `divbar`) always wraps, and `off` keeps each name on one line and ends a long one with an ellipsis. `gutterwidth(#)` sets the width of the left margin in pixels. All three `wraplabel()` settings work with and without `over()`.

### Pages inside other pages: iframe height

Every page that `sparkta2` draws itself reports its height to the page around it, with `window.parent.postMessage({type:'sparkta2-resize', height: H}, '*')`, when it loads and whenever elements are added or removed. Pages built by `sparkta2_dashboard` and the webdoc2 demo listen for that message, set each iframe to the reported height, and turn its scroll bar off.

If you use the listener from the webdoc2 demo in your own page, add the attribute `data-skip-resize="1"` to an iframe that it should leave alone. sparkta (Chart.js) pages need it, because they do not report their height; the iframe then keeps its declared height and a scroll bar. Pages built by `sparkta2_dashboard` do not check this attribute. For a sparkta page there, set `heights()` large enough.

### TopoJSON and GeoJSON geographies

The engine reads a TopoJSON file (with `objects`) or a GeoJSON `FeatureCollection` (with `features`). [Working outside Texas](#working-outside-texas) explains how to add one. The map is always fitted to the focused layer, and `basemap` is drawn beneath it.

`texas_districts.geojson` has the boundaries of 1,018 Texas school districts, built from the NCES EDGE SY2025-26 shapefile and simplified (Douglas-Peucker) to 1.4 MB. Before v0.8.19 the file had the 1,016 districts of SY2024-25; the new file adds Boys Ranch ISD (4811040) and Randolph Field ISD (4836450). Use `geo(texas_districts) idwidth(7)` with 7-digit LEAID ids. `test_sparkta2_nces.do` runs `sparkta2` on school districts; it needs a district data file (`NCES_EDGE_Texas_District_Map.dta`), which is not included.

### Files, folders, and number formats

`sparkta2` copies the engine and map files into the page byte by byte in Mata, without the operating system's shell, so folder names with spaces (OneDrive or Google Drive, for example) and forward slashes work on Windows, macOS, and Linux. A missing file stops with an error. Numbers in the page use a period as the decimal point under any `set dp` setting, and values are written with 15 significant digits.

## Folder layout

The repository is flat: the package files and the developer test files are side by side at the top level. `net install` copies only the files listed in `sparkta2.pkg`.

```
sparkta2-stata-public/
├── sparkta2.ado                  # dispatcher (forwards non-map/non-chart types to sparkta)
├── sparkta2_version.ado          # the one place the version number lives
├── sparkta2_map.ado              # map command
├── sparkta2_chart.ado            # native chart command (donut, bar2, line2, divbar, barrace)
├── sparkta2_dashboard.ado        # combine maps + charts -> one page (scroll or tabs)
├── sparkta2_findfile.ado         # locate engine + map assets (downloads missing ones)
├── sparkta2_writehtml.ado        # map HTML assembler (emits sparkta2-resize postMessage)
├── sparkta2_chart_writehtml.ado  # chart HTML assembler (emits sparkta2-resize postMessage)
├── sparkta2_embedjs.ado          # <script>…</script> wrapper
├── sparkta2_appendfile.ado       # byte-for-byte file embedder (Mata)
├── sparkta2_streamfile.ado       # line-by-line file stream (not called by the current version)
├── sparkta2_open.ado             # cross-platform browser open
├── sparkta2_engine.js            # D3 map engine
├── sparkta2_chart_engine.js      # D3 chart engine
├── sparkta2.sthlp                # Stata help
├── sparkta2.pkg, stata.toc       # net install manifest
├── d3.min.js, topojson-client.min.js, d3-hexbin.min.js
├── texas_counties.topojson       # 254 TX counties; 50 US states, DC, and five territories; nation
├── texas_districts.geojson       # 1,018 NCES EDGE SY2025-26 school districts
├── texas_county_demo.csv         # made-up demo data (fips, county, poverty_rate, uninsured_rate)
├── test_sparkta2_v080.do         # regression battery (not in the package)
├── test_sparkta2_enginecheck.do  # engine version check after an upgrade (not in the package)
├── test_sparkta2_georefresh.do   # cached map file downloaded again after an upgrade (not in the package)
├── test_sparkta2_barlabels.do    # value labels on every bar layout (not in the package)
├── test_sparkta2_geojson.do      # overlays and default projection on GeoJSON geographies (not in the package)
├── test_helpfile_examples.do     # runs most of the `help sparkta2` examples (not in the package)
├── test_sparkta2_map.do          # county-level + US-state examples (not in the package)
├── test_sparkta2_nces.do         # school-district examples; needs your own district data
├── test_sparkta2_in_webdoc2.do   # webdoc2 demo (maps + charts + sparkta forwards)
├── build_texas_districts_geojson.py  # builds a district GeoJSON from an NCES EDGE shapefile (see its notes)
├── assets/                       # pictures shown on this page
├── LICENSE
└── README.md
```

## Roadmap: where sparkta2 goes next vs leaflet / QGIS-style web mapping

sparkta2's lane is deliberate: **one Stata command → one dependency-free HTML file** that works offline (with the `offline` option), emailed, or dropped on GitHub Pages. Leaflet is a JS library you program; QGIS is a GIS you operate; sparkta2 is a *figure command*. The features below would close the most-noticed gaps without leaving that lane, roughly ordered by value-for-effort:

1. **Opt-in tile basemap mode**, `basemap(tiles)`: d3-tile + a Carto/OSM tile URL, forcing `projection(mercator)`, online-only by definition, with attribution baked in. This gives the leaflet look for cases where offline use doesn't matter. (The notes under [`rasterimage()`](#rasterimage-an-image-under-the-data-layer) say why this is separate.)
2. **GeoJSON export button**: an Export-menu item that downloads the focused layer *with the joined data values* as GeoJSON, so a sparkta2 map round-trips into QGIS/geopandas for print cartography.
3. **Linked small multiples**: shared hover/zoom across `multiples` panels (d3 event bus; the panels already share state).
4. **Fullscreen button**: a one-line `requestFullscreen` call, useful for any embedded map.
5. **Vector simplification at build time**: optional Douglas-Peucker via topojson-simplify when a custom TopoJSON is oversized, keeping single-file outputs light.
6. **PMTiles/vector-tile reading is the anti-goal**: it requires servers and toolchains; if a project needs it, it needs leaflet, and that's fine.

## Returned values

Maps and native charts:

- `r(export)`: path of the written HTML
- `r(type)`: resolved map or chart type
- `r(geo)`: resolved `geo()` (maps only)
- `r(n_rows)`: number of data rows actually written (summed across tabs with `dashtab()`)
- `r(n_tabs)`: number of tabs rendered (1 without `dashtab()`)

`sparkta2_dashboard` returns `r(export)`, `r(layout)` (`tabs` or `scroll`), and `r(n_files)`. Types passed to sparkta return whatever sparkta returns.

## Version history

| Version | Date | Added or changed |
|---|---|---|
| 0.8.19 | 2026-12-27 | Maps take `nodatalabel(text)`, which adds a legend key for grey shapes (missing value) and pale shapes with no data row; without it the legend is unchanged. The bundled `texas_districts.geojson` is now the NCES EDGE SY2025-26 file (1,018 districts; the earlier file had 1,016). After the upgrade, `sparkta2` replaces the engine files and downloads again, once, a map file it had downloaded into `sysdir PLUS/s/sparkta2/` under an earlier release, so the new district file replaces the old one (`sparkta2_findfile` 0.7.0). |
| 0.8.18 | 2026-12-27 | `export()` stops if its path is the dataset in memory or a file that the command reads, and a repeated `id()` stops the command with a message. Notes name repeated bars, levels missing from `levelorder()`, and negative values in `divbar` and `barrace`. `bins()` draws a full palette for 2, 4, and 5 bins, `type(divbar)` takes the diverging `scheme()` names, `tooltipvars()` also works on stacked bars and `divbar`, `line2` legends wrap, and difference and ratio legends list the largest value first. Numeric categories, filters, and small values show more digits. The `export()` path may contain a dollar sign. |
| 0.8.17 | 2026-12-25 | `bar2` with `stacked` draws negative values below (or left of) a zero line, and `wraplabel()` also works with `over()`. `layer()`, `dashtablayer()`, and `overlays()` accept object names with capital letters, and a name that the map file does not have prints a note. `sliders()` skips a variable with no values. `zoomto()` places the chosen features beside the legend, and saved PNG and SVG maps keep the border and label styles. |
| 0.8.16 | 2026-12-25 | `filters()`, `sliders()`, and `search` redraw the marks on `type(points)` and `type(hexbin)` maps. A diverging bar chart with an even number of levels splits between the two middle ones, `centerlevel()` ignores case, and segment labels turn dark on pale colors. |
| 0.8.15 | 2026-12-24 | `over()`, `name()`, `cutout()`, and the other sparkta options also work with `export()`. The bivariate legend now places its nine colors as the map does and wraps long axis labels, and the `line2` hover names each value by its own axis. |
| 0.8.14 | 2026-11-14 | Missing map values now draw grey as no data and are left out of the class breaks and the hexagons, so legend cutpoints can differ from earlier versions when the data have missing values. |
| 0.8.13 | 2026-11-12 | `overlays()` with a variable also outlines its groups on GeoJSON geographies such as `texas_districts`. The default projection now follows the geography: Texas files use the Texas-tuned projection, and other custom geographies use one centered on their own features. |
| 0.8.12 | 2026-11-10 | `sparkta2` checks that the two engine files match the installed version, downloads the current ones when they do not, and prints a note. |
| 0.8.11 | 2026-11-09 | The default look is now neutral, and the house style is opt-in. `bar2` draws negative values from a zero line, values are written with 15 significant digits, `sparkta2_dashboard` takes paths with spaces, and pages work under `set dp comma`. |
| 0.8.10 | 2026-11-09 | Labels, titles, subtitles, and notes show text exactly as typed, including `$`, `&`, and `<`. `type(donut)` requires non-negative values with a positive sum. |
| 0.8.9 | 2026-11-09 | `sparkta2` leaves `r()` and `e()` unchanged, so `marginsplot`, `eventstudy`, and `matrix(r(table))` work after `margins`. Relative `export()` paths are passed to sparkta in full. |
| 0.8.8 | 2026-11-09 | Works with sparkta 3.6.1, where the chart type is the first word, and with the older `type()` syntax. Either form is accepted for every chart type. |
| 0.8.7 | 2026-11-09 | `zeroneutral` and `zerolabel()` draw exact zeros in neutral grey with their own legend key; without them, maps now classify zeros like any other value. Named color schemes extend past nine categories. |
| 0.8.6 | 2026-11-08 | Maintenance release. |
| 0.8.5 | 2026-09-21 | `line2` now takes its default axis titles from the variable on each axis: the second variable for the horizontal axis and the first for the vertical. |
| 0.8.4 | 2026-09-21 | `line2` draws axis titles from `xlabel()` and `ylabel()`, and years on the axis show without a thousands separator. |
| 0.8.3 | 2026-09-21 | `line2` extends its vertical axis below zero for negative values and draws a zero line. Repository moved to github.com/ericabooth. |
| 0.8.2 | 2026-08-12 | `linecolor()`, `linewidth()`, `basemapcolor()`, and `basemapwidth()` style the feature borders and the backdrop outline. |
| 0.8.1 | 2026-08-12 | `classes()` and `breaks()`; `scalebar` and `northarrow`; colors, widths, and dash patterns for each overlay. Legends and axes read variable labels. |
| 0.8.0 | 2026-08-11 | `dashtab()` tabs, `overlays()` layers, `maplabels`, `rasterimage()`, the `tabs` option of `sparkta2_dashboard`, and `directlabels` on every bar layout. |
| 0.7.9 | 2026-08-11 | Chart types find their engine through the same lookup as maps, and `global sparkta2_remote_base` sets another download source. |
| 0.7.8 | 2026-06-26 | The Texas projection now draws the panhandle's top edge flat. See [Projection](#projection-texas-tuned-albers-and-how-to-override-it). |
| 0.7.7 | 2026-06-26 | Pages report their height, so a parent page can size each iframe to fit. |
| 0.7.3 | 2026-06-26 | `wraplabel()` and `gutterwidth()` for long category labels. |
| 0.7.2 | 2026-06-26 | `downloadpos()` and the opt-in `tx2036style`. |
| 0.7.1 | 2026-06-26 | The native bar and line charts are named `bar2` and `line2`; `type(bar)` and `type(line)` go to sparkta. |
| 0.7.0 | 2026-06-26 | Native D3 chart types: donut, bar, line, diverging stacked bar, and bar chart race. |
| 0.6.1 | 2026-06-26 | Texas-tuned Albers projection, now the default for `geo(texas)`; `projection()`, `rotate()`, `parallels()`, and `center()`. |
| 0.6.0 | 2026-06-23 | Export menu (PNG, SVG, print), `datatable` with CSV download, and `animate`. |
| 0.5.0 | 2026-06-20 | GeoJSON geographies are accepted, and `texas_districts.geojson` is included. The map is fitted to the focused layer, with the basemap drawn beneath it. |

## License

MIT for `sparkta2`. `sparkta` is MIT-licensed by Fahad Mirza (refer to that repo for the canonical license). The bundled D3 and `topojson-client` files are under the ISC license and `d3-hexbin` is under the BSD 3-Clause license, all by Mike Bostock. Their notices are in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).

## See also

- [`sparkta`](https://github.com/fahad-mirza/sparkta_stata): the chart engine this command wraps (Fahad Mirza)
- [`spmap`](https://ideas.repec.org/c/boc/bocode/s456812.html): Maurizio Pisati's static Stata mapping package
- [`geo2xy`](https://ideas.repec.org/c/boc/bocode/s457990.html), [`shp2dta`](https://ideas.repec.org/c/boc/bocode/s456718.html): companion utilities for prepping geographic data in Stata
- Eric's other Stata packages: [github.com/ericabooth](https://github.com/ericabooth)

## Companion book

`sparkta2` is used in Chapters 10 and 12 of:

Booth, E. A., and E. Teas. January 2027. *Applied Program Evaluation Using Stata:
A Practical Workflow from Data to Deliverables*. Austin, TX: Applied Evidence Press.
<https://ericabooth.github.io/applied-evaluation-stata/>

## Author

Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com).

Mapping renderer, dispatcher, dashboard helper, and all sparkta2-specific plumbing. Chart types that `sparkta2` does not draw itself (`bar`, `line`, `scatter`, and others) are passed to `sparkta`; credit for those belongs entirely to Fahad Mirza.
