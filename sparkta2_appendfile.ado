*! sparkta2_appendfile v0.3.1  2026-12-27
*! sparkta2_appendfile: copies a file byte for byte into an open output file
*
* Close an open file handle, append another file's contents byte-for-byte,
* then reopen the same handle in append mode.  Bypasses Stata's file write
* parser so arbitrary content (minified JS with `"' sequences, lines past
* the macro length limit, base64 blobs) can be embedded safely.
*
* The copy is done in Mata (fopen/fread/fwrite), without the operating
* system's shell, so the direction of slashes, spaces in folder names, and
* quoting do not matter, and Windows opens no console window.  A missing
* source file stops with an error.
program define sparkta2_appendfile
    version 17.0
    syntax , FH(name) PATH(string) OUTPATH(string)

    file close `fh'
    mata: _sparkta2_fappend(st_local("path"), st_local("outpath"))
    file open `fh' using `"`macval(outpath)'"', write text append
end

version 17.0
mata:
void _sparkta2_fappend(string scalar src, string scalar dst)
{
    real scalar   fin, fout
    string scalar chunk

    fin = fopen(src, "r")
    fout = fopen(dst, "rw")
    fseek(fout, 0, 1)
    while ((chunk = fread(fin, 1048576)) != J(0, 0, "")) {
        fwrite(fout, chunk)
    }
    fclose(fin)
    fclose(fout)
}
end
