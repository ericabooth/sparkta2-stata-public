*! sparkta2_checkexport v1.0.0  2026-12-27
*! sparkta2_checkexport: stops when export() names a file that the call reads
*
* USAGE
*     sparkta2_checkexport, export(path) [reads("path1" "path2" ...)]
*
* An existing page at export() is replaced without a question.  This program
* exits with r(602) if the path is the dataset in memory or one of the files
* in reads(), and with r(198) if it ends in .dta, .do or .ado.  Two spellings
* of one path (relative, with .. or ~, through a link, in another letter case) count as the
* same file.
program define sparkta2_checkexport
    version 17.0
    syntax , EXPort(string) [READs(string asis)]
    if "`c(os)'" == "Windows" local home : environment USERPROFILE
    else                      local home : environment HOME
    mata: _s2x_check()
    if "`bad'" == "ext" {
        display as error `"sparkta2: export() names a web page; `macval(export)' ends in `ext'"'
        exit 198
    }
    if "`bad'" == "data" {
        display as error `"sparkta2: export(`macval(export)') is the dataset in memory; give the page another name"'
        exit 602
    }
    if "`bad'" == "read" {
        display as error `"sparkta2: export(`macval(export)') is a file that this command reads; give the page another name"'
        exit 602
    }
end

version 17.0
mata:
// A path in one spelling, lowercase: the folder is the one the system opens,
// so a link to a folder and the folder give one name.
string scalar _s2x_norm(string scalar p0, string scalar home)
{
    string scalar s, dir, base, here

    s = p0
    if (s == "~" | substr(s, 1, 2) == "~/" | substr(s, 1, 2) == "~" + char(92)) s = home + substr(s, 2, .)
    s = pathisabs(s) ? s : pathjoin(pwd(), s)
    dir = base = ""
    pathsplit(s, dir, base)
    here = pwd()
    if (_chdir(dir + "/") == 0) {
        s = pathjoin(pwd(), base)
        (void) _chdir(here)
    }
    else s = pathresolve(pwd(), s)
    return(ustrlower(ustrnormalize(subinstr(s, char(92), "/"), "nfc")))
}
// Do two names point to one file?  On Mac and Linux the system is asked too,
// because one name can be a link to the file.
real scalar _s2x_same(string scalar a, string scalar b, string scalar home)
{
    string scalar t, q, e
    if (_s2x_norm(a, home) == _s2x_norm(b, home)) return(1)
    if (st_global("c(os)") == "Windows" | !fileexists(_s2x_home(a, home)) | !fileexists(_s2x_home(b, home))) return(0)
    t = st_tempfilename()
    q = char(39)
    e = q + char(92) + q + q
    st_local("_s2x_cmd", "[ " + q + subinstr(_s2x_home(a, home), q, e) + q + " -ef " + q + subinstr(_s2x_home(b, home), q, e) + q + " ] && echo 1 > " + q + t + q)
    stata("quietly shell " + char(96) + "macval(_s2x_cmd)" + char(39), 1)
    return(fileexists(t))
}
string scalar _s2x_home(string scalar p, string scalar home)
{
    return(substr(p, 1, 2) == "~/" ? home + substr(p, 2, .) : p)
}
void _s2x_check()
{
    string scalar    e, h, x
    string rowvector r
    real scalar      i
    h = st_local("home")
    e = _s2x_norm(st_local("export"), h)
    x = pathsuffix(e)
    st_local("bad", "")
    st_local("ext", x)
    if (st_global("c(filename)") != "") {
        if (_s2x_same(st_local("export"), st_global("c(filename)"), h)) {
            st_local("bad", "data")
            return
        }
    }
    r = tokens(st_local("reads"))
    for (i = 1; i <= cols(r); i++) {
        if (r[i] == "") continue
        if (_s2x_same(st_local("export"), r[i], h)) {
            st_local("bad", "read")
            return
        }
    }
    if (x == ".dta" | x == ".do" | x == ".ado") st_local("bad", "ext")
}
end
