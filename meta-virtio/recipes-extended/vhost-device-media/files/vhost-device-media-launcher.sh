#!/bin/sh

set -eu

SOCKET_PATH="${VHOST_MEDIA_SOCKET_PATH:-/run/vhost-user/media.sock}"
BACKEND="${VHOST_MEDIA_BACKEND:-v4l2-proxy}"
WAIT_COUNT="${VHOST_MEDIA_WAIT_COUNT:-10}"
WAIT_INTERVAL="${VHOST_MEDIA_WAIT_INTERVAL:-1}"

# An explicitly configured device takes priority over automatic detection.
CONFIGURED_DEVICE="${VHOST_MEDIA_DEVICE:-}"

# These drivers expose V4L2 capture queues on Raspberry Pi 5, but should not
# be selected automatically as standalone camera sources.
#
# This list affects automatic detection only. A device using one of these
# drivers can still be selected explicitly with VHOST_MEDIA_DEVICE.
AUTO_IGNORE_DRIVERS="${VHOST_MEDIA_AUTO_IGNORE_DRIVERS:-pispbe rpi-hevc-dec}"

log()
{
    echo "vhost-device-media-launcher: $*" >&2
}

get_device_info()
{
    device="$1"

    v4l2-ctl --device="$device" --all 2>/dev/null
}

get_driver_name()
{
    device="$1"
    info="$(get_device_info "$device")" || return 1

    printf '%s\n' "$info" |
        sed -n 's/^[[:space:]]*Driver name[[:space:]]*:[[:space:]]*//p' |
        head -n 1
}

get_device_name()
{
    device="$1"
    name="$(basename "$device")"

    cat "/sys/class/video4linux/${name}/name" 2>/dev/null ||
        echo "unknown"
}

is_vivid_device()
{
    device="$1"
    name="$(basename "$device")"

    sys_name="$(cat "/sys/class/video4linux/${name}/name" 2>/dev/null || true)"
    device_path="$(
        readlink -f "/sys/class/video4linux/${name}/device" 2>/dev/null ||
            true
    )"

    case "${sys_name}:${device_path}" in
        *vivid*|*Vivid*)
            return 0
            ;;
    esac

    return 1
}

is_ignored_auto_driver()
{
    device="$1"
    driver="$(get_driver_name "$device" 2>/dev/null || true)"

    for ignored_driver in $AUTO_IGNORE_DRIVERS; do
        if [ "$driver" = "$ignored_driver" ]; then
            return 0
        fi
    done

    return 1
}

is_capture_device()
{
    device="$1"

    [ -c "$device" ] || return 1

    info="$(get_device_info "$device")" || return 1

    # Exclude memory-to-memory codec devices. Such devices have capture
    # queues, but they are not camera capture sources for v4l2src.
    printf '%s\n' "$info" |
        grep -Eq \
            '^[[:space:]]+Video Memory-to-Memory$|^[[:space:]]+Video Memory-to-Memory Multiplanar$' &&
        return 1

    # Require either single-planar or multi-planar capture capability.
    printf '%s\n' "$info" |
        grep -Eq \
            '^[[:space:]]+Video Capture$|^[[:space:]]+Video Capture Multiplanar$' ||
        return 1

    # Require streaming capability.
    printf '%s\n' "$info" |
        grep -Eq '^[[:space:]]+Streaming$' ||
        return 1

    # Require capture formats to be enumerable.
    v4l2-ctl --device="$device" --list-formats-ext \
        >/dev/null 2>&1 ||
        return 1

    return 0
}

is_auto_capture_candidate()
{
    device="$1"

    # vivid is the fallback and must not win automatic physical-camera
    # detection when both vivid and another capture device are present.
    if is_vivid_device "$device"; then
        return 1
    fi

    # Exclude known processing and codec drivers only during auto-detection.
    if is_ignored_auto_driver "$device"; then
        return 1
    fi

    is_capture_device "$device"
}

find_v4l2_capture_device()
{
    for device in /dev/video*; do
        [ -e "$device" ] || continue

        if is_auto_capture_candidate "$device"; then
            echo "$device"
            return 0
        fi
    done

    return 1
}

find_vivid_capture_device()
{
    for device in /dev/video*; do
        [ -e "$device" ] || continue

        if is_vivid_device "$device" &&
            is_capture_device "$device"; then
            echo "$device"
            return 0
        fi
    done

    return 1
}

wait_for_vivid_capture_device()
{
    count=0

    while [ "$count" -lt "$WAIT_COUNT" ]; do
        device="$(find_vivid_capture_device || true)"

        if [ -n "$device" ]; then
            echo "$device"
            return 0
        fi

        sleep "$WAIT_INTERVAL"
        count=$((count + 1))
    done

    return 1
}

select_video_device()
{
    # 1. Explicit administrator configuration.
    if [ -n "$CONFIGURED_DEVICE" ]; then
        if ! is_capture_device "$CONFIGURED_DEVICE"; then
            log "configured device is not a usable V4L2 capture device: $CONFIGURED_DEVICE"
            return 1
        fi

        echo "$CONFIGURED_DEVICE"
        return 0
    fi

    # 2. Automatic detection.
    device="$(find_v4l2_capture_device || true)"

    if [ -n "$device" ]; then
        echo "$device"
        return 0
    fi

    # 3. Reuse an existing vivid capture device if vivid is already loaded.
    device="$(find_vivid_capture_device || true)"

    if [ -n "$device" ]; then
        log "no automatically selectable V4L2 capture device found; using existing vivid device"
        echo "$device"
        return 0
    fi

    # 4. Load vivid as the final fallback.
    log "no automatically selectable V4L2 capture device found; loading vivid"

    modprobe vivid

    device="$(wait_for_vivid_capture_device || true)"

    if [ -z "$device" ]; then
        log "failed to find a vivid V4L2 capture device"
        return 1
    fi

    echo "$device"
}

video_device="$(select_video_device)" || exit 1
device_name="$(get_device_name "$video_device")"
driver_name="$(get_driver_name "$video_device" 2>/dev/null || echo "unknown")"

if [ -n "$CONFIGURED_DEVICE" ]; then
    selection_method="explicit configuration"
elif is_vivid_device "$video_device"; then
    selection_method="vivid fallback"
else
    selection_method="automatic detection"
fi

log "selection method: $selection_method"
log "using V4L2 capture device: $video_device"
log "device name: $device_name"
log "driver name: $driver_name"

exec /usr/bin/vhost-device-media \
    --socket-path "$SOCKET_PATH" \
    -d "$video_device" \
    --backend "$BACKEND"
