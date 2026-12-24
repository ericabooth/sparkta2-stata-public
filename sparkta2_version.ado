*! sparkta2_version v1.0.0  2026-09-21
*! sparkta2_version: the one place the sparkta2 version number is written
*
* WHY THIS FILE EXISTS
*     The dispatcher's banner, the map writer, the chart writer, and the
*     dashboard's HTML footer all state the version.  They read it from
*     here, so they always state the same one.
*
*     It is an rclass program for two reasons.  A local macro set in
*     sparkta2.ado is not visible inside sparkta2_chart.  A global macro is,
*     but it would keep the old number for the rest of a session in which the
*     package is updated.  A returned value is rebuilt on every call.
*
* USAGE
*     sparkta2_version
*     display "running `r(version)'"
*
* RELEASING
*     Change the string below, and change the same number in the first
*     line of sparkta2_engine.js and sparkta2_chart_engine.js.
*     sparkta2_findfile compares those two lines with this string and
*     downloads an engine file again when it does not match, so the three
*     numbers must agree.  test_sparkta2_enginecheck.do checks them.
program define sparkta2_version, rclass
    version 17.0
    return local version "0.8.15"
end
