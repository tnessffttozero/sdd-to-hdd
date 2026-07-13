#!/bin/bash
# Migration script: SSD (btrfs, /dev/sdc2) -> HDD (btrfs, /dev/sda2)
# Asks for confirmation before EVERY command. Shows what's running.
# If a command fails, script stops immediately so you can report it back.

set -u  # stop on undefined variable use

STEP_NUM=0

# Runs one command: shows it, asks for Enter to confirm, runs it, checks result
run_step() {
    local description="$1"
    local cmd="$2"

    STEP_NUM=$((STEP_NUM + 1))
    echo ""
    echo "=============================================="
    echo "STEP $STEP_NUM: $description"
    echo "=============================================="
    echo "Command to run:"
    echo "  $cmd"
    echo ""
    read -r -p "Press ENTER to run this command (or type 's' + ENTER to skip, 'q' + ENTER to quit): " answer

    if [ "$answer" = "q" ]; then
        echo "Quitting script at step $STEP_NUM."
        exit 0
    fi

    if [ "$answer" = "s" ]; then
        echo ">>> SKIPPED step $STEP_NUM"
        return 0
    fi

    echo ">>> Running..."
    eval "$cmd"
    local rc=$?

    if [ $rc -ne 0 ]; then
        echo ""
        echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
        echo "ERROR: Step $STEP_NUM failed with exit code $rc"
        echo "Command was: $cmd"
        echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
        echo "Script stopped. Copy this error and report it back before continuing."
        exit 1
    else
        echo ">>> STEP $STEP_NUM completed successfully."
    fi
}

echo "################################################"
echo "# SSD -> HDD btrfs migration script"
echo "# Devices used: HDD=/dev/sda  SSD=/dev/sdc"
echo "# Double-check these are correct with 'lsblk' before continuing!"
echo "################################################"
read -r -p "Press ENTER to begin, or Ctrl+C to abort now: " _

# ---------- MOUNT ----------
run_step "Create mount point directories" \
    "mkdir -p /mnt/hdd-check /mnt/ssd-check"

run_step "Mount HDD root partition (sda2)" \
    "mount /dev/sda2 /mnt/hdd-check"

run_step "Mount SSD root partition (sdc2)" \
    "mount /dev/sdc2 /mnt/ssd-check"

run_step "List current HDD subvolumes (for your reference)" \
    "btrfs subvolume list /mnt/hdd-check"

run_step "List current SSD subvolumes (for your reference)" \
    "btrfs subvolume list /mnt/ssd-check"

# ---------- DELETE OLD HDD SUBVOLUMES ----------
run_step "Delete old HDD subvolume: @/var/lib/portables" \
    "btrfs subvolume delete /mnt/hdd-check/@/var/lib/portables"

run_step "Delete old HDD subvolume: @/var/lib/machines" \
    "btrfs subvolume delete /mnt/hdd-check/@/var/lib/machines"

run_step "Delete old HDD subvolume: @" \
    "btrfs subvolume delete /mnt/hdd-check/@"

run_step "Delete old HDD subvolume: @.snapshots" \
    "btrfs subvolume delete /mnt/hdd-check/@.snapshots"

run_step "Delete old HDD subvolume: @log" \
    "btrfs subvolume delete /mnt/hdd-check/@log"

run_step "Delete old HDD subvolume: @pkg" \
    "btrfs subvolume delete /mnt/hdd-check/@pkg"

run_step "Delete old HDD timeshift snapshot subvolume" \
    "btrfs subvolume delete \"/mnt/hdd-check/timeshift-btrfs/snapshots/2026-03-21_20-02-51/@\""

run_step "Remove leftover empty timeshift-btrfs folder on HDD" \
    "rm -rf /mnt/hdd-check/timeshift-btrfs"

run_step "Confirm HDD is clean (should print nothing)" \
    "btrfs subvolume list /mnt/hdd-check"

# ---------- CREATE FRESH SUBVOLUMES ----------
run_step "Create fresh subvolume @ on HDD" \
    "btrfs subvolume create /mnt/hdd-check/@"

run_step "Create fresh subvolume @home on HDD" \
    "btrfs subvolume create /mnt/hdd-check/@home"

run_step "Create fresh subvolume @log on HDD" \
    "btrfs subvolume create /mnt/hdd-check/@log"

run_step "Create fresh subvolume @pkg on HDD" \
    "btrfs subvolume create /mnt/hdd-check/@pkg"

# ---------- COPY DATA ----------
run_step "Copy root subvolume @ (SSD -> HDD, full copy, shows progress)" \
    "rsync -aAXv --info=progress2 /mnt/ssd-check/@/ /mnt/hdd-check/@/"

EXCLUDES="--exclude=lx/Desktop --exclude=lx/Documents --exclude=lx/Downloads \
--exclude=lx/Music --exclude=lx/Pictures --exclude=lx/Videos \
--exclude=lx/Arch-Linux --exclude=lx/Project --exclude=lx/Projects \
--exclude=lx/Short-Linux --exclude=lx/temp \
--exclude=lx/.android --exclude=lx/.codex --exclude=lx/.copilot \
--exclude=lx/.cursor --exclude=lx/.wine --exclude=lx/.vscode \
--exclude=lx/.vscode-oss --exclude=lx/.vscode-react-native --exclude=lx/.vscode-shared \
--exclude=lx/.ollama --exclude=lx/.cache --exclude=lx/.gradle \
--exclude=lx/.npm --exclude=lx/.cargo --exclude=lx/.dotnet --exclude=lx/.mozilla \
--exclude=lx/.config/Code --exclude=lx/.config/Code- --exclude=lx/.config/Cursor \
--exclude=lx/.config/Motrix --exclude=lx/.config/Signal --exclude=lx/.config/Thunar \
--exclude=lx/.config/chromium --exclude=lx/.config/cursor --exclude=lx/.config/litellm \
--exclude=lx/.config/microsoft-edge --exclude=lx/.config/mozilla --exclude=lx/.config/mpv \
--exclude=lx/.config/opencode --exclude=lx/.config/qBittorrent --exclude=lx/.config/teams-for-linux \
--exclude=lx/.config/uGet --exclude=lx/.config/vlc --exclude=lx/.config/whatsdesk \
--exclude=lx/.config/zed --exclude=lx/.config/@filen \
--exclude=lx/.local/opt/tor-browser --exclude=lx/.local/share/Trash \
--exclude=lx/.local/share/opencode --exclude=lx/.local/share/qBittorrent \
--exclude=lx/.local/share/onlyoffice --exclude=lx/.local/share/opentui \
--exclude=lx/.local/share/kotlin --exclude=lx/.local/share/zed"

run_step "Copy home subvolume @home (SSD -> HDD, WITH excludes, shows progress)" \
    "rsync -aAXv --info=progress2 $EXCLUDES /mnt/ssd-check/@home/ /mnt/hdd-check/@home/"

run_step "Copy log subvolume @log (SSD -> HDD)" \
    "rsync -aAXv --info=progress2 /mnt/ssd-check/@log/ /mnt/hdd-check/@log/"

run_step "Copy pkg subvolume @pkg (SSD -> HDD)" \
    "rsync -aAXv --info=progress2 /mnt/ssd-check/@pkg/ /mnt/hdd-check/@pkg/"

echo ""
echo "################################################"
echo "# All steps finished."
echo "# Data copy is done. Boot setup (fstab, GRUB) is NOT"
echo "# included in this script - handle that separately."
echo "################################################"
