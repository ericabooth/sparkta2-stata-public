/* sparkta2-engine 0.8.19 -- sparkta2_findfile reads this line; it must match the ado version */
/* sparkta2_engine.js -- D3 choropleth + bivariate + hexbin + points map engine
   Builds on:
     https://observablehq.com/@d3/bivariate-choropleth
     https://observablehq.com/@mbostock/methods-of-comparison-compared
     https://observablehq.com/@d3/zoom-to-bounding-box
     https://d3-graph-gallery.com/graph/hexbinmap_geo_label.html
     https://d3-graph-gallery.com/graph/backgroundmap_country.html

   Features:
     - Choropleth / bivariate / diff / ratio modes
     - Hexbin aggregation over centroids or lat/lon points
     - Point (graduated-symbol) maps for lat/lon data
     - Background-map style: faded states/nation outline behind features
     - Categorical filter dropdowns, dual-handle range sliders
     - Pan/zoom, click-to-zoom, dblclick reset
     - In-browser county/ZIP-name search
     - Auto-zoom to a FIPS subset on load
     - Tooltip data table from arbitrary Stata vars
     - Swap-axes button
     - Export menu: PNG, SVG, CSV download + view-data table + print-to-PDF
     - Animate-on-view (IntersectionObserver-gated fade-in)
     - Small-multiples mode
     - Overlay layers with checkbox toggles (boundary mesh of any
       topo object, or client-side dissolve of the focused layer by a
       data variable via topojson.merge), with color, width, and dash
       settings for each overlay
     - Georeferenced raster image layer, toggleable feature name labels
     - Dashtab re-render protocol (the page bootstrap calls sparkta2Render
       once per tab switch)
     - Classification control (classes: quantile|jenks|equal|std, or
       explicit breaks) for choropleth/bivariate/hexbin scales
     - Miles scale bar (follows the zoom) and north arrow
     - Sequential legend: the zero key sits right under the color classes,
       and nodatalabel() adds a "No data" key (opt-in)
*/
(function () {
  "use strict";

  var BIV3 = {
    rdbu: ["#e8e8e8","#e4acac","#c85a5a","#b0d5df","#ad9ea5","#985356","#64acbe","#627f8c","#574249"],
    bupu: ["#e8e8e8","#ace4e4","#5ac8c8","#dfb0d6","#a5add3","#5698b9","#be64ac","#8c62aa","#3b4994"],
    gnbu: ["#e8e8e8","#b5c0da","#6c83b5","#b8d6be","#90b2b3","#567994","#73ae80","#5a9178","#2a5a5b"],
    puor: ["#e8e8e8","#e4d9ac","#c8b35a","#cbb8d7","#c8ada0","#af8e53","#9972af","#976b82","#804d36"]
  };

  function seqScheme(name, k) {
    k = k || 7;
    var map = {
      blues: d3.schemeBlues, reds: d3.schemeReds, greens: d3.schemeGreens,
      oranges: d3.schemeOranges, purples: d3.schemePurples, greys: d3.schemeGreys
    };
    if (map[name] && map[name][k]) return map[name][k];
    // d3's ready-made schemes only cover 3-9 classes; interpolate outside that
    // range instead of returning undefined (which left charts blank).
    var interp = {
      blues: d3.interpolateBlues, reds: d3.interpolateReds, greens: d3.interpolateGreens,
      oranges: d3.interpolateOranges, purples: d3.interpolatePurples, greys: d3.interpolateGreys
    };
    if (interp[name]) return d3.quantize(function (t) { return interp[name](0.15 + 0.85 * t); }, k);
    if (name === "viridis") return d3.range(k).map(function (i) { return d3.interpolateViridis(i / (k - 1)); });
    if (name === "magma")   return d3.range(k).map(function (i) { return d3.interpolateMagma(i / (k - 1)); });
    if (name === "inferno") return d3.range(k).map(function (i) { return d3.interpolateInferno(i / (k - 1)); });
    if (name === "plasma")  return d3.range(k).map(function (i) { return d3.interpolatePlasma(i / (k - 1)); });
    if (name === "cividis") return d3.range(k).map(function (i) { return d3.interpolateCividis(i / (k - 1)); });
    return d3.schemeBlues[k] || d3.quantize(function (t) { return d3.interpolateBlues(0.15 + 0.85 * t); }, k);
  }

  function divScheme(name, k) {
    k = k || 9;
    if (name === "brbg")   return d3.range(k).map(function (i) { return d3.interpolateBrBG(i / (k - 1)); });
    if (name === "puor")   return d3.range(k).map(function (i) { return d3.interpolatePuOr(i / (k - 1)); });
    if (name === "rdylbu") return d3.range(k).map(function (i) { return d3.interpolateRdYlBu(i / (k - 1)); });
    return d3.range(k).map(function (i) { return d3.interpolateRdBu(1 - i / (k - 1)); });
  }

  // ---- v0.8.1 classification -------------------------------------------
  // Fisher-Jenks natural breaks (simple-statistics-style DP).  Returns the
  // k-1 interior cut values, each the smallest member of its upper class,
  // so d3.scaleThreshold assigns boundary values the class Jenks chose.
  function jenksBreaks(vals, k) {
    var d = vals.slice().sort(function (a, b) { return a - b; });
    var n = d.length;
    if (n === 0) return [];
    // no more classes than distinct values
    k = Math.min(k, d.filter(function (v, i) { return i === 0 || v !== d[i - 1]; }).length);
    if (k >= n) return d.slice(1);
    var LC = [], VC = [], i, j;
    for (i = 0; i < n + 1; i++) {
      var lc = [], vc = [];
      for (j = 0; j < k + 1; j++) { lc.push(0); vc.push(0); }
      LC.push(lc); VC.push(vc);
    }
    for (j = 1; j < k + 1; j++) {
      LC[1][j] = 1;
      VC[1][j] = (j === 1) ? 0 : Infinity;   // one value cannot fill two classes
      for (i = 2; i < n + 1; i++) VC[i][j] = Infinity;
    }
    var variance = 0;
    for (var l = 2; l < n + 1; l++) {
      var sum = 0, sumSq = 0, w = 0;
      for (var m = 1; m < l + 1; m++) {
        var lower = l - m + 1;
        var val = d[lower - 1];
        w++;
        sum += val;
        sumSq += val * val;
        variance = sumSq - (sum * sum) / w;
        if (lower !== 1) {
          for (j = 2; j < k + 1; j++) {
            if (VC[l][j] >= (variance + VC[lower - 1][j - 1])) {
              LC[l][j] = lower;
              VC[l][j] = variance + VC[lower - 1][j - 1];
            }
          }
        }
      }
      LC[l][1] = 1;
      VC[l][1] = variance;
    }
    var cuts = [], idx = n;
    for (j = k; j > 1; j--) {
      cuts.push(d[LC[idx][j] - 1]);
      idx = LC[idx][j] - 1;
    }
    return cuts.reverse();
  }

  // Build a color/index scale for the requested classification.  The
  // returned scale always exposes .quantiles() (the interior cuts) so the
  // legend renderers work unchanged.  kind: quantile|jenks|equal|std;
  // breaks: explicit ascending cutpoints (win over kind when present).
  function classScale(vals, range, kind, breaks) {
    kind = (kind || "quantile").toLowerCase();
    var k = range.length, cuts = null, i;
    if (breaks && breaks.length) {
      cuts = breaks.slice(0, k - 1);
    }
    else if (kind === "equal") {
      var lo = d3.min(vals), hi = d3.max(vals);
      if (!(hi > lo)) { lo = (lo || 0) - 1; hi = (hi || 0) + 1; }
      cuts = [];
      for (i = 1; i < k; i++) cuts.push(lo + (hi - lo) * i / k);
    }
    else if (kind === "std") {
      // k classes in 1-sd steps centered on the mean
      var mu = d3.mean(vals), sd = d3.deviation(vals);
      if (!sd) sd = 1;
      cuts = [];
      for (i = 1; i < k; i++) cuts.push(mu + sd * (i - k / 2));
    }
    else if (kind === "jenks") {
      cuts = jenksBreaks(vals, k);
    }
    if (cuts === null) {
      return d3.scaleQuantile(vals, range);
    }
    // Heavily tied data can yield duplicate cuts — keep strictly ascending.
    var asc = [];
    cuts.forEach(function (c) {
      if (Number.isFinite(c) && (asc.length === 0 || c > asc[asc.length - 1])) asc.push(c);
    });
    var th = d3.scaleThreshold().domain(asc).range(range.slice(0, asc.length + 1));
    th.quantiles = function () { return asc; };
    return th;
  }

  function esc(s) {
    return String(s == null ? "" : s)
      .replace(/&/g, "&amp;").replace(/</g, "&lt;")
      .replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  }
  // A missing value reaches the engine as JSON null (or "" from a string
  // column).  Unary + turns both into 0, and Number.isFinite(0) is true, so
  // before v0.8.14 a feature with no value was classed and colored as a real
  // zero and pulled the class breaks toward 0.  num() returns NaN for them,
  // so every finite-value check below treats them as no data (grey).
  function num(v) {
    return (v == null || v === "") ? NaN : +v;
  }
  function fmt(v) {
    if (v == null || !Number.isFinite(+v)) return "N/A";
    var n = +v;
    // below .01 two decimals would read 0.00, so show two significant digits
    if (n !== 0 && Math.abs(n) < 0.01) return d3.format(".2~r")(n);
    return Math.abs(n) >= 1000 ? d3.format(",.0f")(n) : d3.format(",.2f")(n);
  }
  function padId(id, width) {
    if (id == null) return "";
    var s = String(id);
    width = width || 5;
    while (s.length < width) s = "0" + s;
    return s;
  }
  function binLabel(scale, idx) {
    var q = scale.quantiles();
    if (!q || !q.length) return "";
    if (idx === 0) return "< " + fmt(q[0]);
    if (idx === q.length) return "≥ " + fmt(q[q.length - 1]);
    return fmt(q[idx - 1]) + " – " + fmt(q[idx]);
  }
  function modeNice(m, meta) {
    if (m === "bivariate") return "Bivariate";
    if (m === "x")         return meta.xlabel || meta.xvar || "X";
    if (m === "y")         return meta.ylabel || meta.yvar || "Y";
    if (m === "diff")      return (meta.ylabel || meta.yvar || "Y") + " − " + (meta.xlabel || meta.xvar || "X");
    if (m === "ratio")     return (meta.ylabel || meta.yvar || "Y") + " / " + (meta.xlabel || meta.xvar || "X");
    return m;
  }

  // A pending animate-on-view observer from a previous render (dashtab
  // switch before the map scrolled into view) must be disconnected before
  // the next render arms its own.
  var _animIO = null;

  // ---- Main render -------------------------------------------------------
  function render(cfg) {
    if (_animIO) { try { _animIO.disconnect(); } catch (e) {} _animIO = null; }

    var meta = cfg.meta || {};
    var data = cfg.data || [];
    var ctrl = cfg.controls || { filters: [], sliders: [], tooltipvars: [] };
    var topo = cfg.topo;

    // Rows without a usable id can never join a feature; once zero-padded
    // they'd collapse into duplicate keys and crash d3.index below.
    data = data.filter(function (d) {
      return d.id != null && String(d.id) !== "" && String(d.id) !== ".";
    });

    if (!ctrl.tooltipvars) ctrl.tooltipvars = [];

    var nBins = Math.max(2, Math.min(5, +meta.bins || 3));
    var biv = BIV3[(meta.scheme || "rdbu").toLowerCase()] || BIV3.rdbu;
    if (biv.length !== 9) biv = BIV3.rdbu;
    if (nBins !== 3) {
      // 2, 4 or 5 bins: blend the 3 x 3 palette, keeping its corner colors
      var biv9 = biv;
      biv = d3.cross(d3.range(nBins), d3.range(nBins)).map(function (p) {
        var u = p[0] * 2 / (nBins - 1), v = p[1] * 2 / (nBins - 1);   // place on the 0-2 axes
        var i = Math.min(1, Math.floor(u)), j = Math.min(1, Math.floor(v));
        var lo = d3.interpolateRgb(biv9[j + i * 3], biv9[j + 1 + i * 3])(v - j);
        var hi = d3.interpolateRgb(biv9[j + (i + 1) * 3], biv9[j + 1 + (i + 1) * 3])(v - j);
        return d3.interpolateRgb(lo, hi)(u - i);
      });
    }

    var idwidth = +meta.idwidth || 5;
    var renderType = (meta.type || "bivariate").toLowerCase();
    // renderType ∈ {bivariate, choropleth, hexbin, points}

    var hasYvar = !!meta.yvar;
    var hasLatLon = !!(meta.latvar && meta.lonvar);
    var hexRadius = +meta.hexradius || 18;
    var hexStat = (meta.hexstat || "mean").toLowerCase();
    var pointSize = +meta.pointsize || 4;
    var basemap = !!meta.basemap;

    // v0.8.1 classification: quantile (default) | jenks | equal | std,
    // or explicit breaks (pipe-separated cutpoints; override the kind).
    var classKind = (meta.classes || "quantile").toLowerCase();
    var classBreaks = parseNumList(meta.breaksstr);

    var allowedModes = (meta.modes || "x").split("|").filter(Boolean);
    if (!hasYvar) allowedModes = allowedModes.filter(function (m) { return m === "x"; });
    if (!allowedModes.length) allowedModes = hasYvar ? ["bivariate"] : ["x"];

    var state = {
      mode: (meta.mode || allowedModes[0] || "x").toLowerCase(),
      swap: false,
      filters: {},
      sliders: {},
      search: "",
      multiples: !!meta.multiples && allowedModes.length > 1
    };
    if (!hasYvar) state.mode = "x";
    if (allowedModes.indexOf(state.mode) < 0) state.mode = allowedModes[0];

    ctrl.filters.forEach(function (f) { state.filters[f.var] = "__all__"; });
    ctrl.sliders.forEach(function (s) { state.sliders[s.var] = [s.min, s.max]; });

    // Layer-toggle state (checkboxes in the "Layers" controls section).
    // Populated after ctrl is known; overlays default to visible.
    state.layersOn = { labels: true, raster: true };

    // ---- Pick topojson layer (with GeoJSON FeatureCollection fallback) ---
    // The bundled texas_counties topojson exposes objects {counties, states,
    // nation}.  For custom geographies the file may be either a TopoJSON
    // (with .objects) or a GeoJSON FeatureCollection (with .features).
    var isGeoJSON = (topo.type === "FeatureCollection");
    var layerName = meta.layer || "";
    var features = [];
    // Name of a TopoJSON object: as typed, then in lowercase, then the first
    // one that differs only in case.  An unknown name comes back unchanged.
    function objectName(want) {
      if (topo.objects[want]) return want;
      var low = String(want).toLowerCase();
      if (topo.objects[low]) return low;
      var hit = Object.keys(topo.objects).filter(function (k) { return k.toLowerCase() === low; });
      return hit.length ? hit[0] : want;
    }
    if (isGeoJSON) {
      layerName = layerName.toLowerCase();
      features = topo.features || [];
    } else {
      if (!layerName) {
        if (topo.objects.counties)      layerName = "counties";
        else if (topo.objects.districts) layerName = "districts";
        else if (topo.objects.zctas)     layerName = "zctas";
        else if (topo.objects.tracts)    layerName = "tracts";
        else                              layerName = Object.keys(topo.objects)[0];
      }
      else layerName = objectName(layerName);
      features = topo.objects[layerName]
        ? topojson.feature(topo, topo.objects[layerName]).features
        : [];
    }

    // Reference layers for basemap — only meaningful for TopoJSON inputs.
    var basemapFeatures = [];
    if (basemap && !isGeoJSON) {
      if (topo.objects.states && layerName !== "states") {
        basemapFeatures = topojson.feature(topo, topo.objects.states).features;
      }
      else if (topo.objects.nation && layerName !== "nation") {
        basemapFeatures = topojson.feature(topo, topo.objects.nation).features;
      }
    }

    // ---- v0.8.0 layer stack: overlays / raster / name labels -------------
    // ctrl.overlays: [{kind:"object"|"groupvar", key, label}, ...]
    //   object   -> boundary mesh of another object in the same TopoJSON
    //   groupvar -> dissolve the focused layer by the o__<key> row field
    //               (client-side topojson.merge — no extra shapefile needed)
    // ctrl.raster: {href, bounds:[west,south,east,north], opacity, label}
    var overlays = ctrl.overlays || [];
    var raster = ctrl.raster || null;
    var showLabels = !!meta.maplabels;
    var labelSize = +meta.labelsize || 9;
    var OVERLAY_STROKE = 1.3, OVERLAY_FONT = 11;

    var index = d3.index(data, function (d) { return padId(d.id, idwidth); });

    var fullW  = +meta.width  || 980;
    var fullH  = +meta.height || 720;

    function passes(row) {
      if (!row) return false;
      for (var k in state.filters) {
        var sel = state.filters[k];
        if (sel !== "__all__" && (row["f__" + k] || "") !== sel) return false;
      }
      for (var s in state.sliders) {
        var range = state.sliders[s];
        var v = row["s__" + s];
        if (v == null) continue;
        if (+v < range[0] || +v > range[1]) return false;
      }
      if (state.search) {
        var nm = (row.name || "").toLowerCase();
        if (nm.indexOf(state.search) < 0) return false;
      }
      return true;
    }

    // true while a filter, slider or search narrows the map (then a pale shape is "filtered out", not "no data")
    function filtersActive() {
      for (var k in state.filters) if (state.filters[k] !== "__all__") return true;
      if (state.search) return true;
      return ctrl.sliders.some(function (c) {
        var r = state.sliders[c.var];
        return r && (r[0] > c.min || r[1] < c.max);
      });
    }

    function buildPalette(modeForPanel) {
      var activeRows = data.filter(passes);
      if (!activeRows.length) activeRows = data;

      var xVar = state.swap ? "y" : "x";
      var yVar = state.swap ? "x" : "y";
      var xVals = activeRows.map(function (d) { return num(d[xVar]); }).filter(Number.isFinite);
      var yVals = hasYvar ? activeRows.map(function (d) { return num(d[yVar]); }).filter(Number.isFinite) : [];
      // zeroneutral (opt-in): for maps where an exact zero means "none"
      // (installed capacity, say), break classes on the positive values and
      // draw zeros in a neutral grey with their own legend key.  Off by
      // default, so negative values and real zeros are classified normally.
      var zeroNeutral = !!meta.zeroneutral;
      var xPositive = zeroNeutral ? xVals.filter(function (v) { return v > 0; }) : xVals;
      var yPositive = zeroNeutral ? yVals.filter(function (v) { return v > 0; }) : yVals;
      if (!xPositive.length) xPositive = xVals;
      if (!yPositive.length) yPositive = yVals;

      var xLab = state.swap ? (meta.ylabel || meta.yvar || "Y") : (meta.xlabel || meta.xvar || "X");
      var yLab = state.swap ? (meta.xlabel || meta.xvar || "X") : (meta.ylabel || meta.yvar || "Y");

      var palette = {
        mode: modeForPanel,
        xLab: xLab, yLab: yLab,
        xVar: xVar, yVar: yVar,
        xVals: xVals, yVals: yVals
      };

      if (modeForPanel === "bivariate") {
        palette.xScale = classScale(xPositive, d3.range(nBins), classKind, null);
        palette.yScale = classScale(yPositive, d3.range(nBins), classKind, null);
        palette.colorFn = function (row) {
          if (!row || !Number.isFinite(num(row[xVar])) || !Number.isFinite(num(row[yVar]))) return "#ccc";
          // A county with no installed capacity in either comparison period is
          // substantively different from a county in the lowest nonzero bin.
          // Draw that common case neutrally so bivariate maps make the
          // counties with recorded capacity visible.
          if (zeroNeutral && num(row[xVar]) === 0 && num(row[yVar]) === 0) return "#e2e8f0";
          return biv[palette.yScale(num(row[yVar])) + palette.xScale(num(row[xVar])) * nBins];
        };
      }
      else if (modeForPanel === "x" || modeForPanel === "y") {
        var v = modeForPanel === "x" ? xVar : yVar;
        var vals = modeForPanel === "x" ? xPositive : yPositive;
        var kSeq = (classBreaks && classBreaks.length)
          ? Math.max(3, Math.min(9, classBreaks.length + 1)) : 7;
        var seq = seqScheme((meta.scheme || "blues").toLowerCase(), kSeq);
        if (!Array.isArray(seq) || seq.length < 3) seq = d3.schemeBlues[kSeq];
        palette.scale = classScale(vals, seq, classKind, classBreaks);
        palette.colorFn = function (row) {
          if (!row || !Number.isFinite(num(row[v]))) return "#ccc";
          if (zeroNeutral && num(row[v]) === 0) return "#e2e8f0";
          return palette.scale(num(row[v]));
        };
        palette.varLabel = modeForPanel === "x" ? xLab : yLab;
      }
      else if (modeForPanel === "diff") {
        var xRank = d3.scaleLinear().domain(d3.extent(xVals)).range([0, 1]);
        var yRank = d3.scaleLinear().domain(d3.extent(yVals)).range([0, 1]);
        var diffs = activeRows.map(function (d) {
          var xv = num(d[xVar]), yv = num(d[yVar]);
          if (!Number.isFinite(xv) || !Number.isFinite(yv)) return NaN;
          return meta.comparable ? (yv - xv) : (yRank(yv) - xRank(xv));
        }).filter(Number.isFinite);
        var ext = d3.extent(diffs);
        var absMax = Math.max(Math.abs(ext[0] || 0), Math.abs(ext[1] || 0)) || 1;
        var divColors = divScheme((meta.scheme || "rdbu").toLowerCase(), 9);
        palette.diffScale = d3.scaleQuantize().domain([-absMax, absMax]).range(divColors);
        palette.colorFn = function (row) {
          if (!row || !Number.isFinite(num(row[xVar])) || !Number.isFinite(num(row[yVar]))) return "#ccc";
          var dv = meta.comparable
            ? (num(row[yVar]) - num(row[xVar]))
            : (yRank(num(row[yVar])) - xRank(num(row[xVar])));
          return palette.diffScale(dv);
        };
        palette.diffExtent = [-absMax, absMax];
        palette.comparable = !!meta.comparable;
        palette.xRank = xRank;
        palette.yRank = yRank;
      }
      else if (modeForPanel === "ratio") {
        var ratios = activeRows.map(function (d) {
          var xv = num(d[xVar]), yv = num(d[yVar]);
          if (!Number.isFinite(xv) || !Number.isFinite(yv) || xv === 0) return NaN;
          return yv / xv;
        }).filter(function (v) { return Number.isFinite(v) && v > 0; });
        var logRatios = ratios.map(function (r) { return Math.log(r); });
        var ext2 = d3.extent(logRatios);
        var absMax2 = Math.max(Math.abs(ext2[0] || 0), Math.abs(ext2[1] || 0)) || 1;
        var divColors2 = divScheme((meta.scheme || "rdbu").toLowerCase(), 9);
        palette.ratioScale = d3.scaleQuantize().domain([-absMax2, absMax2]).range(divColors2);
        palette.colorFn = function (row) {
          if (!row) return "#ccc";
          var xv = num(row[xVar]), yv = num(row[yVar]);
          if (!Number.isFinite(xv) || !Number.isFinite(yv) || xv === 0) return "#ccc";
          if (!(yv / xv > 0)) return "#ccc";   // the log needs a ratio above zero
          return palette.ratioScale(Math.log(yv / xv));
        };
        palette.ratioExtent = [Math.exp(-absMax2), Math.exp(absMax2)];
      }

      return palette;
    }

    var tooltip = d3.select("#tooltip");
    function showTip(html, ev) {
      tooltip.style("opacity", 1).html(html)
        .style("left", (ev.pageX + 14) + "px")
        .style("top",  (ev.pageY - 28) + "px");
    }
    function hideTip() { tooltip.style("opacity", 0); }

    function tipHTML(row, name, palette) {
      if (!row) return "<strong>" + esc(name) + "</strong><br/><span style='color:#94a3b8'>no data</span>";
      var lines = ["<strong>" + esc(name) + "</strong>"];
      var xv = num(row[palette.xVar]), yv = hasYvar ? num(row[palette.yVar]) : null;
      if (palette.mode === "bivariate") {
        var xi = palette.xScale(xv), yi = palette.yScale(yv);
        lines.push(esc(palette.xLab) + ": " + fmt(xv) + (Number.isFinite(xv) ? " <span style='color:#94a3b8'>(" + binLabel(palette.xScale, xi) + ")</span>" : ""));
        lines.push(esc(palette.yLab) + ": " + fmt(yv) + (Number.isFinite(yv) ? " <span style='color:#94a3b8'>(" + binLabel(palette.yScale, yi) + ")</span>" : ""));
      } else if (palette.mode === "x") {
        lines.push(esc(palette.xLab) + ": " + fmt(xv));
      } else if (palette.mode === "y") {
        lines.push(esc(palette.yLab) + ": " + fmt(yv));
      } else if (palette.mode === "diff") {
        lines.push(esc(palette.xLab) + ": " + fmt(xv));
        lines.push(esc(palette.yLab) + ": " + fmt(yv));
        if (palette.comparable) lines.push("Diff (y − x): " + fmt(yv - xv));
        else if (Number.isFinite(xv) && Number.isFinite(yv)) lines.push("Rank diff (y − x): " + d3.format("+.2f")(palette.yRank(yv) - palette.xRank(xv)));
      } else if (palette.mode === "ratio") {
        lines.push(esc(palette.xLab) + ": " + fmt(xv));
        lines.push(esc(palette.yLab) + ": " + fmt(yv));
        if (xv !== 0) lines.push("Ratio (y / x): " + fmt(yv / xv));
      }
      if (ctrl.tooltipvars.length) {
        var rows = ctrl.tooltipvars.map(function (t) {
          var raw = row["t__" + t.var];
          var disp;
          if (raw == null || raw === "") disp = "—";
          else if (Number.isFinite(+raw) && t.numeric) disp = fmt(+raw);
          else disp = esc(raw);
          return "<tr><td style='color:#94a3b8;padding:1px 8px 1px 0'>" + esc(t.label) + "</td>"
            + "<td style='text-align:right'>" + disp + "</td></tr>";
        }).join("");
        lines.push("<table style='margin-top:6px;border-spacing:0;font-size:11px;line-height:1.35;border-top:1px solid rgba(255,255,255,.15);padding-top:4px'>" + rows + "</table>");
      }
      var fctx = [];
      ctrl.filters.forEach(function (f) {
        var v = row["f__" + f.var];
        if (v) fctx.push(esc(f.label) + ": " + esc(v));
      });
      if (fctx.length) lines.push("<span style='color:#94a3b8;font-size:11px'>" + fctx.join(" · ") + "</span>");
      if (!passes(row)) lines.push("<span style='color:#fbbf24'>(filtered out)</span>");
      return lines.join("<br/>");
    }

    function hexTipHTML(bin, palette, aggVal) {
      var lines = ["<strong>Hex bin</strong> · " + bin.length + " points"];
      lines.push(esc(palette.varLabel || "Value") + ": " + fmt(aggVal));   // the label names the statistic
      var samples = bin.slice(0, 6).map(function (p) {
        return "<li style='margin:0;color:#cbd5e1;font-size:11px'>" + esc(p.name || p.id) + " — " + fmt(p.v) + "</li>";
      }).join("");
      var more = bin.length > 6 ? "<li style='margin:0;color:#94a3b8;font-size:11px'>… and " + (bin.length - 6) + " more</li>" : "";
      lines.push("<ul style='margin:4px 0 0 0;padding-left:14px'>" + samples + more + "</ul>");
      return lines.join("<br/>");
    }

    // ---- Panel construction ----------------------------------------------
    var panels = [];

    function buildPanels() {
      panels.forEach(function (p) { p.svg.selectAll("*").remove(); });
      panels = [];

      if (state.multiples) {
        d3.select("#map").style("display", "none");
        var pdiv = d3.select("#panels").classed("active", true);
        pdiv.selectAll("*").remove();
        var n = allowedModes.length;
        var cols = n <= 2 ? n : (n <= 4 ? 2 : 3);
        pdiv.style("grid-template-columns", "repeat(" + cols + ", 1fr)");
        var pw = Math.round(fullW / Math.max(1, cols));
        var ph = Math.round(fullH / Math.max(1, cols));
        var legendM = Math.round(pw * 0.32);
        allowedModes.forEach(function (m) {
          var panel = pdiv.append("div").attr("class", "panel");
          panel.append("h4").attr("class", "panel-title").text(modeNice(m, meta));
          var svg = panel.append("svg")
            .attr("viewBox", [0, 0, pw, ph])
            .attr("preserveAspectRatio", "xMidYMid meet");
          panels.push(makePanel(svg, m, pw, ph, legendM));
        });
      }
      else {
        d3.select("#map").style("display", null);
        d3.select("#panels").classed("active", false).selectAll("*").remove();
        var svg = d3.select("#map")
          .attr("viewBox", [0, 0, fullW, fullH])
          .attr("preserveAspectRatio", "xMidYMid meet");
        svg.selectAll("*").remove();
        panels.push(makePanel(svg, state.mode, fullW, fullH, 220));
      }

      if (meta.zoom !== 0) {
        panels.forEach(function (panel) {
          var zoom = d3.zoom()
            .scaleExtent([1, 12])
            .on("zoom", function (ev) {
              panel.gWrap.attr("transform", ev.transform);
              panel.gWrap.attr("stroke-width", 0.45 / ev.transform.k);
              // Counter-scale overlay strokes and label text so they keep a
              // constant on-screen size while the map zooms underneath.
              var k = ev.transform.k;
              panel.gOver.attr("font-size", (OVERLAY_FONT / k) + "px");
              panel.gOver.selectAll("g.overlay").each(function () {
                var gg = d3.select(this);
                gg.attr("stroke-width", (+gg.attr("data-w") || OVERLAY_STROKE) / k);
                var dash = gg.attr("data-dash");
                if (dash) {
                  gg.attr("stroke-dasharray", dash.split(" ")
                    .map(function (d0) { return +d0 / k; }).join(" "));
                }
              });
              panel.gLbl.attr("font-size", (labelSize / k) + "px");
              updateScaleBar(panel, k);
            });
          panel.zoom = zoom;
          panel.svg.call(zoom);
          // Reset any stale node-level __zoom left by a previous render on
          // the same singleton svg (mode switches, dashtab switches) — the
          // fresh gWrap has no transform, so a leftover __zoom would make
          // the first wheel/drag jump to the old view.
          panel.svg.call(zoom.transform, d3.zoomIdentity);
          panel.svg.on("dblclick.zoom", null);
          panel.svg.on("dblclick", function () {
            panel.svg.transition().duration(500).call(zoom.transform, d3.zoomIdentity);
          });
        });
      }

      panels.forEach(drawFurniture);
    }

    // ---- Projection builder (v0.6.1) ------------------------------------
    // Resolve meta.projection + auto-defaults + numeric overrides into a
    // configured d3 projection instance.  fitExtent() is applied by the
    // caller after this returns.
    function parseNumList(s) {
      if (!s) return null;
      var out = String(s).split("|").map(function (v) { return +v; })
        .filter(Number.isFinite);
      return out.length ? out : null;
    }
    function buildProjection(fitFC) {
      var preset = (meta.projection || "").toLowerCase();
      var auto = null;
      if (!preset) {
        var geoName = String(meta.geo || "").toLowerCase();
        if (layerName === "states" || layerName === "nation" || geoName === "us") {
          preset = "albers_usa";
        } else if (geoName === "texas" || /^(texas|tx)[_-]/.test(geoName)) {
          // texas_districts and other Texas files get the same Texas-tuned
          // projection as the county file, so every Texas map has the same
          // shape.  Before v0.8.13 only geo(texas) did, and the others were
          // drawn with the national projection, which tilts Texas.
          preset = "albers_tx";
        } else {
          // Any other geography: an Albers projection centred on the
          // features themselves, with the standard parallels one sixth of
          // the way in from the south and north edges.  The national
          // composite (albers_usa) is kept only for a file that spans most
          // of the country, where its Alaska and Hawaii insets are wanted.
          preset = "albers_usa";
          try {
            var bb = d3.geoBounds(fitFC);
            var lon0 = bb[0][0], lat0 = bb[0][1], lon1 = bb[1][0], lat1 = bb[1][1];
            var ok = [lon0, lat0, lon1, lat1].every(Number.isFinite);
            if (ok && lon1 >= lon0 && (lon1 - lon0) < 40 && (lat1 - lat0) < 25 &&
                (lat1 - lat0) > 0) {
              preset = "albers";
              auto = { lon: (lon0 + lon1) / 2, lat: (lat0 + lat1) / 2,
                       p1: lat0 + (lat1 - lat0) / 6, p2: lat1 - (lat1 - lat0) / 6 };
            }
          } catch (e) { /* keep albers_usa */ }
        }
      }

      var proj;
      switch (preset) {
        case "albers_tx":
          // Central meridian = panhandle top midpoint (-101.5 deg lon), upper
          // standard parallel = panhandle top latitude (36.5 deg N).  In
          // Albers conic, a latitude line renders as an arc symmetric around
          // the central meridian; setting the CM to the panhandle midpoint
          // makes the two ends of the top edge (-103 deg W and -100 deg W)
          // land at the same y, which renders the top edge horizontally
          // flat instead of with the residual ~1.3 deg lean the previous
          // (rotate=99, parallels=27.5/35.5) tuning still produced.  Also
          // placing the upper parallel at exactly the panhandle latitude
          // makes that latitude conformal (zero N-S distortion at the top).
          proj = d3.geoAlbers()
            .rotate([101.5, 0])
            .center([0, 31.5])
            .parallels([27.5, 36.5]);
          break;
        case "albers":
          proj = d3.geoAlbers();
          if (auto) {
            proj.rotate([-auto.lon, 0]).center([0, auto.lat])
                .parallels([auto.p1, auto.p2]);
          }
          break;
        case "mercator":
          proj = d3.geoMercator();
          break;
        case "albers_usa":
        default:
          proj = d3.geoAlbersUsa();
          break;
      }

      // Numeric overrides.  geoAlbersUsa is a composite that doesn't expose
      // rotate/parallels/center, so these flags are silently no-ops there
      // (d3 will throw if we try -- guard accordingly).
      var rot = parseNumList(meta.rotate);
      var par = parseNumList(meta.parallels);
      var ctr = parseNumList(meta.center);

      if (rot && typeof proj.rotate === "function") {
        if (rot.length === 1) proj.rotate([rot[0], 0]);
        else                  proj.rotate([rot[0], rot[1]]);
      }
      if (par && par.length === 2 && typeof proj.parallels === "function") {
        proj.parallels([par[0], par[1]]);
      }
      if (ctr && ctr.length === 2 && typeof proj.center === "function") {
        proj.center([ctr[0], ctr[1]]);
      }
      return proj;
    }

    function makePanel(svg, mode, w, h, legendMargin) {
      var margin = { top: 18, right: legendMargin, bottom: 14, left: 10 };

      // Always fit the projection to the FOCUSED features so the user's region
      // fills the viewport.  The basemap is drawn beneath at whatever extent —
      // it may extend off-screen, that's fine for a "background" effect.
      // If the focused layer is empty (rare), fall back to the basemap.
      var fitFeatures = features.length ? features : basemapFeatures;
      var fc = { type: "FeatureCollection", features: fitFeatures };

      // Projection selection.  Order of precedence:
      //   1. meta.projection -- explicit preset (albers_usa|albers_tx|albers|mercator)
      //   2. Auto-default driven by geo / layer:
      //        layer = states|nation OR geo = us   -> albers_usa (CONUS composite)
      //        geo   = texas, texas_*, tx_*         -> albers_tx  (Texas-tuned)
      //        anything else                         -> albers centred on the
      //                                                 features (albers_usa if
      //                                                 they span the country)
      //   3. Numeric overrides (meta.rotate, meta.parallels, meta.center) layer
      //      on top of the chosen preset.  Pipe-separated lists like "27.5|35.5".
      //
      // The Texas-tuned albers_tx preset corrects a ~3-degree downward lean of
      // the panhandle's top edge that occurs when geoAlbersUsa()'s CONUS-wide
      // standard parallels (29.5/45.5) and -96 rotation are applied to a
      // Texas-only viewport.  See v0.6.1 notes in sparkta2_map.ado.
      var projection = buildProjection(fc);
      projection.fitExtent(
        [[margin.left, margin.top], [w - margin.right, h - margin.bottom]],
        fc
      );

      var pathGen = d3.geoPath(projection);
      var gWrap   = svg.append("g").attr("class", "wrap");
      var gBase   = gWrap.append("g").attr("class", "basemap");
      var gRaster = gWrap.append("g").attr("class", "rasterlayer");
      var gMap    = gWrap.append("g").attr("class", "regions");
      var gHex    = gWrap.append("g").attr("class", "hexbins");
      var gPts    = gWrap.append("g").attr("class", "points");
      var gOver   = gWrap.append("g").attr("class", "overlays");
      var gLbl    = gWrap.append("g").attr("class", "maplabels");
      var gLegend = svg.append("g").attr("class", "legend");
      // Map furniture (scale bar, north arrow) sits OUTSIDE gWrap so it
      // holds its position and size while the map pans/zooms beneath it.
      var gFurn   = svg.append("g").attr("class", "furniture");

      return {
        mode: mode, svg: svg, w: w, h: h, margin: margin,
        pathGen: pathGen, projection: projection,
        gWrap: gWrap, gBase: gBase, gRaster: gRaster, gMap: gMap, gHex: gHex,
        gPts: gPts, gOver: gOver, gLbl: gLbl, gLegend: gLegend, gFurn: gFurn
      };
    }

    // ---- Paint one panel -------------------------------------------------
    function paintPanel(panel) {
      var palette = buildPalette(panel.mode);
      panel._palette = palette;

      // Always paint basemap first (faded outline)
      panel.gBase.selectAll("path").remove();
      if (basemapFeatures.length) {
        panel.gBase.selectAll("path").data(basemapFeatures).enter().append("path")
          .attr("d", panel.pathGen)
          .attr("fill", "#eef2f7")
          .attr("stroke", meta.basemapcolor || "#cbd5e1")
          .attr("stroke-width", +meta.basemapwidth || 0.6)
          .attr("pointer-events", "none");
      }

      paintRaster(panel);

      if (renderType === "hexbin") {
        paintHexbins(panel, palette);
      }
      else if (renderType === "points") {
        paintPoints(panel, palette);
      }
      else {
        paintRegions(panel, palette);
      }

      paintOverlays(panel);
      paintLabels(panel);

      drawLegend(panel, palette);
    }

    // ---- v0.8.0 painters: raster / overlays / labels ---------------------
    function paintRaster(panel) {
      panel.gRaster.selectAll("*").remove();
      if (!raster || !raster.href || state.layersOn.raster === false) return;
      var b = raster.bounds || [];
      if (b.length !== 4) return;
      // bounds = [west, south, east, north] in decimal degrees.
      // Project the NW and SE corners and stretch the image between them.
      // Exact only for Mercator; conic projections bend the graticule while
      // the pixels stay straight, so expect drift toward the image edges.
      var tl = panel.projection([+b[0], +b[3]]);
      var br = panel.projection([+b[2], +b[1]]);
      if (!tl || !br) return;   // corners outside a composite projection's zones
      panel.gRaster.append("image")
        .attr("href", raster.href)
        .attr("x", tl[0]).attr("y", tl[1])
        .attr("width", br[0] - tl[0]).attr("height", br[1] - tl[1])
        .attr("opacity", raster.opacity == null ? 0.75 : +raster.opacity)
        .attr("preserveAspectRatio", "none")
        .attr("pointer-events", "none");
    }

    // Dissolved / referenced overlay geometry, computed once per overlay.
    var _overlayCache = {};
    var _ovSeq = 0;   // makes mask ids unique across panels and repaints
    function overlayFeatures(ov) {
      var ck = ov.kind + ":" + ov.key;
      if (_overlayCache[ck]) return _overlayCache[ck];
      var out = [];
      if (isGeoJSON) {
        // A GeoJSON file has no shared arcs, so topojson.merge cannot
        // dissolve it.  For a group variable, collect each group's member
        // polygons instead; paintOverlays() draws their common outline with
        // an SVG mask.  An object token (states, nation) names a second
        // layer, which a GeoJSON file does not have: nothing to draw.
        if (ov.kind !== "object") {
          var gj = {};
          features.forEach(function (f) {
            var row = index.get(padId(f.id, idwidth));
            var v = row ? row["o__" + ov.key] : null;
            if (v == null || v === "" || !f.geometry) return;
            (gj[v] = gj[v] || []).push(f.geometry);
          });
          Object.keys(gj).sort().forEach(function (v) {
            out.push({ type: "Feature",
                       properties: { __ovname: v, __undissolved: true },
                       geometry: { type: "GeometryCollection", geometries: gj[v] } });
          });
        } else if (typeof console !== "undefined" && console.warn) {
          console.warn("sparkta2: overlay '" + ov.key + "' needs a TopoJSON " +
                       "file with that object; this map uses a GeoJSON file.");
        }
        _overlayCache[ck] = out;
        return out;
      }
      if (ov.kind === "object") {
        var ovObj = topo.objects[objectName(ov.key)];
        if (ovObj) {
          out = [{ type: "Feature", properties: {},
                   geometry: topojson.mesh(topo, ovObj) }];
        }
      }
      else {  // groupvar: dissolve focused-layer features by the o__<key> field
        var src = topo.objects[layerName];
        var groups = {};
        ((src && src.geometries) || []).forEach(function (g) {
          var row = index.get(padId(g.id, idwidth));
          var v = row ? row["o__" + ov.key] : null;
          if (v == null || v === "") return;
          (groups[v] = groups[v] || []).push(g);
        });
        Object.keys(groups).sort().forEach(function (v) {
          out.push({ type: "Feature", properties: { __ovname: v },
                     geometry: topojson.merge(topo, groups[v]) });
        });
      }
      _overlayCache[ck] = out;
      return out;
    }

    function paintOverlays(panel) {
      panel.gOver.selectAll("*").remove();
      if (!overlays.length) return;
      // Repaints can arrive mid-zoom (filters, search, layer checkboxes):
      // read the live zoom scale so strokes/labels keep their counter-scaled
      // on-screen size instead of snapping back to the base values.
      var k = 1;
      try { k = d3.zoomTransform(panel.svg.node()).k || 1; } catch (e) {}
      panel.gOver.attr("font-size", (OVERLAY_FONT / k) + "px");
      overlays.forEach(function (ov) {
        if (state.layersOn["ov_" + ov.key] === false) return;
        var feats = overlayFeatures(ov);
        if (!feats.length) return;
        // v0.8.1 per-overlay styling: color / width / dash from the spec.
        var col = ov.color || "#0f172a";
        var w = +ov.width || OVERLAY_STROKE;
        var dashBase = ov.dash === "dashed" ? "7 4"
                     : (ov.dash === "dotted" ? "1.5 3" : null);
        var g = panel.gOver.append("g").attr("class", "overlay")
          .attr("data-w", w)
          .attr("stroke-width", w / k);
        if (dashBase) {
          g.attr("data-dash", dashBase)
           .attr("stroke-dasharray", dashBase.split(" ")
              .map(function (d0) { return +d0 / k; }).join(" "));
        }
        if (feats[0].properties && feats[0].properties.__undissolved) {
          // GeoJSON input: each group is a set of separate polygons.  Draw
          // every group with a stroke twice the asked width and hide the
          // inner half with a mask shaped like the group, so the borders
          // between members of one group disappear and only the group's
          // outline is left.  The mask also covers the groups drawn after
          // this one, so a border shared by two groups is drawn once and
          // every line has the same width.  The mask shapes carry a thin
          // stroke of their own, which closes the hairline gaps that
          // per-feature simplification leaves between neighbours.
          _ovSeq += 1;
          var uid = "s2ov" + _ovSeq + "_";
          var defs = g.append("defs");
          feats.forEach(function (f, i) {
            defs.append("path").attr("id", uid + "p" + i)
              .attr("d", panel.pathGen(f) || "");
          });
          feats.forEach(function (f, i) {
            var m = defs.append("mask").attr("id", uid + "m" + i)
              .attr("maskUnits", "userSpaceOnUse")
              .attr("x", -panel.w).attr("y", -panel.h)
              .attr("width", 3 * panel.w).attr("height", 3 * panel.h);
            m.append("rect").attr("x", -panel.w).attr("y", -panel.h)
              .attr("width", 3 * panel.w).attr("height", 3 * panel.h)
              .attr("fill", "#fff").attr("stroke", "none");
            for (var j = i; j < feats.length; j++) {
              m.append("use").attr("href", "#" + uid + "p" + j)
                .attr("fill", "#000").attr("stroke", "#000")
                .attr("stroke-width", 0.6).attr("stroke-dasharray", "none")
                .attr("stroke-linejoin", "round");
            }
          });
          // the visible half of a 2w stroke is w wide
          g.attr("data-w", 2 * w).attr("stroke-width", 2 * w / k);
          feats.forEach(function (f, i) {
            g.append("use").attr("href", "#" + uid + "p" + i)
              .attr("mask", "url(#" + uid + "m" + i + ")")
              .attr("fill", "none")
              .attr("stroke", col)
              .attr("stroke-linejoin", "round")
              .attr("pointer-events", "none");
          });
        } else {
          g.selectAll("path").data(feats).enter().append("path")
            .attr("d", panel.pathGen)
            .attr("fill", "none")
            .attr("stroke", col)
            .attr("stroke-linejoin", "round")
            .attr("pointer-events", "none");
        }
        // Group-name labels at polygon centroids (dissolved overlays only).
        // A multi-part dissolve (a region with islands, or a scattered
        // highlight set like "key study counties") gets its label at the
        // centroid of its LARGEST part — the multi-centroid often lands in
        // the empty space between parts.
        feats.forEach(function (f) {
          if (!f.properties || !f.properties.__ovname) return;
          var target = f;
          var geom = f.geometry;
          if (geom && geom.type === "MultiPolygon" && geom.coordinates.length > 1 &&
              !f.properties.__undissolved) {
            var best = null, bestA = -1;
            geom.coordinates.forEach(function (coords) {
              var part = { type: "Feature", properties: {},
                           geometry: { type: "Polygon", coordinates: coords } };
              var a = panel.pathGen.area(part);
              if (a > bestA) { bestA = a; best = part; }
            });
            if (best) target = best;
          }
          var c = panel.pathGen.centroid(target);
          if (!c || !Number.isFinite(c[0]) || !Number.isFinite(c[1])) return;
          g.append("text").attr("class", "ovlabel")
            .attr("x", c[0]).attr("y", c[1])
            .attr("text-anchor", "middle")
            .attr("stroke-dasharray", "none")
            .style("fill", col)
            .text(f.properties.__ovname);
        });
      });
    }

    function paintLabels(panel) {
      panel.gLbl.selectAll("*").remove();
      if (!showLabels || state.layersOn.labels === false) return;
      if (renderType === "hexbin" || renderType === "points") return;
      var k = 1;
      try { k = d3.zoomTransform(panel.svg.node()).k || 1; } catch (e) {}
      panel.gLbl
        .attr("font-size", (labelSize / k) + "px")
        .attr("pointer-events", "none");
      features.forEach(function (f) {
        var row = index.get(padId(f.id, idwidth));
        if (!row || !passes(row)) return;
        var c = panel.pathGen.centroid(f);
        if (!c || !Number.isFinite(c[0]) || !Number.isFinite(c[1])) return;
        panel.gLbl.append("text").attr("class", "maplabel")
          .attr("x", c[0]).attr("y", c[1])
          .attr("text-anchor", "middle")
          .text(row.name || padId(f.id, idwidth));
      });
    }

    function paintRegions(panel, palette) {
      panel.gHex.selectAll("*").remove();
      panel.gPts.selectAll("*").remove();

      var sel = panel.gMap.selectAll("path.region").data(features, function (d) { return d.id; });
      var entered = sel.enter().append("path")
          .attr("class", "region")
          .attr("d", panel.pathGen);

      entered.on("mousemove", function (ev, d) {
        var row = index.get(padId(d.id, idwidth));
        var name = (row && row.name) || ("FIPS " + padId(d.id, idwidth));
        showTip(tipHTML(row, name, panel._palette), ev);
        d3.select(this).classed("hl", true);
      });
      entered.on("mouseleave", function () {
        hideTip();
        d3.select(this).classed("hl", false);
      });

      if (meta.zoom !== 0 && panel.zoom) {
        entered.on("click", function (ev, d) {
          ev.stopPropagation();
          zoomToFeature(panel, d);
        });
      }

      entered.merge(sel)
        .attr("fill", function (d) {
          var row = index.get(padId(d.id, idwidth));
          if (!row || !passes(row)) return null;
          return palette.colorFn(row);
        })
        .classed("dim", function (d) {
          var row = index.get(padId(d.id, idwidth));
          return !row || !passes(row);
        });
    }

    function paintPoints(panel, palette) {
      panel.gMap.selectAll("*").remove();
      panel.gHex.selectAll("*").remove();

      // Outline of layer (counties etc.) underneath, faded
      var outline = panel.gMap.selectAll("path.outline").data(features).enter().append("path")
        .attr("class", "region")
        .attr("d", panel.pathGen)
        .attr("fill", "#f8fafc")
        .attr("stroke", "#cbd5e1")
        .attr("stroke-width", 0.4)
        .attr("pointer-events", "none");

      // Project each row's lat/lon -> [x,y]
      var pts = data.map(function (d) {
        if (d.lat == null || d.lon == null) return null;
        var xy = panel.projection([+d.lon, +d.lat]);
        if (!xy) return null;
        return { row: d, x: xy[0], y: xy[1] };
      }).filter(function (p) { return p; });

      panel.gPts.selectAll("*").remove();
      var circles = panel.gPts.selectAll("circle").data(pts).enter().append("circle")
        .attr("cx", function (p) { return p.x; })
        .attr("cy", function (p) { return p.y; })
        .attr("r", pointSize)
        .attr("fill", function (p) {
          return passes(p.row) ? palette.colorFn(p.row) : "#e2e8f0";
        })
        .attr("stroke", "#fff")
        .attr("stroke-width", 0.4)
        .style("opacity", function (p) { return passes(p.row) ? 0.85 : 0.25; });

      circles.on("mousemove", function (ev, p) {
        var nm = p.row.name || p.row.id;
        showTip(tipHTML(p.row, nm, panel._palette), ev);
        d3.select(this).attr("stroke", "#0f172a").attr("stroke-width", 1.2);
      });
      circles.on("mouseleave", function () {
        hideTip();
        d3.select(this).attr("stroke", "#fff").attr("stroke-width", 0.4);
      });
    }

    function paintHexbins(panel, palette) {
      panel.gPts.selectAll("*").remove();

      // Outline counties (faded) below the hexbins
      panel.gMap.selectAll("*").remove();
      panel.gMap.selectAll("path.outline").data(features).enter().append("path")
        .attr("class", "region")
        .attr("d", panel.pathGen)
        .attr("fill", "#f8fafc")
        .attr("stroke", "#cbd5e1")
        .attr("stroke-width", 0.4)
        .attr("pointer-events", "none");

      // Build the points to hexbin over:
      //   - If lat/lon are set on the data rows, use them
      //   - Else fall back to feature centroids, joined by id
      var points = [];
      if (hasLatLon) {
        data.forEach(function (d) {
          if (d.lat == null || d.lon == null || !passes(d)) return;
          var xy = panel.projection([+d.lon, +d.lat]);
          if (!xy) return;
          var v = num(d[palette.xVar]);
          if (!Number.isFinite(v)) return;
          points.push({ x: xy[0], y: xy[1], v: v, name: d.name, id: d.id, row: d });
        });
      } else {
        features.forEach(function (f) {
          var row = index.get(padId(f.id, idwidth));
          if (!row || !passes(row)) return;
          var c = panel.pathGen.centroid(f);
          if (!c || isNaN(c[0])) return;
          var v = num(row[palette.xVar]);
          if (!Number.isFinite(v)) return;
          points.push({ x: c[0], y: c[1], v: v, name: row.name, id: row.id, row: row });
        });
      }

      // d3-hexbin defaults to array indexing (point[0]/point[1]); set accessors
      // so it reads our object-shaped points correctly.
      var hb = d3.hexbin()
        .x(function (d) { return d.x; })
        .y(function (d) { return d.y; })
        .radius(hexRadius)
        .extent([[0, 0], [panel.w, panel.h]]);
      var bins = hb(points);

      // Aggregate per bin
      function aggregate(bin) {
        var vals = bin.map(function (p) { return +p.v; }).filter(Number.isFinite);
        if (!vals.length) return NaN;
        if (hexStat === "sum")    return d3.sum(vals);
        if (hexStat === "median") return d3.median(vals);
        if (hexStat === "count")  return vals.length;
        if (hexStat === "max")    return d3.max(vals);
        if (hexStat === "min")    return d3.min(vals);
        return d3.mean(vals);
      }
      var aggVals = bins.map(aggregate).filter(Number.isFinite);

      var kSeq = (classBreaks && classBreaks.length)
        ? Math.max(3, Math.min(9, classBreaks.length + 1)) : 7;
      var seq = seqScheme((meta.scheme || "blues").toLowerCase(), kSeq);
      var scale = classScale(aggVals, seq, classKind, classBreaks);

      panel._palette.scale = scale;
      panel._palette.varLabel = (meta.xlabel || meta.xvar || "Value") + " (" + hexStat + ")";

      panel.gHex.selectAll("*").remove();
      var hexes = panel.gHex.selectAll("path.hex").data(bins).enter().append("path")
        .attr("class", "hex")
        .attr("d", hb.hexagon())
        .attr("transform", function (d) { return "translate(" + d.x + "," + d.y + ")"; })
        .attr("fill", function (d) {
          var v = aggregate(d);
          return Number.isFinite(v) ? scale(v) : "#eef2f7";
        })
        .attr("stroke", "#fff")
        .attr("stroke-width", 0.5);

      hexes.on("mousemove", function (ev, d) {
        var v = aggregate(d);
        showTip(hexTipHTML(d, panel._palette, v), ev);
        d3.select(this).attr("stroke", "#0f172a").attr("stroke-width", 1.4);
      });
      hexes.on("mouseleave", function () {
        hideTip();
        d3.select(this).attr("stroke", "#fff").attr("stroke-width", 0.5);
      });
    }

    function zoomToFeature(panel, feature) {
      var b = panel.pathGen.bounds(feature);
      var x0 = b[0][0], y0 = b[0][1], x1 = b[1][0], y1 = b[1][1];
      var k = Math.min(12, 0.9 / Math.max((x1 - x0) / panel.w, (y1 - y0) / panel.h));
      var tx = panel.w / 2 - k * (x0 + x1) / 2;
      var ty = panel.h / 2 - k * (y0 + y1) / 2;
      panel.svg.transition().duration(750)
        .call(panel.zoom.transform, d3.zoomIdentity.translate(tx, ty).scale(k));
    }

    function zoomToFeatures(panel, featureSet) {
      if (!featureSet.length || !panel.zoom) return;
      var fc = { type: "FeatureCollection", features: featureSet };
      var b = panel.pathGen.bounds(fc);
      var x0 = b[0][0], y0 = b[0][1], x1 = b[1][0], y1 = b[1][1];
      // Fit the set into the part of the panel left of the legend.
      var fw = panel.w - panel.margin.right;
      var k = Math.max(1, Math.min(12, 0.9 / Math.max((x1 - x0) / fw, (y1 - y0) / panel.h)));
      var tx = fw / 2 - k * (x0 + x1) / 2;
      var ty = panel.h / 2 - k * (y0 + y1) / 2;
      panel.svg.call(panel.zoom.transform, d3.zoomIdentity.translate(tx, ty).scale(k));
    }

    // ---- v0.8.1 map furniture: north arrow + miles scale bar -------------
    function drawFurniture(panel) {
      panel.gFurn.selectAll("*").remove();
      panel.gScale = null;
      if (meta.northarrow) {
        var gn = panel.gFurn.append("g").attr("class", "northarrow")
          .attr("transform", "translate(" + (panel.margin.left + 16) + "," + (panel.margin.top + 16) + ")");
        gn.append("path")
          .attr("d", "M0,10 L5,-9 L10,10 L5,5 Z")
          .attr("transform", "translate(-5,-4)")
          .attr("fill", "#334155")
          .attr("stroke", "#ffffff").attr("stroke-width", 0.8);
        gn.append("text").attr("x", 0).attr("y", 20)
          .attr("text-anchor", "middle")
          .attr("font-size", "10px").attr("font-weight", 600)
          .attr("fill", "#334155")
          .text("N");
      }
      if (meta.scalebar) {
        panel.gScale = panel.gFurn.append("g").attr("class", "scalebar");
        updateScaleBar(panel, 1);
      }
    }

    function updateScaleBar(panel, zk) {
      if (!panel.gScale) return;
      panel.gScale.selectAll("*").remove();
      if (typeof panel.projection.invert !== "function") return;
      // Ground distance across 100px at the panel center, corrected for
      // the current zoom scale, then rounded to a 1/2/5 x 10^n mileage.
      var cx = panel.w / 2, cy = panel.h / 2;
      var p1 = panel.projection.invert([cx - 50, cy]);
      var p2 = panel.projection.invert([cx + 50, cy]);
      if (!p1 || !p2) return;
      var miPerPx = d3.geoDistance(p1, p2) * 6371 * 0.621371 / 100 / (zk || 1);
      if (!Number.isFinite(miPerPx) || miPerPx <= 0) return;
      var target = miPerPx * 110;
      var pow = Math.pow(10, Math.floor(Math.log(target) / Math.LN10));
      var niceMi = pow;
      [2, 5, 10].forEach(function (mult) {
        if (mult * pow <= target) niceMi = mult * pow;
      });
      var px = niceMi / miPerPx;
      var lblTxt = (niceMi >= 1 ? d3.format(",.0f")(niceMi) : String(niceMi)) + " mi";
      var g = panel.gScale
        .attr("transform", "translate(" + (panel.margin.left + 8) + "," + (panel.h - 16) + ")");
      g.append("rect").attr("x", -5).attr("y", -13)
        .attr("width", px + 12 + lblTxt.length * 6.2).attr("height", 20)
        .attr("fill", "#ffffff").attr("opacity", 0.75).attr("rx", 3);
      g.append("path")
        .attr("d", "M0,-4 L0,2 L" + px.toFixed(1) + ",2 L" + px.toFixed(1) + ",-4")
        .attr("fill", "none").attr("stroke", "#334155").attr("stroke-width", 1.2);
      g.append("text").attr("x", px + 6).attr("y", 2)
        .attr("font-size", "10px").attr("fill", "#334155")
        .text(lblTxt);
    }

    // Length of a legend text in the 12px sans-serif that .legend text uses.
    // It is measured on a canvas because an SVG text in a hidden tab or
    // iframe measures 0.
    var legendCtx = document.createElement("canvas").getContext("2d");
    function legendLength(s) {
      legendCtx.font = "12px sans-serif";
      return legendCtx.measureText(s).width;
    }

    // Write an axis label of the bivariate legend, with its arrow, and return
    // its length.  A label longer than maxLen ends in "…" and shows its full
    // text on hover.
    function axisLabel(textSel, label, maxLen) {
      label = String(label);
      var n = label.length, s = label + " →";
      while (n > 1 && legendLength(s) > maxLen) s = label.slice(0, --n).trim() + "… →";
      textSel.text(s);
      if (n < label.length) textSel.append("title").text(label);
      return legendLength(s);
    }

    function drawLegend(panel, palette) {
      panel.gLegend.selectAll("*").remove();
      var lx = panel.w - panel.margin.right + 14;
      var ly = 28;
      panel.gLegend.attr("transform", "translate(" + lx + "," + ly + ")");

      if (renderType === "hexbin") {
        drawSeqLegend(panel, palette.scale, palette.varLabel);
        return;
      }

      if (palette.mode === "bivariate") {
        var k = Math.max(14, Math.min(24, Math.round((panel.margin.right - 60) / nBins)));
        var side = nBins * k;
        var legendTitle = panel.gLegend.append("text").attr("x", 0).attr("y", -8)
          .attr("font-weight", 600).text("Bivariate scale");
        d3.cross(d3.range(nBins), d3.range(nBins)).forEach(function (pair) {
          var i = pair[0], j = pair[1];
          panel.gLegend.append("rect")
            .attr("x", i * k).attr("y", (nBins - 1 - j) * k)
            .attr("width", k).attr("height", k)
            .attr("fill", biv[j + i * nBins]);   // i = x class, j = y class, as in colorFn
        });
        axisLabel(panel.gLegend.append("text").attr("x", 0).attr("y", side + 14),
          palette.xLab, panel.margin.right - 16);
        // The y label rises from the foot of the squares.  If it is longer than
        // they are, the squares move down by the difference, so that the label
        // ends below the title.  It may use the height of the map, less the
        // text under the squares.
        var under = meta.zeroneutral ? 37 : 18;
        var yLen = axisLabel(panel.gLegend.append("text")
          .attr("transform", "translate(" + (side + 12) + "," + side + ") rotate(-90)"),
          palette.yLab, Math.max(side, panel.h - ly - under));
        if (yLen > side) {
          legendTitle.attr("y", -8 - (yLen - side));
          panel.gLegend.attr("transform", "translate(" + lx + "," + (ly + yLen - side) + ")");
        }
        if (meta.zeroneutral) {
          panel.gLegend.append("rect")
            .attr("x", 0).attr("y", nBins * k + 24)
            .attr("width", 10).attr("height", 10).attr("fill", "#e2e8f0");
          panel.gLegend.append("text").attr("x", 15).attr("y", nBins * k + 33)
            .text(meta.zerolabel || "Zero in both");
        }
      }
      else if (palette.mode === "x" || palette.mode === "y") {
        // keys go right under the colour classes (the zero key used to sit at a fixed y = 160, leaving a gap)
        var yKey = drawSeqLegend(panel, palette.scale, palette.varLabel) + 8;
        if (meta.zeroneutral) { drawZeroCapacityKey(panel, yKey); yKey += 18; }
        drawNoDataKey(panel, yKey, palette);
      }
      else if (palette.mode === "diff") {
        var title = palette.comparable
          ? (palette.yLab + " − " + palette.xLab)
          : "Rank(" + palette.yLab + ") − Rank(" + palette.xLab + ")";
        drawDivLegend(panel, palette.diffScale, title);
      }
      else if (palette.mode === "ratio") {
        drawDivLegend(panel, palette.ratioScale, palette.yLab + " / " + palette.xLab + " (log)");
      }
    }

    function drawSeqLegend(panel, scale, label) {
      if (!scale || !scale.range) return 0;
      panel.gLegend.append("text").attr("x", 0).attr("y", -8)
        .attr("font-weight", 600).text(label);
      var colors = scale.range();
      var quantiles = scale.quantiles ? scale.quantiles() : [];
      var bw = 20, bh = Math.max(14, Math.min(20, Math.round((panel.h - 60) / colors.length)));
      if (meta.nodatalabel) {   // in a short panel, leave room for the keys under the classes
        bh = Math.max(9, Math.min(bh, Math.floor((panel.h - 36 - (meta.zeroneutral ? 36 : 18)) / colors.length)));
      }
      colors.forEach(function (c, i) {
        panel.gLegend.append("rect")
          .attr("x", 0).attr("y", i * bh)
          .attr("width", bw).attr("height", bh).attr("fill", c);
        var lbl;
        if (!quantiles.length) lbl = "All values";
        else if (i === 0) lbl = "< " + fmt(quantiles[0]);
        else if (i === colors.length - 1) lbl = "≥ " + fmt(quantiles[quantiles.length - 1]);
        else lbl = fmt(quantiles[i - 1]) + " – " + fmt(quantiles[i]);
        panel.gLegend.append("text").attr("x", bw + 6).attr("y", i * bh + bh / 2 + 4).text(lbl);
      });
      return colors.length * bh;
    }

    // "No data" key: drawn when the panel shows a shape or point whose value is missing (grey) or, with no filter,
    // slider or search active, a shape with no data row (class "dim").  It counts from the data, not from the fill,
    // because scheme(greys) has #ccc as a class color.  Opt-in: the label is nodatalabel(); without it no key is drawn.
    function drawNoDataKey(panel, y, palette) {
      var lbl = meta.nodatalabel;
      if (!lbl) return;
      var v = palette.mode === "x" ? palette.xVar : palette.yVar;
      var nGrey = 0, nDim = 0;
      function count(row) {
        if (!row) { if (!filtersActive()) nDim++; }
        else if (passes(row) && !Number.isFinite(num(row[v]))) nGrey++;
      }
      if (renderType === "points") {
        panel.gPts.selectAll("circle").each(function (p) { count(p.row); });
      } else {
        panel.gMap.selectAll("path.region").each(function (d) { count(index.get(padId(d.id, idwidth))); });
      }
      if (!nGrey && !nDim) return;
      panel.gLegend.append("rect")
        .attr("x", 0).attr("y", y).attr("width", 20).attr("height", 14)
        .attr("fill", nGrey ? "#ccc" : "#f1f5f9")
        .attr("stroke", "#94a3b8").attr("stroke-width", 0.5);
      // a label too long for the margin ends in "…" and shows its full text on hover
      var full = String(lbl), n = full.length, s = full, maxLen = panel.margin.right - 40;
      while (n > 1 && legendLength(s) > maxLen) s = full.slice(0, --n).trim() + "…";
      var t = panel.gLegend.append("text").attr("x", 26).attr("y", y + 11).text(s);
      if (n < full.length) t.append("title").text(full);
    }

    function drawZeroCapacityKey(panel, y) {
      panel.gLegend.append("rect")
        .attr("x", 0).attr("y", y)
        .attr("width", 10).attr("height", 10).attr("fill", "#e2e8f0");
      panel.gLegend.append("text").attr("x", 15).attr("y", y + 9)
        .text(meta.zerolabel || "Zero");
    }

    function drawDivLegend(panel, scale, label) {
      panel.gLegend.append("text").attr("x", 0).attr("y", -8)
        .attr("font-weight", 600).text(label);
      var colors = scale.range();
      var domain = scale.domain();
      var bw = 20, bh = Math.max(12, Math.min(18, Math.round((panel.h - 60) / colors.length)));
      colors.forEach(function (c, i) {
        panel.gLegend.append("rect")
          .attr("x", 0).attr("y", (colors.length - 1 - i) * bh)   // largest value on top
          .attr("width", bw).attr("height", bh).attr("fill", c);
      });
      var nb = colors.length;
      panel.gLegend.append("text").attr("x", bw + 6).attr("y", bh / 2 + 4).text(fmt(domain[1]));
      panel.gLegend.append("text").attr("x", bw + 6).attr("y", nb * bh - bh / 2 + 4).text(fmt(domain[0]));
      panel.gLegend.append("text").attr("x", bw + 6).attr("y", (nb / 2) * bh + 4).text("0");
    }

    function repaint() {
      panels.forEach(paintPanel);
      updateMeta();
    }

    // ---- Controls panel --------------------------------------------------
    var controlsRoot = d3.select("#controls");

    function buildControls() {
      controlsRoot.selectAll("*").remove();

      // Mode toggle only meaningful for choropleth/bivariate (not hexbin/points)
      if (renderType !== "hexbin" && renderType !== "points"
          && !state.multiples && allowedModes.length > 1) {
        controlsRoot.append("h3").text("Comparison mode");
        var modeBox = controlsRoot.append("div").attr("class", "modes");
        allowedModes.forEach(function (m) {
          modeBox.append("button")
            .attr("type", "button")
            .classed("active", m === state.mode)
            .text(modeNice(m, meta))
            .on("click", function () {
              state.mode = m;
              modeBox.selectAll("button").classed("active", false);
              d3.select(this).classed("active", true);
              buildPanels();
              repaint();
            });
        });
      }
      else if (renderType !== "hexbin" && renderType !== "points" && state.multiples) {
        controlsRoot.append("h3").text("Small multiples");
        controlsRoot.append("div").style("font-size", ".8rem").style("color", "var(--muted)")
          .text(allowedModes.length + " panels: " +
                allowedModes.map(function (m) { return modeNice(m, meta); }).join(", "));
      }

      if (meta.search) {
        controlsRoot.append("h3").style("margin-top", "12px").text("Search");
        controlsRoot.append("input")
          .attr("type", "search")
          .attr("placeholder", "Filter by name…")
          .on("input", function () {
            state.search = (this.value || "").toLowerCase();
            repaint();
          });
      }

      if (meta.swap && hasYvar) {
        controlsRoot.append("button")
          .style("margin-top", "10px")
          .attr("type", "button")
          .text("Swap axes (X ⇄ Y)")
          .on("click", function () {
            state.swap = !state.swap;
            // the mode buttons name the measure that each one shows
            var m2 = !state.swap ? meta : { xlabel: meta.ylabel, xvar: meta.yvar, ylabel: meta.xlabel, yvar: meta.xvar };
            controlsRoot.selectAll(".modes button").text(function (d, i) { return modeNice(allowedModes[i], m2); });
            repaint();
          });
      }

      if ((ctrl.filters || []).length) {
        controlsRoot.append("h3").style("margin-top", "14px").text("Filters");
        ctrl.filters.forEach(function (f) {
          controlsRoot.append("label").text(f.label);
          var sel = controlsRoot.append("select")
            .on("change", function () {
              state.filters[f.var] = this.value;
              repaint();
            });
          sel.append("option").attr("value", "__all__").text("All (" + f.values.length + ")");
          f.values.forEach(function (v) {
            sel.append("option").attr("value", v).text(v);
          });
        });
      }

      if ((ctrl.sliders || []).length) {
        controlsRoot.append("h3").style("margin-top", "14px").text("Range filters");
        ctrl.sliders.forEach(function (s) { buildSlider(controlsRoot, s); });
      }

      // v0.8.0 Layers section: one checkbox per toggleable layer.
      var canLabel = showLabels && renderType !== "hexbin" && renderType !== "points";
      var drawableOv = overlays.filter(function (ov) {
        try { return overlayFeatures(ov).length > 0; } catch (e) { return true; }
      });
      if (drawableOv.length || raster || canLabel) {
        controlsRoot.append("h3").style("margin-top", "14px").text("Layers");
        var lbox = controlsRoot.append("div").attr("class", "layerbox");
        var layerToggle = function (key, text) {
          var lab = lbox.append("label").attr("class", "layerrow");
          lab.append("input").attr("type", "checkbox")
            .property("checked", state.layersOn[key] !== false)
            .on("change", function () {
              state.layersOn[key] = this.checked;
              repaint();
            });
          lab.append("span").text(text);
        };
        overlays.forEach(function (ov) {
          // no checkbox for an overlay this map cannot draw (an object the
          // geography file does not have)
          var n = 0;
          try { n = overlayFeatures(ov).length; } catch (e) { n = 1; }
          if (n) layerToggle("ov_" + ov.key, ov.label || ov.key);
        });
        if (raster)   layerToggle("raster", raster.label || "Raster image");
        if (canLabel) layerToggle("labels", "Name labels");
      }

      var hasZoom = meta.zoom !== 0;
      var dlpos = (meta.downloadpos || "side").toLowerCase();
      var hideExport = (dlpos === "none");
      var exportInFooter = (dlpos === "below");

      if (hasZoom || ((meta.download || meta.datatable) && !hideExport && !exportInFooter)) {
        controlsRoot.append("h3").style("margin-top", "14px").text("View");
        if (hasZoom) {
          controlsRoot.append("button")
            .attr("type", "button")
            .style("margin-bottom", "6px")
            .text("Reset zoom")
            .on("click", resetZoom);
        }
        if ((meta.download || meta.datatable) && !hideExport && !exportInFooter) {
          buildExportMenu(controlsRoot);
        }
      }

      controlsRoot.append("div").attr("class", "meta").attr("id", "metabox");

      // Footer placement: when downloadpos=below, build the Export menu
      // (and Reset zoom button) into the under-chart footer instead.  If
      // that leaves the side controls panel empty, collapse the layout to
      // a single column so the page doesn't reserve the 240px sidebar.
      if (exportInFooter && !hideExport) {
        var foot = d3.select("#chart-footer").classed("active", true);
        foot.selectAll("*").remove();
        if (hasZoom) {
          foot.append("button").attr("type", "button")
            .text("Reset zoom").on("click", resetZoom);
        }
        if (meta.download || meta.datatable) {
          buildExportMenu(foot);
        }
      }
      // If the controls panel ended up holding only the metabox, collapse.
      var ctrlChildren = controlsRoot.node().children;
      var nonMeta = 0;
      for (var i = 0; i < ctrlChildren.length; i++) {
        if (!d3.select(ctrlChildren[i]).classed("meta")) nonMeta++;
      }
      if (nonMeta === 0) {
        controlsRoot.classed("empty", true);
        d3.select(".panels").classed("no-sidebar", true);
      }
    }

    // ---- Export menu (PNG/SVG/CSV/View data/Print to PDF) ----------------
    function buildExportMenu(root) {
      var wrap = root.append("div").attr("class", "exportmenu");
      var btn = wrap.append("button")
        .attr("type", "button")
        .attr("class", "exportbtn")
        .attr("aria-haspopup", "true")
        .attr("aria-expanded", "false")
        .html("Export &#9662;");
      var menu = wrap.append("div").attr("class", "exportlist").style("display", "none");

      function addItem(label, fn) {
        menu.append("button")
          .attr("type", "button")
          .text(label)
          .on("click", function () {
            closeMenu();
            fn();
          });
      }
      function openMenu()  { menu.style("display", "block"); btn.attr("aria-expanded", "true"); }
      function closeMenu() { menu.style("display", "none");  btn.attr("aria-expanded", "false"); }

      btn.on("click", function (ev) {
        ev.stopPropagation();
        if (menu.style("display") === "none") openMenu();
        else closeMenu();
      });
      // Close on outside click
      d3.select(document).on("click.exportmenu", function () { closeMenu(); });
      menu.on("click", function (ev) { ev.stopPropagation(); });

      if (meta.download) {
        addItem("Download PNG", downloadPNG);
        addItem("Download SVG", downloadSVG);
        addItem("Print to PDF…", printToPDF);
      }
      if (meta.datatable) {
        addItem("Download CSV", downloadCSV);
        addItem("View data table", toggleDataTable);
      }
    }

    function resetZoom() {
      panels.forEach(function (p) {
        if (p.zoom) p.svg.transition().duration(500).call(p.zoom.transform, d3.zoomIdentity);
      });
    }

    function buildSlider(root, s) {
      var span = s.max - s.min;
      var pad = span === 0 ? 1 : 0;
      var lo = state.sliders[s.var][0];
      var hi = state.sliders[s.var][1];

      var box = root.append("div").attr("class", "sliderbox");
      var lbl = box.append("div").attr("class", "lbl");
      lbl.append("span").attr("class", "name").text(s.label);
      var vlbl = lbl.append("span").attr("class", "vals").text(fmt(lo) + " – " + fmt(hi));

      var track = box.append("div").attr("class", "track");
      var fill = track.append("div").attr("class", "fill");

      var inputLo = track.append("input")
        .attr("type", "range").attr("min", s.min - pad).attr("max", s.max + pad)
        .attr("step", "any").property("value", lo);
      var inputHi = track.append("input")
        .attr("type", "range").attr("min", s.min - pad).attr("max", s.max + pad)
        .attr("step", "any").property("value", hi);

      function updateFill() {
        var v0 = +inputLo.property("value");
        var v1 = +inputHi.property("value");
        if (v0 > v1) { var t = v0; v0 = v1; v1 = t; }
        var pct0 = (v0 - s.min) / (span || 1) * 100;
        var pct1 = (v1 - s.min) / (span || 1) * 100;
        fill.style("left", pct0 + "%").style("width", (pct1 - pct0) + "%");
        vlbl.text(fmt(v0) + " – " + fmt(v1));
        state.sliders[s.var] = [v0, v1];
      }
      updateFill();
      inputLo.on("input", function () { updateFill(); repaint(); });
      inputHi.on("input", function () { updateFill(); repaint(); });
    }

    function updateMeta() {
      var pass = data.filter(passes).length;
      d3.select("#metabox").html(
        "<strong>" + pass + "</strong> of " + data.length + (renderType === "points" ? " points" : " features") + " shown"
      );
    }

    function downloadPNG() {
      if (state.multiples) compositePNG(panels);
      else compositePNG([panels[0]]);
    }

    // ---- Styles of the saved PNG and SVG --------------------------------
    // The border comes from the page, so linecolor() and linewidth() are
    // kept; the label rules repeat those that sparkta2_writehtml.ado writes.
    function exportCSS() {
      var stroke = "#fff", width = ".45px";
      var node = document.querySelector("path.region:not(.hl)");
      if (node) {
        var cs = window.getComputedStyle(node);
        stroke = cs.stroke || stroke;
        width = cs.strokeWidth || width;
      }
      return ".region{stroke:" + stroke + ";stroke-width:" + width + "}" +
        ".region.dim{fill:#f1f5f9}" +
        ".legend text{font:12px sans-serif;fill:#334155}" +
        ".maplabel{paint-order:stroke;stroke:#fff;stroke-width:2.4px;stroke-linejoin:round;fill:#334155}" +
        ".ovlabel{paint-order:stroke;stroke:#fff;stroke-width:3px;stroke-linejoin:round;fill:#0f172a;font-weight:600}" +
        "text{font-family:-apple-system,sans-serif}";
    }

    // ---- SVG download: serialize the live SVG with inlined CSS -----------
    function downloadSVG() {
      var panelList = state.multiples ? panels : [panels[0]];
      var inlineCSS = exportCSS();

      if (panelList.length === 1) {
        var clone = panelList[0].svg.node().cloneNode(true);
        clone.setAttribute("xmlns", "http://www.w3.org/2000/svg");
        clone.setAttribute("width",  panelList[0].w);
        clone.setAttribute("height", panelList[0].h);
        var styleEl = document.createElementNS("http://www.w3.org/2000/svg", "style");
        styleEl.textContent = inlineCSS;
        clone.insertBefore(styleEl, clone.firstChild);
        var svgText = new XMLSerializer().serializeToString(clone);
        var blob = new Blob([svgText], { type: "image/svg+xml;charset=utf-8" });
        triggerDownload(blob, "sparkta2_map.svg");
        return;
      }

      // Small-multiples: stack panels in a single SVG so the export is one file.
      var totalW = Math.max.apply(null, panelList.map(function (p) { return p.w; }));
      var totalH = panelList.reduce(function (s, p) { return s + p.h + 24; }, 0);
      var outer = document.createElementNS("http://www.w3.org/2000/svg", "svg");
      outer.setAttribute("xmlns", "http://www.w3.org/2000/svg");
      outer.setAttribute("width",  totalW);
      outer.setAttribute("height", totalH);
      var s2 = document.createElementNS("http://www.w3.org/2000/svg", "style");
      s2.textContent = inlineCSS;
      outer.appendChild(s2);
      var yOff = 0;
      panelList.forEach(function (p) {
        var g = document.createElementNS("http://www.w3.org/2000/svg", "g");
        g.setAttribute("transform", "translate(0," + yOff + ")");
        // Copy all children of the panel SVG into the wrapping <g>.
        var src = p.svg.node();
        for (var i = 0; i < src.childNodes.length; i++) {
          g.appendChild(src.childNodes[i].cloneNode(true));
        }
        outer.appendChild(g);
        yOff += p.h + 24;
      });
      var outerText = new XMLSerializer().serializeToString(outer);
      var blob2 = new Blob([outerText], { type: "image/svg+xml;charset=utf-8" });
      triggerDownload(blob2, "sparkta2_multiples.svg");
    }

    // ---- CSV download: serialize the bound data rows --------------------
    function downloadCSV() {
      var rows = data;
      if (!rows || !rows.length) {
        alert("No data to download.");
        return;
      }
      // Stable, predictable column order: id, name, x, y, lat, lon, then
      // f__/s__/t__ helper columns last.  Skip helper-prefix names in the
      // header by mapping them back to their bare variable name.
      var coreCols = ["id", "name", "x", "y", "lat", "lon"];
      var keys = Object.keys(rows[0]);
      var fCols = keys.filter(function (k) { return k.indexOf("f__") === 0; });
      var sCols = keys.filter(function (k) { return k.indexOf("s__") === 0; });
      var tCols = keys.filter(function (k) { return k.indexOf("t__") === 0; });
      var ordered = coreCols.filter(function (k) { return keys.indexOf(k) >= 0; })
        .concat(fCols).concat(sCols).concat(tCols);

      // Header line uses the variable's real name (strip f__/s__/t__).
      var displayHead = ordered.map(function (k) {
        if (k.indexOf("f__") === 0) return k.slice(3);
        if (k.indexOf("s__") === 0) return k.slice(3);
        if (k.indexOf("t__") === 0) return k.slice(3);
        if (k === "x") return meta.xvar || "x";
        if (k === "y") return meta.yvar || "y";
        return k;
      });

      function csvCell(v) {
        if (v == null) return "";
        var s = String(v);
        if (s.indexOf(",") >= 0 || s.indexOf("\"") >= 0 || s.indexOf("\n") >= 0) {
          return "\"" + s.replace(/"/g, "\"\"") + "\"";
        }
        return s;
      }

      var lines = [ displayHead.map(csvCell).join(",") ];
      rows.forEach(function (r) {
        lines.push(ordered.map(function (k) { return csvCell(r[k]); }).join(","));
      });
      var csv = lines.join("\n");
      var blob = new Blob([csv], { type: "text/csv;charset=utf-8" });
      triggerDownload(blob, "sparkta2_data.csv");
    }

    // ---- Toggle the collapsible data-view table -------------------------
    function toggleDataTable() {
      var host = d3.select("#datatable");
      if (host.empty()) return;
      var shown = host.classed("open");
      if (shown) {
        host.classed("open", false).style("display", "none").html("");
        return;
      }
      // Build a simple, scrollable HTML table.  Only show rows that pass the
      // active filters/sliders/search so what the user reads matches what
      // the map shows.
      var rows = data.filter(passes);
      var coreCols = ["id", "name", "x", "y", "lat", "lon"];
      var keys = rows.length ? Object.keys(rows[0]) : [];
      var fCols = keys.filter(function (k) { return k.indexOf("f__") === 0; });
      var sCols = keys.filter(function (k) { return k.indexOf("s__") === 0; });
      var tCols = keys.filter(function (k) { return k.indexOf("t__") === 0; });
      var ordered = coreCols.filter(function (k) { return keys.indexOf(k) >= 0; })
        .concat(fCols).concat(sCols).concat(tCols);
      function head(k) {
        if (k.indexOf("f__") === 0) return k.slice(3);
        if (k.indexOf("s__") === 0) return k.slice(3);
        if (k.indexOf("t__") === 0) return k.slice(3);
        if (k === "x") return meta.xvar || "x";
        if (k === "y") return meta.yvar || "y";
        return k;
      }
      var html = "<div class='dt-header'><strong>Data behind the map</strong> "
        + "<span class='dt-count'>" + rows.length + " of " + data.length + " rows shown</span>"
        + "<button type='button' class='dt-close' aria-label='Close'>&times;</button></div>";
      html += "<div class='dt-scroll'><table class='dt-table'><thead><tr>";
      ordered.forEach(function (k) { html += "<th>" + esc(head(k)) + "</th>"; });
      html += "</tr></thead><tbody>";
      // Cap visible rows to keep the DOM light; CSV download has the full set.
      var MAX = 500;
      rows.slice(0, MAX).forEach(function (r) {
        html += "<tr>";
        ordered.forEach(function (k) {
          var v = r[k];
          html += "<td>" + esc(v == null ? "" : v) + "</td>";
        });
        html += "</tr>";
      });
      html += "</tbody></table></div>";
      if (rows.length > MAX) {
        html += "<div class='dt-truncated'>Showing first " + MAX + " of "
          + rows.length + " rows — use <em>Download CSV</em> for the full set.</div>";
      }
      host.html(html).classed("open", true).style("display", "block");
      host.select(".dt-close").on("click", toggleDataTable);
    }

    // ---- Print to PDF: open the browser's print dialog ------------------
    function printToPDF() {
      // The browser-native print path is the most reliable way to a PDF
      // without bundling a 70KB jsPDF lib.  Use a CSS print sheet to hide
      // the controls and show only the map.  The user picks "Save as PDF"
      // in the print dialog.
      window.print();
    }

    function triggerDownload(blob, filename) {
      var url = URL.createObjectURL(blob);
      var a = document.createElement("a");
      a.href = url; a.download = filename;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      setTimeout(function () { URL.revokeObjectURL(url); }, 5000);
    }

    // ---- Animate-on-view: fade regions in when chart enters viewport ----
    function setupAnimateOnView() {
      if (!meta.animate) return;
      if (typeof IntersectionObserver === "undefined") {
        // Older browser: fall back to immediate fade-in.
        triggerAnimation();
        return;
      }
      var fired = false;
      var target = document.getElementById("map") || document.getElementById("panels");
      if (!target) return;
      var io = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting && !fired) {
            fired = true;
            io.disconnect();
            if (_animIO === io) _animIO = null;
            triggerAnimation();
          }
        });
      }, { threshold: 0.2 });
      io.observe(target);
      _animIO = io;
    }

    function triggerAnimation() {
      // Stagger by feature index for a "sweep across the map" effect; keep
      // total duration short (under 900ms) so it doesn't feel sluggish.
      panels.forEach(function (panel) {
        var sel;
        if (renderType === "hexbin") sel = panel.gHex.selectAll("path.hex");
        else if (renderType === "points") sel = panel.gPts.selectAll("circle");
        else sel = panel.gMap.selectAll("path.region");
        if (!sel || sel.empty()) return;
        var n = sel.size();
        sel.style("opacity", 0)
           .transition()
           .duration(450)
           .delay(function (d, i) { return Math.min(450, i * (450 / Math.max(1, n))); })
           .style("opacity", null);
      });
    }

    function compositePNG(panelList) {
      var scale = 2;
      var totalW = Math.max.apply(null, panelList.map(function (p) { return p.w; }));
      var totalH = panelList.reduce(function (s, p) { return s + p.h + 24; }, 0);
      var canvas = document.createElement("canvas");
      canvas.width  = totalW * scale;
      canvas.height = totalH * scale;
      var ctx = canvas.getContext("2d");
      ctx.fillStyle = "#ffffff";
      ctx.fillRect(0, 0, canvas.width, canvas.height);

      var inlineCSS = exportCSS();

      var yOffset = 0;
      var loaded = 0;
      panelList.forEach(function (panel, i) {
        var pw = panel.w, ph = panel.h;
        var node = panel.svg.node();
        var clone = node.cloneNode(true);
        clone.setAttribute("xmlns", "http://www.w3.org/2000/svg");
        clone.setAttribute("width", pw);
        clone.setAttribute("height", ph);
        var styleEl = document.createElementNS("http://www.w3.org/2000/svg", "style");
        styleEl.textContent = inlineCSS;
        clone.insertBefore(styleEl, clone.firstChild);
        var svgText = new XMLSerializer().serializeToString(clone);
        var url = "data:image/svg+xml;charset=utf-8;base64," + btoa(unescape(encodeURIComponent(svgText)));
        var img = new Image();
        var yi = yOffset;
        img.onload = function () {
          ctx.drawImage(img, 0, yi * scale, pw * scale, ph * scale);
          loaded++;
          if (loaded === panelList.length) {
            canvas.toBlob(function (blob) {
              var dl = document.createElement("a");
              dl.download = "sparkta2_" + (panelList.length > 1 ? "multiples" : "map") + ".png";
              dl.href = URL.createObjectURL(blob);
              dl.click();
              setTimeout(function () { URL.revokeObjectURL(dl.href); }, 5000);
            });
          }
        };
        img.onerror = function () { loaded++; };
        img.src = url;
        yOffset += ph + 24;
      });
    }

    buildControls();
    buildPanels();
    repaint();
    setupAnimateOnView();

    if (meta.zoomto) {
      // Tokens arrive RAW from Stata; pad with the ACTIVE tab's idwidth so
      // one zoomto() list matches across dashtab tabs with different widths.
      var wantFips = (meta.zoomto || "").split("|").filter(Boolean)
        .map(function (w) { return padId(w, idwidth); });
      if (wantFips.length) {
        var toZoom = features.filter(function (f) { return wantFips.indexOf(padId(f.id, idwidth)) >= 0; });
        panels.forEach(function (p) { zoomToFeatures(p, toZoom); });
      }
    }
  }

  window.sparkta2Render = render;
})();
