#!/bin/bash
set -Eeuo pipefail

### CONFIG ###
MOUNT_BASE="/mnt"
SHARE_FILE="/etc/samba/shares.conf"
MAP_FILE="/etc/samba/usb_letter.map"
SAMBA_USER="samba"
LETTERS=(D E F G H I J K L M N O P Q R S T U V W X Y Z)

### LOGGING ###
LOG_FILE="/var/log/samba_usb_mount.log"
exec > >(tee -a "$LOG_FILE") 2>&1
echo "[$(date '+%F %T')] Script started."

### Ensure samba user exists ###
id "$SAMBA_USER" &>/dev/null || useradd -M -s /sbin/nologin "$SAMBA_USER"

### Ensure files exist ###
touch "$SHARE_FILE" "$MAP_FILE"
chmod 600 "$SHARE_FILE" "$MAP_FILE"

### Ensure smb.conf includes shares file ###
if ! grep -q "^include = $SHARE_FILE" /etc/samba/smb.conf; then
    sed -i "/^\[global\]/a include = $SHARE_FILE" /etc/samba/smb.conf
fi

### Collect used letters ###
USED_LETTERS="$(grep -E '^\[' "$SHARE_FILE" 2>/dev/null | tr -d '[]' || true)"

get_next_letter() {
    for L in "${LETTERS[@]}"; do
        if ! echo "$USED_LETTERS" | grep -qw "$L"; then
            echo "$L"
            return 0
        fi
    done
    return 1
}

mount_and_share() {
    DEV="$1"
    [[ -b "$DEV" ]] || return

    FSTYPE=$(lsblk -n -o FSTYPE "$DEV" | xargs)
    MP=$(lsblk -n -o MOUNTPOINT "$DEV" | xargs)

    echo "Processing $DEV | FS=$FSTYPE | MP=$MP"

    # Skip unwanted
    [[ "$FSTYPE" =~ ^(vfat|ntfs)$ ]] || { echo "Skipping $DEV (unsupported FS)"; return; }
    [[ "$MP" =~ /boot/efi ]] && { echo "Skipping EFI partition"; return; }

    UUID=$(blkid -s UUID -o value "$DEV" || true)
    [[ -n "$UUID" ]] || { echo "No UUID for $DEV"; return; }

    LETTER=$(grep "^$UUID=" "$MAP_FILE" 2>/dev/null | cut -d= -f2 || true)
    if [[ -z "$LETTER" ]]; then
        LETTER=$(get_next_letter || true)
        [[ -n "$LETTER" ]] || { echo "❌ No free drive letters left"; return; }
        echo "$UUID=$LETTER" >> "$MAP_FILE"
    fi

    USED_LETTERS="$USED_LETTERS $LETTER"
    MOUNT_POINT="$MOUNT_BASE/$LETTER"
    mkdir -p "$MOUNT_POINT"

    # Filesystem-specific handling
    if [[ "$FSTYPE" == "vfat" ]]; then
        TYPE="vfat"
        OPTS="uid=$(id -u $SAMBA_USER),gid=$(id -g $SAMBA_USER),umask=002"
    elif [[ "$FSTYPE" == "ntfs" ]]; then
        TYPE="ntfs-3g"
        OPTS="uid=$(id -u $SAMBA_USER),gid=$(id -g $SAMBA_USER),rw"
    else
        echo "Skipping unknown FS $FSTYPE"
        return
    fi

    # Add to fstab if missing
    if ! grep -q "$UUID" /etc/fstab; then
        echo "UUID=$UUID $MOUNT_POINT $TYPE $OPTS 0 0" >> /etc/fstab
    fi

    # Mount
    if ! mountpoint -q "$MOUNT_POINT"; then
        if ! mount -t "$TYPE" -o "$OPTS" "$DEV" "$MOUNT_POINT"; then
            echo "❌ Mount FAILED for $DEV"
            return
        fi
    fi

    # SELinux
    if command -v semanage &>/dev/null; then
        semanage fcontext -a -t samba_share_t "$MOUNT_POINT(/.*)?" 2>/dev/null || true
        restorecon -Rv "$MOUNT_POINT" >/dev/null || true
    fi

    # Samba share
    if ! grep -q "^\[$LETTER\]" "$SHARE_FILE"; then
cat <<EOF >> "$SHARE_FILE"

[$LETTER]
   path = $MOUNT_POINT
   browsable = yes
   writable = yes
   read only = no
   valid users = $SAMBA_USER
   force user = $SAMBA_USER
   force group = $SAMBA_USER
   create mask = 0640
   directory mask = 0750
EOF
    fi

    echo "✅ Mounted and shared $DEV -> $MOUNT_POINT as [$LETTER]"
}

### If device passed ###
DEV="${1:-}"
if [[ -n "$DEV" ]]; then
    mount_and_share "$DEV"
    exit 0
fi

### Scan all unmounted vfat/ntfs partitions ###
lsblk -J -o NAME,TYPE,FSTYPE,MOUNTPOINT | \
jq -r '
.blockdevices[]
| recurse(.children[]?)
| select(.type=="part" and (.fstype=="vfat" or .fstype=="ntfs") and (.mountpoint==null or .mountpoint==""))
| .name' | \
while read -r DEV; do
    mount_and_share "/dev/$DEV"
done

### SELinux ###
setsebool -P samba_export_all_rw on || true

### Firewall ###
if systemctl is-active firewalld &>/dev/null; then
    firewall-cmd --add-service=samba --permanent
    firewall-cmd --reload
fi

### Restart Samba ###
systemctl enable smb --now
systemctl daemon-reload
systemctl restart smb

echo "🎉 All USB drives mounted and shared via Samba."
