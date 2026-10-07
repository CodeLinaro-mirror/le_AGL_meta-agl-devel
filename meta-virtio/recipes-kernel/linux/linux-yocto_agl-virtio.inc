FILESEXTRAPATHS:prepend := "${THISDIR}/linux-yocto:"

SRC_URI += "file://0001-can-virtio-Add-virtio-CAN-driver.patch"

# import patches for virtio-media
# https://lwn.net/Articles/1088803/
SRC_URI += " \
    file://0001-virtio-Add-ID-for-virtio-media.patch \
    file://0001-media-virtio-v7-Add-skeleton-virtio-media-driver.patch \
    file://0002-media-virtio-v7-Add-session-management.patch \
    file://0003-media-virtio-v7-Add-scatterlist-builder.patch \
    file://0004-media-virtio-v7-Add-ioctl-operations-and-driver-logic.patch \
    file://0009-media-virtio-fix-spurious-POLLERR-from-virtio-media.patch \
"

AGL_KCONFIG_FRAGMENTS += " \
    virtio_can.cfg \
    virtio_input.cfg \
    virtio_sound.cfg \
    virtio_rtc.cfg \
    virtio_media.cfg \
"
