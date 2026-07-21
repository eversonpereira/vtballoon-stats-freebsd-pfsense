# Installation guide

This guide describes a cautious installation process for `vtballoon_stats.ko` on supported pfSense CE virtual machines.

## Important safety requirements

Before installing:

- use only the release matching the exact pfSense version;
- confirm the VM architecture is `amd64`;
- ensure console access through Proxmox VE or another out-of-band method;
- create a current pfSense configuration backup;
- create a VM snapshot or verified full backup;
- verify the module SHA-256 checksum;
- read the installation script before running it.

A kernel module can prevent a system from booting. Do not perform the first installation on a remote production firewall without console access and a tested recovery path.

## 1. Identify the pfSense build

Run inside pfSense:

```sh
cat /etc/version
uname -a
uname -K
uname -m
```

Expected architecture:

```text
amd64
```

Select only the directory or GitHub Release matching the exact pfSense version.

## 2. Confirm the VM configuration

On the Proxmox VE host:

```sh
qm config <VMID> | grep -i balloon
qm showcmd <VMID> --pretty | grep -i balloon
```

The virtual machine must have a VirtIO balloon device. The QEMU device is commonly exposed as:

```text
/machine/peripheral/balloon0
```

Do not continue if the VM does not have the expected balloon device.

## 3. Back up the guest

At minimum:

1. Export the pfSense configuration from the web interface.
2. Create a Proxmox VE snapshot when the storage and backup policy permit it.
3. Confirm that you can open the VM console.

Do not rely on a snapshot as the only backup for a critical firewall.

## 4. Transfer the release files

Copy the three files for the selected version to a temporary directory inside pfSense:

```text
install-balloon.sh
vtballoon_stats.ko
vtballoon_stats.ko.sha256
```

Example destination:

```text
/root/vtballoon-install/
```

Restrict access to the files:

```sh
chmod 700 /root/vtballoon-install
chmod 600 /root/vtballoon-install/vtballoon_stats.ko
chmod 600 /root/vtballoon-install/vtballoon_stats.ko.sha256
chmod 700 /root/vtballoon-install/install-balloon.sh
```

## 5. Inspect the installation script

Before running any root script:

```sh
less /root/vtballoon-install/install-balloon.sh
```

Confirm that it only performs the expected operations, such as:

- checking the pfSense version and architecture;
- verifying the module checksum;
- copying the module to a system module directory;
- configuring module loading;
- loading or scheduling the module to load;
- preserving backups of changed configuration files.

Do not run a script that downloads or executes additional unverified content.

## 6. Verify the SHA-256 checksum

From the directory containing the files:

Calculate the module digest and display the published checksum:

```sh
cd /root/vtballoon-install
sha256 -q vtballoon_stats.ko
cat vtballoon_stats.ko.sha256
```

Compare the 64-character hexadecimal values. To automate the comparison while accepting both BSD-style and GNU-style checksum files:

```sh
EXPECTED=$(grep -Eo '[[:xdigit:]]{64}' vtballoon_stats.ko.sha256 | head -1)
ACTUAL=$(sha256 -q vtballoon_stats.ko)

if [ -n "$EXPECTED" ] && [ "$ACTUAL" = "$EXPECTED" ]; then
    echo "SHA-256 OK"
else
    echo "SHA-256 FAILED"
    exit 1
fi
```

Do not continue when the values differ or the checksum file does not contain a valid digest.

## 7. Run the installer

```sh
cd /root/vtballoon-install
./install-balloon.sh
```

Read every warning printed by the installer. Save the complete output for troubleshooting.

Example:

```sh
./install-balloon.sh 2>&1 | tee /root/vtballoon-install/install.log
```

## 8. Verify the loaded module

```sh
kldstat | grep -i vtballoon
```

Also check the system log:

```sh
dmesg | tail -100
```

Look for errors such as:

- version mismatch;
- undefined symbol;
- module already loaded;
- device attach failure;
- interrupt or virtqueue errors;
- kernel panic.

## 9. Validate from Proxmox VE

Open the QEMU monitor:

```sh
qm monitor <VMID>
```

Check the polling interval:

```text
qom-get /machine/peripheral/balloon0 guest-stats-polling-interval
```

For testing, set it to two seconds if necessary:

```text
qom-set /machine/peripheral/balloon0 guest-stats-polling-interval 2
```

Read statistics twice, waiting a few seconds between commands:

```text
qom-get /machine/peripheral/balloon0 guest-stats
```

The `last-update` value should change and supported statistics should contain valid values.

## 10. Reboot validation

Only reboot after confirming that the recovery procedure in `RECOVERY.md` is understood.

```sh
reboot
```

After boot:

```sh
kldstat | grep -i vtballoon
```

Repeat the QEMU monitor validation.

## After a pfSense update

Assume the module is incompatible until proven otherwise.

Before updating pfSense:

1. disable automatic loading of the module;
2. reboot and confirm pfSense starts normally;
3. perform the pfSense update;
4. obtain a module compiled for the new exact kernel;
5. repeat the installation and test process.
