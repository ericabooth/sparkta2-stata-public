*! sparkta2_map v0.8.19  2026-12-27
*! sparkta2_map: choropleth, bivariate, hexbin, and point maps for sparkta2
*
* Options by group (each one is described in help sparkta2):
*   - classes(quantile|jenks|equal|std) and breaks(numlist): class breaks for
*     choropleth, bivariate, and hexbin values (default quantile).  breaks()
*     sets explicit cutpoints for single-measure maps.
*   - zeroneutral and zerolabel(): exact zeros in neutral grey, left out of
*     the class breaks.
*   - nodatalabel(): a legend key with this text for shapes with no value
*     (sequential legend; off without it).
*   - linecolor()/linewidth(): borders of the focused layer.
*     basemapcolor()/basemapwidth(): the backdrop outline.
*   - xlabel()/ylabel(): default to the variable label, so legends, mode
*     buttons, and tooltips show labels instead of variable names.
*   - scalebar and northarrow (the miles bar follows the zoom).
*   - dashtab(varname): higher-order tabs.  Where over() splits within a
*     chart and by() makes small multiples, dashtab() renders one FULL map
*     per level of the variable and puts a tab bar above the output.  Each
*     tab can use its own geography via dashtabgeo() / dashtablayer() /
*     dashtabidwidth() (pipe / space lists, one entry per level in levelsof
*     order), so one HTML file can hold counties, school districts, and
*     dissolved regions as separate tabs.  dashtabstyle(tabs|buttons).
*   - overlays(list): overlay layers with checkboxes, drawn on top of the
*     data layer.  Each token is either an object in the topojson (states,
*     nation, ...) drawn as a boundary mesh, or a variable in the data: the
*     focused features are dissolved in the browser by that variable's value
*     (topojson.merge) and drawn as labelled group boundaries.  A variable
*     also works on a GeoJSON geography; an object token there prints a note.
*     overlaycolors()/overlaywidths()/overlaydash() style each overlay.
*   - maplabels + labelsize(#): feature name labels at centroids with a
*     Layers checkbox; label size counter-scales against zoom.
*   - rasterimage(file) + rasterbounds(w s e n) + rasteropacity(#): embed a
*     georeferenced image (base64 data URI, still fully offline) stretched
*     between its projected corner coordinates, beneath the data layer.
*     Exact in mercator; approximate under conic projections (see help).
*   - download, downloadpos(), datatable, animate: Export menu (PNG, SVG,
*     print, and with datatable a CSV download and a data table) and the
*     fade-in when the map scrolls into view.
*
* Default projection:
*   - geo(texas) and files named texas_* or tx_* use albers_tx, a d3.geoAlbers()
*     with rotate=[101.5,0] and parallels=[27.5,36.5], which draws the top
*     edge of the panhandle flat:
*       - Central meridian at -101.5 deg = midpoint of the panhandle's
*         top edge (-103 deg W to -100 deg W).  In Albers conic, lines
*         of latitude render as circular arcs symmetric around the
*         central meridian, so the two ends of the top edge land at the
*         same y.
*       - Upper standard parallel at 36.5 deg N = panhandle top latitude.
*         A standard parallel is conformal (zero N-S distortion).
*     Tradeoff: longitude lines in East Texas tilt slightly more from
*     vertical (Sabine Pass).  Negligible at this scale.
*   - geo(us) and layer(states|nation) use d3.geoAlbersUsa().
*   - Any other geography gets an Albers projection centered on its features.
*   projection(albers_usa | albers_tx | albers | mercator), rotate(),
*   parallels(), and center() override the default.
*
* How values are written into the page:
*   - Numbers use a period decimal point under any -set dp- setting and 15
*     significant digits for doubles (_s2m_num).  A missing x() or y() is
*     written as null, which the engine reads as no data.  Missing slider
*     limits are written as null too, because `.' is not valid JSON.
*   - Text ids are padded with explicit leading zeros, because real() with
*     a %0Wf format turns ids of nine or more digits into scientific notation.
*   - Labels keep $ and backtick text, and JSON strings escape the
*     characters that could close the inline script block (_s2m_js).
program define sparkta2_map, rclass
    version 17.0

    * Numbers in the page must use a period decimal point.  Under
    * -set dp comma- Stata would write 20,8 and the page would not run, so
    * run the command with dp set to period and restore it afterwards,
    * also when the command stops with an error.
    if c(dp) == "comma" {
        set dp period
        capture noisily sparkta2_map `macval(0)'
        local _rc = _rc
        set dp comma
        if !`_rc' return add
        exit `_rc'
    }

    syntax varlist(min=1 max=2 numeric) [if] [in], ID(varname) [  ///
        TYPE(string)                                       ///  map | bivariate | choropleth | hexbin | points
        NAME(varname)                                      ///  display name var
        GEO(string)                                        ///  texas (default)
        LAYer(string)                                      ///  topojson object: counties | states | nation | zctas | tracts | auto
        IDWIdth(integer 5)                                 ///  zero-pad width for id() values (5 for FIPS, 2 for state FIPS)
        BASEmap                                            ///  draw a faded outline layer behind the focused features
        LATvar(varname numeric)                            ///  latitude variable (points/hexbin)
        LONvar(varname numeric)                            ///  longitude variable (points/hexbin)
        HEXRadius(integer 18)                              ///  hexagon radius in svg units (hexbin only)
        HEXStat(string)                                    ///  hexbin aggregate: mean (default) | sum | median | count | min | max
        POINTSIze(integer 4)                               ///  circle radius for points
        SCHEME(string)                                     ///  rdbu | bupu | gnbu | puor | blues | reds | greens | viridis | ...
        CLASSes(string)                                    ///  quantile (default) | jenks | equal | std
        BREAKs(numlist ascending min=2 max=8)              ///  explicit cutpoints (single-measure classifications)
        LINECOLor(string)                                  ///  focused-layer border color (CSS color; default white)
        LINEWidth(real 0.45)                               ///  focused-layer border width in svg px
        BASEMAPCOLor(string)                               ///  basemap outline color (default #cbd5e1)
        BASEMAPWidth(real 0.6)                             ///  basemap outline width in svg px
        SCALEBar                                           ///  miles scale bar, bottom-left (zoom-aware)
        NORTHArrow                                         ///  north arrow, top-left
        TITLE(string) SUBtitle(string) NOTE(string)        ///
        XLABEL(string) YLABEL(string)                      ///
        FILTERS(varlist)                                   ///  categorical filter dropdowns
        SLIDERS(varlist numeric)                           ///  dual-handle range sliders
        TOOLTIPvars(varlist)                               ///  extra fields shown in tooltip data table
        COUNTies(string)                                   ///  pipe/space FIPS list to restrict to
        ZOOMTo(string)                                     ///  pipe/space FIPS list -- auto-zoom on load
        SEArch                                             ///  show name-search box
        NOZoom                                             ///  disable pan/zoom + click-to-zoom
        MODE(string)                                       ///  initial mode: bivariate | x | y | diff | ratio
        MODES(string)                                      ///  allowed modes in toggle (pipe-sep)
        COMParable                                         ///  declare x/y on comparable units
        SWAPbutton                                         ///  show swap-axes button
        DOWNload                                           ///  show export menu (PNG/SVG/Print)
        DOWNLOADPos(string)                                ///  side (default) | below | none -- Export menu placement
        DATATable                                          ///  add CSV download + collapsible data-table view
        ANIMate                                            ///  fade features in when chart scrolls into view
        TX2036style                                        ///  authors' house style (internal); off by default
        ZERONeutral                                        ///  opt-in: exact zeros drawn grey, left out of class breaks
        ZEROLabel(string)                                  ///  legend text for those zeros (default: Zero)
        NODATALabel(string)                                ///  opt-in: legend key text for shapes with no value
        PROJection(string)                                 ///  albers_usa | albers_tx | albers | mercator
        ROtate(numlist max=2 min=1)                        ///  projection rotation, degrees: lambda [phi]
        PARallels(numlist max=2 min=2)                     ///  two Albers standard parallels, degrees
        CENter(numlist max=2 min=2)                        ///  projection center, degrees: lon lat
        MULTiples                                          ///  small-multiples: one panel per mode
        BINS(integer 3)                                    ///  quantile bins per axis for bivariate
        OVERlays(string)                                   ///  overlay layers: topo objects and/or dissolve-by variables
        OVERLAYCOLors(string)                              ///  per-overlay stroke colors (CSS colors; one or per-token)
        OVERLAYWidths(numlist >0)                          ///  per-overlay stroke widths in svg px
        OVERLAYDash(string)                                ///  per-overlay: solid | dashed | dotted
        MAPLABels                                          ///  feature name labels at centroids (Layers checkbox)
        LABELSize(integer 9)                               ///  label font size in svg px
        RASTERimage(string)                                ///  georeferenced image file to draw under the data layer
        RASTERBounds(numlist min=4 max=4)                  ///  west south east north, decimal degrees
        RASTEROpacity(real 0.75)                           ///  raster opacity 0-1
        RASTERLabel(string)                                ///  checkbox label for the raster layer
        DASHtab(varname)                                   ///  higher-order tabs: one full map per level of this var
        DASHTABGeo(string)                                 ///  pipe-sep geo() per tab, in levelsof order
        DASHTABLayer(string)                               ///  pipe-sep layer() per tab
        DASHTABIDWidth(numlist int >=1)                    ///  per-tab idwidth (space-sep)
        DASHTABStyle(string)                               ///  tabs (default) | buttons
        EXPORT(string) OFFLINE NOOPEN                      ///
        WIDTH(integer 980) HEIGHT(integer 828)             ///
    ]

    marksample touse, novarlist

    local nvar : word count `varlist'
    local xvar : word 1 of `varlist'
    local yvar : word 2 of `varlist'

    if "`geo'" == ""    local geo "texas"
    local geo = lower("`geo'")
    if "`type'" == "" {
        if `nvar' == 2 local type "bivariate"
        else           local type "choropleth"
    }
    local type = lower("`type'")
    if "`type'" == "map" {
        if `nvar' == 2 local type "bivariate"
        else           local type "choropleth"
    }
    if "`type'" == "univariate" local type "choropleth"
    if "`type'" == "point"        local type "points"
    if "`type'" == "bivariatemap" local type "bivariate"

    * type validation
    local _valid_types "bivariate choropleth hexbin points"
    if !`:list type in _valid_types' {
        display as error "sparkta2: type(`type') not recognised."
        display as error "  Valid: bivariate, choropleth, hexbin, points (or map as an auto-pick)."
        exit 198
    }

    if "`type'" == "bivariate" & `nvar' != 2 {
        display as error "sparkta2: type(bivariate) needs two numeric variables"
        exit 198
    }
    if "`type'" == "choropleth" & `nvar' != 1 {
        display as error "sparkta2: type(choropleth) needs one numeric variable"
        exit 198
    }
    if "`type'" == "points" & ("`latvar'" == "" | "`lonvar'" == "") {
        display as error "sparkta2: type(points) requires lat() and lon() variables"
        exit 198
    }
    if "`hexstat'" != "" {
        local _hs = lower("`hexstat'")
        local _valid_hs "mean sum median count min max"
        if !`:list _hs in _valid_hs' {
            display as error "sparkta2: hexstat(`hexstat') not recognised (mean|sum|median|count|min|max)"
            exit 198
        }
        local hexstat "`_hs'"
    }
    else local hexstat "mean"

    if "`scheme'" == "" {
        if "`type'" == "bivariate" local scheme "rdbu"
        else                         local scheme "blues"
    }
    local scheme = lower("`scheme'")
    local _known_sch "rdbu bupu gnbu puor brbg rdylbu blues reds greens oranges purples greys viridis magma inferno plasma cividis"
    if !`:list scheme in _known_sch' {
        local _dflt_scheme "blues"
        if "`type'" == "bivariate" {
            local _dflt_scheme "rdbu"
        }
        display as text "  (note: scheme(`scheme') is not a sparkta2 map scheme; using the default, `_dflt_scheme'."
        display as text "   Map schemes: `_known_sch')"
        local scheme "`_dflt_scheme'"
    }
    if `bins' < 2 | `bins' > 5 {
        local _bn = cond(`bins' < 2, 2, 5)
        display as text "  (note: bins() takes 2 to 5; using bins(`_bn'))"
        local bins `_bn'
    }

    * ---- v0.8.1 classification -----------------------------------------
    if "`classes'" != "" {
        local classes = lower("`classes'")
        local _valid_cl "quantile jenks equal std"
        if !`:list classes in _valid_cl' {
            display as error "sparkta2: classes(`classes') not recognised (quantile | jenks | equal | std)"
            exit 198
        }
    }
    local _brk_str ""
    if "`breaks'" != "" {
        if "`classes'" != "" & "`classes'" != "quantile" {
            display as error "sparkta2: specify either classes() or breaks(), not both"
            exit 198
        }
        if "`type'" == "bivariate" {
            display as error "sparkta2: breaks() needs a single measure; not available with type(bivariate).  Use classes() there."
            exit 198
        }
        foreach _b of numlist `breaks' {
            * leading-zero any bare-dot decimals so the JS payload stays valid
            local _bs "`_b'"
            if substr("`_bs'", 1, 1) == "." local _bs "0`_bs'"
            if substr("`_bs'", 1, 2) == "-." local _bs = "-0" + substr("`_bs'", 2, .)
            if "`_brk_str'" == "" local _brk_str "`_bs'"
            else                  local _brk_str "`_brk_str'|`_bs'"
        }
    }
    local is_scalebar   = cond("`scalebar'"   != "", 1, 0)
    local is_northarrow = cond("`northarrow'" != "", 1, 0)

    * ---- v0.8.2 base boundary styling ----------------------------------
    * linecolor()/linewidth() restyle the focused-layer feature borders
    * (the thin lines between counties); basemapcolor()/basemapwidth()
    * restyle the faded backdrop outline.  Defaults reproduce the
    * long-standing look exactly (white .45px / #cbd5e1 .6px).
    if "`linecolor'" == "" local linecolor "#ffffff"
    local linecolor : subinstr local linecolor `"""' "", all
    local linecolor : subinstr local linecolor `"\"' "", all
    if `linewidth' <= 0 {
        display as error "sparkta2: linewidth() must be > 0"
        exit 198
    }
    local _lw_str = strtrim(strofreal(`linewidth', "%9.0g"))
    if substr("`_lw_str'", 1, 1) == "." local _lw_str "0`_lw_str'"
    if "`basemapcolor'" == "" local basemapcolor "#cbd5e1"
    local basemapcolor : subinstr local basemapcolor `"""' "", all
    local basemapcolor : subinstr local basemapcolor `"\"' "", all
    if `basemapwidth' <= 0 {
        display as error "sparkta2: basemapwidth() must be > 0"
        exit 198
    }
    local _bmw_str = strtrim(strofreal(`basemapwidth', "%9.0g"))
    if substr("`_bmw_str'", 1, 1) == "." local _bmw_str "0`_bmw_str'"

    * ---- v0.8.1 label defaults: fall back to the VARIABLE LABEL before
    * ---- the bare varname, so legends / mode buttons / tooltips read well.
    if `"`macval(xlabel)'"' == "" {
        local xlabel : variable label `xvar'
    }
    if "`yvar'" != "" & `"`macval(ylabel)'"' == "" {
        local ylabel : variable label `yvar'
    }

    if "`mode'" == "" local mode = cond("`type'" == "bivariate", "bivariate", "x")
    local mode = lower("`mode'")
    if !inlist("`mode'", "bivariate", "x", "y", "diff", "ratio") {
        display as text "  (note: mode(`mode') is not a map mode (bivariate|x|y|diff|ratio); the map opens in its first mode)"
    }

    if "`modes'" == "" {
        if "`type'" == "bivariate" {
            local modes "bivariate|x|y|diff|ratio"
        }
        else local modes "x"
    }

    local is_offline    = cond("`offline'"    != "", 1, 0)
    local is_swap       = cond("`swapbutton'" != "", 1, 0)
    local is_download   = cond("`download'"   != "", 1, 0)
    local is_datatable  = cond("`datatable'"  != "", 1, 0)
    local is_animate    = cond("`animate'"    != "", 1, 0)
    local is_tx2036st   = cond("`tx2036style'" != "", 1, 0)
    local is_zeroneutral = cond("`zeroneutral'" != "", 1, 0)

    * downloadpos validation
    if "`downloadpos'" == "" local downloadpos "side"
    local downloadpos = lower("`downloadpos'")
    local _valid_dlpos "side below none"
    if !`:list downloadpos in _valid_dlpos' {
        display as error "sparkta2: downloadpos(`downloadpos') not recognised."
        display as error "  Valid: side | below | none"
        exit 198
    }

    local is_comparable = cond("`comparable'" != "", 1, 0)
    local is_multiples  = cond("`multiples'"  != "", 1, 0)
    local is_zoom       = cond("`nozoom'"     != "", 0, 1)
    local is_search     = cond("`search'"     != "", 1, 0)

    * Projection preset validation.  Empty string means "use the default,
    * which depends on geo()/layer()".  The engine knows the defaults.
    if "`projection'" != "" {
        local _proj = lower("`projection'")
        local _valid_proj "albers_usa albers_tx albers mercator"
        if !`:list _proj in _valid_proj' {
            display as error "sparkta2: projection(`projection') not recognised."
            display as error "  Valid: albers_usa | albers_tx | albers | mercator"
            exit 198
        }
        local projection "`_proj'"
    }
    * Numeric override packing: each numlist becomes a pipe-joined string so
    * the JSON writer can emit it verbatim.  Empty means "use the preset's
    * default values".
    local _rot_str ""
    if "`rotate'" != "" {
        foreach _v of numlist `rotate' {
            if "`_rot_str'" == "" local _rot_str "`_v'"
            else                  local _rot_str "`_rot_str'|`_v'"
        }
    }
    local _par_str ""
    if "`parallels'" != "" {
        foreach _v of numlist `parallels' {
            if "`_par_str'" == "" local _par_str "`_v'"
            else                  local _par_str "`_par_str'|`_v'"
        }
    }
    local _ctr_str ""
    if "`center'" != "" {
        foreach _v of numlist `center' {
            if "`_ctr_str'" == "" local _ctr_str "`_v'"
            else                  local _ctr_str "`_ctr_str'|`_v'"
        }
    }
    local is_basemap    = cond("`basemap'"    != "", 1, 0)

    if `"`macval(title)'"' == "" {
        if "`type'" == "bivariate" local title "Bivariate map: `xvar' vs `yvar'"
        else if "`type'" == "hexbin" local title "Hexbin: `xvar'"
        else if "`type'" == "points" local title "Points: `xvar'"
        else local title "Choropleth: `xvar'"
    }

    if `"`macval(export)'"' == "" {
        local export "`c(pwd)'/sparkta2_`type'_`geo'.html"
    }

    * Parse counties() and zoomto() FIPS lists.
    local _cty_keep_sp ""
    local _cty_keep_set 0
    if "`counties'" != "" {
        local _ctmp = subinstr("`counties'", "|", " ", .)
        local _ctmp = itrim("`_ctmp'")
        foreach _fc of local _ctmp {
            * Mirror the row-loop padding logic exactly (see lines 175-210),
            * so counties() list entries match the formatted row ids 1:1.
            local _fc_p = "`_fc'"
            if strlen("`_fc_p'") < `idwidth' {
                capture local _rn = real("`_fc_p'")
                if !_rc & "`_fc_p'" != "." & !missing(`_rn') {
                    local _padlen = `idwidth' - strlen("`_fc_p'")
                    local _zeros = ""
                    forvalues _z = 1/`_padlen' {
                        local _zeros = "0`_zeros'"
                    }
                    local _fc_p = "`_zeros'`_fc_p'"
                }
            }
            local _cty_keep_sp "`_cty_keep_sp' `_fc_p'"
        }
        local _cty_keep_sp = strtrim("`_cty_keep_sp'")
        local _cty_keep_set 1
    }
    * zoomto() tokens are passed RAW (pipe-joined): the engine zero-pads each
    * one with the ACTIVE tab's idwidth before matching feature ids, so one
    * list works across dashtab() tabs with different id widths.  (Padding
    * here with the global idwidth broke matching on any tab whose
    * dashtabidwidth() differed.)
    local _zoomto_list ""
    if "`zoomto'" != "" {
        local _ztmp = subinstr("`zoomto'", "|", " ", .)
        local _ztmp = itrim("`_ztmp'")
        foreach _fc of local _ztmp {
            if "`_zoomto_list'" == "" local _zoomto_list "`_fc'"
            else                       local _zoomto_list "`_zoomto_list'|`_fc'"
        }
    }

    * ---- dashtab: build tab specs (v0.8.0) --------------------------------
    * A plain call is one tab with no filter; dashtab(varname) makes one tab
    * per level.  Both run the identical row/meta/render pipeline below.
    if "`dashtabstyle'" == "" local dashtabstyle "tabs"
    local dashtabstyle = lower("`dashtabstyle'")
    if !inlist("`dashtabstyle'", "tabs", "buttons") {
        display as error "sparkta2: dashtabstyle(`dashtabstyle') not recognised (tabs | buttons)"
        exit 198
    }
    local _ntabs 1
    local _dt_is_str 0
    if "`dashtab'" != "" {
        if `_cty_keep_set' {
            display as error "sparkta2: counties() cannot be combined with dashtab(); one FIPS list cannot apply across aggregation levels.  Use [if] instead."
            exit 198
        }
        capture confirm string variable `dashtab'
        local _dt_is_str = (_rc == 0)
        local _dt_vallab ""
        if !`_dt_is_str' local _dt_vallab : value label `dashtab'
        if `_dt_is_str' {
            * -levelsof- drops $name text from string values (a level such as
            * "Reg $A" comes back as "Reg "), so string levels are read in Mata.
            mata: _s2m_slevels("`dashtab'", "`touse'", "_dtval_")
            local _ntabs `_dtval_n'
        }
        else {
            mata: _s2m_nlevels("`dashtab'", "`touse'", "_dtval_", "_dtlab_")
            local _ntabs `_dtval_n'
        }
        if `_ntabs' < 2 {
            display as error "sparkta2: dashtab(`dashtab') has only `_ntabs' level on the active sample; need at least 2 tabs"
            exit 198
        }
        if `_ntabs' > 10 {
            display as error "sparkta2: dashtab(`dashtab') has `_ntabs' levels; more than 10 tabs is unusable.  Recode the variable."
            exit 198
        }
        if `_dt_is_str' {
            forvalues _k = 1/`_ntabs' {
                local _dtlab_`_k' `"`macval(_dtval_`_k')'"'
            }
        }
        * "|" is the tab-list separator downstream — swap it out of labels
        forvalues _k = 1/`_ntabs' {
            local _dtlab_`_k' : subinstr local _dtlab_`_k' "|" "/", all
        }
    }

    * The per-tab modifiers only mean something with dashtab(); silently
    * applying dashtabgeo() etc. to a single-tab map would mask user error.
    if "`dashtab'" == "" & "`dashtabgeo'`dashtablayer'`dashtabidwidth'" != "" {
        display as error "sparkta2: dashtabgeo()/dashtablayer()/dashtabidwidth() require dashtab()"
        exit 198
    }

    * Per-tab geo / layer / idwidth: pipe (geo, layer) or space (idwidth)
    * lists in levelsof order; empty entries fall back to the global option.
    forvalues _t = 1/`_ntabs' {
        local _tgeo_`_t' "`geo'"
        local _tlayer_`_t' "`layer'"
        local _tidw_`_t' "`idwidth'"
    }
    if "`dashtabgeo'" != "" {
        local _rest "`dashtabgeo'"
        local _t 0
        while "`_rest'" != "" & `_t' < `_ntabs' {
            local ++_t
            local _pp = strpos("`_rest'", "|")
            if `_pp' > 0 {
                local _piece = substr("`_rest'", 1, `_pp' - 1)
                local _rest  = substr("`_rest'", `_pp' + 1, .)
            }
            else {
                local _piece "`_rest'"
                local _rest ""
            }
            if "`_piece'" != "" local _tgeo_`_t' = lower(strtrim("`_piece'"))
        }
    }
    if "`dashtablayer'" != "" {
        local _rest "`dashtablayer'"
        local _t 0
        while "`_rest'" != "" & `_t' < `_ntabs' {
            local ++_t
            local _pp = strpos("`_rest'", "|")
            if `_pp' > 0 {
                local _piece = substr("`_rest'", 1, `_pp' - 1)
                local _rest  = substr("`_rest'", `_pp' + 1, .)
            }
            else {
                local _piece "`_rest'"
                local _rest ""
            }
            if "`_piece'" != "" local _tlayer_`_t' = strtrim("`_piece'")
        }
    }
    if "`dashtabidwidth'" != "" {
        forvalues _t = 1/`_ntabs' {
            local _w = word("`dashtabidwidth'", `_t')
            if "`_w'" != "" local _tidw_`_t' "`_w'"
        }
    }

    * ---- Resolve engine + per-tab geography assets ------------------------
    forvalues _t = 1/`_ntabs' {
        * Show sparkta2_findfile's messages (downloads, an engine replaced
        * after an upgrade) the first time a map file is used; later tabs
        * with the same file would repeat them.
        local _seen 0
        forvalues _u = 1/`=`_t' - 1' {
            if "`_tgeo_`_u''" == "`_tgeo_`_t''" local _seen 1
        }
        if `_seen' quietly sparkta2_findfile, geo("`_tgeo_`_t''")
        else sparkta2_findfile, geo("`_tgeo_`_t''")
        local _ttopo_`_t' "`r(topopath)'"
        if `_t' == 1 {
            local engpath "`r(engpath)'"
            local d3path  "`r(d3path)'"
            local tcpath  "`r(tcpath)'"
            local hxpath  "`r(hxpath)'"
        }
    }

    * ---- overlays(): classify tokens (v0.8.0) -----------------------------
    * A token that names a variable in memory becomes a dissolve-by overlay
    * (the engine merges focused features sharing that variable's value);
    * anything else is treated as a topojson object name (states, nation, ...)
    * drawn as a boundary mesh.
    local _n_ov 0
    local _ov_gvars ""
    if "`overlays'" != "" {
        foreach _ov of local overlays {
            local ++_n_ov
            * exact: without it, varabbrev reclassifies an intended topo
            * object token (states, nation) as a dissolve variable whenever
            * some variable in memory abbreviates to it (e.g. nationalrank).
            capture confirm variable `_ov', exact
            if !_rc {
                local _ovkind_`_n_ov' "groupvar"
                local _ovkey_`_n_ov' "`_ov'"
                local _lbl : variable label `_ov'
                if `"`macval(_lbl)'"' == "" local _lbl "`_ov' boundaries"
                local _ovlab_`_n_ov' `"`macval(_lbl)'"'
                local _ov_gvars "`_ov_gvars' `_ov'"
            }
            else {
                local _ovkind_`_n_ov' "object"
                local _ovkey_`_n_ov' "`_ov'"
                local _ovlab_`_n_ov' = strproper("`_ov'") + " outline"
            }
        }
        local _ov_gvars = strtrim("`_ov_gvars'")
    }

    * An object token (states, nation) names a second layer inside a
    * TopoJSON file.  A GeoJSON file has only one layer, so such a token
    * cannot be drawn there, and neither can a name that a TopoJSON file does
    * not have: say so instead of drawing nothing.  Group variables work with
    * either kind of file.
    local _anyobj 0
    forvalues _o = 1/`_n_ov' {
        if "`_ovkind_`_o''" == "object" local _anyobj 1
    }
    forvalues _t = 1/`_ntabs' {
        * Tabs with the same file and layer share the notes of the first one.
        local _seenfile 0
        local _seenlayer 0
        forvalues _u = 1/`=`_t' - 1' {
            if `"`_ttopo_`_u''"' == `"`_ttopo_`_t''"' {
                local _seenfile 1
                if "`_tlayer_`_u''" == "`_tlayer_`_t''" local _seenlayer 1
            }
        }
        if `_seenlayer' continue
        local _isgj = lower(substr("`_ttopo_`_t''", -8, .)) == ".geojson"
        local _nobj 0
        * the file is read only if there is a name to check
        if !`_isgj' & ("`_tlayer_`_t''" != "" | `_anyobj') {
            mata: _s2m_objects(st_local("_ttopo_`_t'"), "_obj_")
        }
        if `_nobj' & "`_tlayer_`_t''" != "" {
            mata: st_local("_hit", _s2m_objmatch(st_local("_tlayer_`_t'"), "_obj_"))
            if "`_hit'" == "" {
                display as text "  sparkta2 note: layer(`_tlayer_`_t'') is not in geo(`_tgeo_`_t'')."
                display as text "    No regions are drawn.  Layers in that file: `_objlist'"
            }
        }
        if `_seenfile' continue
        forvalues _o = 1/`_n_ov' {
            if "`_ovkind_`_o''" != "object" continue
            if `_isgj' {
                display as text "  sparkta2 note: overlays(`_ovkey_`_o'') is not drawn on geo(`_tgeo_`_t'')."
                display as text "    `_ovkey_`_o'' is not a variable, so it is read as a layer inside the"
                display as text "    geography file, and a GeoJSON file has no second layer.  A variable"
                display as text "    in overlays() works with GeoJSON: its groups are outlined."
            }
            else if `_nobj' {
                mata: st_local("_hit", _s2m_objmatch(st_local("_ovkey_`_o'"), "_obj_"))
                if "`_hit'" == "" {
                    display as text "  sparkta2 note: overlays(`_ovkey_`_o'') is not drawn on geo(`_tgeo_`_t'')."
                    display as text "    `_ovkey_`_o'' is neither a variable nor a layer in that file."
                    display as text "    Layers in that file: `_objlist'"
                }
                * a layer whose name has capitals is labelled with that name
                else if "`_hit'" != lower("`_hit'") local _ovlab_`_o' "`_hit' outline"
            }
        }
    }

    * ---- v0.8.1 per-overlay styling: color / width / dash lists ----------
    * One value applies to every overlay; several map to the overlays()
    * tokens in order (unmatched trailing overlays keep the defaults).
    forvalues _o = 1/`_n_ov' {
        local _ovcol_`_o' ""
        local _ovwid_`_o' ""
        local _ovdsh_`_o' ""
    }
    if "`overlaycolors'" != "" {
        local _nst : word count `overlaycolors'
        forvalues _o = 1/`_n_ov' {
            if `_nst' == 1 local _ovcol_`_o' : word 1 of `overlaycolors'
            else           local _ovcol_`_o' : word `_o' of `overlaycolors'
            * colors land inside a JS string literal — strip breakers
            local _ovcol_`_o' : subinstr local _ovcol_`_o' `"""' "", all
            local _ovcol_`_o' : subinstr local _ovcol_`_o' `"\"' "", all
        }
    }
    if "`overlaywidths'" != "" {
        local _nst : word count `overlaywidths'
        forvalues _o = 1/`_n_ov' {
            if `_nst' == 1 local _w : word 1 of `overlaywidths'
            else           local _w : word `_o' of `overlaywidths'
            if "`_w'" != "" & substr("`_w'", 1, 1) == "." local _w "0`_w'"
            local _ovwid_`_o' "`_w'"
        }
    }
    if "`overlaydash'" != "" {
        local overlaydash = lower("`overlaydash'")
        local _nst : word count `overlaydash'
        forvalues _o = 1/`_n_ov' {
            if `_nst' == 1 local _d : word 1 of `overlaydash'
            else           local _d : word `_o' of `overlaydash'
            if "`_d'" != "" & !inlist("`_d'", "solid", "dashed", "dotted") {
                display as error "sparkta2: overlaydash(`_d') not recognised (solid | dashed | dotted)"
                exit 198
            }
            if "`_d'" != "solid" local _ovdsh_`_o' "`_d'"
        }
    }
    if ("`overlaycolors'`overlaywidths'`overlaydash'" != "") & `_n_ov' == 0 {
        display as error "sparkta2: overlaycolors()/overlaywidths()/overlaydash() require overlays()"
        exit 198
    }

    * ---- rasterimage(): base64-embed a georeferenced image (v0.8.0) -------
    local _has_raster 0
    if "`rasterimage'" != "" {
        capture confirm file `"`rasterimage'"'
        if _rc {
            display as error `"sparkta2: rasterimage(`rasterimage') not found"'
            exit 601
        }
        if "`rasterbounds'" == "" {
            display as error "sparkta2: rasterimage() requires rasterbounds(west south east north) in decimal degrees"
            exit 198
        }
        if `rasteropacity' < 0 | `rasteropacity' > 1 {
            display as error "sparkta2: rasteropacity() must be between 0 and 1"
            exit 198
        }
        capture python query
        if _rc {
            display as error "sparkta2: rasterimage() needs Stata's Python integration to base64-encode the image; see {help python}"
            exit 198
        }
        local _rb_w : word 1 of `rasterbounds'
        local _rb_s : word 2 of `rasterbounds'
        local _rb_e : word 3 of `rasterbounds'
        local _rb_n : word 4 of `rasterbounds'
        if !(`_rb_w' < `_rb_e' & `_rb_s' < `_rb_n') {
            display as error "sparkta2: rasterbounds() must be west south east north with west < east and south < north"
            exit 198
        }
        quietly checksum `"`rasterimage'"'
        if r(filelen) > 20000000 {
            display as error "sparkta2: rasterimage() file is > 20 MB; downscale it first (the image is embedded base64 into the HTML)"
            exit 198
        }
        if r(filelen) > 2000000 {
            display as txt "  sparkta2: note: rasterimage() is `=strofreal(r(filelen)/1048576, "%4.1f")' MB; the HTML grows by ~4/3 of that"
        }
        if `"`rasterlabel'"' == "" {
            local rasterlabel = substr(`"`rasterimage'"', strrpos(`"`rasterimage'"', "/") + 1, .)
        }
        * Base64-encode via a generated python script.  A `python:' block
        * cannot live inside a program body (its `end' terminates the ado
        * loader's program parse), and a module-level block would drag
        * Python in at load time for everyone — `python script' keeps the
        * dependency lazy: only rasterimage() callers ever touch Python.
        tempfile rasterb64 _pybase
        local pyscript "`_pybase'.py"
        tempname pyf
        quietly file open `pyf' using "`pyscript'", write text replace
        file write `pyf' "import base64, os, sys" _n
        file write `pyf' "src, dst = sys.argv[1], sys.argv[2]" _n
        * expanduser: Stata's own file commands read ~/img.png, Python's open() does not
        file write `pyf' "src = os.path.expanduser(src)" _n
        file write `pyf' `"ext = os.path.splitext(src)[1].lower().lstrip(".")"' _n
        file write `pyf' `"mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg","' _n
        file write `pyf' `"        "gif": "image/gif", "webp": "image/webp"}.get(ext, "image/png")"' _n
        file write `pyf' `"b64 = base64.b64encode(open(src, "rb").read()).decode("ascii")"' _n
        file write `pyf' `"open(dst, "w").write("data:" + mime + ";base64," + b64)"' _n
        file close `pyf'
        python script "`pyscript'", args(`"`rasterimage'"' `"`rasterb64'"')
        capture erase "`pyscript'"
        local _has_raster 1
    }
    local is_maplabels = cond("`maplabels'" != "", 1, 0)

    tempname rfh

    local filt_vars `"`filters'"'
    local slid_vars `"`sliders'"'
    local tip_vars  `"`tooltipvars'"'

    * Determine if id var is string or numeric -- shapes the padding logic
    capture confirm string variable `id'
    local _id_is_string = (_rc == 0)

    * ---- Per-tab row + meta JSON (v0.8.0: one pass per dashtab level; a
    * ---- plain call is a single pass with no tab filter) ------------------
    local _tabrowjsons ""
    local _tabmetajsons ""
    local _tabtopopaths ""
    local _tabgeos ""
    local _tablayers ""
    local _tabidwidths ""
    local _tablabels ""
    local _rows_total 0

    forvalues _t = 1/`_ntabs' {
        local _tidw "`_tidw_`_t''"

        tempfile rowjson_`_t'
        quietly file open `rfh' using "`rowjson_`_t''", write text replace

        local _first 1
        local _rows_written 0
        quietly {
            forvalues _i = 1/`=_N' {
                if !`touse'[`_i'] continue
                * dashtab filter: this pass keeps only the rows on this tab.
                if `_ntabs' > 1 {
                    if `_dt_is_str' {
                        local _dtv = `dashtab'[`_i']
                        local _dtsame = (`"`macval(_dtv)'"' == `"`macval(_dtval_`_t')'"')
                        if !`_dtsame' continue
                    }
                    else {
                        if `dashtab'[`_i'] != `_dtval_`_t'' continue
                    }
                }
                * Build a padded string id matching this tab's idwidth.
                * Padding uses explicit leading-zero prefixing rather than the
                * real()->display %0Wf round-trip: that idiom silently overflows
                * to scientific notation (" 2.0e+08") for any numeric value past
                * ~10^8, collapsing distinct 9-digit ids into one string and
                * breaking d3.index() with duplicate-key errors downstream.
                if `_id_is_string' {
                    local _idraw = `id'[`_i']
                    local _fid = "`_idraw'"
                    * Empty / "." string ids mirror the numeric-missing skip
                    * below: they can never join a feature, and once the
                    * engine zero-pads them they collapse into duplicate
                    * "00000" keys that crash d3.index().
                    if trim("`_fid'") == "" | "`_fid'" == "." continue
                    * Pad with leading zeros only if shorter than idwidth -- and
                    * only when the raw value is numeric-looking (FIPS-style).
                    * Already-padded or long string ids are written verbatim.
                    if strlen("`_fid'") < `_tidw' {
                        capture local _rn = real("`_fid'")
                        if !_rc & "`_fid'" != "." & !missing(`_rn') {
                            local _padlen = `_tidw' - strlen("`_fid'")
                            local _zeros = ""
                            forvalues _z = 1/`_padlen' {
                                local _zeros = "0`_zeros'"
                            }
                            local _fid = "`_zeros'`_fid'"
                        }
                    }
                }
                else {
                    local _idnum = `id'[`_i']
                    if missing(`_idnum') continue
                    * Format with width 19 (max int64 digits) then strip the
                    * leading sign-padding spaces.  Avoids the `display %0Wf`
                    * scientific-notation overflow on values past ~10^8 that
                    * the legacy idiom triggered.
                    local _fid : display %19.0f `_idnum'
                    local _fid = strtrim("`_fid'")
                    if strlen("`_fid'") < `_tidw' {
                        local _padlen = `_tidw' - strlen("`_fid'")
                        local _zeros = ""
                        forvalues _z = 1/`_padlen' {
                            local _zeros = "0`_zeros'"
                        }
                        local _fid = "`_zeros'`_fid'"
                    }
                }

                if `_cty_keep_set' {
                    if !`:list _fid in _cty_keep_sp' continue
                }

                local _xv = `xvar'[`_i']
                local _yv .
                if "`yvar'" != "" local _yv = `yvar'[`_i']

                local _nm ""
                if "`name'" != "" mata: st_local("_nm", _s2m_text("`name'", `_i'))
                if `"`macval(_nm)'"' == "" local _nm "`_fid'"
                mata: st_local("_nm", _s2m_js(st_local("_nm")))

                if `_first' local _first 0
                else file write `rfh' "," _n

                file write `rfh' "        {"
                file write `rfh' `""id":"`_fid'""'
                file write `rfh' `","name":"`macval(_nm)'""'

                if missing(`_xv') file write `rfh' `","x":null"'
                else {
                    mata: _s2m_numl("_ns", "`xvar'", `_i')
                    file write `rfh' `","x":`_ns'"'
                }

                if "`yvar'" != "" {
                    if missing(`_yv') file write `rfh' `","y":null"'
                    else {
                        mata: _s2m_numl("_ns", "`yvar'", `_i')
                        file write `rfh' `","y":`_ns'"'
                    }
                }

                if "`latvar'" != "" {
                    local _ltv = `latvar'[`_i']
                    if missing(`_ltv') file write `rfh' `","lat":null"'
                    else {
                        mata: _s2m_numl("_ns", "`latvar'", `_i')
                        file write `rfh' `","lat":`_ns'"'
                    }
                }
                if "`lonvar'" != "" {
                    local _lnv = `lonvar'[`_i']
                    if missing(`_lnv') file write `rfh' `","lon":null"'
                    else {
                        mata: _s2m_numl("_ns", "`lonvar'", `_i')
                        file write `rfh' `","lon":`_ns'"'
                    }
                }

                foreach _fv of local filt_vars {
                    mata: st_local("_val", _s2m_text("`_fv'", `_i'))
                    mata: st_local("_val", _s2m_js(st_local("_val")))
                    file write `rfh' `","f__`_fv'":"`macval(_val)'""'
                }
                foreach _sv of local slid_vars {
                    local _snum = `_sv'[`_i']
                    if missing(`_snum') file write `rfh' `","s__`_sv'":null"'
                    else {
                        mata: _s2m_numl("_ns", "`_sv'", `_i')
                        file write `rfh' `","s__`_sv'":`_ns'"'
                    }
                }
                * v0.8.0 dissolve-by overlay group values (same display logic
                * as filters: string verbatim, value label when present).
                foreach _gv of local _ov_gvars {
                    mata: st_local("_val", _s2m_text("`_gv'", `_i'))
                    mata: st_local("_val", _s2m_js(st_local("_val")))
                    file write `rfh' `","o__`_gv'":"`macval(_val)'""'
                }
                foreach _tv of local tip_vars {
                    capture confirm string variable `_tv'
                    local _isstr = (_rc == 0)
                    if `_isstr' {
                        local _tval = `_tv'[`_i']
                        mata: st_local("_tval", _s2m_js(st_local("_tval")))
                        file write `rfh' `","t__`_tv'":"`macval(_tval)'""'
                    }
                    else {
                        local _tnum = `_tv'[`_i']
                        local _tlab : value label `_tv'
                        if "`_tlab'" != "" & !missing(`_tnum') {
                            local _tdsp : label `_tlab' `_tnum'
                            mata: st_local("_tdsp", _s2m_js(st_local("_tdsp")))
                            file write `rfh' `","t__`_tv'":"`macval(_tdsp)'""'
                        }
                        else if missing(`_tnum') {
                            file write `rfh' `","t__`_tv'":null"'
                        }
                        else {
                            mata: _s2m_numl("_ns", "`_tv'", `_i')
                            file write `rfh' `","t__`_tv'":`_ns'"'
                        }
                    }
                }

                file write `rfh' "}" _n
                local ++_rows_written
            }
        }
        file close `rfh'

        if `_rows_written' == 0 {
            if `_ntabs' > 1 {
                display as error `"sparkta2: no rows to plot on dashtab() tab `_t' ("`macval(_dtlab_`_t')'"); check [if]/[in] and `dashtab'"'
            }
            else {
                display as error "sparkta2: no rows to plot (check [if]/[in], counties(), or filter expressions)"
            }
            exit 459
        }
        mata: _s2m_dupid(st_local("rowjson_`_t'"))
        if `_ndup' {
            local _onwhere ""
            if `_ntabs' > 1 local _onwhere `" on dashtab() tab `_t' ("`macval(_dtlab_`_t')'")"'
            display as error `"sparkta2: id(`id') must name one row per feature; `_ndup' row(s) repeat an id`macval(_onwhere)', the first one `_dupid'"'
            display as error "  See {bf:help duplicates}, or use collapse to make one row per id."
            exit 459
        }
        local _rows_total = `_rows_total' + `_rows_written'

        * Restrict the meta-JSON scans (filter levels, slider ranges) to the
        * rows on this tab so each tab's controls match its own data.
        local _tcond ""
        if `_ntabs' > 1 {
            if `_dt_is_str' {
                local _tcond `" & `dashtab' == `"`macval(_dtval_`_t')'"'"'
            }
            else local _tcond " & `dashtab' == `_dtval_`_t''"
        }

        tempfile metajson_`_t'
        quietly file open `rfh' using "`metajson_`_t''", write text replace
        file write `rfh' "{"
        file write `rfh' `""filters":["'
        local _fcount = 0
        foreach _fv of local filt_vars {
            if `_fcount' > 0 file write `rfh' ","
            local ++_fcount
            local _lbl : variable label `_fv'
            if `"`macval(_lbl)'"' == "" local _lbl "`_fv'"
            mata: st_local("_lbl", _s2m_js(st_local("_lbl")))
            file write `rfh' `"{"var":"`_fv'","label":"`macval(_lbl)'","values":["'
            * The levels are read in Mata: -levelsof- drops $name text from
            * strings, and the text of a number must equal the text that the
            * rows above were given (_s2m_text), or no row would match it.
            capture confirm string variable `_fv'
            local _fstr = (_rc == 0)
            tempvar _fsel
            quietly gen byte `_fsel' = `touse' `macval(_tcond)'
            if `_fstr' mata: _s2m_slevels("`_fv'", "`_fsel'", "_flv_")
            else       mata: _s2m_nlevels("`_fv'", "`_fsel'", "_flv_", "_fltxt_")
            quietly drop `_fsel'
            local _nlev `_flv_n'
            forvalues _lvi = 1/`_nlev' {
                if `_lvi' > 1 file write `rfh' ","
                if `_fstr' {
                    local _disp `"`macval(_flv_`_lvi')'"'
                }
                else {
                    local _disp `"`macval(_fltxt_`_lvi')'"'
                }
                mata: st_local("_disp", _s2m_js(st_local("_disp")))
                file write `rfh' `""`macval(_disp)'""'
            }
            file write `rfh' "]}"
        }
        file write `rfh' `"],"sliders":["'
        local _scount = 0
        foreach _sv of local slid_vars {
            quietly summarize `_sv' if `touse' `macval(_tcond)', meanonly
            local _lo = r(min)
            local _hi = r(max)
            * If the variable has no observed range (all-missing on `touse'),
            * skip the slider rather than emit Stata's `.' as bare JSON (which
            * would cause the JS parser to bail and the map to render blank).
            if missing(`_lo') | missing(`_hi') {
                display as txt "sparkta2: sliders(`_sv') has no observed range -- skipped"
                continue
            }
            mata: st_local("_los", _s2m_num(st_numscalar("r(min)")))
            mata: st_local("_his", _s2m_num(st_numscalar("r(max)")))
            if `_scount' > 0 file write `rfh' ","
            local ++_scount
            local _lbl : variable label `_sv'
            if `"`macval(_lbl)'"' == "" local _lbl "`_sv'"
            mata: st_local("_lbl", _s2m_js(st_local("_lbl")))
            file write `rfh' `"{"var":"`_sv'","label":"`macval(_lbl)'","min":`_los',"max":`_his'}"'
        }
        file write `rfh' `"],"tooltipvars":["'
        local _tcount = 0
        foreach _tv of local tip_vars {
            if `_tcount' > 0 file write `rfh' ","
            local ++_tcount
            local _lbl : variable label `_tv'
            if `"`macval(_lbl)'"' == "" local _lbl "`_tv'"
            mata: st_local("_lbl", _s2m_js(st_local("_lbl")))
            capture confirm numeric variable `_tv'
            local _isnum = (_rc == 0)
            local _tlabname : value label `_tv'
            local _numfmt = cond(`_isnum' & "`_tlabname'" == "", 1, 0)
            file write `rfh' `"{"var":"`_tv'","label":"`macval(_lbl)'","numeric":`_numfmt'}"'
        }
        file write `rfh' `"]"'
        * v0.8.0 overlay specs: [{kind, key, label}, ...]
        file write `rfh' `","overlays":["'
        forvalues _o = 1/`_n_ov' {
            if `_o' > 1 file write `rfh' ","
            local _olb `"`macval(_ovlab_`_o')'"'
            mata: st_local("_olb", _s2m_js(st_local("_olb")))
            file write `rfh' `"{"kind":"`_ovkind_`_o''","key":"`_ovkey_`_o''","label":"`macval(_olb)'""'
            if "`_ovcol_`_o''" != "" file write `rfh' `","color":"`_ovcol_`_o''""'
            if "`_ovwid_`_o''" != "" file write `rfh' `","width":`_ovwid_`_o''"'
            if "`_ovdsh_`_o''" != "" file write `rfh' `","dash":"`_ovdsh_`_o''""'
            file write `rfh' "}"
        }
        file write `rfh' `"]"'
        * v0.8.0 raster layer: bounds + opacity + base64 data URI.
        if `_has_raster' {
            local _rlb `"`macval(rasterlabel)'"'
            mata: st_local("_rlb", _s2m_js(st_local("_rlb")))
            file write `rfh' `","raster":{"bounds":[`_rb_w',`_rb_s',`_rb_e',`_rb_n'],"opacity":`rasteropacity',"label":"`macval(_rlb)'","href":""'
            sparkta2_appendfile, fh(`rfh') path("`rasterb64'") outpath("`metajson_`_t''")
            file write `rfh' `""}"'
        }
        file write `rfh' "}"
        file close `rfh'

        * Accumulate the per-tab pipe/space lists for the HTML writer.
        if `_t' == 1 {
            local _tabrowjsons  "`rowjson_`_t''"
            local _tabmetajsons "`metajson_`_t''"
            local _tabtopopaths "`_ttopo_`_t''"
            local _tabgeos      "`_tgeo_`_t''"
            local _tablayers    "`_tlayer_`_t''"
            local _tabidwidths  "`_tidw_`_t''"
            local _tablabels    `"`macval(_dtlab_`_t')'"'
        }
        else {
            local _tabrowjsons  "`_tabrowjsons'|`rowjson_`_t''"
            local _tabmetajsons "`_tabmetajsons'|`metajson_`_t''"
            local _tabtopopaths "`_tabtopopaths'|`_ttopo_`_t''"
            local _tabgeos      "`_tabgeos'|`_tgeo_`_t''"
            local _tablayers    "`_tablayers'|`_tlayer_`_t''"
            local _tabidwidths  "`_tabidwidths' `_tidw_`_t''"
            local _tablabels    `"`macval(_tablabels)'|`macval(_dtlab_`_t')'"'
        }
    }

    local _reads `""`engpath'" "`d3path'" "`tcpath'" "`hxpath'" `"`rasterimage'"'"'
    forvalues _t = 1/`_ntabs' {
        local _reads `"`_reads' "`_ttopo_`_t''""'
    }
    sparkta2_checkexport, export(`"`macval(export)'"') reads(`_reads')

    sparkta2_writehtml,                                    ///
        engpath("`engpath'")                                ///
        d3path("`d3path'") tcpath("`tcpath'")               ///
        hxpath("`hxpath'")                                  ///
        ntabs(`_ntabs')                                     ///
        tabrowjsons("`_tabrowjsons'")                       ///
        tabmetajsons("`_tabmetajsons'")                     ///
        tabtopopaths("`_tabtopopaths'")                     ///
        tabgeos("`_tabgeos'") tablayers("`_tablayers'")     ///
        tabidwidths("`_tabidwidths'")                       ///
        tablabels(`"`macval(_tablabels)'"')                 ///
        tabstyle("`dashtabstyle'")                          ///
        islabels(`is_maplabels') labelsize(`labelsize')     ///
        export(`"`macval(export)'"') isoffline(`is_offline')        ///
        type("`type'") scheme("`scheme'")                   ///
        title(`"`macval(title)'"')                          ///
        hexradius(`hexradius') hexstat("`hexstat'")         ///
        pointsize(`pointsize')                              ///
        latvar("`latvar'") lonvar("`lonvar'")               ///
        subtitle(`"`macval(subtitle)'"')                    ///
        note(`"`macval(note)'"')                            ///
        xlabel(`"`macval(xlabel)'"') ylabel(`"`macval(ylabel)'"') ///
        xvar("`xvar'") yvar("`yvar'")                       ///
        mode("`mode'") modes("`modes'")                     ///
        zoomto("`_zoomto_list'")                            ///
        isswap(`is_swap') isdownload(`is_download')         ///
        isdatatable(`is_datatable') isanimate(`is_animate') ///
        istx2036style(`is_tx2036st') downloadpos("`downloadpos'") ///
        zeroneutral(`is_zeroneutral') zerolabel(`"`macval(zerolabel)'"') ///
        nodatalabel(`"`macval(nodatalabel)'"')            ///
        iscomparable(`is_comparable') ismultiples(`is_multiples') ///
        iszoom(`is_zoom') issearch(`is_search')             ///
        isbasemap(`is_basemap')                             ///
        projection("`projection'") rotatestr("`_rot_str'")  ///
        parallelsstr("`_par_str'") centerstr("`_ctr_str'")  ///
        classes("`classes'") breaksstr("`_brk_str'")        ///
        isscalebar(`is_scalebar') isnortharrow(`is_northarrow') ///
        linecolor("`linecolor'") linewidthstr("`_lw_str'")  ///
        basemapcolor("`basemapcolor'") basemapwidthstr("`_bmw_str'") ///
        bins(`bins')                                         ///
        width(`width') height(`height')

    sparkta2_version
    display as text _n "[sparkta2 v`r(version)']  `type' map written:"
    display as text `"  {browse "`macval(export)'":`macval(export)'}"'
    display as text "  Rows: `_rows_total'  Geo: `_tabgeos'  Scheme: `scheme'  Mode: `mode'"
    if `_ntabs' > 1 {
        display as text `"  Tabs: `_ntabs' (`dashtab'): `macval(_tablabels)'"'
    }

    return local export `"`macval(export)'"'
    return local type   "`type'"
    return local geo    "`geo'"
    return scalar n_rows = `_rows_total'
    return scalar n_tabs = `_ntabs'

    if "`noopen'" == "" {
        sparkta2_open, file(`"`macval(export)'"')
    }
end

* Escape text for a double-quoted JSON/JS string that is spliced into an
* inline script block.  Besides backslash, double quote and control
* characters, six more characters become backslash-u escapes: less-than,
* greater-than, ampersand, apostrophe, the backtick and the dollar sign.
* The browser reads them back unchanged, a closing script tag in the data
* can no longer end the script block, and the escaped text holds nothing
* that Stata's macro parser would expand, so later file writes keep it
* exactly as written.
version 17.0
mata:
string scalar _s2m_u(real scalar c)
{
    string scalar h
    h = inbase(16, c)
    while (strlen(h) < 4) h = "0" + h
    return(char(92) + "u" + h)
}
string scalar _s2m_js(string scalar s)
{
    real scalar   i
    string scalar r
    r = subinstr(s, char(92), char(92) + char(92))
    r = subinstr(r, char(34), char(92) + char(34))
    r = subinstr(r, char(10), char(92) + "n")
    r = subinstr(r, char(13), char(92) + "r")
    r = subinstr(r, char(9),  char(92) + "t")
    for (i = 1; i <= 31; i++) {
        if (i != 9 & i != 10 & i != 13) r = subinstr(r, char(i), _s2m_u(i))
    }
    r = subinstr(r, char(60), _s2m_u(60))
    r = subinstr(r, char(62), _s2m_u(62))
    r = subinstr(r, char(38), _s2m_u(38))
    r = subinstr(r, char(39), _s2m_u(39))
    r = subinstr(r, char(96), _s2m_u(96))
    r = subinstr(r, char(36), _s2m_u(36))
    return(r)
}
// A number as JSON text: always a period decimal point, and null when
// missing.  Seven significant digits are used if they give back the same
// float-precision value, so a float 20.8 reads 20.8; otherwise 15 digits.
string scalar _s2m_num(real scalar x)
{
    string scalar s
    if (x >= .) return("null")
    s = strtrim(strofreal(x, "%15.7g"))
    if (x == floatround(x)) {
        if (floatround(strtoreal(s)) == x) return(s)
    }
    return(strtrim(strofreal(x, "%24.15g")))
}
// A number as the text of a label, with enough digits to tell values apart.
string scalar _s2m_lab(real scalar x)
{
    string scalar s
    s = strofreal(x)
    if (strtoreal(s) == x) return(s)
    return(_s2m_num(x))
}
// Observation i of a variable as text: the string, the value label, or the
// number.  A missing value is empty text.
string scalar _s2m_text(string scalar var, real scalar i)
{
    real scalar   x
    string scalar l, s
    if (st_isstrvar(var)) return(_st_sdata(i, st_varindex(var)))
    x = _st_data(i, st_varindex(var))
    if (x >= .) return("")
    l = st_varvaluelabel(var)
    s = ""
    if (l != "") {
        if (st_vlexists(l)) s = st_vlmap(l, x)
    }
    return(s != "" ? s : _s2m_lab(x))
}
// Distinct nonmissing values of a numeric variable where sel is nonzero:
// the values (hexadecimal, exact) in locals pfx1, ... and their text in
// locals txt1, ...; the number of values in pfxn.
void _s2m_nlevels(string scalar var, string scalar sel, string scalar pfx, string scalar txt)
{
    real colvector u
    real scalar    i
    string scalar  l, s
    u = uniqrows(st_data(., var, sel))
    if (rows(u)) u = select(u, u :< .)
    l = st_varvaluelabel(var)
    for (i = 1; i <= rows(u); i++) {
        s = ""
        if (l != "") {
            if (st_vlexists(l)) s = st_vlmap(l, u[i])
        }
        st_local(pfx + strofreal(i), strtrim(strofreal(u[i], "%21x")))
        st_local(txt + strofreal(i), s != "" ? s : _s2m_lab(u[i]))
    }
    st_local(pfx + "n", strofreal(rows(u)))
}
void _s2m_numl(string scalar mac, string scalar var, real scalar i)
{
    st_local(mac, _s2m_num(_st_data(i, st_varindex(var))))
}
// Ids that occur more than once in the row file of one tab: their number in
// _ndup and the first of them in _dupid.
void _s2m_dupid(string scalar path)
{
    string colvector r
    string scalar    a
    real scalar      i
    a = "        {" + char(34) + "id" + char(34) + ":" + char(34)
    r = cat(path)
    r = select(r, substr(r, 1, strlen(a)) :== a)
    for (i = 1; i <= rows(r); i++) {
        r[i] = substr(r[i], strlen(a) + 1, .)
        r[i] = substr(r[i], 1, strpos(r[i], char(34)) - 1)
    }
    st_local("_ndup", strofreal(rows(r) - rows(uniqrows(r)), "%12.0f"))
    st_local("_dupid", "")
    r = sort(r, 1)
    for (i = rows(r); i > 1; i--) {
        if (r[i] == r[i - 1]) st_local("_dupid", r[i])
    }
}
// Names of the objects (layers) in a TopoJSON file, into caller locals
// pfx1, pfx2, ..., with their number in _nobj and the list in _objlist.
// Only the quotes at the first two nesting levels are visited, so a large
// file is read quickly.  _nobj is 0 if the file has no such list.
void _s2m_objects(string scalar path, string scalar pfx)
{
    real scalar   fh, p, q0, d0, i, n, len, chunk
    real rowvector a, q, d, at
    string scalar S, s, top, list
    string matrix b

    st_local("_nobj", "0")
    st_local("_objlist", "")
    fh = _fopen(path, "r")
    if (fh < 0) return
    S = ""
    while ((b = fread(fh, 10000000)) != J(0, 0, "")) S = S + b
    fclose(fh)
    // blank out escaped backslashes and quotes, keeping every position
    S = subinstr(S, char(92) + char(92), "__")
    S = subinstr(S, char(92) + char(34), "__")
    len = strlen(S)
    chunk = 1000000
    q0 = d0 = n = 0
    top = list = ""
    for (p = 1; p <= len; p = p + chunk) {
        a = ascii(substr(S, p, chunk))
        // q: 1 inside a string (from its opening quote on); d: nesting depth
        q = mod(runningsum(a :== 34) :+ q0, 2)
        d = runningsum(((a :== 123) + (a :== 91) - (a :== 125) - (a :== 93)) :* (q :== 0)) :+ d0
        at = select(1..cols(a), (a :== 34) :& (q :== 1) :& (d :<= 2))
        for (i = 1; i <= cols(at); i++) {
            s = substr(S, p + at[i], 1000)
            s = substr(s, 1, strpos(s, char(34)) - 1)
            if (d[at[i]] == 1) {
                if (n) i = cols(at)
                top = s
            }
            else if (top == "objects") {
                n++
                st_local(pfx + strofreal(n), s)
                list = list + (n > 1 ? ", " : "") + s
            }
        }
        if (n & top != "objects") break
        q0 = q[cols(q)]
        d0 = d[cols(d)]
    }
    st_local("_nobj", strofreal(n))
    st_local("_objlist", list)
}
// The object that a layer name selects, as the map engine reads it: the same
// name, then its lowercase form, then the first that differs only in case.
string scalar _s2m_objmatch(string scalar want, string scalar pfx)
{
    real scalar      i, n
    string colvector o
    n = strtoreal(st_local("_nobj"))
    o = J(n, 1, "")
    for (i = 1; i <= n; i++) o[i] = st_local(pfx + strofreal(i))
    if (anyof(o, want)) return(want)
    if (anyof(o, strlower(want))) return(strlower(want))
    o = select(o, strlower(o) :== strlower(want))
    return(rows(o) ? o[1] : "")
}
// Distinct non-empty values of a string variable over the rows where
// sel is nonzero, sorted, into caller locals pfx1, pfx2, ... and pfxn.
// Used instead of -levelsof-, which drops dollar-sign text from values.
void _s2m_slevels(string scalar var, string scalar sel, string scalar pfx)
{
    string colvector u
    real scalar      i
    u = uniqrows(st_sdata(., var, sel))
    if (rows(u)) u = select(u, u :!= "")
    for (i = 1; i <= rows(u); i++) st_local(pfx + strofreal(i), u[i])
    st_local(pfx + "n", strofreal(rows(u)))
}
end
