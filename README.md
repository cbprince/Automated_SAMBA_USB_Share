# Automated_SAMBA_USB_Share
Automatic USB detection, mounting, persistent drive-letter mapping, and dynamic Samba share creation for Linux servers.
# Samba USB Auto Mounter

Automatically detects, mounts, maps, and shares USB storage devices through Samba with persistent drive-letter assignments.

This project creates a lightweight hot-plug USB sharing system for Linux servers. When a USB drive is connected, it can automatically:

- Detect supported devices
- Mount the filesystem
- Assign a persistent drive letter
- Create Samba shares dynamically
- Update `/etc/fstab`
- Configure permissions
- Handle cleanup and removal

Designed for Linux environments using Samba as a file-sharing service.

---

## Features

✅ Automatic USB detection

✅ FAT32 (`vfat`) support

✅ NTFS (`ntfs-3g`) support

✅ Persistent drive letters (`D`, `E`, `F`, ...)

✅ Dynamic Samba share generation

✅ Automatic `/etc/fstab` updates

✅ Logging support

✅ Individual drive cleanup

✅ Multi-drive support

✅ SELinux handling

✅ Firewall integration

---

## Project Structure

```text
samba-usb-auto-mounter/
├── README.md
├── LICENSE
├── scripts/
│   ├── auto_usb_add_samba.sh
│   ├── auto_usb_remove_samba.sh
│   └── remove_usb_by_letter.sh
├── config/
│   ├── shares.conf.example
│   └── usb_letter.map.example
├── udev/
│   └── 99-usb-samba.rules
└── logs/
    └── .gitkeep
```

---

## Requirements

### Supported Linux distributions

- RHEL
- Rocky Linux
- AlmaLinux
- CentOS
- Fedora
- Debian
- Ubuntu

---

## Dependencies

Install required packages:

### RHEL / Rocky / Alma / CentOS

```bash
sudo dnf install -y \
samba \
jq \
ntfs-3g \
policycoreutils-python-utils
```

### Ubuntu / Debian

```bash
sudo apt update

sudo apt install -y \
samba \
jq \
ntfs-3g \
policycoreutils-utils
```

---

## Installation

Clone repository:

```bash
git clone https://github.com/YOUR_USERNAME/samba-usb-auto-mounter.git

cd samba-usb-auto-mounter
```

Copy scripts:

```bash
sudo cp scripts/*.sh /usr/local/bin/
sudo chmod +x /usr/local/bin/*.sh
```

Create Samba files:

```bash
sudo mkdir -p /etc/samba

sudo touch /etc/samba/shares.conf

sudo touch /etc/samba/usb_letter.map
```

---

## Samba Configuration

Ensure `/etc/samba/smb.conf` contains:

```ini
[global]
include = /etc/samba/shares.conf
```

Restart Samba:

```bash
sudo systemctl restart smb
```

Enable at boot:

```bash
sudo systemctl enable smb
```

---

## USB Letter Mapping

USB devices receive persistent drive letters.

Example:

```text
# UUID=LETTER

94CA-69F8=D
4E90BFA790BF93C5=E
```

Resulting mount points:

```text
/mnt/D
/mnt/E
```

Samba shares:

```ini
[D]
path=/mnt/D

[E]
path=/mnt/E
```

---

## Usage

### Add and mount USB devices

Run:

```bash
sudo auto_usb_add_samba.sh
```

Example output:

```text
[2026-04-17 10:15:12]

Processing /dev/sdb1

Mounted and shared:

/dev/sdb1 → /mnt/D
```

---

### Remove one USB drive

Remove only a specific drive:

```bash
sudo remove_usb_by_letter.sh D
```

Example:

```bash
sudo remove_usb_by_letter.sh E
```

This performs:

- unmount
- remove Samba share
- remove fstab entry
- remove mapping
- remove mount directory

without affecting other drives.

---

### Remove all mounted USB shares

```bash
sudo auto_usb_remove_samba.sh
```

---

## Logs

Logs are stored at:

```text
/var/log/samba_usb_mount.log
```

View logs:

```bash
tail -f /var/log/samba_usb_mount.log
```

---

## Udev Automation (Optional)

Create:

```bash
sudo nano /etc/udev/rules.d/99-usb-samba.rules
```

Add:

```text
ACTION=="add", KERNEL=="sd*[0-9]", RUN+="/usr/local/bin/auto_usb_add_samba.sh /dev/%k"

ACTION=="remove", KERNEL=="sd*[0-9]", RUN+="/usr/local/bin/auto_usb_remove_samba.sh"
```

Reload rules:

```bash
sudo udevadm control --reload-rules

sudo udevadm trigger
```

Now USB devices are handled automatically.

---

## Troubleshooting

### Device detected but not mounted

Check:

```bash
lsblk
```

Check filesystem:

```bash
blkid
```

---

### NTFS fails to mount

Install:

```bash
sudo dnf install ntfs-3g
```

or

```bash
sudo apt install ntfs-3g
```

---

### Mount busy during removal

Check processes:

```bash
sudo fuser -vm /mnt/D
```

Force cleanup:

```bash
sudo fuser -km /mnt/D

sudo umount -l /mnt/D
```

---

### Samba share not visible

Restart Samba:

```bash
sudo systemctl restart smb
```

Check:

```bash
testparm
```

---

## Security Notes

Current configuration uses:

```ini
writable = yes
force user = samba
```

For production environments consider:

- restricting users
- disabling guest access
- enabling authentication
- implementing share-level permissions

---

## Contributing

Pull requests, issues, and improvements are welcome.

Suggestions:

- Label-based mounting
- exFAT support
- Web dashboard
- Per-user access control
- Usage statistics

---

## License

MIT License

---

## Author

Prince Banda

Technology Data | AI | Data Science | Linux Automation
