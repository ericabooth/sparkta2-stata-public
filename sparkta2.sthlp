{smcl}
{* *! version 0.8.19  27dec2026}{...}
{vieweralsosee "" "--"}{...}
{vieweralsosee "[R] sparkta" "help sparkta"}{...}
{vieweralsosee "[R] spmap" "help spmap"}{...}
{title:Title}

{phang}
{bf:sparkta2} {hline 2} Interactive choropleth, bivariate, hexbin, and point
maps and native D3 charts from Stata, with other chart types passed to
sparkta.


{title:Description}

{pstd}
{cmd:sparkta2} is a thin dispatcher around these engines:

{phang2}o  A bundled D3 v7 {bf:map engine} that handles {cmd:type(bivariate)},
{cmd:type(choropleth)}, {cmd:type(hexbin)}, and {cmd:type(points)}.{p_end}

{phang2}o  A bundled D3 v7 {bf:chart engine} that handles native non-map
chart types: {cmd:type(donut)}, {cmd:type(bar2)}, {cmd:type(line2)},
{cmd:type(divbar)} (Pew-style diverging stacked bar for Likert / survey
items), and {cmd:type(barrace)} (animated bar chart race).  These all
have the Export menu, the {cmd:datatable} option, and the
{cmd:animate} option.{p_end}

{phang2}o  Fahad Mirza's
{browse "https://github.com/fahad-mirza/sparkta_stata":{bf:sparkta}}
chart package, used for every other {cmd:type()} value
({cmd:bar}, {cmd:line}, {cmd:scatter}, {cmd:pie}, {cmd:violin},
{cmd:histogram}, CI bar, CI line, area, bubble, and the stacked variants).
Install {cmd:sparkta} separately if you intend to use those chart types.{p_end}

{pstd}
{bf:Note on}{cmd: bar }{bf:vs}{cmd: bar2}{bf:.}  {cmd:type(bar)} and
{cmd:type(line)} go to sparkta, so do-files written for sparkta's bar and
line syntax (several variables, {cmd:stat()}, {cmd:fit()}, {cmd:over()} with
stat=mean, ...) work unchanged.  The charts drawn by the bundled engine are
named {cmd:type(bar2)} and {cmd:type(line2)}.  They have the Export menu,
{cmd:datatable}, and {cmd:animate}, and they take simpler input: {cmd:bar2}
takes one numeric variable with {cmd:name()}, {cmd:line2} takes two
({it:y x}), and both accept an optional {cmd:over()}.

{pstd}
{cmd:sparkta2} requires Stata 17 or newer.

{pstd}
{cmd:dashtab()} draws one full map or chart per level of a variable, behind a
tab bar.  {cmd:overlays()}, {cmd:maplabels}, and {cmd:rasterimage()} add
layers to a map.  See
{help sparkta2##layers:Higher-order tabs, overlays, and raster underlays} and
examples 9k to 9n below.  {help sparkta2##versions:Version history} lists what
each release added.

{pstd}
{bf:line2 axis order (read this before a line chart).}  For
{cmd:type(line2)} the varlist is {it:y x}: name the {bf:vertical}
(measure) variable {bf:first} and the {bf:horizontal} variable
{bf:second}, e.g. {cmd:sparkta2 generation month, type(line2)} draws
generation up the vertical axis against month across the horizontal.
{cmd:xlabel()} titles the horizontal axis and {cmd:ylabel()} the
vertical, matching the on-screen axes rather than the varlist position.
Without them, each axis takes the label of the variable drawn on it.  The
vertical axis includes zero, and a zero line is drawn when the values have
both signs.  The horizontal axis shows plain numbers, so use a year or another
number a reader knows: a Stata date appears as its number of days.

{pstd}
{bf:Negative values and long legends in bar2.}  {cmd:bar2} draws negative
values from a zero line.  With {cmd:stacked}, positive values go up (or right)
and negative values down (or left), and with {cmd:normalize} each value is a
share of the sum of the absolute values in its stack.  Without {cmd:over()}, a
diverging {cmd:scheme()} such as {bf:rdbu} colors the bars by sign.  The {cmd:over()} legend wraps onto extra rows;
after six rows it ends with the number of groups left.

{pstd}
Map design borrows from Mike Bostock's Observable notebooks
({browse "https://observablehq.com/@d3/bivariate-choropleth":bivariate-choropleth},
{browse "https://observablehq.com/@mbostock/methods-of-comparison-compared":methods-of-comparison-compared},
{browse "https://observablehq.com/@d3/zoom-to-bounding-box":zoom-to-bounding-box}),
and from the D3 Graph Gallery
({browse "https://d3-graph-gallery.com/graph/hexbinmap_geo_label.html":hexbin map},
{browse "https://d3-graph-gallery.com/graph/backgroundmap_country.html":background map}).
{cmd:d3-hexbin} v0.2.2 is bundled for the hexbin renderer (BSD 3-Clause,
© Mike Bostock).


{title:Syntax}

{p 8 16 2}
Maps (handled by sparkta2 directly):
{p_end}
{p 8 16 2}
{cmd:sparkta2} {it:xvar} [{it:yvar}] {ifin} {cmd:,} {cmd:id(}{it:idvar}{cmd:)}
{cmd:type(}{it:maptype}{cmd:)} [{it:map_options}]
{p_end}

{p 8 16 2}
Native charts (handled by sparkta2 directly, v0.7.0+):
{p_end}
{p 8 16 2}
{cmd:sparkta2} {it:xvar} [{it:yvar}] {ifin} {cmd:,}
{cmd:type(}donut{c |}bar2{c |}line2{c |}divbar{c |}barrace{cmd:)}
[ {cmd:name(}{it:catvar}{cmd:)} {cmd:over(}{it:groupvar}{cmd:)}
{cmd:level(}{it:lvlvar}{cmd:)} {cmd:time(}{it:tvar}{cmd:)} {it:chart_options} ]
{p_end}

{p 8 16 2}
Other charts (passed to sparkta, in the syntax the installed sparkta expects):
{p_end}
{p 8 16 2}
{cmd:sparkta2} {it:charttype} {it:varlist} [{cmd:,} {it:sparkta_options}]
{p_end}
{p 8 16 2}
{cmd:sparkta2} {it:varlist} {cmd:,} {cmd:type(}{it:charttype}{cmd:)} [{it:sparkta_options}]
{p_end}
{p 8 8 2}
Either form works for every chart type, and for the map and native types too
(for example {cmd:sparkta2 choropleth} {it:var}{cmd:, id(fips)}).  sparkta 3.6.1
(GitHub, October 2026) takes the type as its first word, {cmd:sparkta scatter y x};
earlier versions, including the one on SSC, take {cmd:type()}.  {cmd:sparkta2}
reads the installed sparkta's version and writes the call the way that version
expects, so the same do-file runs with either.  It also translates the box and
violin names that 3.6.1 renamed ({cmd:hbox}/{cmd:hboxplot},
{cmd:hviolin}/{cmd:hviolinplot}).  With no type, the call goes to sparkta's
default bar chart.  {cmd:type(donut)} uses the {cmd:sparkta2} D3 donut (one
slice per row of {cmd:name()}) unless you use {cmd:over()} without {cmd:name()}
or add a sparkta-only donut option ({cmd:cutout()}, {cmd:rotation()},
{cmd:circumference()}, {cmd:sliceborder()}, {cmd:hoveroffset()},
{cmd:pielabels}, abbreviations included); those calls go to sparkta's donut.
The D3 donut shows shares of a total, so its values must be non-negative
with a positive sum; otherwise it stops with an error (r(459)).
{cmd:sparkta2} leaves {cmd:r()} and {cmd:e()} as it found them, so
{cmd:marginsplot}, {cmd:eventstudy}, and {cmd:matrix(r(table))} work after
{cmd:margins} or {cmd:estat}.  When the first word is both a chart type and a
variable name (for example {cmd:area}), it is read as a variable if you also
give {cmd:type()}, and as the chart type otherwise.  Give the type once:
a second {cmd:type()} (or {cmd:ty()}), or a {cmd:type()} that names two
types, stops with r(198).  Option names are lowercase in Stata, so
{cmd:TYPE(map)} is not read as {cmd:type()}; it reaches sparkta as an
unknown option.  A map needs a map type: an untyped call with {cmd:id()}
goes to sparkta and prints a note suggesting {cmd:type(map)}.  A relative
{cmd:export()} path is passed to sparkta as a full path in the working folder.  To force one syntax, set
{cmd:global sparkta2_sparkta_syntax new} or {cmd:old}; any other value is
ignored with a note.  {cmd:coefplot}, {cmd:eventstudy}, and
{cmd:marginsplot} need sparkta 3.6.0 or later; with an older sparkta,
{cmd:sparkta2} stops with an error that says so.  When a sparkta call fails
and more than one {cmd:sparkta.ado} or {cmd:sparkta.jar} is on the adopath,
{cmd:sparkta2} lists the copies, since an ado from one version loading the
jar of another is a common cause.
{p_end}

{p 8 16 2}
Combined dashboard:
{p_end}
{p 8 16 2}
{cmd:sparkta2_dashboard,} {cmd:files(}{it:list}{cmd:)} {cmd:export(}{it:path}{cmd:)}
[{cmd:titles(}{it:pipelist}{cmd:)} {cmd:heights(}{it:numlist}{cmd:)}
{cmd:title(}{it:string}{cmd:)} {cmd:subtitle(}{it:string}{cmd:)} {cmd:tabs}
{cmd:tx2036style} {cmd:noopen}]
{p_end}
{p 8 8 2}
See {help sparkta2##dashboard:Combining outputs: sparkta2_dashboard} below.
{p_end}

{phang}
Map {cmd:type()} values:

{phang2}{bf:bivariate}  - two-variable joint NxN choropleth (default 3x3){p_end}
{phang2}{bf:choropleth} - one-variable sequential choropleth{p_end}
{phang2}{bf:hexbin}     - hexagonal aggregation of feature centroids or lat/lon points{p_end}
{phang2}{bf:points}     - circles at lat/lon (ZIP centroids, addresses){p_end}
{phang2}{bf:map}        - auto-pick: bivariate if two vars, choropleth if one{p_end}


{title:Options}

{synoptset 32 tabbed}{...}
{synopthdr}
{synoptline}
{syntab :Identification + geometry}
{synopt :{cmd:id(}{it:varname}{cmd:)}}id variable. 5-digit county FIPS, 5-digit ZIP, 2-digit state FIPS, 11-digit tract GEOID, etc. Numeric ids are zero-padded to {cmd:idwidth()}; string ids are left as-is and only padded when shorter than {cmd:idwidth()}.{p_end}
{synopt :{cmd:name(}{it:varname}{cmd:)}}display name for tooltips and the search box{p_end}
{synopt :{cmd:geo(}{it:string}{cmd:)}}geography label; chooses {it:<geo>_counties.topojson} or {it:<geo>.geojson}. Default {bf:texas}{p_end}
{synopt :{cmd:layer(}{it:string}{cmd:)}}TopoJSON object to draw. The bundled Texas file has {bf:counties} (default), {bf:states}, and {bf:nation}; your own file may have others. Upper and lower case do not matter, unless two objects differ only in case. If omitted, the engine uses counties, districts, zctas, or tracts if the file has one, and otherwise the first object.{p_end}
{synopt :{cmd:idwidth(}{it:#}{cmd:)}}zero-pad width for short {cmd:id()} values; default 5. Ids longer than this width are written verbatim, without truncation.{p_end}
{synopt :{cmd:lat(}{it:varname}{cmd:)}}numeric latitude (required for {cmd:type(points)}; optional for {cmd:type(hexbin)}){p_end}
{synopt :{cmd:lon(}{it:varname}{cmd:)}}numeric longitude{p_end}

{syntab :Rendering style}
{synopt :{cmd:type(}{it:string}{cmd:)}}{bf:bivariate} | {bf:choropleth} | {bf:hexbin} | {bf:points} | {bf:map}{p_end}
{synopt :{cmd:scheme(}{it:string}{cmd:)}}bivariate: {bf:rdbu|bupu|gnbu|puor}; sequential: {bf:blues|reds|greens|oranges|purples|greys|viridis|magma|inferno|plasma|cividis}; diverging (diff and ratio modes): {bf:rdbu|brbg|puor|rdylbu}.  Maps default to {bf:rdbu} (bivariate) or {bf:blues}; another name prints a note and the map uses its default.  A name from another family, such as {bf:rdbu} on a one-variable map, also gives the default, without a note.  Native charts take the sequential names, the diverging names ({bf:rdbu|brbg|puor|rdylbu|rdylgn}; they apply to {cmd:divbar} and to {cmd:bar2} without {cmd:over()} when values have both signs, and other charts draw in {bf:blues}), and two categorical palettes: {bf:tableau10} (neutral; ten colors, extended by interpolation past ten categories) and {bf:tx2036} (the author's internal house palette, used only on request).  {cmd:type(donut)} defaults to {bf:tableau10}, {cmd:divbar} to {bf:rdbu}, and the other charts to {bf:blues}; an unknown name prints a note and the chart uses its default.{p_end}
{synopt :{cmd:bins(}{it:#}{cmd:)}}quantile bins per axis (bivariate). Default 3, the palette as designed; other values blend it.  A value outside 2-5 is moved to the nearer end with a note.{p_end}
{synopt :{cmd:classes(}quantile{c |}jenks{c |}equal{c |}std{cmd:)}}how choropleth/bivariate/hexbin values are binned (v0.8.1); default {bf:quantile}. {bf:jenks} = Fisher-Jenks natural breaks; {bf:equal} = equal intervals over [min,max]; {bf:std} = one-standard-deviation steps centered on the mean. Applies to the bivariate x/y axis scales, the x/y single-measure modes, and hexbin aggregates; the diff and ratio modes keep their symmetric diverging scales regardless.{p_end}
{synopt :{cmd:breaks(}{it:numlist}{cmd:)}}2 to 8 explicit ascending cutpoints for single-measure classifications (choropleth x/y modes and hexbin; v0.8.1). Number of classes = number of cuts + 1. Cannot be combined with {cmd:type(bivariate)} (r(198): use {cmd:classes()} there) nor with a non-quantile {cmd:classes()} (r(198): specify one or the other). Legend rows show the cut values.{p_end}
{synopt :{cmd:basemap}}draw a faded states/nation outline behind the focused features (background-map style){p_end}
{synopt :{cmd:linecolor(}{it:color}{cmd:)}}focused-layer border color (any CSS color); default white (v0.8.2){p_end}
{synopt :{cmd:linewidth(}{it:#}{cmd:)}}focused-layer border width in SVG px; default 0.45 (v0.8.2){p_end}
{synopt :{cmd:basemapcolor(}{it:color}{cmd:)}}basemap outline color; default #cbd5e1 (v0.8.2){p_end}
{synopt :{cmd:basemapwidth(}{it:#}{cmd:)}}basemap outline width in SVG px; default 0.6 (v0.8.2){p_end}
{synopt :{cmd:hexradius(}{it:#}{cmd:)}}hexagon radius in SVG units; default 18{p_end}
{synopt :{cmd:hexstat(}{it:string}{cmd:)}}hexbin aggregate: {bf:mean} (default) | {bf:sum} | {bf:median} | {bf:count} | {bf:min} | {bf:max}{p_end}
{synopt :{cmd:pointsize(}{it:#}{cmd:)}}circle radius for {cmd:type(points)}; default 4{p_end}

{syntab :Map furniture (v0.8.1)}
{synopt :{cmd:scalebar}}miles scale bar at the bottom-left of the map, on a translucent chip. Zoom-aware: recomputes its round-number length (1/2/5 x 10^n miles) as you zoom. Computed from the projection at the panel center; suppressed automatically if the projection cannot invert there.{p_end}
{synopt :{cmd:northarrow}}north arrow at the top-left. Under rotated conic projections north is exact only at the central meridian; treat as cartographic furniture.{p_end}

{syntab :Comparison-mode toggle}
{synopt :{cmd:mode(}{it:string}{cmd:)}}initial mode: {bf:bivariate|x|y|diff|ratio}; another value prints a note and the map opens in the first allowed mode{p_end}
{synopt :{cmd:modes(}{it:string}{cmd:)}}allowed modes in toggle (pipe-sep), e.g. {bf:bivariate|diff|ratio}{p_end}
{synopt :{cmd:comparable}}x and y are in the same units: the difference map shows y minus x in those units{p_end}
{synopt :{cmd:multiples}}small-multiples: one panel per mode in a responsive grid{p_end}

{syntab :Interactivity}
{synopt :{cmd:filters(}{it:varlist}{cmd:)}}categorical filter dropdowns; one per variable.  The class breaks and the legend follow the features that pass the filters and sliders{p_end}
{synopt :{cmd:sliders(}{it:varlist}{cmd:)}}dual-handle range sliders (numeric); one per variable{p_end}
{synopt :{cmd:tooltipvars(}{it:varlist}{cmd:)}}extra fields rendered as a data table inside the tooltip (maps, {cmd:donut}, {cmd:bar2}, {cmd:line2}, and {cmd:divbar}; {cmd:barrace} has no tooltip){p_end}
{synopt :{cmd:search}}in-browser name-search box (filters by {cmd:name()}){p_end}
{synopt :{cmd:counties(}{it:idlist}{cmd:)}}restrict the map to a pipe- or space-separated list of {cmd:id()} values{p_end}
{synopt :{cmd:zoomto(}{it:idlist}{cmd:)}}auto-zoom to the bounding box of these ids on load{p_end}
{synopt :{cmd:nozoom}}disable pan, zoom, and click-to-zoom{p_end}
{synopt :{cmd:swapbutton}}include a "Swap axes" button (bivariate / diff / ratio){p_end}
{synopt :{cmd:download}}include an "Export" menu (PNG, SVG, Print to PDF){p_end}
{synopt :{cmd:downloadpos(}{it:string}{cmd:)}}{cmd:side}|{cmd:below}|{cmd:none}: Export menu placement (v0.7.2){p_end}
{synopt :{cmd:datatable}}add "Download CSV" + "View data table" to the Export menu{p_end}
{synopt :{cmd:animate}}fade map features in when the chart scrolls into view{p_end}
{synopt :{cmd:tx2036style}}{it:internal}: the author's house style (house page colors + Montserrat font); off by default.  See {help sparkta2##housestyle:Colors and the internal house style}{p_end}
{synopt :{cmd:zeroneutral}}maps: draw exact zeros in neutral grey and compute the class breaks from the positive values, for variables where zero means "none" and no value is negative (v0.8.7; off by default){p_end}
{synopt :{cmd:zerolabel(}{it:string}{cmd:)}}legend text for those zeros; default {cmd:Zero} ({cmd:Zero in both} on bivariate maps){p_end}
{synopt :{cmd:nodatalabel(}{it:string}{cmd:)}}maps (sequential legend): adds a legend key with this text while the map shows a grey shape or point (missing value) or, with no filter, slider or search active, a pale shape with no data row; off without it (v0.8.19){p_end}
{synopt :{cmd:wraplabel(}{it:string}{cmd:)}}{cmd:auto}|{cmd:on}|{cmd:off}: category-label wrap policy (v0.7.3; for {cmd:bar2}/{cmd:divbar}){p_end}
{synopt :{cmd:gutterwidth(}{it:#}{cmd:)}}explicit left-margin width in px for horizontal category labels (v0.7.3){p_end}
{synopt :{cmd:projection(}{it:string}{cmd:)}}{cmd:albers_usa}|{cmd:albers_tx}|{cmd:albers}|{cmd:mercator}; default is auto by {cmd:geo()}{p_end}
{synopt :{cmd:rotate(}{it:lambda} [{it:phi}]{cmd:)}}override projection rotation in degrees{p_end}
{synopt :{cmd:parallels(}{it:p1 p2}{cmd:)}}override Albers standard parallels in degrees{p_end}
{synopt :{cmd:center(}{it:lon lat}{cmd:)}}override projection center in degrees{p_end}

{syntab :Native chart types only (donut, bar2, line2, divbar, barrace)}
{synopt :{cmd:name(}{it:varname}{cmd:)}}category (bar2, donut, barrace) or item ({cmd:divbar}) label variable.  {cmd:bar2} bars and {cmd:donut} slices appear in the order of the data, so sort the data before the call.{p_end}
{synopt :{cmd:over(}{it:varname}{cmd:)}}grouping variable: side-by-side groups for {cmd:bar2}, series for {cmd:line2}{p_end}
{synopt :{cmd:horizontal}}horizontal bars ({cmd:bar2}){p_end}
{synopt :{cmd:stacked}}stack the {cmd:over()} groups instead of placing them side by side ({cmd:bar2}){p_end}
{synopt :{cmd:normalize}}scale each stack to 100% ({cmd:bar2} with {cmd:stacked}){p_end}
{synopt :{cmd:directlabels}}print the value on each bar.  Works on every bar variant (single, grouped, and stacked; horizontal and vertical) and on {cmd:divbar}, where it is on by default.  {cmd:donut} always labels its larger slices.  Stacked and diverging segments get a centred, contrast-aware label and segments too narrow to fit one are skipped, so the value stays available in the tooltip{p_end}
{synopt :{cmd:innerradius(}{it:#}{cmd:)}}donut hole as a fraction of the outer radius; default 0.55{p_end}
{synopt :{cmd:level(}{it:varname}{cmd:)}}response-level variable ({cmd:divbar}; required){p_end}
{synopt :{cmd:levelorder(}{it:a}{c |}{it:b}{c |}{it:...}{cmd:)}}explicit response order, pipe-separated ({cmd:divbar}).  Type each level exactly as it is in the data; a level left out is not drawn, and a note names it{p_end}
{synopt :{cmd:centerlevel(}{it:string}{cmd:)}}response level the diverging baseline is centred on ({cmd:divbar}){p_end}
{synopt :{cmd:suppressaxis}}drop the bottom axis ({cmd:divbar}; on by default there){p_end}
{synopt :{cmd:time(}{it:varname}{cmd:)}}time variable, shown as a number ({cmd:barrace}; required).  A category without a row at some time has no bar in that frame{p_end}
{synopt :{cmd:top(}{it:#}{cmd:)}}categories shown per frame ({cmd:barrace}); default 12{p_end}
{synopt :{cmd:duration(}{it:#}{cmd:)}}total animation seconds ({cmd:barrace}); default 25{p_end}
{synopt :{cmd:fps(}{it:#}{cmd:)}}accepted, but has no effect; {cmd:duration()} sets the speed{p_end}

{syntab :Higher-order tabs (v0.8.0)}
{synopt :{cmd:dashtab(}{it:varname}{cmd:)}}one full map per level of {it:varname}, with a tab bar above the output; string or labeled-numeric, 2-10 levels ({cmd:levelsof} order); native types only{p_end}
{synopt :{cmd:dashtabgeo(}{it:a}{c |}{it:b}{c |}{it:...}{cmd:)}}per-tab {cmd:geo()}, pipe-separated in {cmd:levelsof} order; empty entries fall back to {cmd:geo()}{p_end}
{synopt :{cmd:dashtablayer(}{it:a}{c |}{it:b}{c |}{it:...}{cmd:)}}per-tab {cmd:layer()}, pipe-separated{p_end}
{synopt :{cmd:dashtabidwidth(}{it:# #...}{cmd:)}}per-tab {cmd:idwidth()}, space-separated{p_end}
{synopt :{cmd:dashtabstyle(}tabs{c |}buttons{cmd:)}}underline tab strip (default) or pill buttons ("dashbuttons"){p_end}

{syntab :Overlays and raster underlays (v0.8.0)}
{synopt :{cmd:overlays(}{it:tokens}{cmd:)}}checkbox-toggleable layers on top of the data layer: each token is a variable (client-side dissolve into labelled group boundaries) or a TopoJSON object name (boundary mesh){p_end}
{synopt :{cmd:overlaycolors(}{it:list}{cmd:)}}CSS colors (named or #hex) for the overlay strokes: one value for all overlays or one per {cmd:overlays()} token in order; default #0f172a (v0.8.1). Requires {cmd:overlays()}; without it, the command exits with r(198).{p_end}
{synopt :{cmd:overlaywidths(}{it:numlist}{cmd:)}}overlay stroke widths in SVG px, one for all or one per token; default 1.3 (v0.8.1). Widths keep their on-screen size while zooming. Requires {cmd:overlays()}.{p_end}
{synopt :{cmd:overlaydash(}{it:list}{cmd:)}}{bf:solid} | {bf:dashed} | {bf:dotted} per token; default solid (v0.8.1). Dash patterns keep their on-screen scale under zoom. Requires {cmd:overlays()}.{p_end}
{synopt :{cmd:maplabels}}feature name labels at centroids, with a "Name labels" checkbox; regions-based types only (choropleth/bivariate){p_end}
{synopt :{cmd:labelsize(}{it:#}{cmd:)}}label font size in SVG px; default 9{p_end}
{synopt :{cmd:rasterimage(}{it:file}{cmd:)}}georeferenced raster image under the data layer, base64-embedded (PNG/JPG/GIF/WebP); requires {cmd:rasterbounds()} and Stata's Python integration{p_end}
{synopt :{cmd:rasterbounds(}{it:west south east north}{cmd:)}}raster extent in decimal degrees{p_end}
{synopt :{cmd:rasteropacity(}{it:#}{cmd:)}}raster opacity, 0-1; default 0.75{p_end}
{synopt :{cmd:rasterlabel(}{it:str}{cmd:)}}checkbox label for the raster layer; default = image filename{p_end}

{syntab :Output}
{synopt :{cmd:title(}{it:string}{cmd:)}}{p_end}
{synopt :{cmd:subtitle(}{it:string}{cmd:)}}{p_end}
{synopt :{cmd:note(}{it:string}{cmd:)}}{p_end}
{synopt :{cmd:xlabel(}{it:string}{cmd:)}}label for the {bf:horizontal} axis (and the x-measure in legends/tooltips). Default (v0.8.1): the variable label of the variable actually on that axis, then the varname; the label is used in legends, mode-toggle buttons, and tooltips; among the native charts, only {cmd:line2} draws axis titles. For {cmd:line2} the varlist is {it:y x} (see below), so the horizontal axis is the {bf:second} variable and {cmd:xlabel()} defaults from it.{p_end}
{synopt :{cmd:ylabel(}{it:string}{cmd:)}}label for the {bf:vertical} axis (and the y-measure); same variable-label default. For {cmd:line2} the vertical axis is the {bf:first} variable, so {cmd:ylabel()} defaults from it.{p_end}
{synopt :{cmd:export(}{it:path}{cmd:)}}output HTML path; default {bf:sparkta2_}{it:type}{bf:.html} for charts and {bf:sparkta2_}{it:type}{bf:_}{it:geo}{bf:.html} for maps, in the working folder.  An existing page with that name is replaced.  The command stops if the path is the dataset in memory, a file that it reads, or a .dta, .do, or .ado file{p_end}
{synopt :{cmd:offline}}embed D3 + topojson-client + d3-hexbin inline, so the page needs no internet to view.  Without {cmd:offline} those libraries load from cdn.jsdelivr.net when the page is opened.{p_end}
{synopt :{cmd:noopen}}do not auto-open the result in the default browser{p_end}
{synopt :{cmd:width(}{it:#}{cmd:)}}svg viewBox width; default 980{p_end}
{synopt :{cmd:height(}{it:#}{cmd:)}}svg viewBox height; default 828 for maps and 644 for native charts{p_end}
{synoptline}

{phang}
{cmd:[if] [in]} qualifiers are honored: excluded rows are not embedded
in the page at all.  On a map the corresponding feature renders as dim
grey; on a native chart the row is simply left out.


{title:Browser interactions and the Stata options that produce them}

{pstd}
Every interactive control in the rendered HTML is enabled by a specific
Stata option. The table below maps the option to the in-browser behavior.

{synoptset 32 tabbed}{...}
{synopthdr:Browser control / behavior}
{synoptline}
{synopt :{cmd:mode(...) modes(...)}}A row of buttons appears at the top of the controls panel. Clicking switches the colour palette among bivariate / x-only / y-only / y - x (diff) / y/x (ratio). Only one panel is shown at a time.{p_end}
{synopt :{cmd:multiples}}Suppresses the mode toggle and instead lays out every mode in {cmd:modes()} side-by-side in a responsive grid. Filters and sliders update all panels simultaneously.{p_end}
{synopt :{cmd:comparable}}By default the difference map first rescales each measure to 0 to 1 over its range (the legend calls this a rank). {cmd:comparable} shows y minus x in the original units; use it only when x and y share units.{p_end}
{synopt :{cmd:filters(varlist)}}Each variable becomes a dropdown. Selecting a value dims every county whose value differs (it keeps its outline but goes to light grey).{p_end}
{synopt :{cmd:sliders(varlist)}}Each variable becomes a dual-handle range slider. Dragging the handles dims counties whose value lies outside the range.{p_end}
{synopt :{cmd:search}}Adds a text input. Typing dims counties whose {cmd:name()} doesn't contain the typed substring (case-insensitive).{p_end}
{synopt :{cmd:counties(fips_list)}}The data of counties not in the list are not embedded; their shapes are drawn in light grey. Add {cmd:zoomto()} to fill the view with the chosen set.{p_end}
{synopt :{cmd:[if] [in]}}Same effect as {cmd:counties()} but expressed as a Stata logical condition. Excluded rows are not embedded.{p_end}
{synopt :{cmd:zoomto(fips_list)}}On page load, the projection is auto-zoomed to the bounding box of the listed features.{p_end}
{synopt :{it:default (no} {cmd:nozoom}{it:)}}Mouse wheel zooms in/out. Drag pans. On choropleth and bivariate maps, {bf:clicking a feature} zooms the map to that feature's bounding box. {bf:Double-clicking} the map resets to the initial view. A {bf:Reset zoom} button appears in the controls panel.{p_end}
{synopt :{cmd:nozoom}}All of the above are disabled, and the map renders statically. Use for slide exports.{p_end}
{synopt :{cmd:swapbutton}}A "Swap axes (X ⇄ Y)" button appears. Clicking flips the variable assignment for bivariate/diff/ratio.{p_end}
{synopt :{cmd:download}}An "Export" dropdown appears with {bf:Download PNG} (full SVG rasterised, all panels at 2x), {bf:Download SVG} (live SVG with inlined CSS), and {bf:Print to PDF{c 133}} (opens the browser print dialog with a print-only stylesheet that hides the controls panel and tooltip).{p_end}
{synopt :{cmd:datatable}}Extends the Export menu with {bf:Download CSV} (every row of the map or of the open tab, including {cmd:tooltipvars()}; the {cmd:id()}, {cmd:name()}, {cmd:lat()}, and {cmd:lon()} columns are named id, name, lat, and lon, and the others keep their Stata names) and {bf:View data table} (a collapsible scrollable HTML table beneath the chart showing the rows that pass the active filters/sliders/search; capped at 500 visible rows for performance; use CSV for the full set).{p_end}
{synopt :{cmd:animate}}On first paint, the map is invisible; an IntersectionObserver fires when the chart scrolls into view and the features fade in over ~450ms with a small per-feature stagger. The animation runs once and does not re-trigger on subsequent scrolls.{p_end}
{synopt :{cmd:downloadpos()}}Places the Export menu either in the side controls panel ({cmd:side}, default), in a right-aligned footer below the chart ({cmd:below}), or hides it entirely ({cmd:none}).  When set to {cmd:below} and there are no other controls (no filters, sliders, modes, search), the side panel collapses entirely so the page doesn't reserve the 240px sidebar.  On a map, also add {cmd:nozoom}.{p_end}
{synopt :{cmd:tx2036style}}{it:Internal house style, off by default.}  Switches the page colors to the author's house colors, loads Montserrat from Google Fonts as the HTML body font, and tightens typography (heavy h1 weight, kerning).  SVG text stays on the system stack so {cmd:getComputedTextLength} measurements (used by divbar wrap, donut label suppression) stay stable across the async font load, and the page falls back to a system sans-serif if the font cannot load.  Add {cmd:scheme(tx2036)} on a native chart for the house palette as well.{p_end}
{synopt :{cmd:wraplabel()}}Controls how long category labels render on {cmd:type(bar2)} (horizontal) and {cmd:type(divbar)}.  {cmd:auto} (default for bar2) wraps when the longest label exceeds ~28 characters.  {cmd:on} (default for divbar; aliased {cmd:wrap}) always wraps to a multi-line block.  All settings work with and without {cmd:over()}.  {cmd:off} (aliased {cmd:truncate}) renders a single line and truncates with a Unicode ellipsis (...) when a label exceeds the gutter width.  No effect on the other chart types or on vertical bars.{p_end}
{synopt :{cmd:sorted(}{it:string}{cmd:)}}accepted by the native charts so that older do-files run; it has no effect, and the bars appear in the order of the data.{p_end}
{synopt :{cmd:gutterwidth()}}Override the left-margin width in pixels for the category-label gutter on horizontal {cmd:bar2} and on {cmd:divbar}.  Default depends on context: 160 (bar2 no-wrap), 300 (bar2 wrap), 300 (divbar).  Useful for tight grid embeds where you want to trade wrap fidelity for a narrower chart.{p_end}
{synopt :{cmd:projection()}}Picks the d3 projection.  Default is auto: {cmd:geo(texas)} and other Texas files such as {cmd:geo(texas_districts)} (any name that starts with {cmd:texas_} or {cmd:tx_}) -> {bf:albers_tx} (Texas-tuned d3.geoAlbers: rotate=[101.5,0], center=[0,31.5], parallels=[27.5,36.5], which draws the panhandle's top edge flat); {cmd:geo(us)} or {cmd:layer(states|nation)} -> {bf:albers_usa} (the d3.geoAlbersUsa composite with AK/HI insets); any other geography gets an Albers projection centered on its own features, unless it spans most of the country, in which case {bf:albers_usa} is used.  Explicit values: {bf:albers_usa}, {bf:albers_tx}, {bf:albers} (generic Albers; use with {cmd:rotate()}/{cmd:parallels()}/{cmd:center()} to tune), {bf:mercator}.  {help sparkta2##projection:Projection tuning} below gives the settings that earlier versions used.{p_end}
{synopt :{cmd:rotate() parallels() center()}}Numeric overrides applied on top of the chosen preset.  {cmd:rotate(}{it:lambda}{cmd:)} or {cmd:rotate(}{it:lambda phi}{cmd:)} sets the projection rotation in degrees.  {cmd:parallels(}{it:p1 p2}{cmd:)} sets the two Albers standard parallels in degrees.  {cmd:center(}{it:lon lat}{cmd:)} sets the projection center in degrees.  These have no effect under {cmd:projection(albers_usa)} because the composite projection does not expose them.{p_end}
{synopt :{cmd:tooltipvars(varlist)}}Each listed variable becomes a labelled row in the tooltip table when hovering over a county/ZIP/state. Labels use {cmd:variable label} when present.{p_end}
{synopt :{cmd:basemap}}A faded {bf:states} (or {bf:nation}) outline is drawn behind the focused features and remains visible at every zoom level.{p_end}
{synopt :{cmd:hexradius() hexstat()}}Active only for {cmd:type(hexbin)}. Hovering a hex shows its aggregate value and a sample of the points it contains.{p_end}
{synopt :{cmd:pointsize()}}Active only for {cmd:type(points)}. Hovering a circle shows the underlying ZIP/feature record.{p_end}
{synopt :{cmd:dashtab()}}A tab strip renders above the output, with one tab per level of the variable, labelled by the string value / value label.  Clicking a tab swaps in that level's full map or chart.  {cmd:dashtabstyle(buttons)} restyles the underline strip as pill buttons.{p_end}
{synopt :{cmd:overlays() maplabels rasterimage()}}A {bf:Layers} section appears in the controls panel: one checkbox per overlay (labelled by the variable label or object name), a {bf:Name labels} checkbox for {cmd:maplabels}, and a checkbox for the raster underlay (named by {cmd:rasterlabel()}).  {cmd:maplabels} text counter-scales against pan/zoom so its on-screen size stays constant.{p_end}
{synopt :Mode toggle (auto)}If two or more modes are allowed, a button row appears.  Click a button to switch the active mode.  Disabled when {cmd:multiples} is on.{p_end}
{synoptline}


{title:Data prep: getting your data into the right shape}

{pstd}
{bf:Every map needs} an {cmd:id} (county FIPS, ZIP, state
FIPS, …) and at least one numeric measure to color by.  Add a {cmd:name}
variable for readable hover text.  Beyond that, prep needs differ
by map type:

{phang}
{bf:choropleth / bivariate (polygon types)}{break}
{cmd:id()} must match the topojson's feature ids exactly after zero-padding
to {cmd:idwidth()}. For Texas counties that means 5-digit FIPS; pad to 5
with {cmd:tostring fips, replace force format("%05.0f")} or pass the
numeric var and let sparkta2 do it.  Pre-aggregate to one row per feature
({cmd:collapse (mean) value, by(fips)}); a duplicate id stops the
command with r(459).  Missing values render as
{bf:no data} (grey), show N/A in the tooltip, and are left out of the class
breaks; use {cmd:[if] !missing(value)} if you want to drop them entirely.

{phang}
{bf:points (graduated symbols at lat/lon)}{break}
You need {cmd:lat()} and {cmd:lon()} (decimal degrees, WGS84) and they must
both be non-missing on every row you want to plot. Drop missing-coord rows
first: {cmd:drop if missing(lat) | missing(lon)}.  {cmd:id()} can be ZIP,
parcel id, or anything unique; the topojson is still used for the underlying
geography (county outline shows beneath the points).

{phang}
{bf:hexbin}{break}
If you pass {cmd:lat()} and {cmd:lon()}, each row is one point
and the hex aggregation runs over the lat/lon set (useful for ZIP-level
or school-level points).  If you don't pass lat/lon, the engine falls back to
the feature centroids of {cmd:layer()} and aggregates the value bound to
each feature (used for county-level hexagons).  {cmd:hexstat()} chooses the
aggregator; default {bf:mean}.  Points with a missing value are left out of
the hexagons.

{phang}
{bf:Categorical filters and labelled numerics}{break}
{cmd:filters(varlist)} accepts a string variable or a
numeric variable with a value label.  Pass {cmd:label define} +
{cmd:label values} on your numeric region/category codes BEFORE calling
sparkta2; the dropdown shows the value label, not the raw number.
Without a value label, numeric codes are displayed as raw numbers.
Multi-word string
values like {bf:"Middle / Jr. High"} are preserved as single dropdown
entries (no whitespace tokenization).

{phang}
{bf:Sliders}{break}
{cmd:sliders(varlist)} require numeric variables only.  The slider range is
auto-set from the {cmd:summarize, meanonly} min/max; the data shouldn't
have a single repeated value (span 0 collapses the slider).  If the
variable is fully missing on the active rows, the slider is skipped with a
warning rather than emitting invalid JSON.

{phang}
{bf:Tooltipvars}{break}
{cmd:tooltipvars(varlist)} accepts any mix of string, labelled numeric, and
unlabelled numeric.  String and labelled-numeric values render verbatim;
other numbers are rounded for reading: whole numbers with commas from 1,000
up, two decimals below that on maps, and one decimal (two below 1) on charts.
The CSV download has the values.  Set a {cmd:variable label} on each var so the tooltip row gets a
readable left column.

{phang}
{bf:Sanity checks before plotting}{break}
{cmd:assert !missing(fips)}; {cmd:isid fips} (one row per feature);
{cmd:tab region_n, missing} (verify your filter categories aren't all
missing); {cmd:summarize lat lon} (decimal degrees, not radians, not
degrees-minutes).


{title:Working outside Texas}

{pstd}
{cmd:sparkta2} includes Texas boundary files, but the engine itself is
geography-agnostic.  To map something other than Texas counties, use one of
the approaches below.

{phang}
{bf:Reuse the bundled topojson at a different layer.}{break}
{cmd:texas_counties.topojson} contains these layers: {bf:counties}
(254 TX, 5-digit FIPS), {bf:states} (56 features: the 50 states, DC, and
five territories; 2-digit FIPS), and {bf:nation} (one US outline). To draw
an all-US state choropleth, supply 2-digit state FIPS in {cmd:id()} and pass
{cmd:layer(states) idwidth(2)}. The same data drives {cmd:type(bivariate)}
when you have two measures for each state.

{phang}
{bf:Add a new geography.}{break}
Put a {bf:<geo>_counties.topojson} (TopoJSON) or a {bf:<geo>.geojson}
(GeoJSON FeatureCollection) in the working folder, in a folder on the adopath,
or in {bf:PLUS/s/sparkta2/}, where sparkta2 keeps its map files, and pass
{cmd:geo(<geo>)}.  If a TopoJSON file has several objects, name the one to
draw in {cmd:layer()}.  Standard pipeline for a TopoJSON file:

{phang2}1.  Download a shapefile (US Census TIGER for US geographies; Natural
Earth or GADM for international).{p_end}
{phang2}2.  Convert to TopoJSON with
{browse "https://mapshaper.org":mapshaper} or
{browse "https://github.com/topojson/topojson-server":topojson-server}.
Mapshaper has a GUI: drop the shapefile, "Export" as TopoJSON, pick a
quantization (1e5 is a good default).{p_end}
{phang2}3.  In mapshaper, set the {bf:id} attribute to whatever you'll
pass in {cmd:id()} (e.g. {cmd:GEOID} for US Census features); pad it to
the width you'll use with {cmd:idwidth()}.{p_end}
{phang2}4.  Save the file as
{it:<geo>_counties.topojson} next to {cmd:sparkta2_engine.js}, and
re-run {cmd:adopath ++ "<that dir>"}.{p_end}

{pstd}
If you want a custom backdrop (e.g. an Asia-Pacific map), include a
{bf:states} (regions/admin1) and {bf:nation} (country outline) object in
the same topojson; {cmd:basemap} will pick them up automatically.

{pstd}
For US-wide work outside Texas, the bundled topojson is sufficient via the
{cmd:layer(states)} trick; see examples 6 and 7 below.


{marker projection}{...}
{title:Projection tuning: Texas-tuned Albers and how to override it}

{pstd}
sparkta2 has projection presets, and options for an Albers projection of your
own:

{phang}1. {bf:albers_usa}: the d3.geoAlbersUsa composite with AK/HI insets.
Default for {cmd:geo(us)} and for any {cmd:layer(states|nation)} call.
Optimized for CONUS; centers near Kansas with parallels (29.5{c 176}, 45.5{c 176}).{p_end}

{phang}2. {bf:albers_tx}: a Texas-tuned d3.geoAlbers preset.  Default for
{cmd:geo(texas)} and other Texas files.  Settings: {bf:rotate=[101.5,0]},
{bf:parallels=[27.5,36.5]}, {bf:center=[0,31.5]}.{p_end}

{phang}3. {bf:mercator}: d3.geoMercator.  Useful for web-tile interop.
Produces a noticeable upward bulge in Texas because Mercator's polar
distortion grows quickly above ~30{c 176} N.{p_end}

{phang}4. {bf:albers}: a generic d3.geoAlbers with default settings.  Pair
with {cmd:rotate()}/{cmd:parallels()}/{cmd:center()} for arbitrary tuning.{p_end}

{pstd}
{bf:The lean of the panhandle.}  With {cmd:projection(albers_usa)}, the
panhandle's top edge leans about 3.3{c 176} downward on a map of Texas.  With
{cmd:projection(albers_tx) rotate(99) parallels(27.5 35.5)} it leans about
1.3{c 176}.  With the {bf:albers_tx} settings above it is horizontal.

{pstd}
{bf:The geometry.}  In Albers conic, lines of constant latitude render as
{bf:circular arcs} centered on the cone apex.  Two settings control how
any one latitude line slopes on the rendered map:

{phang}- The {bf:central meridian} (set by {cmd:rotate(}{it:lambda}{cmd:)})
determines where the arc {it:peaks}.  For the arc between two endpoints
to render as a horizontal chord, the central meridian must be at the
{bf:longitudinal midpoint} of those endpoints.{p_end}

{phang}- The {bf:standard parallels} (set by {cmd:parallels(}{it:phi1 phi2}{cmd:)})
mark where the projection is conformal (zero N-S distortion).  Placing
one parallel exactly at the latitude you want to render flat makes that
latitude line conformal.{p_end}

{pstd}
The Texas panhandle's top edge runs from 103{c 176} W to 100{c 176} W at 36.5{c 176} N.
Midpoint: {bf:101.5{c 176} W}.  Latitude: {bf:36.5{c 176} N}.  Those are the
albers_tx values.

{pstd}
{bf:Trade-off.}  With the central meridian at 101.5{c 176} W, longitude lines in
{bf:East Texas} tilt slightly more from vertical than with
{cmd:rotate(99)}: Sabine Pass (93.5{c 176} W) is 8{c 176} east of the central
meridian instead of 5.5{c 176}.  At Texas scale this is visually negligible,
but next to an albers_usa map of the same data, East Texas counties look
slightly rotated.

{pstd}
{bf:Common overrides.}

{phang}{cmd}* Less shear in East Texas, ~1.3 deg lean (the default in v0.6.1 to v0.7.7):{p_end}
{phang}{cmd}sparkta2 ..., geo(texas) projection(albers_tx) rotate(99) parallels(27.5 35.5){p_end}

{phang}{cmd}* The d3 composite with AK/HI insets, ~3.3 deg lean (the default before v0.6.1):{p_end}
{phang}{cmd}sparkta2 ..., geo(texas) projection(albers_usa){p_end}

{phang}{cmd}* Use plain Albers conic with custom parameters (no Texas-specific tuning):{p_end}
{phang}{cmd}sparkta2 ..., projection(albers) rotate(99) parallels(27.5 35.5) center(0 31.5){p_end}

{phang}{cmd}* Use Mercator (web-tile interop; Texas gets a slight upward bulge):{p_end}
{phang}{cmd}sparkta2 ..., projection(mercator){p_end}

{pstd}
{bf:Why your map might look tilted differently from this gallery.}
If your map's panhandle top is not flat (or is tilted more than expected),
check, in order:

{phang}1. The {cmd:geo()} value.  {cmd:geo(texas)} and other Texas files
({cmd:texas_districts}, or any name that starts with {cmd:texas_} or
{cmd:tx_}) default to albers_tx; {cmd:geo(us)} defaults to albers_usa; any
other geography defaults to an Albers projection centered on its features
(albers_usa in versions before v0.8.13).{p_end}

{phang}2. The {cmd:layer()} value.  {cmd:layer(states|nation)} forces
albers_usa regardless of {cmd:geo()}, so a {cmd:geo(texas) layer(states)}
call uses albers_usa, not albers_tx.{p_end}

{phang}3. Any explicit {cmd:projection() / rotate() / parallels() / center()}
overrides you've passed.  These take precedence over the preset defaults.{p_end}

{phang}4. The sparkta2 version installed.  Versions before v0.6.1 used
albers_usa for every map, and v0.6.1 to v0.7.7 used albers_tx with
{cmd:rotate(99) parallels(27.5 35.5)}.  Run any sparkta2 map call and the
line at the top of the Stata Results window prints the running
version.{p_end}


{marker layers}{...}
{title:Higher-order tabs, overlays, and raster underlays}

{pstd}
{bf:Higher-order tabs.}  Where {cmd:over()} breaks out subgroups within a
chart and {cmd:by()} makes small multiples, {cmd:dashtab(}{it:varname}{cmd:)}
renders one {bf:full map} per level of {it:varname}, with a tab bar above
the output.  {it:varname} is a string or labeled-numeric variable with
2-10 levels; tabs appear in {cmd:levelsof} order and take their labels
from the string value / value label.  Rows with a missing {cmd:dashtab()}
value appear on no tab.  {cmd:dashtab()} cannot be combined with
{cmd:counties()}, and is not available for sparkta pass-through types;
the call stops with an error that points to the {cmd:tabs} option of
{cmd:sparkta2_dashboard} instead (see example 9m).

{pstd}
{bf:Per-tab geometry.}  {cmd:dashtabgeo()} and {cmd:dashtablayer()} take
pipe-separated values in {cmd:levelsof} order; empty entries fall back to
{cmd:geo()} / {cmd:layer()}.  {cmd:dashtabidwidth()} takes space-separated
widths.  This is how one HTML file can show counties {bf:and} school
districts: {cmd:dashtab(level) dashtabgeo(texas|texas_districts) dashtabidwidth(5 7)}.
{cmd:dashtabstyle(buttons)} swaps the underline tab strip (the default,
{cmd:dashtabstyle(tabs)}) for pill buttons ("dashbuttons").

{pstd}
The native chart types ({cmd:donut}, {cmd:bar2}, {cmd:line2},
{cmd:divbar}, {cmd:barrace}) also accept {cmd:dashtab()} and
{cmd:dashtabstyle()} with the same semantics; the per-tab geo variants
apply to maps only.

{pstd}
{bf:Text in labels and titles.}  Category, group, level, and tab labels on
maps and native charts display exactly as they are in the data, including
{cmd:$}, quotes, {cmd:&}, and {cmd:<}.  {cmd:title()}, {cmd:subtitle()},
and {cmd:note()} are plain text, not HTML.  In a do-file, type a dollar sign
that stands before a letter as {cmd:\$}, as in {cmd:title("Revenue (\$M)")},
because Stata reads {cmd:$M} as a global macro.

{pstd}
{bf:Overlays.}  {cmd:overlays(}{it:tokens}{cmd:)} draws
checkbox-toggleable layers on {bf:top} of the data layer, each with its
own checkbox in the "Layers" controls section.  Each space-separated
token is either:

{phang2}o  a {bf:variable} in the data: the focused features are dissolved
client-side by that variable's value ({cmd:topojson.merge} in the browser;
no extra shapefile needed) and drawn as labelled group boundaries.
For example, {cmd:overlays(region)} draws Comptroller-region outlines
with region names on top of a county choropleth.  The checkbox label is
the variable label.{p_end}

{phang2}o  the {bf:name of another object} in the TopoJSON ({cmd:states},
{cmd:nation}, ...), drawn as a boundary mesh.  A token counts as a variable
only when a variable of exactly that name exists (abbreviations do not
capture it).  Object names match in upper or lower case, and a token that is
neither a variable nor an object in the file prints a note.{p_end}

{pstd}
{bf:Highlight layers.}  A dissolve variable may be {bf:sparse}: rows with
an empty (or missing) value belong to no group, so a variable that is
filled in for only a handful of features becomes a toggleable
{it:spotlight}.  For example, after
{cmd:replace keystudy = "Key study counties" if inlist(fips, 48201, 48113, 48439)},
{cmd:overlays(keystudy)} outlines just those counties.  When a
dissolved group has several disconnected parts (a scattered highlight
set, a region with islands), its label is placed at the centroid of the
{bf:largest} part rather than the multi-part centroid.

{pstd}
{bf:Per-overlay styling (v0.8.1).}  {cmd:overlaycolors(}{it:list}{cmd:)},
{cmd:overlaywidths(}{it:numlist}{cmd:)}, and
{cmd:overlaydash(}{it:list}{cmd:)} style each overlay stroke: CSS colors
(named or #hex; default #0f172a), widths in SVG px (default 1.3), and
solid {c |} dashed {c |} dotted (default solid).  Each option takes
either one value applied to every overlay or one value per
{cmd:overlays()} token in order.  Widths and dash patterns keep their
on-screen size while zooming, and dissolved-group labels are drawn in their
overlay's color.  Any of these options without {cmd:overlays()} is an
error (r(198)).

{pstd}
{bf:Overlays and GeoJSON files (v0.8.13).}  A variable in {cmd:overlays()}
works with a GeoJSON geography such as {bf:texas_districts.geojson}: each
group of features is outlined, with a border shared by two groups drawn
once, and {cmd:overlaycolors()}, {cmd:overlaywidths()}, and
{cmd:overlaydash()} apply.  A GeoJSON file has no shared arcs to merge, so
the outline is made with an SVG mask in place of a dissolve; it is offset
from the true boundary by less than a pixel, and a group in several
separate pieces gets one label at its overall centroid.  A layer token such
as {cmd:states} or {cmd:nation} names a second layer inside a TopoJSON
file, which a GeoJSON file does not have; {cmd:sparkta2} prints a note and
leaves that token out of the Layers box.

{pstd}
{bf:Name labels.}  {cmd:maplabels} adds feature name labels at centroids
(uses {cmd:name()}, falls back to the padded id), with a "Name labels"
checkbox in the Layers section.  Regions-based types only (choropleth /
bivariate; ignored for hexbin / points).  Labels counter-scale against
pan and zoom, so their on-screen size stays constant.  Practical up to a
few hundred features; for 1,000+ districts, toggle off or subset first.
{cmd:labelsize(}{it:#}{cmd:)} sets the label font size in SVG px
(default 9).

{pstd}
{bf:Raster underlays.}  {cmd:rasterimage(}{it:file}{cmd:)} draws a
georeferenced raster image {bf:under} the data layer, base64-embedded
into the HTML so the output stays fully offline (the file grows by ~4/3
of the image size; >20 MB errors, >2 MB prints a note).  PNG / JPG /
GIF / WebP.  Requires {cmd:rasterbounds(}{it:west south east north}{cmd:)}
in decimal degrees, plus Stata's Python integration; only raster
calls need Python.  Positioning projects the NW / SE corners and
stretches the image between them: exact under {cmd:projection(mercator)};
under the (default) Albers projections the graticule bends while the
pixels stay straight, so expect drift toward the edges of large extents.
That is fine for regional insets; use mercator for precise alignment.  The
raster is toggleable via its Layers checkbox;
{cmd:rasteropacity(}{it:#}{cmd:)} sets the opacity 0-1 (default 0.75) and
{cmd:rasterlabel(}{it:str}{cmd:)} sets the checkbox label (default = the
image filename).  The file name may start with {cmd:~}.

{pstd}
{bf:Tabbed dashboards.}  {cmd:sparkta2_dashboard} has a {cmd:tabs}
option: one tab per file instead of one long page.  Use it to switch among
sparkta pass-through charts at different aggregation levels, which cannot
use native {cmd:dashtab()}.


{title:Examples}

{pstd}
A do-file with most of the examples below (1 to 10, 9a, 9b, and 9d to 9j),
{bf:test_helpfile_examples.do}, is at the top level of the GitHub repository
({browse "https://github.com/ericabooth/sparkta2-stata-public":github.com/ericabooth/sparkta2-stata-public});
it is not part of the {cmd:net install}.  The Texas county demo data
({bf:texas_county_demo.csv}; random numbers, not real rates) are not copied
by {cmd:net install}.  This line puts them in the current folder:

{phang2}{cmd:. net get sparkta2, from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/")}{p_end}
{phang2}{cmd:. import delimited using texas_county_demo.csv, varnames(1) clear}{p_end}

{pstd}
The file has {cmd:fips}, {cmd:county}, {cmd:poverty_rate}, and
{cmd:uninsured_rate}.  Several examples also use {cmd:region_n}, {cmd:urban},
{cmd:median_income}, {cmd:life_expect}, and {cmd:pop_thou}, which
{bf:test_helpfile_examples.do} creates as synthetic variables near its top.

{pstd}
Each geography is downloaded by the first map that uses it.  The
school-district data used in examples 8 and 9
({bf:NCES_EDGE_Texas_District_Map.dta}) are not included; the do-file skips
those two examples unless you point it at your own copy.


{dlgtab:1. County bivariate choropleth: full UI}

{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    id(fips) name(county) type(bivariate) scheme(rdbu)         ///{p_end}
{phang}{cmd}    modes(bivariate|x|y|diff|ratio) comparable                 ///{p_end}
{phang}{cmd}    filters(region_n urban) sliders(poverty_rate uninsured_rate) ///{p_end}
{phang}{cmd}    tooltipvars(median_income life_expect)                     ///{p_end}
{phang}{cmd}    swapbutton download search offline                         ///{p_end}
{phang}{cmd}    title("Texas counties: poverty vs uninsured")              ///{p_end}
{phang}{cmd}    export("01_bivariate.html"){p_end}


{dlgtab:2. Small multiples: three modes side by side}

{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    id(fips) name(county) type(bivariate)                      ///{p_end}
{phang}{cmd}    modes(bivariate|diff|ratio) multiples comparable           ///{p_end}
{phang}{cmd}    filters(region_n) width(1300) height(620) offline          ///{p_end}
{phang}{cmd}    export("02_multiples.html"){p_end}


{dlgtab:3. Subset to specific counties + auto-zoom}

{phang}{cmd}local big8 "48201 48029 48113 48439 48453 48141 48215 48085"{p_end}
{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    id(fips) name(county) type(bivariate)                      ///{p_end}
{phang}{cmd}    counties("`big8'") zoomto("`big8'")                         ///{p_end}
{phang}{cmd}    tooltipvars(median_income pop_thou)                        ///{p_end}
{phang}{cmd}    download offline                                           ///{p_end}
{phang}{cmd}    export("03_big8.html"){p_end}


{dlgtab:4. Hexbin of county centroids}

{phang}{cmd}sparkta2 poverty_rate,                                         ///{p_end}
{phang}{cmd}    id(fips) name(county) type(hexbin) scheme(viridis)         ///{p_end}
{phang}{cmd}    hexradius(22) hexstat(mean) download offline               ///{p_end}
{phang}{cmd}    title("Mean poverty rate per hex")                         ///{p_end}
{phang}{cmd}    export("04_hexbin.html"){p_end}


{dlgtab:5. Basemap: faded US-state backdrop}

{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    id(fips) name(county) type(bivariate) basemap              ///{p_end}
{phang}{cmd}    modes(bivariate|x|y|diff|ratio) comparable offline         ///{p_end}
{phang}{cmd}    export("05_basemap.html"){p_end}


{dlgtab:6. US 50-state choropleth (works outside Texas)}

{phang}{cmd}* user data: 2-digit string state_fips + numeric value pop_mil{p_end}
{phang}{cmd}sparkta2 pop_mil,                                              ///{p_end}
{phang}{cmd}    id(state_fips) name(state_name) geo(texas)                 ///{p_end}
{phang}{cmd}    layer(states) idwidth(2)                                   ///{p_end}
{phang}{cmd}    type(choropleth) scheme(blues) download                    ///{p_end}
{phang}{cmd}    tooltipvars(gdp_thou)                                      ///{p_end}
{phang}{cmd}    title("US state population")                               ///{p_end}
{phang}{cmd}    width(1200) height(720) offline                            ///{p_end}
{phang}{cmd}    export("06_us_states.html"){p_end}


{dlgtab:7. US 50-state bivariate (works outside Texas)}

{phang}{it:Note:} hexbin assumes a dense point cloud; with only 50 state
centroids the bins are sparse and align oddly. Use {cmd:type(bivariate)} or
{cmd:type(choropleth)} for state-level data instead.{p_end}

{phang}{cmd}sparkta2 pop_mil gdp_thou,                                     ///{p_end}
{phang}{cmd}    id(state_fips) name(state_name) geo(texas)                 ///{p_end}
{phang}{cmd}    layer(states) idwidth(2)                                   ///{p_end}
{phang}{cmd}    type(bivariate) scheme(rdbu)                                ///{p_end}
{phang}{cmd}    modes(bivariate|x|y|diff|ratio) swapbutton download         ///{p_end}
{phang}{cmd}    width(1200) height(720) offline                            ///{p_end}
{phang}{cmd}    export("07_us_states_bivariate.html"){p_end}


{dlgtab:8. School-district choropleth (bundled NCES boundaries; district data not included)}

{phang}{cmd}use "NCES_EDGE_Texas_District_Map.dta", clear{p_end}
{phang}{cmd}destring intptlat intptlon, replace force{p_end}
{phang}{cmd}generate float frpl_pct100 = frpl_pct * 100{p_end}
{phang}{cmd}sparkta2 frpl_pct100 students_per_teacher,                    ///{p_end}
{phang}{cmd}    id(leaid) name(name) geo(texas_districts) idwidth(7)      ///{p_end}
{phang}{cmd}    type(bivariate) scheme(rdbu)                              ///{p_end}
{phang}{cmd}    filters(sdtyp) sliders(frpl_pct100 student_count)         ///{p_end}
{phang}{cmd}    tooltipvars(student_count teacher_fte school_count)       ///{p_end}
{phang}{cmd}    download search offline                                   ///{p_end}
{phang}{cmd}    export("08_districts.html"){p_end}


{dlgtab:9. District hexbin (centroids from `intptlat'/`intptlon')}

{phang}{cmd}sparkta2 frpl_pct100,                                         ///{p_end}
{phang}{cmd}    id(leaid) name(name) geo(texas_districts) idwidth(7)      ///{p_end}
{phang}{cmd}    type(hexbin) lat(intptlat) lon(intptlon)                  ///{p_end}
{phang}{cmd}    hexradius(20) hexstat(mean) scheme(viridis) offline       ///{p_end}
{phang}{cmd}    export("09_districts_hexbin.html"){p_end}


{dlgtab:9a. Export menu with data download (v0.6.0)}

{phang}{it:Use the}{cmd: datatable} {it:option together with}{cmd: download} {it:so the Export menu offers PNG, SVG, Print to PDF, Download CSV, and View data table.}{p_end}

{phang}{cmd}sparkta2 poverty_rate,                                         ///{p_end}
{phang}{cmd}    id(fips) name(county) type(choropleth) scheme(blues)       ///{p_end}
{phang}{cmd}    tooltipvars(median_income pop_thou)                        ///{p_end}
{phang}{cmd}    download datatable offline                                 ///{p_end}
{phang}{cmd}    title("Texas poverty by county")                           ///{p_end}
{phang}{cmd}    export("09a_export_menu.html"){p_end}


{dlgtab:9b. Animate features on scroll into view (v0.6.0)}

{phang}{it:When the chart enters the viewport, the regions fade in over ~450ms.}
{it:Useful for one-pagers embedded mid-document so the reader sees motion exactly when they reach the figure.}{p_end}

{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    id(fips) name(county) type(bivariate) scheme(rdbu)         ///{p_end}
{phang}{cmd}    modes(bivariate|x|y|diff|ratio) comparable                 ///{p_end}
{phang}{cmd}    download datatable animate offline                         ///{p_end}
{phang}{cmd}    export("09b_animate.html"){p_end}


{dlgtab:9d. Projection control (v0.6.1)}

{phang}{it:Default behavior is automatic.}{cmd: geo(texas)} {it:uses a Texas-tuned Albers projection (rotate 101.5, parallels 27.5 and 36.5) that renders the panhandle's top edge flat.}{p_end}

{phang}{it:The d3 composite projection, which was the default before v0.6.1 (the panhandle leans about 3.3 degrees):}{p_end}
{phang}{cmd}sparkta2 poverty_rate,                                         ///{p_end}
{phang}{cmd}    id(fips) name(county) type(choropleth)                     ///{p_end}
{phang}{cmd}    projection(albers_usa)                                     ///{p_end}
{phang}{cmd}    export("legacy_look.html"){p_end}

{phang}{it:Your own Texas projection (these lines give the v0.6.1 settings, with a lean of about 1.3 degrees; the current default is} {cmd:rotate(101.5) parallels(27.5 36.5)}{it:):}{p_end}
{phang}{cmd}sparkta2 poverty_rate,                                         ///{p_end}
{phang}{cmd}    id(fips) name(county) type(choropleth)                     ///{p_end}
{phang}{cmd}    projection(albers) rotate(99) parallels(27.5 35.5)         ///{p_end}
{phang}{cmd}    center(0 31.5)                                             ///{p_end}
{phang}{cmd}    export("custom_albers.html"){p_end}

{phang}{it:Web Mercator for international or partial-state work:}{p_end}
{phang}{cmd}sparkta2 some_metric,                                          ///{p_end}
{phang}{cmd}    id(border_county) name(county) type(choropleth)            ///{p_end}
{phang}{cmd}    projection(mercator)                                       ///{p_end}
{phang}{cmd}    export("mercator.html"){p_end}


{dlgtab:9c. Points map with Export menu, data table, and animation}

{phang}{cmd}sparkta2 enrollment,                                           ///{p_end}
{phang}{cmd}    id(campus_id) name(campus_name) type(points)               ///{p_end}
{phang}{cmd}    lat(latitude) lon(longitude)                               ///{p_end}
{phang}{cmd}    geo(texas) idwidth(9)                                      ///{p_end}
{phang}{cmd}    scheme(viridis) pointsize(5)                               ///{p_end}
{phang}{cmd}    download datatable animate                                 ///{p_end}
{phang}{cmd}    tooltipvars(district_name esc_region rating)               ///{p_end}
{phang}{cmd}    title("Texas campuses by enrollment")                      ///{p_end}
{phang}{cmd}    export("09c_points_all.html"){p_end}


{dlgtab:9e. Donut chart of enrollment by sector (v0.7.0)}

{phang}{it:One slice per row.}{cmd: name(category)} {it:supplies the slice label and}{cmd: <xvar>} {it:supplies the slice value.  Center label shows the total automatically.}{p_end}

{phang}{cmd}sparkta2 enrollment,                                            ///{p_end}
{phang}{cmd}    name(sector) type(donut)                                    ///{p_end}
{phang}{cmd}    download datatable animate                                  ///{p_end}
{phang}{cmd}    title("Texas postsecondary enrollment by sector")           ///{p_end}
{phang}{cmd}    export("09e_donut.html"){p_end}

{phang}{it:Internal house style (the author's own workflows; off by default, and you do not need it).  The same donut with the house page colors, Montserrat, and the house palette:}{p_end}

{phang}{cmd}sparkta2 enrollment,                                            ///{p_end}
{phang}{cmd}    name(sector) type(donut) tx2036style scheme(tx2036)         ///{p_end}
{phang}{cmd}    title("Texas postsecondary enrollment by sector")           ///{p_end}
{phang}{cmd}    export("09e_donut_housestyle.html"){p_end}


{dlgtab:9f. Native bar2 / line2 (v0.7.1)}

{phang}{bf:Why bar2 / line2 (not bar / line).}  sparkta (Fahad Mirza) draws
{cmd:type(bar)} and {cmd:type(line)} with Chart.js and has its own
multi-variable / {cmd:stat()} / {cmd:fit()} syntax.  {cmd:sparkta2} passes
those two names to sparkta, so do-files written for sparkta work unchanged.
The charts drawn by the bundled D3 engine are named {cmd:bar2} and
{cmd:line2}.{p_end}

{phang}{it:Simple horizontal bar (no}{cmd: over()}{it:, value var =}{cmd: poverty_pct}{it:):}{p_end}
{phang}{cmd}sparkta2 poverty_pct, name(region) type(bar2) horizontal        ///{p_end}
{phang}{cmd}    scheme(blues) download datatable animate                    ///{p_end}
{phang}{cmd}    title("Estimated poverty rate by Comptroller region")       ///{p_end}
{phang}{cmd}    export("09f_bar_simple.html"){p_end}

{phang}{it:Stacked + normalised to 100% (long input:}{cmd: yr } x{cmd: sector } x{cmd: share}{it:):}{p_end}
{phang}{cmd}sparkta2 share, name(yr) over(sector) type(bar2) stacked normalize ///{p_end}
{phang}{cmd}    scheme(tableau10) download datatable                           ///{p_end}
{phang}{cmd}    title("Enrollment share by sector, 2020-2024")              ///{p_end}
{phang}{cmd}    export("09f_bar_stacked.html"){p_end}

{phang}{it:Multi-series line.  Two-var input}{cmd: y x }{it: with}{cmd: over(series)}{it:.}{p_end}
{phang}{cmd}sparkta2 metric yr, over(region) type(line2) scheme(tableau10)     ///{p_end}
{phang}{cmd}    download datatable animate                                  ///{p_end}
{phang}{cmd}    title("Trend, 2018-2024") xlabel("Year") ylabel("Value")    ///{p_end}
{phang}{cmd}    export("09f_line.html"){p_end}


{dlgtab:9g. Diverging stacked bar (Pew-style) for Likert items (v0.7.0)}

{phang}{bf:Why this chart.}  Pew Research Center has popularised the
"diverging stacked bar" for showing Likert-scale survey items: agree /
disagree responses spread to the right and left of a central zero line, with
percentages labelled inside each segment and no distracting bottom axis.
The result is a single panel that lets a reader scan many items by net
favourability while still reading each item's full breakdown.{p_end}

{phang}{bf:What's bundled by default.}  Setting {cmd:type(divbar)} turns on
these Pew-style behaviours automatically:{p_end}
{phang2}o  {bf:Horizontal bars} with {bf:wrapping} on long item text in the
left margin.  Survey questions can be a sentence long, so sparkta2 wraps them to
multiple lines and vertically centres the block on its bar.{p_end}
{phang2}o  {bf:Central zero baseline}: a vertical line drawn at
the centring response level.  Negative segments (e.g. {it:Disagree},
{it:Strongly disagree}) extend to the left; positive to the right.{p_end}
{phang2}o  {bf:Direct labels} inside each segment showing the percentage
({cmd:directlabels} is on by default for divbar).  Labels are suppressed automatically
for segments too narrow to fit them.{p_end}
{phang2}o  {bf:No bottom axis} ({cmd:suppressaxis} on by default).  The
direct labels do the job a bottom axis would otherwise do; the axis would
just add clutter.{p_end}

{phang}{bf:Data shape.}  Long form: one row per (item, response level, share).
{cmd:name()} is the item identifier (a string of any length; it wraps),
{cmd:level()} is the response category, and {it:xvar} is the share (numeric
percent).  {cmd:levelorder()} lets you fix the response order via a
pipe-separated string; {cmd:centerlevel()} declares which level the bars
center on (by default the middle level when the number of levels is odd; when
it is even, the bars split between the two middle levels).  If you have a
"Don't know" level, drop it before plotting.{p_end}

{phang}{bf:Bonus annotation.}  A {bf:Net (+/-)} column appears at the right
edge showing each item's net favourability (positive total minus negative
total).  Blue means net-positive, red means net-negative.{p_end}

{phang}{cmd}* Long-form Likert data: (item q, response, % share){p_end}
{phang}{cmd}sparkta2 share, name(q) level(response) type(divbar)            ///{p_end}
{phang}{cmd}    levelorder("Strongly disagree|Disagree|Neutral|Agree|Strongly agree") ///{p_end}
{phang}{cmd}    centerlevel(Neutral)                                        ///{p_end}
{phang}{cmd}    download datatable                                          ///{p_end}
{phang}{cmd}    title("Texans on K-12 and higher-ed policy")                ///{p_end}
{phang}{cmd}    subtitle("Pew-style diverging stacked bar")                 ///{p_end}
{phang}{cmd}    width(1100) height(560)                                     ///{p_end}
{phang}{cmd}    export("09g_divbar.html"){p_end}

{phang}{it:Style notes for reproducible Pew-style output:}{p_end}
{phang2}o  Always pass {cmd:levelorder()} explicitly so the legend and the
within-bar stacking match.  Don't rely on input row order.{p_end}
{phang2}o  Hand off the cleaned long file to a separate reproducible step
that computes {cmd:share} per item, so the chart itself stays a thin
visualisation layer.{p_end}


{dlgtab:9i. Likert "three ways" comparison of 9 items (v0.7.2)}

{phang}{bf:Pattern:}  the same 9 Likert items rendered three different ways
on a single dashboard page so the viewer can scan trade-offs at a glance:
(A) divbar full distribution, (B) sparkta2-native bar2 % Agree summary,
(C) sparkta2-native bar2 net favourability with an RdBu diverging palette
and animate-on-scroll.  All three iframes embed via
{help sparkta2##dashboard:sparkta2_dashboard}.  Each panel deliberately uses horizontal labels
so readers don't have to read angled text.{p_end}

{phang}{bf:Sort discipline:}  compute net favourability per item
({it:%Agree + %Strongly agree minus %Strongly disagree - %Disagree}) and pin
the row order to that sort across all three charts so readers can track each
item down the page.{p_end}

{phang}{cmd}* Long-form input: q | response | share (a 9-item version sits in{p_end}
{phang}{cmd}* test_helpfile_examples.do, block 9i).  Compute the row order once:{p_end}
{phang}{cmd}preserve{p_end}
{phang}{cmd}gen byte _sign = -1 if inlist(response, "Strongly disagree", "Disagree"){p_end}
{phang}{cmd}replace  _sign =  1 if inlist(response, "Agree", "Strongly agree"){p_end}
{phang}{cmd}replace  _sign =  0 if response == "Neutral"{p_end}
{phang}{cmd}gen double _signed = share * _sign{p_end}
{phang}{cmd}collapse (sum) net_fav = _signed, by(q){p_end}
{phang}{cmd}gsort -net_fav{p_end}
{phang}{cmd}gen int item_order = _n{p_end}
{phang}{cmd}tempfile order{p_end}
{phang}{cmd}save "`order'", replace{p_end}
{phang}{cmd}restore{p_end}
{phang}{cmd}merge m:1 q using "`order'", nogenerate{p_end}
{phang}{cmd}sort item_order response{p_end}

{phang}{cmd}* (A) Pew-style diverging stacked bar -- full Likert distribution{p_end}
{phang}{cmd}sparkta2 share, name(q) level(response) type(divbar)                       ///{p_end}
{phang}{cmd}    levelorder("Strongly disagree|Disagree|Neutral|Agree|Strongly agree")  ///{p_end}
{phang}{cmd}    centerlevel(Neutral) downloadpos(below) download datatable             ///{p_end}
{phang}{cmd}    title("A. Pew-style diverging stacked bar: full distribution")         ///{p_end}
{phang}{cmd}    width(1100) height(850) offline noopen                                  ///{p_end}
{phang}{cmd}    export("09i_A_divbar.html"){p_end}

{phang}{cmd}* (B) sparkta2-native bar2 -- % Agree (incl. Strongly agree){p_end}
{phang}{cmd}preserve{p_end}
{phang}{cmd}gen byte _pos = inlist(response, "Agree", "Strongly agree"){p_end}
{phang}{cmd}collapse (sum) pct_agree = share if _pos == 1, by(q item_order){p_end}
{phang}{cmd}gsort item_order{p_end}
{phang}{cmd}sparkta2 pct_agree, name(q) type(bar2) horizontal                          ///{p_end}
{phang}{cmd}    scheme(blues) downloadpos(below) download datatable animate             ///{p_end}
{phang}{cmd}    title("B. sparkta2-native bar2 (D3): % Agree")                          ///{p_end}
{phang}{cmd}    width(1100) height(850) offline noopen                                  ///{p_end}
{phang}{cmd}    export("09i_B_bar2.html"){p_end}
{phang}{cmd}restore{p_end}

{phang}{cmd}* (C) sparkta2-native bar2 -- net favourability with animate-on-scroll{p_end}
{phang}{cmd}preserve{p_end}
{phang}{cmd}gen byte _pos = inlist(response, "Agree", "Strongly agree"){p_end}
{phang}{cmd}gen byte _neg = inlist(response, "Strongly disagree", "Disagree"){p_end}
{phang}{cmd}gen double _signed = share * _pos - share * _neg{p_end}
{phang}{cmd}collapse (sum) net_fav_pct = _signed, by(q item_order){p_end}
{phang}{cmd}gsort item_order{p_end}
{phang}{cmd}sparkta2 net_fav_pct, name(q) type(bar2) horizontal                        ///{p_end}
{phang}{cmd}    scheme(rdbu) downloadpos(below) download datatable animate             ///{p_end}
{phang}{cmd}    title("C. sparkta2-native bar2 (D3): net favourability")               ///{p_end}
{phang}{cmd}    xlabel("Net % favourable (positive minus negative)")                   ///{p_end}
{phang}{cmd}    width(1100) height(850) offline noopen                                  ///{p_end}
{phang}{cmd}    export("09i_C_bar2_netfav.html"){p_end}
{phang}{cmd}restore{p_end}

{phang}{cmd}* Combine all three on a single HTML page for the viewer:{p_end}
{phang}{cmd}sparkta2_dashboard,                                                        ///{p_end}
{phang}{cmd}    files("09i_A_divbar.html 09i_B_bar2.html 09i_C_bar2_netfav.html")     ///{p_end}
{phang}{cmd}    titles("A. Pew divbar|B. bar2 (% Agree)|C. bar2 (net favourability)") ///{p_end}
{phang}{cmd}    heights("900")                                                        ///{p_end}
{phang}{cmd}    title("Likert survey items, three ways (9-item version)")              ///{p_end}
{phang}{cmd}    export("09i_comparison.html"){p_end}


{dlgtab:9h. Bar chart race of categories over time (v0.7.0)}

{phang}{it:Long form input:}{cmd: name(category) time(yvar)}{it: with}
{cmd: <xvar>}{it: as the bar value.  Top-N is fixed per frame via}
{cmd: top()}{it:.  A play/pause/replay button appears under Race in the controls panel.}{p_end}

{phang}{cmd}sparkta2 pop, name(county) time(yr) type(barrace) top(10)       ///{p_end}
{phang}{cmd}    duration(15) scheme(tableau10) download datatable              ///{p_end}
{phang}{cmd}    title("Top-10 Texas counties by population, 2019-2024")     ///{p_end}
{phang}{cmd}    export("09h_barrace.html"){p_end}


{dlgtab:9j. Label-wrap control on bar2 / divbar (v0.7.3)}

{phang}{bf:Two options} govern how long category labels render on horizontal
{cmd:bar2} and on {cmd:divbar}:{p_end}

{phang}{cmd:wraplabel(}{it:string}{cmd:)} sets the wrap policy:{p_end}
{phang2}{cmd:auto}: default for bar2; wraps when the longest label exceeds ~28 chars.{p_end}
{phang2}{cmd:on}: always wrap (default for divbar).{p_end}
{phang2}{cmd:off}: never wrap; truncate with Unicode ellipsis if a label overflows.{p_end}

{phang}{cmd:gutterwidth(}{it:#}{cmd:)} sets the left-margin width in px for the category-label gutter.  Default depends on context (160 bar2 no-wrap, 300 wrapped).{p_end}

{phang}{bf:When to override.}  The auto rule covers most policy work, but
real corner cases exist: short labels you want stacked anyway ({cmd:wraplabel(on)});
very long labels you want cleanly truncated for grid embeds
({cmd:wraplabel(off)}); narrow charts in a 2x2 panel ({cmd:gutterwidth(220)}).{p_end}

{phang}{bf:Each setting on the same 9-item Likert data:}{p_end}

{phang}{cmd}* % Agree by item, from the long Likert data of example 9i{p_end}
{phang}{cmd}gen byte _pos = inlist(response, "Agree", "Strongly agree"){p_end}
{phang}{cmd}collapse (sum) pct_agree = share if _pos == 1, by(q item_order){p_end}
{phang}{cmd}gsort item_order{p_end}

{phang}{cmd}* (a) Default auto -- wrap kicks in because labels are long{p_end}
{phang}{cmd}sparkta2 pct_agree, name(q) type(bar2) horizontal                          ///{p_end}
{phang}{cmd}    downloadpos(below) scheme(blues)                                        ///{p_end}
{phang}{cmd}    title("9j-a. wraplabel(auto) -- default, wraps long items")            ///{p_end}
{phang}{cmd}    export("09j_a_auto.html"){p_end}

{phang}{cmd}* (b) Force on -- explicit wrap even when labels are short{p_end}
{phang}{cmd}sparkta2 pct_agree, name(q) type(bar2) horizontal                          ///{p_end}
{phang}{cmd}    wraplabel(on) downloadpos(below) scheme(blues)                          ///{p_end}
{phang}{cmd}    title("9j-b. wraplabel(on) -- always wrap")                            ///{p_end}
{phang}{cmd}    export("09j_b_on.html"){p_end}

{phang}{cmd}* (c) Force off -- single line, truncated with ellipsis{p_end}
{phang}{cmd}sparkta2 pct_agree, name(q) type(bar2) horizontal                          ///{p_end}
{phang}{cmd}    wraplabel(off) downloadpos(below) scheme(blues)                         ///{p_end}
{phang}{cmd}    title("9j-c. wraplabel(off) -- truncate with ellipsis")                ///{p_end}
{phang}{cmd}    export("09j_c_off.html"){p_end}

{phang}{cmd}* (d) Narrow gutter via gutterwidth -- truncates more aggressively{p_end}
{phang}{cmd}sparkta2 pct_agree, name(q) type(bar2) horizontal                          ///{p_end}
{phang}{cmd}    wraplabel(off) gutterwidth(120) downloadpos(below)                       ///{p_end}
{phang}{cmd}    scheme(blues)                                                           ///{p_end}
{phang}{cmd}    title("9j-d. gutterwidth(120) + wraplabel(off)")                        ///{p_end}
{phang}{cmd}    export("09j_d_narrow.html"){p_end}


{dlgtab:9k. Higher-order tabs: counties vs districts (v0.8.0)}

{phang}{it:One HTML, one full map per level of}{cmd: level}{it:, switched by a tab bar.  Per-tab}{cmd: geo()} {it:and}{cmd: idwidth()} {it:let the county tab and the school-district tab use different geographies.}{p_end}

{phang}{cmd}sparkta2 pov, id(geoid) dashtab(level)                          ///{p_end}
{phang}{cmd}    dashtabgeo(texas|texas_districts) dashtabidwidth(5 7)      ///{p_end}
{phang}{cmd}    type(choropleth) export(tabs.html) offline{p_end}


{dlgtab:9l. Region overlays + name labels (v0.8.0)}

{phang}{it:Comptroller-region outlines dissolved client-side from the}{cmd: region} {it:variable, a}{cmd: states} {it:boundary mesh, and county name labels, each toggleable from its own checkbox in the Layers section.}{p_end}

{phang}{cmd}sparkta2 poverty_rate, id(fips) name(county) type(choropleth)  ///{p_end}
{phang}{cmd}    overlays(region_n states) maplabels labelsize(7)           ///{p_end}
{phang}{cmd}    export(overlay.html) offline{p_end}


{dlgtab:9m. Tabbed dashboard for pass-through charts (v0.8.0)}

{phang}{it:Native}{cmd: dashtab()} {it:is not available for sparkta pass-through types.  Compose instead: export each chart to its own file, then combine with}{cmd: sparkta2_dashboard, tabs}{it:, with one tab per file.}{p_end}

{phang}{cmd}sparkta2_dashboard, files("d1.html d2.html")                    ///{p_end}
{phang}{cmd}    titles("Districts|Regions") tabs export(dash.html){p_end}


{dlgtab:9n. Everything together: tabs x overlays x labels x filters (v0.8.0)}

{phang}{it:The layers work together with the other options: one call combining}{cmd: dashtab()}{it: (here switching county values vs region averages collapsed onto the same county geometry), a dissolved region overlay, a sparse "key counties" highlight overlay, name labels, filters, sliders, search, and the Export menu pinned bottom-right via}{cmd: downloadpos(below)}{it:.  Each tab re-renders the full stack.}{p_end}

{phang}{cmd}* level 1 = county values; level 2 = the region MEANS repeated{p_end}
{phang}{cmd}* across each region's counties (same ids, coarser signal){p_end}
{phang}{cmd}* (build this file first with collapse (mean), by(region_n), then merge and append){p_end}
{phang}{cmd}generate str28 keystudy = ""{p_end}
{phang}{cmd}replace keystudy = "Key study counties" if inlist(fips, 48201, 48113, 48439){p_end}
{phang}{cmd}sparkta2 poverty_rate uninsured_rate, id(fips) name(county)    ///{p_end}
{phang}{cmd}    type(bivariate) dashtab(level) overlays(region_n keystudy) ///{p_end}
{phang}{cmd}    maplabels labelsize(6) filters(region_n)                   ///{p_end}
{phang}{cmd}    sliders(poverty_rate) search swapbutton download datatable ///{p_end}
{phang}{cmd}    downloadpos(below) export(kitchen_sink.html) offline{p_end}

{phang}{it:dashtab() also works as a measure switcher: stack two measures long (one}{cmd: value}{it: column, a labelled}{cmd: measure}{it: variable) and}{cmd: dashtab(measure) dashtabstyle(buttons)}{it: flips between them, and it can be combined with}{cmd: rasterimage()}{it: and overlays.}{p_end}


{dlgtab:9o. Classified choropleth with furniture and styled overlays (v0.8.1)}

{phang}{it:Fisher-Jenks natural breaks via}{cmd: classes(jenks)}{it:, a zoom-aware miles scale bar and north arrow, and per-overlay colors, widths, and dash patterns for the region and key-county layers.}{p_end}

{phang}{cmd}generate str28 keystudy = ""{p_end}
{phang}{cmd}replace keystudy = "Key study counties" if inlist(fips, 48201, 48113, 48439){p_end}
{phang}{cmd}sparkta2 poverty_rate, id(fips) name(county)                   ///{p_end}
{phang}{cmd}    type(choropleth) classes(jenks) scalebar northarrow        ///{p_end}
{phang}{cmd}    overlays(region_n keystudy)                                ///{p_end}
{phang}{cmd}    overlaycolors("#1B2D55 #D44500") overlaywidths(1.5 2)      ///{p_end}
{phang}{cmd}    overlaydash(solid dashed)                                  ///{p_end}
{phang}{cmd}    export(jenks_map.html) offline{p_end}


{dlgtab:10. Chart pass-through to sparkta}

{phang}{cmd}sparkta2 scatter poverty_rate uninsured_rate,                  ///{p_end}
{phang}{cmd}    fit(lfit) fitci offline export("10_scatter.html"){p_end}
{phang}{cmd}* the classic form gives the same page:{p_end}
{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    type(scatter) fit(lfit) fitci offline                      ///{p_end}
{phang}{cmd}    export("10_scatter.html"){p_end}
{phang}{cmd}sparkta2 poverty_rate uninsured_rate,                          ///{p_end}
{phang}{cmd}    type(bar) over(region_n) stat(mean) offline                ///{p_end}
{phang}{cmd}    export("10_bar.html"){p_end}


{title:Returned values}

{pstd}
Maps and native charts return:

{phang}{bf:r(export)} - path of the written HTML.{p_end}
{phang}{bf:r(type)}   - resolved map or chart type.{p_end}
{phang}{bf:r(geo)}    - {cmd:geo()} as resolved (maps only).{p_end}
{phang}{bf:r(n_rows)} - number of data rows actually written (the total across all tabs when {cmd:dashtab()} is set).{p_end}
{phang}{bf:r(n_tabs)} - number of tabs rendered; 1 when {cmd:dashtab()} is not set.{p_end}

{pstd}
{cmd:sparkta2_dashboard} returns {bf:r(export)}, {bf:r(layout)}
({bf:tabs} or {bf:scroll}), and {bf:r(n_files)}.  Types passed to sparkta
return whatever sparkta returns.


{marker housestyle}{...}
{title:Colors and the internal house style}

{pstd}
Every default is neutral.  Pages use neutral ink, link, and background
colors and the system font stack.  Maps default to {bf:blues}
({bf:rdbu} for {cmd:type(bivariate)}); {cmd:type(donut)} defaults to the
categorical {bf:tableau10} palette, {cmd:type(divbar)} to {bf:rdbu}, and
the other native charts to {bf:blues}.  An unknown {cmd:scheme()} prints a
note and the default is used.

{pstd}
{cmd:tx2036style} and {cmd:scheme(tx2036)} apply the house style the author
uses at Texas 2036.  They are internal conveniences, off unless you ask for
them.  With {cmd:tx2036style}, the page uses the house page colors and requests
the Montserrat font from Google Fonts when it opens; if that font cannot load
(offline or blocked), the browser uses a system font and the page still
draws with the same layout.  No font or style files are needed on your
computer, and nothing about the house style can stop a map or chart made
without it.  {cmd:scheme(tx2036)} is a palette for native charts
only; on a map it prints a note and the map uses its default scheme.
Pages made before v0.8.11 used the house page colors, and donuts the house
palette, by default; {cmd:tx2036style scheme(tx2036)} reproduces that look.


{marker dashboard}{...}
{title:Combining outputs: sparkta2_dashboard}

{pstd}
{cmd:sparkta2_dashboard} writes one HTML page that embeds several
{cmd:sparkta2} or sparkta pages as iframes, either as one long page with a
"Jump to" list (default) or behind a tab bar ({cmd:tabs}).

{phang}{cmd:files(}{it:list}{cmd:)} lists the pages, separated by spaces;
put a path that contains spaces in double quotes, for example
{cmd:files(`"map.html "my charts/line.html""')}.  A relative path is read
from the working folder (or, if it is not there, from the dashboard's
folder).  Each iframe path is written relative to the dashboard's folder,
so pages in subfolders, in other folders, or given with Windows
backslashes all load; keep the pages and the dashboard together when you
move them.  A page that cannot be found gets a note and its path is
written as given.{p_end}
{phang}{cmd:export(}{it:path}{cmd:)} names the dashboard file.  An existing file is replaced, except a page listed in {cmd:files()}: then the command stops.{p_end}
{phang}{cmd:titles(}{it:a}{c |}{it:b}{c |}{it:...}{cmd:)} gives one section title per page, pipe-separated; the default is the file name.{p_end}
{phang}{cmd:heights(}{it:numlist}{cmd:)} sets the starting iframe heights in pixels, one number for all pages or one per page; default 1060.  Each sparkta2 page then resizes its iframe to fit.{p_end}
{phang}{cmd:title()} and {cmd:subtitle()} head the page; {cmd:tabs} switches to the tab bar; {cmd:noopen} skips opening the page.  {cmd:tx2036style} applies the author's internal house style to the dashboard page (off by default; see {help sparkta2##housestyle:Colors and the internal house style}).{p_end}


{marker files}{...}
{title:Engine and map files}

{pstd}
{cmd:net install} copies the ado files and this help file.  The D3 engines
and the map files are separate: the first map or chart looks for them on the
adopath, which includes the current folder, and downloads any that are
missing into {cmd:PLUS/s/sparkta2/}.  Later calls use those copies.  To
download from another address or a local folder, set
{cmd:global sparkta2_remote_base "}{it:address}{cmd:/"} before the first call.

{pstd}
The first line of each engine file ({cmd:sparkta2_engine.js} and
{cmd:sparkta2_chart_engine.js}) states its version, and {cmd:sparkta2}
compares it with the installed version on every call.  If they differ, the
current file is downloaded once and a note reports it.  If it cannot be
downloaded, {cmd:sparkta2} uses the copy it found, and the note says how to
update it.

{pstd}
A map file that {cmd:sparkta2} downloaded into {cmd:PLUS/s/sparkta2/}, such as
{bf:texas_districts.geojson}, gets a small stamp file next to it, named after
it with {cmd:.version} added, that records the release that downloaded it.
After an upgrade, the first map that uses the file downloads it once more and
replaces the cached copy (v0.8.19).  If that download fails, {cmd:sparkta2}
uses the cached copy, prints a note, and tries again on the next map.  A map
file in the current folder or anywhere else on the adopath is never replaced.
Nor is a map file that you put in {cmd:PLUS/s/sparkta2/} yourself, unless it is
the 1,016-district file that earlier releases downloaded.
To refresh the cache by hand, delete the files in {cmd:PLUS/s/sparkta2/}; the
next map or chart downloads them again.

{pstd}
The files are copied into the page byte by byte, without the operating
system's shell, so folder names with spaces (OneDrive or Google Drive, for
example) work on every system.  Numbers in the page use a period as the
decimal point under any {cmd:set dp} setting, and your setting is kept.
Values are written with up to 15 significant digits.


{title:References}

{phang}
Bostock, M. {it:Bivariate choropleth}, {it:Methods of comparison compared},
and {it:Zoom to bounding box}.  Observable notebooks at
{browse "https://observablehq.com/@d3":observablehq.com/@d3}.

{phang}
Holtz, Y. {it:D3 Graph Gallery: Hexbin map} and {it:Background map} at
{browse "https://d3-graph-gallery.com":d3-graph-gallery.com}.

{phang}
Mirza, F. {bf:sparkta}: interactive HTML charts from Stata.
{browse "https://github.com/fahad-mirza/sparkta_stata":github.com/fahad-mirza/sparkta_stata}.


{title:Embedding in webdoc2 and the iframe auto-resize protocol (v0.7.7)}

{pstd}
sparkta2 maps and charts embed in webdoc2 reports via {cmd:wdiframe}, the same way
sparkta dashboards do. Write the map / chart .html into the parent report's
folder, or into a folder inside it, and use a relative path:

{phang}{cmd}sparkta2 ..., offline noopen export("mymap.html"){p_end}
{phang}{cmd}wdiframe mymap.html, height(820px){p_end}

{pstd}
The do-file must be invoked via {cmd:webdoc do mydoc.do, replace} (not
plain {cmd:do}) for {cmd:wdinit}/{cmd:webdoc put}/{cmd:wdiframe} to
register. A runnable proof-of-concept is
{bf:test_sparkta2_in_webdoc2.do}, at the top level of the GitHub repository
(12-section comprehensive demo; not part of the {cmd:net install}).

{pstd}
{bf:Auto-resize protocol (v0.7.7).}  Every sparkta2-native HTML page embeds
a small inline {cmd:<script>} that calls
{cmd}window.parent.postMessage({c 123}type:'sparkta2-resize', height: H{c 125}, '*'){txt}
when the page loads and whenever elements are added or removed, where H is
the rendered content height in pixels.  Parent pages
({cmd:sparkta2_dashboard} wrappers and the companion webdoc2 demo) include a
listener that grows each iframe to fit its content and sets
{cmd:scrolling="no"}, so embedded outputs never get clipped behind a
scrollbar.

{pstd}
{bf:Per-iframe escape hatch.}  Mark a single {cmd:<iframe>} with HTML
attribute {cmd:data-skip-resize="1"} and the parent listener will leave
its height and scrolling untouched.  Use this for sparkta / Chart.js
pass-throughs (which don't emit the {cmd:sparkta2-resize} postMessage):
without the escape hatch, those iframes get silently clipped at the
declared height; with it, they get a native scrollbar.  Section 11 of
{bf:test_sparkta2_in_webdoc2.do} is the canonical example.  Pages built by
{cmd:sparkta2_dashboard} do not check this attribute.  For a sparkta
(Chart.js) page there, set {cmd:heights()} large enough.


{title:See also}

{phang}{help sparkta}: Fahad Mirza's chart engine that this command wraps.{p_end}
{phang}{help spmap}: Maurizio Pisati's static Stata mapping package.{p_end}
{phang}{help webdoc2}: Texas 2036 webdoc2 wrapper around Ben Jann's {cmd:webdoc}.{p_end}


{marker versions}{...}
{title:Version history}

{phang}
{bf:0.8.19} (27 Dec 2026): Maps take {cmd:nodatalabel(}{it:text}{cmd:)}, which
adds a legend key with that text for grey shapes (missing value) and pale
shapes with no data row; without it the legend is unchanged.  The
bundled {bf:texas_districts.geojson} is now the NCES EDGE SY2025-26 file, with
1,018 districts (the earlier file had 1,016).  After the upgrade,
{cmd:sparkta2} replaces the engine files and downloads again, once, a map file
it had downloaded into {cmd:PLUS/s/sparkta2/} under an earlier release, so the
new district file replaces the old one.{p_end}

{phang}
{bf:0.8.18} (27 Dec 2026): {cmd:export()} stops if its path is the dataset in memory or a file that the
command reads, and a repeated {cmd:id()} stops the command with a message.
Notes name repeated bars, levels missing from {cmd:levelorder()}, and
negative values in {cmd:divbar} and {cmd:barrace}.  {cmd:bins()} draws a full
palette for 2, 4, and 5 bins, {cmd:type(divbar)} takes the diverging
{cmd:scheme()} names, {cmd:tooltipvars()} also works on stacked bars and
{cmd:divbar}, {cmd:line2} legends wrap, and difference and ratio legends list
the largest value first.  Numeric categories, filters, and small values show
more digits.  The {cmd:export()} path may contain a dollar sign.{p_end}

{phang}
{bf:0.8.17} (25 Dec 2026): {cmd:bar2} with {cmd:stacked} draws negative values
below (or left of) a zero line, and {cmd:wraplabel()} also works with
{cmd:over()}.  {cmd:layer()}, {cmd:dashtablayer()}, and {cmd:overlays()} accept
object names with capital letters, and a name that the map file does not have
prints a note.  {cmd:sliders()} skips a variable with no values.
{cmd:zoomto()} places the chosen features beside the legend, and saved PNG and
SVG maps keep the border and label styles.{p_end}

{phang}
{bf:0.8.16} (25 Dec 2026): {cmd:filters()}, {cmd:sliders()}, and {cmd:search}
redraw the marks on {cmd:type(points)} and {cmd:type(hexbin)} maps.  A
diverging bar chart with an even number of levels splits between the two
middle ones, {cmd:centerlevel()} ignores case, and segment labels turn dark on
pale colors.{p_end}

{phang}
{bf:0.8.15} (24 Dec 2026): {cmd:over()}, {cmd:name()}, {cmd:cutout()}, and the
other sparkta options also work with {cmd:export()}.  The bivariate legend now
places its nine colors as the map does and wraps long axis labels, and the
{cmd:line2} hover names each value by its own axis.{p_end}

{phang}
{bf:0.8.14} (14 Nov 2026): Missing map values now draw grey as no data and are
left out of the class breaks and the hexagons, so legend cutpoints can differ
from earlier versions when the data have missing values.{p_end}

{phang}
{bf:0.8.13} (12 Nov 2026): {cmd:overlays()} with a variable also outlines its
groups on GeoJSON geographies such as {cmd:geo(texas_districts)}.  The default
projection now follows the geography: Texas files use the Texas-tuned
projection, and other custom geographies use one centered on their own
features.{p_end}

{phang}
{bf:0.8.12} (10 Nov 2026): {cmd:sparkta2} checks that the two engine files
match the installed version, downloads the current ones when they do not, and
prints a note.{p_end}

{phang}
{bf:0.8.11} (9 Nov 2026): The default look is now neutral, and the house style
is opt-in ({cmd:tx2036style scheme(tx2036)}).  {cmd:bar2} draws negative values
from a zero line, values are written with 15 significant digits,
{cmd:sparkta2_dashboard} takes paths with spaces, and pages work under
{cmd:set dp comma}.{p_end}

{phang}
{bf:0.8.10} (9 Nov 2026): Labels, titles, subtitles, and notes show text
exactly as typed, including {cmd:$}, {cmd:&}, and {cmd:<}.  {cmd:type(donut)}
requires non-negative values with a positive sum.{p_end}

{phang}
{bf:0.8.9} (9 Nov 2026): {cmd:sparkta2} leaves {cmd:r()} and {cmd:e()}
unchanged, so {cmd:marginsplot}, {cmd:eventstudy}, and {cmd:matrix(r(table))}
work after {cmd:margins}.  Relative {cmd:export()} paths are passed to sparkta
in full.{p_end}

{phang}
{bf:0.8.8} (9 Nov 2026): Works with sparkta 3.6.1, where the chart type is the
first word, and with the older {cmd:type()} syntax.  Either form is accepted
for every chart type.{p_end}

{phang}
{bf:0.8.7} (9 Nov 2026): {cmd:zeroneutral} and {cmd:zerolabel()} draw exact
zeros in neutral grey with their own legend key; without them, maps now
classify zeros like any other value.  Named color schemes extend past nine
categories.{p_end}

{phang}
{bf:0.8.6} (8 Nov 2026): Maintenance release.{p_end}

{phang}
{bf:0.8.5} (21 Sep 2026): {cmd:line2} now takes its default axis titles from
the variable on each axis: the second variable for the horizontal axis and the
first for the vertical.{p_end}

{phang}
{bf:0.8.4} (21 Sep 2026): {cmd:line2} draws axis titles from {cmd:xlabel()} and
{cmd:ylabel()}, and years on the axis show without a thousands separator.{p_end}

{phang}
{bf:0.8.3} (21 Sep 2026): {cmd:line2} extends its vertical axis below zero for
negative values and draws a zero line.  Repository moved to
github.com/ericabooth.{p_end}

{phang}
{bf:0.8.2} (12 Aug 2026): {cmd:linecolor()}, {cmd:linewidth()},
{cmd:basemapcolor()}, and {cmd:basemapwidth()} style the feature borders and
the backdrop outline.{p_end}

{phang}
{bf:0.8.1} (12 Aug 2026): {cmd:classes()} and {cmd:breaks()}; {cmd:scalebar}
and {cmd:northarrow}; colors, widths, and dash patterns for each overlay.
Legends and axes read variable labels.{p_end}

{phang}
{bf:0.8.0} (11 Aug 2026): {cmd:dashtab()} tabs, {cmd:overlays()} layers,
{cmd:maplabels}, {cmd:rasterimage()}, the {cmd:tabs} option of
{cmd:sparkta2_dashboard}, and {cmd:directlabels} on every bar layout.{p_end}

{pstd}
The README at
{browse "https://github.com/ericabooth/sparkta2-stata-public#version-history":github.com/ericabooth/sparkta2-stata-public}
lists versions 0.5.0 to 0.7.9.


{title:Companion book}

{pstd}
{cmd:sparkta2} is used in Chapters 10 and 12 of:{p_end}

{phang}
Booth, E. A., and E. Teas.  January 2027.
{it:Applied Program Evaluation Using Stata: A Practical Workflow from Data to}
{it:Deliverables}.  Austin, TX: Applied Evidence Press.
{browse "https://ericabooth.github.io/applied-evaluation-stata/"}{p_end}


{title:Author}

{pstd}
Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com).

{pstd}
Map renderer, dispatcher, dashboard helper, and all sparkta2-specific
plumbing.  Chart types that {cmd:sparkta2} does not draw itself
({cmd:bar}, {cmd:line}, {cmd:scatter}, and others) are passed to
{help sparkta}; credit for those belongs entirely to Fahad Mirza.
