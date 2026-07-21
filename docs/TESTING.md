# Testing guide

This document defines the minimum validation expected before a `vtballoon_stats.ko` binary is published or installed in production.

## Test environment record

Record the following before testing:

```text
pfSense CE version:
uname -a:
uname -K:
Architecture:
Proxmox VE version:
QEMU version:
VM machine type:
VMID:
Configured RAM:
Minimum balloon memory:
qemu-guest-agent status:
Module SHA-256:
Source commit:
```

## 1. Baseline before installation

Inside pfSense:

```sh
cat /etc/version
uname -a
uname -K
kldstat
```

On the Proxmox VE host:

```sh
qm config <VMID>
qm showcmd <VMID> --pretty | grep -i balloon
```

Open the QEMU monitor:

```sh
qm monitor <VMID>
```

Capture the baseline:

```text
qom-get /machine/peripheral/balloon0 guest-stats-polling-interval
qom-get /machine/peripheral/balloon0 guest-stats
```

Save the output.

## 2. Load test

Install or load the module according to `INSTALL.md`.

Inside pfSense:

```sh
kldstat | grep -i vtballoon
dmesg | tail -100
```

Pass criteria:

- the module loads without undefined symbols;
- no kernel panic occurs;
- no repeated interrupt or virtqueue errors appear;
- networking and pfSense services remain operational.

## 3. Statistics refresh test

In the QEMU monitor, check polling:

```text
qom-get /machine/peripheral/balloon0 guest-stats-polling-interval
```

Enable a two-second interval when needed:

```text
qom-set /machine/peripheral/balloon0 guest-stats-polling-interval 2
```

Collect at least three samples:

```text
qom-get /machine/peripheral/balloon0 guest-stats
```

Wait two to five seconds between samples.

Pass criteria:

- `last-update` changes between samples;
- supported fields show plausible byte or counter values;
- supported fields are not permanently equal to `18446744073709551615`;
- QEMU monitor commands complete without timeout.

The value `18446744073709551615` is the unsigned 64-bit maximum and is commonly used to represent an unavailable statistic. Not every field is guaranteed to be supported.

## 4. Memory activity test

Generate controlled memory activity inside a non-production test guest. Use tools already available in the system and avoid exhausting all guest memory.

Observe whether free, available and cache-related statistics change in the expected direction.

Do not use an uncontrolled memory exhaustion test on a production firewall.

## 5. Network and firewall regression test

Verify at minimum:

- LAN and WAN interfaces remain up;
- routing is functional;
- DNS resolution works;
- firewall rules continue to pass expected traffic;
- VPN services continue operating when configured;
- the pfSense web interface and SSH remain reachable;
- packet loss and latency remain normal.

## 6. Reboot test

After confirming the recovery procedure:

```sh
reboot
```

After boot:

```sh
kldstat | grep -i vtballoon
dmesg | tail -100
```

Repeat the guest statistics test.

Pass criteria:

- pfSense boots normally;
- the module loads once;
- interfaces attach normally;
- `last-update` continues refreshing;
- no recurring kernel errors are logged.

## 7. Extended stability test

For a candidate release, run the guest for an extended period under normal traffic.

Monitor:

- kernel logs;
- memory usage;
- interface errors;
- packet loss;
- VM resets;
- QEMU or Proxmox task logs;
- guest statistics refresh consistency.

A release should state the duration and workload of its longest successful test.

## 8. Uninstall test

Follow `RECOVERY.md` to disable and remove the module, then reboot.

Pass criteria:

- pfSense starts normally without the custom module;
- the loader configuration contains no stale entry;
- no unrelated files were removed;
- the original system state can be restored.

## Test report template

```text
Result: PASS / FAIL
pfSense version:
Kernel ABI:
Module SHA-256:
Proxmox VE version:
Machine type:
Polling interval:
last-update refreshed: yes/no
Valid memory fields: yes/no
Reboot test: pass/fail
Uninstall test: pass/fail
Test duration:
Known warnings:
Tester:
Date:
```
