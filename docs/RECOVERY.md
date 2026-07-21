# Recovery and uninstall guide

Keep this guide available outside the pfSense virtual machine before enabling the module at boot.

## Recovery priorities

1. Preserve console access.
2. Prevent the custom module from loading.
3. Boot pfSense with the original kernel configuration.
4. Remove or correct the persistent loader entry.
5. Restore networking and verify the firewall.

## Normal uninstall while pfSense is running

First identify the module:

```sh
kldstat | grep -i vtballoon
```

Review the installation script to determine which files and loader entries it created.

Disable automatic loading before deleting the module. Common locations that may have been changed include:

```text
/boot/loader.conf
/boot/loader.conf.local
/boot/modules/
/boot/kernel/
```

Do not edit or delete files until their purpose is confirmed.

If the module was configured through a loader variable such as:

```text
vtballoon_stats_load="YES"
```

remove or comment out that line.

A loaded kernel module may be in use. A controlled reboot after disabling automatic loading is safer than forcing an unload on a production firewall.

When an unload is supported and safe in the test environment, the command is typically:

```sh
kldunload vtballoon_stats
```

If the command reports that the module is busy, do not force it. Disable loading and reboot instead.

## Boot fails after enabling the module

Use the Proxmox VE console.

At the FreeBSD loader prompt, prevent the module from loading for that boot. If the persistent variable is named `vtballoon_stats_load`, use:

```text
unset vtballoon_stats_load
boot
```

The exact variable must match the entry created by the installer.

If the normal boot menu offers a loader prompt, use it. Do not run unrelated loader commands unless you understand their effect.

## Single-user recovery

When pfSense can boot into single-user mode:

1. Start single-user mode from the boot menu.
2. Remount the root filesystem read-write if necessary:

```sh
mount -uw /
```

3. Inspect loader configuration:

```sh
grep -R "vtballoon_stats" /boot/loader.conf /boot/loader.conf.local 2>/dev/null
```

4. Edit the affected file and remove or comment out the module loading line.
5. Move the custom module out of the loader path rather than deleting it immediately:

```sh
mkdir -p /root/vtballoon-disabled
mv /boot/modules/vtballoon_stats.ko /root/vtballoon-disabled/ 2>/dev/null || true
```

The actual module path may be different. Confirm it before moving the file.

6. Reboot:

```sh
reboot
```

## Restore from snapshot or backup

Use a VM snapshot only when the operational impact is understood. Reverting a firewall snapshot can restore outdated configuration, certificates, DHCP leases, VPN state or logs.

For critical environments, compare the current pfSense configuration backup with the snapshot timestamp before reverting.

## Post-recovery validation

After pfSense starts without the module:

```sh
kldstat | grep -i vtballoon
```

No custom module entry should be returned.

Verify:

- WAN and LAN interfaces;
- default route;
- DNS resolution;
- firewall rules;
- VPN services;
- web interface access;
- packet forwarding;
- system logs.

## Information to preserve for debugging

Before removing evidence, save:

```sh
cat /etc/version
uname -a
uname -K
kldstat
dmesg
```

Also save the Proxmox VE task log, VM configuration and QEMU monitor output.
