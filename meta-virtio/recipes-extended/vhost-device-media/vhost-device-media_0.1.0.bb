SUMMARY = "vhost Media backend device"
DESCRIPTION = "A vhost-user backend that emulates a VirtIO media device"
HOMEPAGE = "https://github.com/rust-vmm/vhost-device"


LICENSE = "Apache-2.0 | BSD-3-Clause"

LIC_FILES_CHKSUM = " \
    file://vhost-device-media/LICENSE-BSD-3-Clause;md5=2489db1359f496fff34bd393df63947e \
    file://vhost-device-media/LICENSE-APACHE;md5=3b83ef96387f14655fc854ddc3c6bd57 \
"

SRC_URI = " \
    git://github.com/rust-vmm/vhost-device.git;name=vhost-device;protocol=https;branch=main \
    file://0001-vhost-device-media-align-mappings-to-the-host-page-s.patch \
    git://github.com/Gnurou/v4l2r.git;name=v4l2r;protocol=https;branch=master;destsuffix=v4l2r \
    file://0001-lib-fix-EBUSY-caused-by-the-poller.patch;patchdir=${UNPACKDIR}/v4l2r \
    git://github.com/chromeos/virtio-media.git;name=virtio-media;protocol=https;branch=main;destsuffix=virtio-media \
    file://vhost-device-media.service \
    file://vhost-device-media-launcher.sh \
"
SRCREV_FORMAT = "vhost-device_v4l2r_virtio-media"

SRCREV_vhost-device = "d343f8274587b19c94f1a04e063070c92e498101"
SRCREV_v4l2r = "12afd03878d2ff44768fb222b713b0b8bbefb539"
SRCREV_virtio-media = "c6cc93af5372d6aa37e370f88cfdb9288d27d66a"

RDEPENDS:${PN} += " \
    v4l-utils \
    busybox \
"
CARGO_VENDORING = "1"
require ${BPN}-crates.inc

inherit cargo cargo-update-recipe-crates
inherit pkgconfig

export BINDGEN_EXTRA_CLANG_ARGS = "--target=${TARGET_SYS} -I${RECIPE_SYSROOT}/usr/include"


CARGO_SRC_DIR = "vhost-device-media"
CARGO_LOCK_PATH = "${S}/Cargo.lock"

# cargo_common.bbclass generates a [patch] entry for every git entry of SRC_URI,
# pointing at the root of the unpacked tree. That root is a virtual manifest for
# v4l2r, so the path has to be moved down to the crate itself. On top of that,
# virtio-media pulls v4l2r from crates.io rather than from git, and that is the
# copy actually used by the V4L2 proxy device, so the registry has to be
# redirected as well. Cargo refuses to see the same package coming from two
# different paths, hence both entries point at the same tree.
fix_cargo_git_dependencies() {
    # The repository roots of v4l2r and virtio-media are not package
    # manifests. Point the automatically generated Cargo patch entries
    # to the actual crate directories.
    sed -i \
        -e "s|path = \"${UNPACKDIR}/v4l2r\"|path = \"${UNPACKDIR}/v4l2r/lib\"|" \
        -e "s|path = \"${UNPACKDIR}/virtio-media\"|path = \"${UNPACKDIR}/virtio-media/device\"|" \
        ${CARGO_HOME}/config.toml

    # v4l2r: git dependency -> local path
    sed -i \
        -e 's|^v4l2r = { git *= *"https://github.com/Gnurou/v4l2r", rev = "[0-9a-f]*", optional = true }|v4l2r = { path = "${UNPACKDIR}/v4l2r/lib", optional = true }|' \
        ${S}/${CARGO_SRC_DIR}/Cargo.toml

    # virtio-media: git dependency -> local path
    sed -i \
        -e 's|^virtio-media = { git = "https://github.com/chromeos/virtio-media", rev = "[0-9a-f]*"}|virtio-media = { path = "${UNPACKDIR}/virtio-media/device" }|' \
        ${S}/${CARGO_SRC_DIR}/Cargo.toml

    # virtio-media-ffmpeg-decoder: git dependency -> local path
    sed -i \
        -e 's|^virtio-media-ffmpeg-decoder = { git = "https://github.com/chromeos/virtio-media/", package = "virtio-media-ffmpeg-decoder", rev = "[0-9a-f]*", optional = true}|virtio-media-ffmpeg-decoder = { path = "${UNPACKDIR}/virtio-media/extras/ffmpeg-decoder", optional = true }|' \
        ${S}/${CARGO_SRC_DIR}/Cargo.toml

    # virtio-media depends on the crates.io version of v4l2r.
    # Redirect it to the same locally fetched source.
    if ! grep -q '^\[patch\.crates-io\]' ${CARGO_HOME}/config.toml; then
        cat <<- EOF >> ${CARGO_HOME}/config.toml

	[patch.crates-io]
	v4l2r = { path = "${UNPACKDIR}/v4l2r/lib" }
	EOF
    fi
    # Regenerate Cargo.lock after replacing git and registry dependencies
    # with locally fetched path dependencies. This keeps the lock file
    # consistent for cargo's subsequent --frozen build.
    cargo generate-lockfile \
        --offline \
        --manifest-path=${S}/${CARGO_SRC_DIR}/Cargo.toml
}
do_configure[postfuncs] += "fix_cargo_git_dependencies"

DEPENDS += "clang llvm"
DEPENDS += "clang-native llvm-native"
export LIBCLANG_PATH = "${STAGING_LIBDIR_NATIVE}"

inherit systemd

do_install:append() {
    install -d ${D}${systemd_unitdir}/system
    install -m 0644 ${UNPACKDIR}/vhost-device-media.service ${D}${systemd_unitdir}/system/

    install -d ${D}${libexecdir}
    install -m 0755 ${UNPACKDIR}/vhost-device-media-launcher.sh ${D}${libexecdir}/vhost-device-media-launcher.sh
}

FILES:${PN} += " ${systemd_unitdir}/system/vhost-device-media.service "
SYSTEMD_SERVICE:${PN} = "vhost-device-media.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"
