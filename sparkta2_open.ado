*! sparkta2_open v0.3.2  2026-12-27
*! sparkta2_open: opens a file in the default application on each system
*
* A leading ~ is expanded to the home folder first, because the shell does
* not expand ~ inside quotes.  The macOS and Linux calls quote the path with
* plain double quotes.  Console Stata on a Mac reports c(os) "Unix", so the
* Mac is recognised from c(machine_type) as well.  On Windows, forward
* slashes become backslashes before the path goes to cmd (`start` treats /x
* as a switch in some configurations).  Folder names with spaces work on
* every system.
program define sparkta2_open
    version 17.0
    syntax , FILE(string)
    local os = lower("`c(os)'")
    local _tl = substr(`"`macval(file)'"', 1, 1) == "~" & inlist(substr(`"`macval(file)'"', 2, 1), "", "/", char(92))
    if `_tl' {
        if strpos("`os'", "win") local _home : environment USERPROFILE
        else                     local _home : environment HOME
        local file = `"`_home'"' + substr(`"`macval(file)'"', 2, .)
    }
    * the Mac and Linux shells read a dollar sign and a backtick in quotes
    if !strpos("`os'", "win") {
        local file = subinstr(`"`macval(file)'"', char(36), char(92) + char(36), .)
        local file = subinstr(`"`macval(file)'"', char(96), char(92) + char(96), .)
    }
    if strpos("`os'", "win") {
        local _wf : subinstr local file "/" "\", all
        shell start "" "`macval(_wf)'"
    }
    else if strpos("`os'", "mac") | strpos(lower(c(machine_type)), "mac") {
        shell open "`macval(file)'"
    }
    else {
        shell xdg-open "`macval(file)'" &
    }
end
