# Security

If you find a way for a recursive delete of a protected path to get past the guard through one of the wrapped calls (`shutil.rmtree`, `os.removedirs`, `fs.rm*`, `fs.rmdir*`, `rm -r`, `chmod`, `chown`), please report it privately through GitHub's "Report a vulnerability" on this repository rather than in a public issue.

Known limits that are not vulnerabilities are listed in the README under "Limits".
