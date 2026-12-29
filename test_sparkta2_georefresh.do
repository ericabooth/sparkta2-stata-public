*! test_sparkta2_georefresh.do
*! Checks that sparkta2_findfile downloads a cached map file again after an
*! upgrade (sparkta2_findfile v0.7.0, sparkta2 0.8.19).
*! Run from the repository folder:  stata-mp -b do test_sparkta2_georefresh.do
*!
*! A map file that sparkta2 downloaded into PLUS/s/sparkta2/ gets a stamp file
*! next to it (<file>.version) with the release that downloaded it.  When the
*! stamp names another release, the file is downloaded once more.  A file
*! without a stamp is the user's own (case G), except the 1,016-district file
*! of releases before 0.8.19, which findfile knows by its checksum (case H,
*! run only if global sparkta2_oldgeo holds a path to that file).  A map file
*! found anywhere else is never replaced.
*!
*! Everything happens in a scratch folder made under c(tmpdir).  PLUS, SITE,
*! PERSONAL, and OLDPLACE point at empty folders there, the ado files are
*! copied there (so the repository's own map file is not on the adopath), and
*! the "remote" is this repository folder, so no network is needed.  The old
*! cached files are made by the test: a small two-district GeoJSON and engine
*! files whose first line names release 0.8.14.

version 17.0
clear all
set more off

local repo "`c(pwd)'"
capture confirm file "`repo'/sparkta2_findfile.ado"
if _rc {
    display as error "run this file from the sparkta2 repository folder"
    exit 601
}
local nfail 0
local ntest 0

*--- scratch folders ----------------------------------------------------------*
tempfile stub
local S "`stub'_gr"
capture mkdir "`S'"
foreach d in ado work site_empty pers_empty old_empty plus_a plus_b old remote_none badremote pers_t {
    capture mkdir "`S'/`d'"
}
local W "`S'/work"
local NEWREMOTE "`repo'/"

local savedplus "`c(sysdir_plus)'"
local savedsite "`c(sysdir_site)'"
local savedpers "`c(sysdir_personal)'"
local savedold  "`c(sysdir_oldplace)'"
local savedremote "$sparkta2_remote_base"

* the ado files only; the map and engine files must come from the cache
local adofiles : dir "`repo'" files "sparkta2*.ado"
foreach f of local adofiles {
    copy "`repo'/`f'" "`S'/ado/`f'", replace
}
sysdir set SITE "`S'/site_empty/"
sysdir set PERSONAL "`S'/pers_empty/"
sysdir set OLDPLACE "`S'/old_empty/"
adopath ++ "`S'/ado"
cd "`W'"
which sparkta2_findfile
sparkta2_version
local V "`r(version)'"
display "ado version: `V'"

mata:
string scalar _gr_slurp(string scalar f)
{
    real scalar fh
    string scalar s, b
    fh = fopen(f, "r"); s = ""
    while ((b = fread(fh, 1048576)) != J(0, 0, "")) s = s + b
    fclose(fh)
    return(s)
}
real scalar _gr_count(string scalar f, string scalar pat)
{
    string scalar s
    real scalar n, k
    s = _gr_slurp(f); n = 0
    while ((k = strpos(s, pat)) > 0) {
        n++
        s = substr(s, k + strlen(pat), .)
    }
    return(n)
}
string scalar _gr_first(string scalar f)
{
    real scalar fh
    string matrix l
    fh = _fopen(f, "r")
    if (fh < 0) return("")
    l = fget(fh); fclose(fh)
    if (rows(l) == 0) return("")
    return(strtrim(l))
}
// copy an engine file, naming release 0.8.14 on its first line
void _gr_oldengine(string scalar from, string scalar to, string scalar v)
{
    real scalar fh
    string scalar s
    s = _gr_slurp(from)
    s = subinstr(s, "sparkta2-engine " + v + " ", "sparkta2-engine 0.8.14 ", 1)
    if (fileexists(to)) unlink(to)
    fh = fopen(to, "w")
    fwrite(fh, s)
    fclose(fh)
}
end

local FEAT = char(34) + "type" + char(34) + ":" + char(34) + "Feature" + char(34) + ","
mata: st_local("NNEW", strofreal(_gr_count(st_local("repo") + "/texas_districts.geojson", st_local("FEAT"))))
display "features in the repository's texas_districts.geojson: `NNEW'"

* the old cached files
local q = char(34)
local OLDGEO "`S'/old/texas_districts.geojson"
file open fo using "`OLDGEO'", write text replace
file write fo `"{`q'type`q':`q'FeatureCollection`q',`q'features`q':["'
file write fo `"{`q'type`q':`q'Feature`q',`q'id`q':`q'4800001`q',`q'properties`q':{},`q'geometry`q':{`q'type`q':`q'Polygon`q',`q'coordinates`q':[[[-100,30],[-100,31],[-99,31],[-99,30],[-100,30]]]}},"'
file write fo `"{`q'type`q':`q'Feature`q',`q'id`q':`q'4800002`q',`q'properties`q':{},`q'geometry`q':{`q'type`q':`q'Polygon`q',`q'coordinates`q':[[[-99,30],[-99,31],[-98,31],[-98,30],[-99,30]]]}}"'
file write fo "]}" _n
file close fo
mata: st_local("NOLD", strofreal(_gr_count(st_local("OLDGEO"), st_local("FEAT"))))
foreach f in sparkta2_engine.js sparkta2_chart_engine.js {
    mata: _gr_oldengine(st_local("repo") + "/`f'", st_local("S") + "/old/`f'", st_local("V"))
}
local ++ntest
mata: st_local("o1", _gr_first(st_local("S") + "/old/sparkta2_engine.js"))
if `NOLD' != 2 | `NNEW' <= `NOLD' | strpos("`o1'", "sparkta2-engine 0.8.14 ") == 0 {
    display as error "FAIL setup: old file features=`NOLD', new=`NNEW', old engine line: `o1'"
    local ++nfail
}

*=== (a) fresh cache: files fetched, stamp written ===========================*
display _n as result "=== CASE A: fresh cache"
local P "`S'/plus_a/"
local C "`P's/sparkta2/"
sysdir set PLUS "`P'"
global sparkta2_remote_base "`NEWREMOTE'"
sparkta2_findfile, geo(texas_districts)
local tpa "`r(topopath)'"
mata: st_local("st", _gr_first(st_local("C") + "texas_districts.geojson.version"))
mata: st_local("nf", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
local ++ntest
if "`tpa'" != "`C'texas_districts.geojson" {
    display as error "FAIL a: topopath `tpa'"
    local ++nfail
}
local ++ntest
if "`st'" != "`V'" {
    display as error "FAIL a: stamp is '`st''"
    local ++nfail
}
local ++ntest
if `nf' != `NNEW' {
    display as error "FAIL a: cached file has `nf' features, expected `NNEW'"
    local ++nfail
}
display "case a: topopath=`tpa' stamp=`st' features=`nf'"

*=== (b) cache holds an old map file (stamp 0.8.14) + old engines =============*
display _n as result "=== CASE B: old cache, stamp of an earlier release"
local P "`S'/plus_b/"
local C "`P's/sparkta2/"
sysdir set PLUS "`P'"
capture mkdir "`P's"
capture mkdir "`C'"
foreach f in texas_districts.geojson sparkta2_engine.js sparkta2_chart_engine.js {
    copy "`S'/old/`f'" "`C'`f'", replace
}
foreach f in d3.min.js topojson-client.min.js d3-hexbin.min.js {
    copy "`repo'/`f'" "`C'`f'", replace
}
file open fs using "`C'texas_districts.geojson.version", write text replace
file write fs "0.8.14" _n
file close fs
sparkta2_findfile, geo(texas_districts) charts
local tp "`r(topopath)'"
mata: st_local("nf", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
mata: st_local("st", _gr_first(st_local("C") + "texas_districts.geojson.version"))
mata: st_local("e1", _gr_first(st_local("C") + "sparkta2_engine.js"))
mata: st_local("e2", _gr_first(st_local("C") + "sparkta2_chart_engine.js"))
local ++ntest
if `nf' != `NNEW' | "`st'" != "`V'" | "`tp'" != "`C'texas_districts.geojson" {
    display as error "FAIL b: geo features=`nf' stamp=`st' path=`tp'"
    local ++nfail
}
local ++ntest
if strpos("`e1'", "sparkta2-engine `V' ") == 0 | strpos("`e2'", "sparkta2-engine `V' ") == 0 {
    display as error "FAIL b: engines not replaced: `e1' | `e2'"
    local ++nfail
}
display "case b: features=`nf' stamp=`st'"
display "case b: engine line: `e1'"
display "case b: chart engine line: `e2'"
* a district map drawn from the refreshed cache
clear
mata:
s = _gr_slurp(st_local("C") + "texas_districts.geojson")
ids = J(0, 1, "")
tag = char(34) + "type" + char(34) + ":" + char(34) + "Feature" + char(34) + "," + char(34) + "id" + char(34) + ":" + char(34)
p = 1
while ((k = strpos(substr(s, p, .), tag)) > 0) {
    ids = ids \ substr(s, p + k - 1 + strlen(tag), 7)
    p = p + k + strlen(tag) + 6
}
(void) st_addobs(rows(ids))
(void) st_addvar("str7", "leaid")
st_sstore(., "leaid", ids)
end
display "district ids read: " _N
gen value = mod(_n, 17)
gen name = "District " + leaid
sparkta2 value, id(leaid) name(name) geo(texas_districts) idwidth(7) ///
    type(choropleth) offline noopen export("`W'/b_districts.html")
mata: st_local("nh", strofreal(_gr_count(st_local("W") + "/b_districts.html", st_local("FEAT"))))
mata: st_local("hv", strofreal(_gr_count(st_local("W") + "/b_districts.html", "sparkta2-engine " + st_local("V") + " ")))
local ++ntest
if `nh' != `NNEW' | `hv' < 1 {
    display as error "FAIL b map: page features=`nh' engine-`V' marks=`hv'"
    local ++nfail
}
display "case b map: features in page=`nh', page embeds engine `V': " (`hv' >= 1)

*=== (c) second run: no refetch ===============================================*
display _n as result "=== CASE C: second run, no refetch"
* point the remote at an empty folder: a refetch would fail and print the note
global sparkta2_remote_base "`S'/remote_none/"
* mark the cached file so a replacement would show
file open fa using "`C'texas_districts.geojson", write text append
file write fa " "
file close fa
mata: st_local("sz0", strofreal(strlen(_gr_slurp(st_local("C") + "texas_districts.geojson"))))
log using "`W'/c.log", text replace name(cl)
sparkta2_findfile, geo(texas_districts)
log close cl
mata: st_local("sz1", strofreal(strlen(_gr_slurp(st_local("C") + "texas_districts.geojson"))))
mata: st_local("nn", strofreal(_gr_count(st_local("W") + "/c.log", "sparkta2:") + _gr_count(st_local("W") + "/c.log", "sparkta2 note")))
local ++ntest
if "`sz0'" != "`sz1'" | `nn' != 0 {
    display as error "FAIL c: size `sz0' -> `sz1', sparkta2 messages: `nn'"
    local ++nfail
}
display "case c: cached file untouched (size `sz0' -> `sz1'), messages printed: `nn'"
* and with the real remote available: still nothing fetched
global sparkta2_remote_base "`NEWREMOTE'"
sparkta2_findfile, geo(texas_districts)
mata: st_local("sz2", strofreal(strlen(_gr_slurp(st_local("C") + "texas_districts.geojson"))))
local ++ntest
if "`sz2'" != "`sz0'" {
    display as error "FAIL c: refetched although the stamp is current"
    local ++nfail
}

*=== (d) remote unreachable: old file kept, one note, no error ================*
display _n as result "=== CASE D: remote unreachable"
copy "`OLDGEO'" "`C'texas_districts.geojson", replace
file open fs using "`C'texas_districts.geojson.version", write text replace
file write fs "0.8.14" _n
file close fs
global sparkta2_remote_base "`S'/remote_none/"
log using "`W'/d.log", text replace name(dl)
capture noisily sparkta2_findfile, geo(texas_districts)
local rcd = _rc
local tpd "`r(topopath)'"
log close dl
mata: st_local("nf", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
mata: st_local("nn", strofreal(_gr_count(st_local("W") + "/d.log", "sparkta2 note:")))
mata: st_local("std", _gr_first(st_local("C") + "texas_districts.geojson.version"))
local stampd = ("`std'" != "0.8.14")
local ++ntest
if `rcd' | `nf' != `NOLD' | `nn' != 1 | `stampd' | "`tpd'" != "`C'texas_districts.geojson" {
    display as error "FAIL d: rc=`rcd' features=`nf' notes=`nn' stamp=`stampd' path=`tpd'"
    local ++nfail
}
display "case d: rc=`rcd', features kept=`nf', notes=`nn', stamp changed=`stampd'"
* an error page (not JSON) from the remote must not replace the cache either
file open fb using "`S'/badremote/texas_districts.geojson", write text replace
file write fb "404: Not Found" _n
file close fb
global sparkta2_remote_base "`S'/badremote/"
capture noisily sparkta2_findfile, geo(texas_districts)
local rcd2 = _rc
mata: st_local("nf", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
local ++ntest
if `rcd2' | `nf' != `NOLD' {
    display as error "FAIL d2: rc=`rcd2' features=`nf'"
    local ++nfail
}
display "case d2 (non-JSON download): rc=`rcd2', features kept=`nf'"

*=== (e) a user map file in the working folder is never replaced =============*
display _n as result "=== CASE E: user file in working folder"
copy "`OLDGEO'" "`W'/texas_districts.geojson", replace
global sparkta2_remote_base "`NEWREMOTE'"
sparkta2_findfile, geo(texas_districts)
local tpe "`r(topopath)'"
mata: st_local("nf", strofreal(_gr_count(st_local("W") + "/texas_districts.geojson", st_local("FEAT"))))
capture confirm file "`W'/texas_districts.geojson.version"
local stw = (_rc == 0)
local ++ntest
if `nf' != `NOLD' | `stw' | strpos("`tpe'", "`C'") == 1 {
    display as error "FAIL e: features=`nf' stampInWork=`stw' path=`tpe'"
    local ++nfail
}
display "case e: path used=`tpe', user file features=`nf', stamp beside it=`stw'"
* the cache copy (old, no stamp) is not refreshed either while the user file wins
mata: st_local("nfc", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
display "case e: cache copy features=`nfc' (left alone because it is not in use)"
erase "`W'/texas_districts.geojson"

*=== (f) a PERSONAL/sparkta2 copy is never replaced ==========================*
display _n as result "=== CASE F: PERSONAL/sparkta2 copy"
local PE "`S'/pers_t/"
capture mkdir "`PE'sparkta2"
copy "`OLDGEO'" "`PE'sparkta2/texas_districts.geojson", replace
erase "`C'texas_districts.geojson"
sysdir set PERSONAL "`PE'"
sparkta2_findfile, geo(texas_districts)
local tpf "`r(topopath)'"
sysdir set PERSONAL "`S'/pers_empty/"
mata: st_local("nf", strofreal(_gr_count(st_local("PE") + "sparkta2/texas_districts.geojson", st_local("FEAT"))))
local ++ntest
if `nf' != `NOLD' | "`tpf'" != "`PE'sparkta2/texas_districts.geojson" {
    display as error "FAIL f: features=`nf' path=`tpf'"
    local ++nfail
}
display "case f: path=`tpf', features=`nf'"

*=== (g) the user's own files in PLUS/s/sparkta2/ are never replaced ==========*
display _n as result "=== CASE G: user files in PLUS/s/sparkta2"
capture erase "`C'texas_districts.geojson.version"
copy "`OLDGEO'" "`C'texas_districts.geojson", replace
copy "`OLDGEO'" "`C'mycity.geojson", replace
log using "`W'/g.log", text replace name(gl)
sparkta2_findfile, geo(texas_districts)
sparkta2_findfile, geo(mycity)
local tpg "`r(topopath)'"
log close gl
mata: st_local("nf", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
mata: st_local("nn", strofreal(_gr_count(st_local("W") + "/g.log", "sparkta2:") + _gr_count(st_local("W") + "/g.log", "sparkta2 note")))
local ++ntest
if `nf' != `NOLD' | `nn' != 0 | "`tpg'" != "`C'mycity.geojson" {
    display as error "FAIL g: features=`nf' messages=`nn' path=`tpg'"
    local ++nfail
}
* a stamped file that the user has replaced since (another checksum)
file open fs using "`C'texas_districts.geojson.version", write text replace
file write fs "0.8.14" _n "1 1" _n
file close fs
sparkta2_findfile, geo(texas_districts)
mata: st_local("nf2", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
local ++ntest
if `nf2' != `NOLD' {
    display as error "FAIL g2: a file with another checksum than its stamp was replaced"
    local ++nfail
}
display "case g: features=`nf' and `nf2', messages=`nn'"

*=== (h) the real old district file without a stamp is replaced ===============*
if `"$sparkta2_oldgeo"' != "" {
    erase "`C'texas_districts.geojson.version"
    copy `"$sparkta2_oldgeo"' "`C'texas_districts.geojson", replace
    sparkta2_findfile, geo(texas_districts)
    mata: st_local("nf", strofreal(_gr_count(st_local("C") + "texas_districts.geojson", st_local("FEAT"))))
    mata: st_local("st", _gr_first(st_local("C") + "texas_districts.geojson.version"))
    local ++ntest
    if `nf' != `NNEW' | "`st'" != "`V'" {
        display as error "FAIL h: features=`nf' stamp=`st'"
        local ++nfail
    }
    display "case h: features=`nf' stamp=`st'"
}

*--- restore ------------------------------------------------------------------*
cd "`repo'"
adopath - "`S'/ado"
sysdir set PLUS "`savedplus'"
sysdir set SITE "`savedsite'"
sysdir set PERSONAL "`savedpers'"
sysdir set OLDPLACE "`savedold'"
global sparkta2_remote_base "`savedremote'"
display as text "scratch files left in `S'"
display as text _n "georefresh: `ntest' checks, `nfail' failed"
if `nfail' exit 9
display as result "GEOREFRESH_OK"
