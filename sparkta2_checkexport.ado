*! sparkta2_checkexport v1.0.0  2026-12-27
*! sparkta2_checkexport: stops when export() names a file that the call reads
*
* USAGE
*     sparkta2_checkexport, export(path) [reads("path1" "path2" ...)]
*
* An existing page at export() is replaced without a question.  This program
* exits with r(602) if the path is the dataset in memory or one of the files
* in reads(), and with r(198) if it ends in .dta, .do or .ado.  Two spellings
* of one path (relative, with .. or ~, in another letter case) count as the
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
// The path in one spelling: absolute, forward slashes, no . or .., lowercase.
string scalar _s2x_norm(string scalar p0, string scalar home)
{
    string scalar    p, root
    string rowvector t, s
    real scalar      i
    p = subinstr(p0, char(92), "/")
    if (p == "~" | substr(p, 1, 2) == "~/") p = subinstr(home, char(92), "/") + substr(p, 2, .)
    if (substr(p, 1, 1) != "/" & substr(p, 2, 1) != ":") {
        p = subinstr(st_global("c(pwd)"), char(92), "/") + "/" + p
    }
    root = substr(p, 1, 2) == "//" ? "//" : "/"
    t = tokens(p, "/")
    s = J(1, 0, "")
    for (i = 1; i <= cols(t); i++) {
        if (t[i] == "/" | t[i] == ".") continue
        if (t[i] == "..") {
            if (cols(s)) s = cols(s) > 1 ? s[1..cols(s) - 1] : J(1, 0, "")
            continue
        }
        s = s, t[i]
    }
    return(ustrlower(ustrnormalize(root + invtokens(s, "/"), "nfc")))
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
        if (e == _s2x_norm(st_global("c(filename)"), h)) {
            st_local("bad", "data")
            return
        }
    }
    r = tokens(st_local("reads"))
    for (i = 1; i <= cols(r); i++) {
        if (r[i] == "") continue
        if (e == _s2x_norm(r[i], h)) {
            st_local("bad", "read")
            return
        }
    }
    if (x == ".dta" | x == ".do" | x == ".ado") st_local("bad", "ext")
}
end
