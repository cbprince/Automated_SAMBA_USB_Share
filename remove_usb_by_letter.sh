#!/bin/bash
set -Eeuo pipefail

LETTER="${1:-}"

if [[ -z "$LETTER" ]]; then
    echo "Usage: remove_usb_by_letter.sh <LETTER>"
    exit 1
fi

MP="/mnt/$LETTER"
MAP_FILE="/etc/samba/usb_letter.map"
SHARE_FILE="/etc/samba/shares.conf"

echo "Removing USB mapped to letter [$LETTER]"

# Unmount safely (no Samba restart)
if mountpoint -q "$MP"; then
    echo "Unmounting $MP"
    umount "$MP" || {
        echo "Busy → forcing..."
        fuser -km "$MP" || true
        sleep 1
        umount -l "$MP"
    }
fi

# Clean Samba share
sed -i "/^\[$LETTER\]/,/^$/d" "$SHARE_FILE"

# Clean fstab
sed -i "\|/mnt/$LETTER|d" /etc/fstab

# Clean mapping file (precise match)
sed -i -E "/^[^#].*=[[:space:]]*$LETTER$/d" "$MAP_FILE"

# Remove mount dir
rmdir "$MP" 2>/dev/null || true

echo "✅ Removed drive [$LETTER]"
