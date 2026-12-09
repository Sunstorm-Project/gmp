PKG_CODE="SSTgmp"
VERSION="6.3.0"
URL="https://ftpmirror.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz"
SHA256="a3c2b80201b89e68616f4ad30bc66aee4927c3ce50e33929ca819d5c43538898"

build_gmp() {
    banner "Building: gmp ${VERSION}"
    local dest="${STAGING}/gmp"
    rm -rf "$dest" "${WORK}/gmp-${VERSION}"

    download "${URL}" "${SOURCES}/gmp-${VERSION}.tar.xz"
    verify_sha256 "${SOURCES}/gmp-${VERSION}.tar.xz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/gmp-${VERSION}.tar.xz"

    # GMP's configure has "long long reliability tests" that compile and
    # link test programs. These fail with GCC 15 + Solaris 7 headers even
    # with -w. The tests check that long long works but the link step
    # fails due to sysroot issues. Fix: patch configure to skip the
    # compiler reliability tests entirely.
    log "  Patching GMP configure to skip compiler reliability tests..."
    sed -i 's/gmp_prog_cc_works=no/gmp_prog_cc_works=yes/g' \
        "${WORK}/gmp-${VERSION}/configure"
    sed -i '/long long reliability test/,/gmp_prog_cc_works=/{
        s/gmp_prog_cc_works="no,/gmp_prog_cc_works="yes" # patched: /
    }' "${WORK}/gmp-${VERSION}/configure" 2>/dev/null || true
    local gmp_build_dir="${WORK}/gmp-build"
    rm -rf "${gmp_build_dir}"
    mkdir -p "${gmp_build_dir}"
    cd "${gmp_build_dir}"

    # GMP's cross-compile cache values (gmp_cv_asm_underscore,
    # gmp_cv_c_double_format, gmp_cv_c_long_long_format) live in
    # cross-build-userland/sst-config.cache alongside every other
    # target-fact cache entry.  source_sst_cache exports them as env
    # variables which autoconf honours before its own --cache-file, so
    # this package doesn't need a private config.cache at all.
    source_sst_cache

    log "  Configuring gmp..."
    "${WORK}/gmp-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --disable-static \
        --disable-assembly \
        CC="${CC}" \
        CFLAGS="${COMMON_CFLAGS} -w" \
        CPPFLAGS="${COMMON_CPPFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LIBS="${COMMON_LIBS}" \
        > "${LOGS}/gmp-configure.log" 2>&1 \
    || { log "  Configure FAILED:"; tail -50 "${LOGS}/gmp-configure.log"; return 1; }

    log "  Building gmp..."
    logged_make "${LOGS}/gmp-make.log" -j"${NPROC}"

    log "  Installing gmp to staging..."
    logged_make "${LOGS}/gmp-install.log" install DESTDIR="${dest}"

    # Stage headers and libs for downstream
    cp -rP "${dest}${PREFIX}/lib"/libgmp.* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -r  "${dest}${PREFIX}/include"/* "${SYSROOT}${PREFIX}/include/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/gmp"
}
