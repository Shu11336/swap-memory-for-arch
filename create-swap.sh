#!/bin/bash
set -e

SWAPFILE="/swapfile"
SIZE="2G"

# Detect root filesystem type
FSTYPE=$(findmnt -n -o FSTYPE /)
echo "Detected filesystem: $FSTYPE"

# Disable existing swapfile if active
if swapon --show | grep -q "$SWAPFILE"; then
    echo "Disabling existing swapfile..."
    sudo swapoff "$SWAPFILE"
fi

# Remove old swapfile if it exists
sudo rm -f "$SWAPFILE"

# Create swapfile
echo "Creating $SIZE swapfile at $SWAPFILE..."

if [ "$FSTYPE" = "btrfs" ]; then
    echo "Btrfs detected — using Btrfs-safe method."
    sudo truncate -s 0 "$SWAPFILE"
    sudo chattr +C "$SWAPFILE"
    sudo fallocate -l $SIZE "$SWAPFILE" || \
        sudo dd if=/dev/zero of="$SWAPFILE" bs=1M count=$(( ${SIZE%G} * 1024 )) status=progress
else
    sudo fallocate -l $SIZE "$SWAPFILE" || \
        sudo dd if=/dev/zero of="$SWAPFILE" bs=1M count=$(( ${SIZE%G} * 1024 )) status=progress
fi

# Secure and activate
sudo chmod 600 "$SWAPFILE"
sudo mkswap "$SWAPFILE"
sudo swapon "$SWAPFILE"

# Clean up any old fstab entry
sudo sed -i "\|$SWAPFILE|d" /etc/fstab

# Set lower priority than zram if present
ZRAM_DEV=$(swapon --show=NAME | grep zram || true)

if [ -n "$ZRAM_DEV" ]; then
    echo "$SWAPFILE none swap sw,pri=10 0 0" | sudo tee -a /etc/fstab
else
    echo "$SWAPFILE none swap defaults 0 0" | sudo tee -a /etc/fstab
fi

# Summary
echo
echo "✅ Swapfile created and enabled."
swapon --show
echo
free -h
