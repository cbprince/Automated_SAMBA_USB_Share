#!/bin/bash
set -Eeuo pipefail

DEV="${1:-}"
LOG="/var/log/samba_usb_mount.log"
MAP_FILE="/etc/samba/usb_letter.map"
SHARE_FILE="/etc/samba/shares.conf"

exec >>"$LOG" 2>&1
echo "[$(date '+%F %T')] REMOVE event for $DEV"

[[ -b "$DEV" ]] || { echo "Not a block device"; exit 0; }

# If it's a disk (e.g. /dev/sdb), get its partitions
PARTS=$(lsblk -ln -o NAME "$DEV" 2>/dev/null | tail -n +2 || true)

# If no partitions, assume it's already a partition
if [[ -z "$PARTS" ]]; then
    PARTS=$(basename "$DEV")
fi

for P in $PARTS; do
    PART_DEV="/dev/$P"

    UUID=$(blkid -s UUID -o value "$PART_DEV" 2>/dev/null || true)
    [[ -n "$UUID" ]] || { echo "No UUID for $PART_DEV"; continue; }

    LETTER=$(grep "^$UUID=" "$MAP_FILE" 2>/dev/null | cut -d= -f2 || true)
    [[ -n "$LETTER" ]] || { echo "No mapping for $UUID"; continue; }

    MP="/mnt/$LETTER"

    echo "Processing removal: $PART_DEV ($LETTER)"

    # Unmount first (CRITICAL)
    if mountpoint -q "$MP"; then
        if ! umount "$MP"; then
            echo "❌ Failed to unmount $MP"
            continue
        fi
    fi

    # Remove from fstab
    sed -i "\|UUID=$UUID|d" /etc/fstab

    # Remove Samba share block
    sed -i "/^\[$LETTER\]/,/^$/d" "$SHARE_FILE"

    # Remove mapping
    sed -i "\|^$UUID=|d" "$MAP_FILE"

    # Remove mount directory if empty
    rmdir "$MP" 2>/dev/null || true

    echo "✅ Removed $PART_DEV ($LETTER)"
done

# Reload Samba automatically
systemctl reload smb || systemctl restart smb

echo "[$(date '+%F %T')] Removal process completed."
