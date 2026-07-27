SUMMARY = "VirtIO backend packages for AGL"

inherit packagegroup

RDEPENDS:${PN} = " \
    vhost-device-rtc \
    vhost-device-media \
"
