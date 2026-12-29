*! sparkta2_findfile v0.7.0  2026-12-27
*! sparkta2_findfile: finds the engine and map files, and downloads missing ones
*
* Stata's `net install' copies only recognised extensions, so the .js,
* .topojson, and .geojson files are not installed with the ado files.  This
* program looks for each file in three places: the adopath (which includes the
* current folder), the PLUS/s/sparkta2/ cache, and then the GitHub
* repository, from which it downloads the file into the cache.
*
* charts resolves sparkta2_chart_engine.js and d3.min.js; geo() resolves the
* files a map needs.  Give geo() and/or charts.
*
* The first line of the two engine files states a version, and it must equal
* the ado version, because -net install, replace- updates the ado files but
* not the .js files.  An engine that does not match is replaced by a current
* copy in PLUS/s/sparkta2/ (downloaded if needed).  If no current copy can be
* had, the one found is used and a note says so.
*
* A map file (such as texas_districts.geojson) that this program downloaded
* into PLUS/s/sparkta2/ gets a stamp file next to it, named after it with
* .version added, that holds the release that downloaded it and the file's
* checksum.  When the map file in use is that cached copy and its stamp names
* another release, the file is downloaded once more and the cached copy
* replaced, so
* a new map file reaches users after an upgrade (v0.7.0, sparkta2 0.8.19).
* A file without a stamp is replaced only if it is the 1,016-district file
* that earlier releases downloaded.  Any other file in that folder is the
* user's own and stays as it is, as does a stamped file whose checksum has
* changed.  If the download fails or does not look like JSON, the cached copy is used,
* a note says so, and the next map tries again.  A map file found anywhere
* else (the current folder, the adopath, PERSONAL/sparkta2/) is never
* replaced.
*
* The global sparkta2_remote_base sets another download source (a URL or a
* folder, with a slash at the end).
program define sparkta2_findfile, rclass
    version 17.0
    syntax , [GEO(string) CHARTs]

    local wantmap   = "`geo'" != ""
    local wantchart = "`charts'" != ""
    if !`wantmap' & !`wantchart' {
        display as error "sparkta2_findfile: specify geo() and/or charts"
        exit 198
    }

    * Files we need.  The geo file is tried as <geo>_counties.topojson first
    * (the default Texas layout); if that fails, fall back to <geo>.geojson
    * (the layout used by texas_districts.geojson and other GeoJSON drop-ins).
    * Charts need only the chart engine and d3 itself.
    local topofile_a "`geo'_counties.topojson"
    local topofile_b "`geo'.geojson"
    local engfile   "sparkta2_engine.js"
    local chartfile "sparkta2_chart_engine.js"
    local d3file    "d3.min.js"
    local tcfile    "topojson-client.min.js"
    local hxfile    "d3-hexbin.min.js"

    local pairs "d3:`d3file'"
    if `wantmap'   local pairs "`pairs' eng:`engfile' tc:`tcfile' hx:`hxfile'"
    if `wantchart' local pairs "`pairs' chart:`chartfile'"

    foreach f in topo eng chart d3 tc hx {
        local `f'path ""
    }

    * Pass 1: findfile on adopath (which includes the current directory, so
    * assets fetched by -net get- into the working folder are found here)
    if `wantmap' {
        foreach cand in "`topofile_a'" "`topofile_b'" {
            if "`topopath'" == "" {
                capture findfile "`cand'"
                if !_rc local topopath "`r(fn)'"
            }
        }
    }
    foreach pair of local pairs {
        local key  = substr("`pair'", 1, strpos("`pair'", ":") - 1)
        local file = substr("`pair'", strpos("`pair'", ":") + 1, .)
        capture findfile "`file'"
        if !_rc local `key'path "`r(fn)'"
    }

    * Pass 2: walk sysdir cache subfolders for any still-missing assets
    local plus     : sysdir PLUS
    local personal : sysdir PERSONAL
    foreach base in "`plus's/sparkta2/" "`personal'sparkta2/" {
        if `wantmap' {
            foreach cand in "`topofile_a'" "`topofile_b'" {
                if "`topopath'" == "" {
                    capture confirm file "`base'`cand'"
                    if !_rc local topopath "`base'`cand'"
                }
            }
        }
        foreach pair of local pairs {
            local key  = substr("`pair'", 1, strpos("`pair'", ":") - 1)
            local file = substr("`pair'", strpos("`pair'", ":") + 1, .)
            if "``key'path'" == "" {
                capture confirm file "`base'`file'"
                if !_rc local `key'path "`base'`file'"
            }
        }
    }

    * Pass 3: auto-bootstrap from the configured remote.
    * Set global sparkta2_remote_base (URL or local path, trailing slash) to
    * override the default GitHub mirror; only files that both local passes
    * missed are fetched, into sysdir PLUS/s/sparkta2/ for reuse.
    local remote_base "$sparkta2_remote_base"
    if "`remote_base'" == "" {
        local remote_base "https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/"
    }
    local anymiss = (`wantmap' & "`topopath'" == "")
    foreach pair of local pairs {
        local key = substr("`pair'", 1, strpos("`pair'", ":") - 1)
        if "``key'path'" == "" local anymiss 1
    }
    sparkta2_version
    local adover "`r(version)'"
    local cache "`plus's/sparkta2/"
    local geofetched 0
    if `anymiss' {
        local dest "`plus's/sparkta2/"
        capture mkdir "`plus's"
        capture mkdir "`dest'"
        if `wantmap' & "`topopath'" == "" {
            foreach cand in "`topofile_a'" "`topofile_b'" {
                display as text "  sparkta2: fetching `cand' from `remote_base'…"
                capture copy "`remote_base'`cand'" "`dest'`cand'", replace
                if !_rc {
                    local topopath "`dest'`cand'"
                    local geofetched 1
                    sparkta2_ff_stamp "`dest'`cand'.version" "`adover'"
                    continue, break
                }
            }
        }
        foreach pair of local pairs {
            local key  = substr("`pair'", 1, strpos("`pair'", ":") - 1)
            local file = substr("`pair'", strpos("`pair'", ":") + 1, .)
            if "``key'path'" == "" {
                display as text "  sparkta2: fetching `file' from `remote_base'…"
                capture copy "`remote_base'`file'" "`dest'`file'", replace
                if !_rc {
                    local `key'path "`dest'`file'"
                }
                else {
                    display as text "    (failed to fetch `file'; rc=" _rc ")"
                }
            }
        }
    }

    * Geo refresh.  A geo file that sparkta2 fetched into its own cache under
    * an earlier release is fetched again once after the version changes.
    * The stamp <file>.version next to the cache copy names the release that
    * fetched it and the file's checksum.  Releases before 0.8.19 wrote no
    * stamp; their district file is known by its checksum.  Users may keep
    * their own map files in the cache folder, so any other file there is left
    * alone.  Only the cache copy is ever replaced: a geo file found on the adopath (the working
    * folder included) or in PERSONAL/sparkta2/ is left alone.
    if `wantmap' & "`topopath'" != "" & !`geofetched' {
        local geoname ""
        foreach cand in "`topofile_a'" "`topofile_b'" {
            if `"`topopath'"' == `"`cache'`cand'"' local geoname "`cand'"
        }
        if "`geoname'" != "" {
            mata: sparkta2_ff_readstamp(st_local("cache") + st_local("geoname") + ".version", "gstamp")
            local ours 0
            if "`gstamp'" != "`adover'" {
                quietly checksum "`cache'`geoname'"
                local gsum "`r(checksum)' `r(filelen)'"
                mata: sparkta2_ff_readstamp(st_local("cache") + st_local("geoname") + ".version", "gwas", 2)
                if "`gstamp'" != "" local ours = ("`gwas'" == "" | "`gwas'" == "`gsum'")
                else local ours = ("`geoname'" == "texas_districts.geojson" & "`gsum'" == "1783184566 1404272")
            }
            if `ours' {
                local was = cond("`gstamp'" == "", "an earlier release", "v`gstamp'")
                tempfile freshgeo
                local gok 0
                capture copy "`remote_base'`geoname'" "`freshgeo'", replace
                if !_rc {
                    mata: sparkta2_ff_isjson(st_local("freshgeo"), "isjson")
                    if "`isjson'" == "1" {
                        capture copy "`freshgeo'" "`cache'`geoname'", replace
                        if !_rc local gok 1
                    }
                }
                if `gok' {
                    sparkta2_ff_stamp "`cache'`geoname'.version" "`adover'"
                    display as text "  sparkta2: fetched a fresh `geoname' for v`adover' (the cached copy was"
                    display as text "            from `was') into `cache'"
                }
                else {
                    display as text "  sparkta2 note: `geoname' in `cache' was fetched by `was' and a"
                    display as text "    fresh copy could not be downloaded from `remote_base'; using the cached copy."
                    display as text "    sparkta2 tries again on the next map."
                }
            }
        }
    }

    * Version check on the two engine files.  Each carries the release it
    * belongs to on its first line.  A copy from another release (left by an
    * upgrade, or by an old -net get- into the working folder) is replaced by
    * the cached copy if that one is current, or by a fresh download.
    local checks ""
    if `wantmap'   local checks "`checks' eng:`engfile'"
    if `wantchart' local checks "`checks' chart:`chartfile'"
    foreach pair of local checks {
        local key  = substr("`pair'", 1, strpos("`pair'", ":") - 1)
        local file = substr("`pair'", strpos("`pair'", ":") + 1, .)
        if "``key'path'" == "" continue
        mata: sparkta2_ff_marker(st_local("`key'path"), "have")
        if "`have'" == "`adover'" continue
        local found "``key'path'"
        * a current copy already in the cache?
        local fixed 0
        capture confirm file "`cache'`file'"
        if !_rc & "`found'" != "`cache'`file'" {
            mata: sparkta2_ff_marker(st_local("cache") + st_local("file"), "cv")
            if "`cv'" == "`adover'" {
                local `key'path "`cache'`file'"
                local fixed 1
            }
        }
        * otherwise download one, check it, and only then put it in the cache
        if !`fixed' {
            tempfile fresh
            capture copy "`remote_base'`file'" "`fresh'", replace
            if !_rc {
                mata: sparkta2_ff_marker(st_local("fresh"), "nv")
                if "`nv'" == "`adover'" {
                    capture mkdir "`plus's"
                    capture mkdir "`cache'"
                    capture copy "`fresh'" "`cache'`file'", replace
                    if !_rc {
                        local `key'path "`cache'`file'"
                        local fixed 1
                    }
                }
            }
        }
        local was = cond("`have'" == "", "an earlier release", "v`have'")
        if `fixed' {
            if "`found'" == "`cache'`file'" {
                display as text "  sparkta2: replaced `file' from `was' with the v`adover' file"
                display as text "            in `cache'"
            }
            else {
                display as text "  sparkta2: `file' at `found' is from `was';"
                display as text "            using the v`adover' copy in `cache'"
            }
        }
        else {
            display as text "  sparkta2 note: `file' is from `was', but sparkta2 is v`adover',"
            display as text "    and a matching copy could not be downloaded.  Some options may"
            display as text "    not draw as documented.  File in use: `found'"
            display as text `"    To fix, connect once and rerun, or: net get sparkta2, from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/") replace"'
        }
    }

    * Requirements depend on what was asked for: maps need the topo layer,
    * map engine, d3, and topojson-client; charts need the chart engine and d3.
    local short 0
    if `wantmap'   & ("`topopath'" == "" | "`engpath'" == "" | "`d3path'" == "" | "`tcpath'" == "") local short 1
    if `wantchart' & ("`chartpath'" == "" | "`d3path'" == "") local short 1
    if `short' {
        display as error "sparkta2: required support files not found locally and could not be downloaded."
        display as error "  Either:"
        display as error `"    (a) net install sparkta2, from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/") replace"'
        display as error `"        (sparkta2_findfile will auto-download the JS / TopoJSON on first use)"'
        display as error `"    (b) net get sparkta2, from("https://raw.githubusercontent.com/ericabooth/sparkta2-stata-public/main/")"'
        display as error `"    (c) clone https://github.com/ericabooth/sparkta2-stata-public locally and adopath ++ "<clone dir>""'
        if `wantmap' & "`topopath'" == "" display as error "    - missing: `topofile_a' (or `topofile_b')"
        if `wantmap' & "`engpath'"  == "" display as error "    - missing: `engfile'"
        if "`d3path'" == ""               display as error "    - missing: `d3file'"
        if `wantmap' & "`tcpath'"   == "" display as error "    - missing: `tcfile'"
        if `wantchart' & "`chartpath'" == "" display as error "    - missing: `chartfile'"
        exit 601
    }
    if `wantmap' & "`hxpath'" == "" {
        display as text "  (note: d3-hexbin.min.js not found; type(hexbin) will not work offline)"
    }

    return local topopath  "`topopath'"
    return local engpath   "`engpath'"
    return local chartpath "`chartpath'"
    return local d3path    "`d3path'"
    return local tcpath    "`tcpath'"
    return local hxpath    "`hxpath'"
end

* Write the release that fetched a cached geo file, and the file's checksum
* and size, into its stamp file (<file>.version).  Without a stamp the file
* counts as the user's own and is not refreshed later.
program define sparkta2_ff_stamp
    args path ver
    local sum ""
    capture quietly checksum "`=substr("`path'", 1, strlen("`path'") - 8)'"
    if !_rc local sum "`r(checksum)' `r(filelen)'"
    tempname fh
    capture file open `fh' using `"`path'"', write text replace
    if _rc exit
    file write `fh' "`ver'" _n
    if "`sum'" != "" file write `fh' "`sum'" _n
    file close `fh'
end

version 17.0
mata:
// Read the release number from the first line of an engine file into the
// caller's local macro.  Empty when the file has no such line (engines
// shipped before v0.8.12) or cannot be opened.
void sparkta2_ff_marker(string scalar path, string scalar lname)
{
    real scalar fh
    string matrix line

    st_local(lname, "")
    fh = _fopen(path, "r")
    if (fh < 0) return
    line = fget(fh)
    fclose(fh)
    if (rows(line) == 0) return
    if (regexm(line, "sparkta2-engine ([0-9]+\.[0-9]+\.[0-9]+)")) {
        st_local(lname, regexs(1))
    }
}

// Read a line of a geo stamp file (see sparkta2_ff_stamp) into the caller's
// local macro: line 1, the release, or line 2, the checksum and size of the
// file.  Empty when there is no stamp or no such line.
void sparkta2_ff_readstamp(string scalar path, string scalar lname, | real scalar nline)
{
    real scalar fh, i
    string matrix line

    st_local(lname, "")
    fh = _fopen(path, "r")
    if (fh < 0) return
    line = fget(fh)
    for (i = 2; i <= (args() < 3 ? 1 : nline) & rows(line) > 0; i++) line = fget(fh)
    fclose(fh)
    if (rows(line) == 0) return
    st_local(lname, strtrim(line))
}

// Set the caller's local macro to "1" when the file starts like a JSON
// document (first character after any byte-order mark and white space is
// "{"), else "0".  Guards the geo refresh against an error page or an empty
// download replacing a good cached file.
void sparkta2_ff_isjson(string scalar path, string scalar lname)
{
    real scalar fh
    string matrix head

    st_local(lname, "0")
    fh = _fopen(path, "r")
    if (fh < 0) return
    head = fread(fh, 4096)
    fclose(fh)
    if (rows(head) == 0) return
    if (substr(head, 1, 3) == char((239, 187, 191))) head = substr(head, 4, .)
    head = strtrim(subinstr(subinstr(subinstr(head, char(10), " "), char(13), " "), char(9), " "))
    if (substr(head, 1, 1) == "{") st_local(lname, "1")
}
end
