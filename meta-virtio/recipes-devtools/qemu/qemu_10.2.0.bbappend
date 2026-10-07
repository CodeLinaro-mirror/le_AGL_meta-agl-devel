FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI:append = " \
    file://0100-virtio-Add-vhost-user-rtc-and-vhost-user-rtc-pci.patch \
    file://0101-vhost-user-Add-VirtIO-Shared-Memory-map-request.patch \
    file://0102-vhost_user.rst-Align-VhostUserMsg-excerpt-members.patch \
    file://0103-vhost_user.rst-Add-SHMEM_MAP-_UNMAP-to-spec.patch \
    file://0104-vhost_user-Add-frontend-get_shmem_config-command.patch \
    file://0105-vhost_user.rst-Add-GET_SHMEM_CONFIG-message.patch \
    file://0106-qmp-add-shmem-feature-map.patch \
    file://0107-vhost-user-device-Add-shared-memory-BAR.patch \
    file://0108-standard-headers-Add-virtio_media.h.patch \
    file://0109-hw-display-add-vhost-user-media.patch \
    file://0110-Fix-u32-data-types.patch \
    file://0111-virtio-media-add-cache_bar.patch \
    file://0112-small-adjustments-after-rebase.patch \
    file://0113-fix-references-in-vhost-media.patch \
    file://0114-virtio-media-align-with-the-merged-upstream-implemen.patch \
"
