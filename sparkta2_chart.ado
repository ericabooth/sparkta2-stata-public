*! sparkta2_chart v0.8.18  2026-12-27
*! sparkta2_chart: donut, bar2, line2, divbar, and barrace charts for sparkta2
*
* Supported types:
*   donut    : ring chart, one slice per row (values must be non-negative
*              with a positive sum)
*   bar2     : sparkta2-native vertical or horizontal bars
*   line2    : sparkta2-native line chart
*   divbar   : Pew-style diverging stacked bar for Likert/survey items
*              (long-form input: item x level x share)
*   barrace  : "bar chart race" -- animated horizontal bar chart over time()
*
* All chart types have the Export menu (PNG/SVG/CSV/Print/View data), the
* `animate' option, and the `datatable' option.
*
* Why bar2 / line2 instead of bar / line:
*   sparkta (Fahad Mirza) draws type(bar) and type(line) with Chart.js, with
*   its own multi-variable / stat() / fit() syntax.  Those two names go to
*   sparkta, so do-files written for sparkta work unchanged, and the D3
*   versions have names of their own.
*
* dashtab(varname): higher-order tabs, as on the map side.  Where over()
*   splits within a chart and by() makes small multiples, dashtab() renders
*   one FULL chart per level of the variable and puts a tab bar above the
*   output (dashtabstyle(tabs|buttons)).  Levels come from levelsof on the
*   active sample (2 to 10 required); tab labels come from the string value /
*   value label / number, with "|" swapped to "/".  Rows with a missing
*   dashtab value belong to no tab.  A plain call has one tab and no tab
*   bar, and uses the same code.
*
* Data-shape conventions:
*   donut    sparkta2 value,  name(category)                              type(donut)
*   bar2     sparkta2 value,  name(category) [over(group)]                type(bar2)
*            [horizontal] [stacked] [normalize]
*   line2    sparkta2 y x,                                  [over(series)] type(line2)
*   divbar   sparkta2 share,  name(item) level(response_level) ///
*                             levelorder("a|b|c|d|e") [centerlevel(c)]    type(divbar)
*   barrace  sparkta2 value,  name(category) time(year)                   type(barrace)
*
* All numeric inputs in `varlist' are required.  Stata `[if] [in]'
* qualifiers are honored row-by-row (excluded rows do not ship).
*
* Defaults: type(donut) uses the neutral tableau10 palette, divbar rdbu, and
* the other charts blues; an unknown scheme() prints a note and the default
* is used.  Numbers are written with a period decimal point under any
* -set dp- setting and with up to 15 significant digits (_s2c_num).
* Labels keep $ and backtick text (block-form writes, macval), and JSON
* strings are escaped by _s2c_js.

program define sparkta2_chart, rclass
    version 17.0

    * Numbers in the page must use a period decimal point; see the same
    * guard in sparkta2_map.
    if c(dp) == "comma" {
        set dp period
        capture noisily sparkta2_chart `macval(0)'
        local _rc = _rc
        set dp comma
        if !`_rc' return add
        exit `_rc'
    }

    syntax varlist(min=1 max=2 numeric) [if] [in], TYPE(string) [    ///
        NAME(varname)                                                ///  category / item label
        OVER(varname)                                                ///  grouping / series var (bar, line)
        LEVel(varname)                                               ///  response level var (divbar)
        LEVELORDer(string)                                           ///  pipe-separated explicit level order (divbar)
        CENTERlevel(string)                                          ///  centering response value (divbar)
        TIME(varname numeric)                                        ///  time var (barrace)
        HORIzontal                                                   ///  horizontal orientation (bar)
        STACKed                                                      ///  stacked bars (bar with over)
        NORMAlize                                                    ///  normalize stacks to 100%
        INNERradius(real 0.55)                                       ///  donut inner radius (fraction of outer)
        SUPPRESSaxis                                                 ///  Pew-style: no x-axis ticks (divbar)
        DIRECTlabels                                                 ///  direct labels on bars / slices
        TOP(integer 12)                                              ///  barrace top-N categories per frame
        FPS(integer 12)                                              ///  accepted; has no effect
        DURation(real 25)                                            ///  barrace total seconds
        SORTed(string)                                               ///  accepted; has no effect
        SCHEME(string)                                               ///  color palette name
        TITLE(string) SUBtitle(string) NOTE(string)                  ///
        XLABel(string) YLABel(string)                                ///
        DOWNload DATATable ANIMate                                   ///  v0.6.0 features
        DOWNLOADPos(string)                                          ///  side (default) | below | none
        TX2036style                                                  ///  authors' house style (internal); off by default
        WRAPlabel(string)                                            ///  auto (default) | on | off -- category-label wrap policy
        GUTTERwidth(integer 0)                                       ///  left-margin width in px for category labels (0 = use default)
        WIDTH(integer 980) HEIGHT(integer 644)                       ///
        EXPORT(string) OFFLINE NOOPEN                                ///
        TOOLTIPvars(varlist)                                         ///
        DASHtab(varname)                                             ///  higher-order tabs: one full chart per level of this var
        DASHTABStyle(string)                                         ///  tabs (default) | buttons
    ]

    marksample touse, novarlist

    local type = lower("`type'")
    local _valid_types "donut bar2 line2 divbar barrace"
    if !`:list type in _valid_types' {
        display as error "sparkta2_chart: type(`type') not recognised."
        display as error "  Valid: donut | bar2 | line2 | divbar | barrace"
        exit 198
    }

    * Internal engine names drop the "2" suffix used in the public API.
    local engine_type "`type'"
    if "`engine_type'" == "bar2"  local engine_type "bar"
    if "`engine_type'" == "line2" local engine_type "line"

    local nvar : word count `varlist'
    local xvar : word 1 of `varlist'
    local yvar : word 2 of `varlist'

    * v0.8.1: axis/legend labels default to the VARIABLE LABEL when unset,
    * so charts read labels rather than raw varnames.
    *
    * v0.8.5 (2026-09-21): default to the label of the variable ACTUALLY ON THAT
    * AXIS. xlabel titles the horizontal axis, ylabel the vertical. For every
    * chart type except the line chart, the first varlist word (xvar) is on the
    * horizontal axis, so xlabel defaults from xvar. The LINE renderer is the
    * exception: it plots the second word (yvar) on the horizontal axis and the
    * first (xvar) on the vertical (see renderLine in the engine). Before this
    * fix a line chart that let both labels default rendered them on the wrong
    * axes; an explicit xlabel()/ylabel() was always honoured correctly and is
    * unaffected. cond() picks the on-axis variable without an if/else block.
    if `"`macval(xlabel)'"' == "" {
        local _hvar = cond("`engine_type'" == "line", "`yvar'", "`xvar'")
        local xlabel : variable label `_hvar'
    }
    if "`yvar'" != "" & `"`macval(ylabel)'"' == "" {
        local _vvar = cond("`engine_type'" == "line", "`xvar'", "`yvar'")
        local ylabel : variable label `_vvar'
    }

    * Per-type required-input checks
    if "`engine_type'" == "line" {
        if `nvar' != 2 {
            display as error "sparkta2_chart: type(line2) requires two numeric vars (y x)"
            exit 198
        }
    }
    else if `nvar' != 1 {
        display as error "sparkta2_chart: type(`type') takes one numeric var (the value)"
        exit 198
    }
    if "`type'" == "divbar" {
        if "`level'" == "" {
            display as error "sparkta2_chart: type(divbar) requires level(varname)"
            exit 198
        }
        if "`name'" == "" {
            display as error "sparkta2_chart: type(divbar) requires name(varname) (item label var)"
            exit 198
        }
    }
    if "`type'" == "barrace" {
        if "`time'" == "" {
            display as error "sparkta2_chart: type(barrace) requires time(varname)"
            exit 198
        }
        if "`name'" == "" {
            display as error "sparkta2_chart: type(barrace) requires name(varname) (category var)"
            exit 198
        }
    }

    * Defaults per type.  Every default is a neutral palette: tableau10
    * (categorical) for a donut, rdbu for divbar, blues otherwise.  The
    * authors' house palette is used only on request, scheme(tx2036).  A
    * name the chart engine does not know falls back to the default with
    * a note.
    local _dflt_scheme "blues"
    if "`engine_type'" == "donut" {
        local _dflt_scheme "tableau10"
    }
    if "`engine_type'" == "divbar" {
        local _dflt_scheme "rdbu"
    }
    local _known_sch "tableau10 tx2036 blues reds greens oranges purples greys viridis magma inferno plasma cividis rdbu brbg puor rdylbu rdylgn"
    if `"`macval(scheme)'"' == "" {
        local scheme "`_dflt_scheme'"
    }
    else {
        local _sch_hit ""
        foreach _s of local _known_sch {
            if strlower(strtrim(`"`macval(scheme)'"')) == "`_s'" {
                local _sch_hit "`_s'"
            }
        }
        if "`_sch_hit'" == "" {
            display as text `"  (note: scheme(`macval(scheme)') is not a sparkta2 chart scheme; using the default, `_dflt_scheme'."'
            display as text "   Chart schemes: `_known_sch')"
            local _sch_hit "`_dflt_scheme'"
        }
        local scheme "`_sch_hit'"
    }

    local is_horizontal = cond("`horizontal'" != "", 1, 0)
    local is_stacked    = cond("`stacked'"    != "", 1, 0)
    local is_normalize  = cond("`normalize'"  != "", 1, 0)
    local is_suppressax = cond("`suppressaxis'" != "", 1, 0)
    local is_directlbl  = cond("`directlabels'" != "", 1, 0)
    if "`engine_type'" == "divbar" {
        * Pew-style defaults: no bottom axis, direct labels on
        if "`suppressaxis'" == "" local is_suppressax = 1
        if "`directlabels'" == "" local is_directlbl  = 1
    }

    local is_offline    = cond("`offline'"    != "", 1, 0)
    local is_download   = cond("`download'"   != "", 1, 0)
    local is_datatable  = cond("`datatable'"  != "", 1, 0)
    local is_animate    = cond("`animate'"    != "", 1, 0)
    local is_tx2036st   = cond("`tx2036style'" != "", 1, 0)

    if "`downloadpos'" == "" local downloadpos "side"
    local downloadpos = lower("`downloadpos'")
    local _valid_dlpos "side below none"
    if !`:list downloadpos in _valid_dlpos' {
        display as error "sparkta2_chart: downloadpos(`downloadpos') not recognised."
        display as error "  Valid: side | below | none"
        exit 198
    }

    * wraplabel validation.  Synonyms collapse to a canonical form so the
    * engine's switch stays tight: "wrap" -> "on", "truncate" -> "off".
    * Public option names use non-overlapping prefixes (wraplabel, gutterwidth)
    * to dodge a Stata syntax-parser quirk that rejects sibling options sharing
    * a common prefix even when the abbreviation rules technically disambiguate.
    if "`wraplabel'" == "" local wraplabel "auto"
    local wraplabel = lower("`wraplabel'")
    local _valid_wraplabel "auto on off wrap truncate"
    if !`:list wraplabel in _valid_wraplabel' {
        display as error "sparkta2_chart: wraplabel(`wraplabel') not recognised."
        display as error "  Valid: auto | on | off  (synonyms: wrap | truncate)"
        exit 198
    }
    if "`wraplabel'" == "wrap"     local wraplabel "on"
    if "`wraplabel'" == "truncate" local wraplabel "off"
    if `gutterwidth' < 0 {
        display as error "sparkta2_chart: gutterwidth(`gutterwidth') must be non-negative."
        exit 198
    }

    if `"`macval(title)'"' == "" {
        if      "`engine_type'" == "donut"   local title "Donut: `xvar'"
        else if "`engine_type'" == "bar"     local title "Bar: `xvar'"
        else if "`engine_type'" == "line"    local title "Line: `yvar' vs `xvar'"
        else if "`engine_type'" == "divbar"  local title "Diverging bar: `xvar' by `name'"
        else if "`engine_type'" == "barrace" local title "Bar chart race: `xvar' over `time'"
    }

    if `"`macval(export)'"' == "" {
        local export "`c(pwd)'/sparkta2_`type'.html"
    }

    * ---- dashtab: build tab specs (v0.8.0) --------------------------------
    * A plain call is one tab with no filter; dashtab(varname) makes one tab
    * per level.  Both run the identical row/JSON/render pipeline below.
    if "`dashtabstyle'" == "" local dashtabstyle "tabs"
    local dashtabstyle = lower("`dashtabstyle'")
    if !inlist("`dashtabstyle'", "tabs", "buttons") {
        display as error "sparkta2_chart: dashtabstyle(`dashtabstyle') not recognised (tabs | buttons)"
        exit 198
    }
    local _ntabs 1
    local _dt_is_str 0
    if "`dashtab'" != "" {
        capture confirm string variable `dashtab'
        local _dt_is_str = (_rc == 0)
        local _dt_vallab ""
        if !`_dt_is_str' local _dt_vallab : value label `dashtab'
        if `_dt_is_str' {
            * -levelsof- drops $name text from string values (a level such as
            * "Reg $A" comes back as "Reg "), so string levels are read in Mata.
            mata: _s2c_slevels("`dashtab'", "`touse'", "_dtval_")
            local _ntabs `_dtval_n'
        }
        else {
            mata: _s2c_nlevels("`dashtab'", "`touse'", "_dtval_", "_dtlab_")
            local _ntabs `_dtval_n'
        }
        if `_ntabs' < 2 {
            display as error "sparkta2_chart: dashtab(`dashtab') has only `_ntabs' level on the active sample; need at least 2 tabs"
            exit 198
        }
        if `_ntabs' > 10 {
            display as error "sparkta2_chart: dashtab(`dashtab') has `_ntabs' levels; more than 10 tabs is unusable.  Recode the variable."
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

    if "`sorted'" != "" {
        display as text "  (note: sorted() has no effect; bars appear in the order of the data)"
    }

    * --- Discover the engine paths (chart engine + d3) ---------------------
    * Route through sparkta2_findfile so charts get the same three-pass
    * lookup maps use (adopath incl. cwd, the PLUS/s/sparkta2/ cache, then
    * auto-download); a bare -findfile- here made the first chart after a
    * fresh net install fail with r(601), because net install cannot place
    * the .js ancillaries.
    sparkta2_findfile, charts
    local engpath "`r(chartpath)'"
    local d3path  "`r(d3path)'"
    sparkta2_checkexport, export(`"`macval(export)'"') reads("`engpath'" "`d3path'")

    * --- Build the row JSON (v0.8.0: one pass per dashtab level; a plain
    * --- call is a single pass with no tab filter) -------------------------
    tempname rfh

    local tip_vars `"`tooltipvars'"'

    local _tabrowjsons ""
    local _tablabels ""
    local _rows_total 0

    forvalues _t = 1/`_ntabs' {

    tempfile rowjson_`_t'
    quietly file open `rfh' using "`rowjson_`_t''", write text replace

    local _first 1
    local _rows_written = 0
    local _dn_sum = 0
    local _dn_neg = 0
    local _neg = 0
    quietly {
        forvalues _i = 1/`=_N' {
            if !`touse'[`_i'] continue

            * dashtab filter: this pass keeps only the rows on this tab.
            * Rows with a missing dashtab value belong to no tab (a missing
            * value never equals a levelsof level, so they are skipped on
            * every pass).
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

            local _xv = `xvar'[`_i']
            local _yv .
            if "`yvar'" != "" local _yv = `yvar'[`_i']
            if missing(`_xv') continue
            if "`yvar'" != "" {
                if missing(`_yv') continue
            }

            * Text of name(), over() and level(): the string, the value label,
            * or the number
            local _nm ""
            if "`name'" != "" mata: st_local("_nm", _s2c_text("`name'", `_i'))
            mata: st_local("_nm", _s2c_js(st_local("_nm")))

            local _ov ""
            if "`over'" != "" mata: st_local("_ov", _s2c_text("`over'", `_i'))
            mata: st_local("_ov", _s2c_js(st_local("_ov")))

            local _lv ""
            if "`level'" != "" mata: st_local("_lv", _s2c_text("`level'", `_i'))
            mata: st_local("_lv", _s2c_js(st_local("_lv")))

            * time() resolution (barrace)
            local _tm .
            if "`time'" != "" {
                local _tm = `time'[`_i']
                if missing(`_tm') continue
            }

            if `_xv' < 0 local ++_neg
            if "`engine_type'" == "donut" {
                if `_xv' < 0 local ++_dn_neg
                else local _dn_sum = `_dn_sum' + `_xv'
            }

            if `_first' local _first 0
            else file write `rfh' "," _n

            file write `rfh' "        {"
            mata: _s2c_numl("_ns", "`xvar'", `_i')
            file write `rfh' `""x":`_ns'"'
            if "`yvar'" != "" {
                mata: _s2c_numl("_ns", "`yvar'", `_i')
                file write `rfh' `","y":`_ns'"'
            }
            * Block form, not an inline -if-: an inline -if- expands its
            * command a second time, which dropped $name and backtick text
            * from labels.  The escaped text is inert anyway (see _s2c_js).
            if "`name'" != "" {
                file write `rfh' `","name":"`macval(_nm)'""'
            }
            if "`over'" != "" {
                file write `rfh' `","g":"`macval(_ov)'""'
            }
            if "`level'" != "" {
                file write `rfh' `","lev":"`macval(_lv)'""'
            }
            if "`time'"  != "" {
                mata: _s2c_numl("_ns", "`time'", `_i')
                file write `rfh' `","t":`_ns'"'
            }

            * Tooltipvars: bare and numeric-aware
            foreach _tv of local tip_vars {
                local _val ""
                capture confirm string variable `_tv'
                if !_rc {
                    local _val = `_tv'[`_i']
                    mata: st_local("_val", _s2c_js(st_local("_val")))
                    file write `rfh' `","t__`_tv'":"`macval(_val)'""'
                }
                else {
                    local _tlab : value label `_tv'
                    local _tnum = `_tv'[`_i']
                    if "`_tlab'" != "" & !missing(`_tnum') {
                        local _tldisp : label `_tlab' `_tnum'
                        mata: st_local("_tldisp", _s2c_js(st_local("_tldisp")))
                        file write `rfh' `","t__`_tv'":"`macval(_tldisp)'""'
                    }
                    else if missing(`_tnum') {
                        file write `rfh' `","t__`_tv'":null"'
                    }
                    else {
                        mata: _s2c_numl("_ns", "`_tv'", `_i')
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
            display as error `"sparkta2_chart: no rows to plot on dashtab() tab `_t' ("`macval(_dtlab_`_t')'"); check [if]/[in], missing values, and `dashtab'"'
        }
        else {
            display as error "sparkta2_chart: no rows to plot (check [if]/[in], missing values, or required varname options)"
        }
        exit 459
    }
    * A donut shows shares of a total, so its values must be non-negative
    * with a positive sum.  All zeros used to draw an empty ring and
    * negative values gave negative shares, both with rc 0.
    if "`engine_type'" == "donut" {
        local _dn_where ""
        if `_ntabs' > 1 {
            local _dn_where `" on dashtab() tab `_t' ("`macval(_dtlab_`_t')'")"'
        }
        if `_dn_neg' > 0 {
            display as error `"sparkta2_chart: type(donut) needs non-negative values; `xvar' has `_dn_neg' negative value(s)`macval(_dn_where)'."'
            display as error "  A donut shows shares of a total.  Use bar2 for values that can be negative."
            exit 459
        }
        if `_dn_sum' <= 0 {
            display as error `"sparkta2_chart: type(donut) needs a positive total; the values of `xvar' sum to zero`macval(_dn_where)'."'
            display as error "  There are no shares to draw.  Check [if]/[in] and the value variable."
            exit 459
        }
    }
    local _rows_total = `_rows_total' + `_rows_written'

    * Notes on rows that the chart cannot show as they are
    local _onwhere ""
    if `_ntabs' > 1 local _onwhere " on tab `_t'"
    if inlist("`type'", "bar2", "divbar", "barrace") {
        mata: _s2c_rowcheck(st_local("rowjson_`_t'"), st_local("levelorder"), st_local("centerlevel"))
        if `_ndup' {
            local _keys "name()"
            if "`over'"  != "" local _keys "`_keys', over()"
            if "`level'" != "" local _keys "`_keys', level()"
            if "`time'"  != "" local _keys "`_keys', time()"
            display as text "  (note: `_ndup' rows repeat the same `_keys'`_onwhere'; one bar shows one row,"
            display as text "   so collapse the data to one row per bar first)"
        }
        if `"`macval(_lostlev)'"' != "" {
            display as text `"  (note: levelorder() leaves out `macval(_lostlev)'`_onwhere'; the chart does not draw it)"'
        }
        if `_badcenter' {
            display as text `"  (note: centerlevel(`macval(centerlevel)') is not a level of `level'`_onwhere'; the default is used)"'
        }
    }
    if `_neg' & inlist("`type'", "divbar", "barrace") {
        display as text "  (note: `xvar' has `_neg' negative value(s)`_onwhere'; type(`type') draws no bar for them)"
    }

    * Accumulate the per-tab pipe lists for the HTML writer.
    if `_t' == 1 {
        local _tabrowjsons "`rowjson_`_t''"
        local _tablabels   `"`macval(_dtlab_`_t')'"'
    }
    else {
        local _tabrowjsons "`_tabrowjsons'|`rowjson_`_t''"
        local _tablabels   `"`macval(_tablabels)'|`macval(_dtlab_`_t')'"'
    }

    }   // end of per-tab row-JSON pass

    * --- Build the meta JSON for tooltipvars -----------------------------
    * Variable metadata only (label + numeric-format flag) — nothing here
    * depends on which rows ship, so ONE shared file is re-referenced by
    * every tab in the payload loop.
    tempfile tipjson
    quietly file open `rfh' using "`tipjson'", write text replace
    file write `rfh' `"["'
    local _tcount = 0
    foreach _tv of local tip_vars {
        if `_tcount' > 0 file write `rfh' ","
        local ++_tcount
        local _lbl : variable label `_tv'
        if `"`macval(_lbl)'"' == "" local _lbl "`_tv'"
        mata: st_local("_lbl", _s2c_js(st_local("_lbl")))
        capture confirm numeric variable `_tv'
        local _isnum = (_rc == 0)
        local _tlabname : value label `_tv'
        local _numfmt = cond(`_isnum' & "`_tlabname'" == "", 1, 0)
        file write `rfh' `"{"var":"`_tv'","label":"`macval(_lbl)'","numeric":`_numfmt'}"'
    }
    file write `rfh' "]"
    file close `rfh'

    * --- Emit final HTML --------------------------------------------------
    * Pass the INTERNAL engine name (without the "2" suffix) so the JS
    * engine's renderType switch stays clean.
    sparkta2_chart_writehtml,                                       ///
        engpath("`engpath'") d3path("`d3path'")                     ///
        ntabs(`_ntabs')                                             ///
        tabrowjsons("`_tabrowjsons'")                               ///
        tablabels(`"`macval(_tablabels)'"')                                 ///
        tabstyle("`dashtabstyle'")                                  ///
        tipjson("`tipjson'")                                        ///
        export(`"`macval(export)'"') isoffline(`is_offline')                ///
        type("`engine_type'") scheme("`scheme'")                    ///
        title(`"`macval(title)'"') subtitle(`"`macval(subtitle)'"') ///
        note(`"`macval(note)'"')                                    ///
        xlabel(`"`macval(xlabel)'"') ylabel(`"`macval(ylabel)'"')   ///
        xvar("`xvar'") yvar("`yvar'") name("`name'") over("`over'") ///
        level("`level'") time("`time'")                             ///
        levelorder(`"`macval(levelorder)'"')                        ///
        centerlevel(`"`macval(centerlevel)'"')                      ///
        horizontal(`is_horizontal') stacked(`is_stacked')           ///
        normalize(`is_normalize') suppressaxis(`is_suppressax')     ///
        directlabels(`is_directlbl')                                ///
        innerradius(`innerradius') top(`top') fps(`fps')            ///
        duration(`duration') sortedstr("`sorted'")                  ///
        isdownload(`is_download') isdatatable(`is_datatable')       ///
        isanimate(`is_animate') istx2036style(`is_tx2036st')         ///
        downloadpos("`downloadpos'")                                ///
        wraplabel("`wraplabel'") gutterwidth(`gutterwidth')          ///
        width(`width') height(`height')

    sparkta2_version
    display as text _n "[sparkta2 v`r(version)']  `type' chart written:"
    display as text `"  {browse "`macval(export)'":`macval(export)'}"'
    display as text "  Rows: `_rows_total'  Scheme: `scheme'"
    if `_ntabs' > 1 {
        display as text `"  Tabs: `_ntabs' (`dashtab'): `macval(_tablabels)'"'
    }

    return local export `"`macval(export)'"'
    return local type   "`type'"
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
string scalar _s2c_u(real scalar c)
{
    string scalar h
    h = inbase(16, c)
    while (strlen(h) < 4) h = "0" + h
    return(char(92) + "u" + h)
}
string scalar _s2c_js(string scalar s)
{
    real scalar   i
    string scalar r
    r = subinstr(s, char(92), char(92) + char(92))
    r = subinstr(r, char(34), char(92) + char(34))
    r = subinstr(r, char(10), char(92) + "n")
    r = subinstr(r, char(13), char(92) + "r")
    r = subinstr(r, char(9),  char(92) + "t")
    for (i = 1; i <= 31; i++) {
        if (i != 9 & i != 10 & i != 13) r = subinstr(r, char(i), _s2c_u(i))
    }
    r = subinstr(r, char(60), _s2c_u(60))
    r = subinstr(r, char(62), _s2c_u(62))
    r = subinstr(r, char(38), _s2c_u(38))
    r = subinstr(r, char(39), _s2c_u(39))
    r = subinstr(r, char(96), _s2c_u(96))
    r = subinstr(r, char(36), _s2c_u(36))
    return(r)
}
// A number as JSON text: always a period decimal point, and null when
// missing.  Seven significant digits are used if they give back the same
// float-precision value, so a float 20.8 reads 20.8; otherwise 15 digits.
string scalar _s2c_num(real scalar x)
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
string scalar _s2c_lab(real scalar x)
{
    string scalar s
    s = strofreal(x)
    if (strtoreal(s) == x) return(s)
    return(_s2c_num(x))
}
// Observation i of a variable as text: the string, the value label, or the
// number.  A missing value is empty text.
string scalar _s2c_text(string scalar var, real scalar i)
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
    return(s != "" ? s : _s2c_lab(x))
}
// Distinct nonmissing values of a numeric variable where sel is nonzero:
// the values (hexadecimal, exact) in locals pfx1, ... and their text in
// locals txt1, ...; the number of values in pfxn.
void _s2c_nlevels(string scalar var, string scalar sel, string scalar pfx, string scalar txt)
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
        st_local(txt + strofreal(i), s != "" ? s : _s2c_lab(u[i]))
    }
    st_local(pfx + "n", strofreal(rows(u)))
}
void _s2c_numl(string scalar mac, string scalar var, real scalar i)
{
    st_local(mac, _s2c_num(_st_data(i, st_varindex(var))))
}
// Check the row file of one tab.  Locals of the caller: _ndup, the rows that
// repeat an earlier name() x over() x level() x time(); _lostlev, the levels
// in the data that levelorder() does not list; _badcenter, 1 if centerlevel()
// matches no level.
void _s2c_rowcheck(string scalar path, string scalar order, string scalar center)
{
    string colvector r, k, v
    string rowvector o
    real rowvector   c
    real scalar      i, p
    r = cat(path)
    r = select(r, strpos(r, char(34) + "x" + char(34) + ":") :> 0)
    k = v = J(rows(r), 1, "")
    for (i = 1; i <= rows(r); i++) {
        k[i] = substr(r[i], strpos(r[i], `","name":""'), .)
        p = strpos(k[i], `","t__"')
        if (p) k[i] = substr(k[i], 1, p - 1)
        p = strpos(k[i], `","lev":""')
        if (p) {
            v[i] = substr(k[i], p + 8, .)
            p = strpos(v[i], char(34))
            v[i] = substr(v[i], 1, p - 1)
        }
    }
    st_local("_ndup", strofreal(rows(k) - rows(uniqrows(k)), "%12.0f"))
    st_local("_lostlev", "")
    st_local("_badcenter", "0")
    v = uniqrows(v)
    o = v'
    if (order != "") {
        // tokens() drops blanks after a pipe, which the page does not
        o = tokens(subinstr(order, " ", char(1)), "|")
        o = subinstr(select(o, o :!= "|"), char(1), " ")
        for (i = 1; i <= cols(o); i++) o[i] = _s2c_js(o[i])
        k = J(0, 1, "")
        for (i = 1; i <= rows(v); i++) {
            if (v[i] != "" & !anyof(o, v[i])) k = k \ (char(34) + v[i] + char(34))
        }
        if (rows(k)) {
            path = invtokens(k', ", ")
            c = (60, 62, 38, 39, 96, 36)
            for (i = 1; i <= 6; i++) path = subinstr(path, _s2c_u(c[i]), char(c[i]))
            st_local("_lostlev", path)
        }
    }
    if (center != "") {
        o = strlower(strtrim(o))
        if (!anyof(o, strlower(strtrim(_s2c_js(center))))) st_local("_badcenter", "1")
    }
}
// Distinct non-empty values of a string variable over the rows where
// sel is nonzero, sorted, into caller locals pfx1, pfx2, ... and pfxn.
// Used instead of -levelsof-, which drops dollar-sign text from values.
void _s2c_slevels(string scalar var, string scalar sel, string scalar pfx)
{
    string colvector u
    real scalar      i
    u = uniqrows(st_sdata(., var, sel))
    if (rows(u)) u = select(u, u :!= "")
    for (i = 1; i <= rows(u); i++) st_local(pfx + strofreal(i), u[i])
    st_local(pfx + "n", strofreal(rows(u)))
}
end
