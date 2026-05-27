#!/bin/bash
set -Eeuo pipefail

DEV="${1:-}"
LOG="/var/log/samba_usb_mount.log"
MAP_FILE="/etc/samba/usb_letter.map"
SHARE_FILE="/etc/samba/shares.conf"

exec >>"$LOG" 2>&1
echo "[$(date '+%F %T')] REMOVE event for $DEV"

# Try to get UUID (may fail if device already gone)
UUID=$(blkid -s UUID -o value "$DEV" 2>/dev/null || true)

# If UUID not found, fallback: remove ALL (force mode)
if [[ -z "$UUID" ]]; then
    echo "UUID not found → fallback to full cleanup"
    TARGETS=$(grep -v '^#' "$MAP_FILE" | cut -d= -f1)
else
    TARGETS="$UUID"
fi

for UUID in $TARGETS; do

    LETTER=$(grep "^$UUID=" "$MAP_FILE" 2>/dev/null | cut -d= -f2 || true)
    [[ -n "$LETTER" ]] || continue

    MP="/mnt/$LETTER"

    echo "Processing removal: UUID=$UUID LETTER=$LETTER"

    if mountpoint -q "$MP"; then
        echo "Unmounting $MP"

        if ! umount "$MP"; then
            echo "Force unmount in progress..."

            fuser -km "$MP" || true
            sleep 1

            umount -l "$MP" || {
                echo "❌ Could not unmount $MP"
                continue
            }
        fi
    fi

    sed -i "\|UUID=$UUID|d" /etc/fstab
    sed -i "/^\[$LETTER\]/,/^$/d" "$SHARE_FILE"
    sed -i "\|^$UUID=|d" "$MAP_FILE"

    rmdir "$MP" 2>/dev/null || true

    echo "✅ Removed $LETTER ($UUID)"
done

systemctl reload smb || systemctl restart smb

echo "[$(date '+%F %T')] Removal completed."
