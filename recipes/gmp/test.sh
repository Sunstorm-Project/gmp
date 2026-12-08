#!/bin/sh
# gmp/test.sh — runs on the Solaris 7 VM after pkgadd of SSTgmp.
# Exit 0 = pass; non-zero = fail.

set -e
SST_PREFIX="${SST_PREFIX:-/opt/sst}"

LIB=${SST_PREFIX}/lib/libgmp.so
HEADER=${SST_PREFIX}/include/gmp.h

[ -f "$LIB"    ] || { echo "FAIL: $LIB not found"; exit 1; }
[ -f "$HEADER" ] || { echo "FAIL: $HEADER not found"; exit 1; }
file "$LIB" | grep -i sparc \
    || { echo "FAIL: $LIB is not SPARC ELF"; exit 1; }

# gmp exports mpz_*, mpq_*, mpf_* families.  Verify a handful of core
# symbols via nm so downstream link failures ("undefined reference to
# __gmpz_init") don't wait until mpfr/gcc tries to build.
inspect() {
    if command -v nm >/dev/null 2>&1; then
        nm -D "$1" 2>/dev/null || nm "$1" 2>/dev/null
    elif [ -x ${SST_PREFIX}/bin/nm ]; then
        ${SST_PREFIX}/bin/nm "$1" 2>/dev/null
    else
        strings "$1"
    fi
}

for sym in __gmpz_init __gmpz_set_ui __gmpz_add __gmpz_mul __gmpz_clear; do
    if ! inspect "$LIB" | grep "$sym"; then
        echo "FAIL: libgmp.so missing symbol $sym"
        exit 1
    fi
done

# Header sanity — gmp.h must declare the mpz_ptr typedef.
grep "mpz_ptr" "$HEADER" \
    || { echo "FAIL: gmp.h does not define mpz_ptr"; exit 1; }

echo "PASS: libgmp library + header smoke test"
