# Troubleshooting

## Module reports `Exec format error`

Likely causes:

- module built for another FreeBSD/pfSense version;
- architecture mismatch;
- kernel ABI mismatch;
- damaged or incomplete module file.

Collect:

```sh
cat /etc/version
uname -a
uname -K
uname -m
sha256 vtballoon_stats.ko
```

Use only a binary built for the exact target.

## Undefined symbols while loading

The module was probably built against a different source tree, kernel configuration or ABI.

Do not try to work around undefined kernel symbols with copied libraries. Rebuild the module against the correct source and kernel environment.

## Module loads but `last-update` does not change

Check the QEMU polling interval:

```text
qom-get /machine/peripheral/balloon0 guest-stats-polling-interval
```

Enable polling for testing:

```text
qom-set /machine/peripheral/balloon0 guest-stats-polling-interval 2
```

Then query statistics repeatedly:

```text
qom-get /machine/peripheral/balloon0 guest-stats
```

Also confirm the expected module is loaded:

```sh
kldstat | grep -i vtballoon
```

## `balloon0` path not found

Confirm the VM has the balloon device:

```sh
qm config <VMID> | grep -i balloon
qm showcmd <VMID> --pretty | grep -i balloon
```

The QOM path can differ when the QEMU device ID differs. Inspect the VM command line or QOM tree instead of assuming `balloon0`.

## Some statistics remain `18446744073709551615`

This value normally indicates that a field is unavailable or unsupported. The module does not guarantee that every possible VirtIO balloon statistic is implemented by every guest kernel.

The primary success indicators are:

- `last-update` refreshes;
- supported fields contain realistic values;
- the hypervisor receives statistics without repeated errors.

## Duplicate or conflicting balloon driver

Do not load multiple drivers intended to attach to the same VirtIO balloon device unless the design explicitly supports it.

Check:

```sh
kldstat | grep -i balloon
dmesg | grep -i balloon
```

If two drivers compete for the same device, disable the custom module and reboot using `RECOVERY.md`.

## System panics or reboots

Stop testing on production systems.

Preserve:

- console output or screenshot;
- panic message;
- core dump information when available;
- `dmesg` from the previous boot;
- exact module checksum;
- source commit;
- pfSense and kernel version;
- VM machine type and balloon configuration.

Recover using `RECOVERY.md`.

## Statistics work until pfSense is upgraded

The update probably changed the kernel or ABI. Disable the old module and obtain a build for the new exact pfSense version.

Never copy the old `.ko` into the upgraded system without rebuilding and testing it.

## Installer fails checksum verification

Do not bypass the check.

Possible causes:

- wrong module and checksum pair;
- file renamed without updating the checksum file;
- incomplete download;
- modified or corrupted binary;
- checksum file created using another filename.

Download the files again from the official project release and verify them manually.
