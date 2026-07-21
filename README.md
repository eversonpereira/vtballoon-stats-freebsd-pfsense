# vtballoon_stats for pfSense CE

Unofficial community kernel module that adds VirtIO Balloon guest memory statistics to supported pfSense CE virtual machines running on QEMU/KVM, including Proxmox VE.

The module allows the hypervisor to obtain values such as available memory, free memory, cached memory, swap counters and the guest statistics update timestamp.

> [!WARNING]
> This project is not affiliated with, maintained by, or supported by Netgate, pfSense, FreeBSD, QEMU, or Proxmox Server Solutions GmbH. A third-party kernel module can prevent a firewall from booting. Test through the VM console and keep a recoverable backup.

## Problem addressed

Without guest statistics support, QEMU may return unavailable values such as `18446744073709551615`, and `last-update` may remain unchanged. The `vtballoon_stats.ko` module implements the guest statistics virtqueue used by QEMU/KVM.

This project:

- reports VirtIO Balloon guest memory statistics;
- allows QEMU and Proxmox VE to refresh `guest-stats`;
- does not replace `qemu-guest-agent`;
- does not itself guarantee dynamic memory ballooning;
- requires a binary built for the exact target kernel ABI.

## Supported builds

| pfSense CE | Architecture | Required `uname -K` | Status |
|---|---:|---:|---|
| 2.7.2 | amd64 | See the installer and release notes for this build | Community / legacy |
| 2.8.1 | amd64 | `1500029` | Community build |

The 2.8.1 installer accepts `/etc/version` beginning with `2.8.1` and requires `uname -K` to be exactly `1500029`. It refuses installation when either check fails.

Do not use a module from one pfSense version on another version.

## Repository layout

```text
.
├── README.md
├── LICENSE
├── CHANGELOG.md
├── src/
│   ├── pfsense-2.7.2/
│   │   └── vtballoon_stats.c
│   └── pfsense-2.8.1/
│       └── vtballoon_stats.c
├── scripts/
│   ├── pfsense-2.7.2/
│   │   └── install-balloon.sh
│   └── pfsense-2.8.1/
│       └── install-balloon.sh
├── releases/
│   ├── pfsense-2.7.2/
│   │   ├── vtballoon_stats.ko
│   │   └── vtballoon_stats.ko.sha256
│   └── pfsense-2.8.1/
│       ├── vtballoon_stats.ko
│       └── vtballoon_stats.ko.sha256
└── docs/
    ├── INSTALL.md
    ├── BUILD.md
    ├── TESTING.md
    ├── RECOVERY.md
    ├── TROUBLESHOOTING.md
    └── RELEASE.md
```

## What the 2.8.1 installer does

The installer performs the following operations:

1. Requires execution as `root`.
2. Accepts no argument or the single argument `--reboot`.
3. Requires `uname -K` to equal `1500029`.
4. Requires `/etc/version` to begin with `2.8.1`.
5. Downloads the module and its `.sha256` file with `fetch`.
6. Extracts the first valid 64-character hexadecimal digest from the checksum file.
7. Verifies the downloaded module with `sha256 -q`.
8. Confirms that the file appears to be an ELF 64-bit relocatable amd64 object.
9. Installs the module as `/boot/modules/vtballoon_stats.ko`, owned by `root:wheel`, mode `0555`.
10. Backs up an existing `/boot/loader.conf.local` to a timestamped file.
11. Removes existing `vtballoon_stats_load=` entries and any `kernel="kernel.vtballoon"` entry from `/boot/loader.conf.local`.
12. Appends `vtballoon_stats_load="YES"`.
13. Verifies the installed module checksum again.
14. Does not run `kldload`; normally a reboot is required.
15. Reboots immediately only when called with `--reboot`.

## Requirements before installation

- pfSense CE version and kernel ABI matching the selected build;
- `amd64` guest architecture;
- VirtIO Balloon device configured in the VM;
- Proxmox or other out-of-band console access;
- current pfSense configuration backup;
- VM backup or snapshot according to your recovery policy;
- outbound HTTPS access from pfSense to GitHub when using the downloader;
- commands `fetch`, `sha256`, `file`, `awk`, `install`, `kldstat`, and standard FreeBSD userland tools.

## Recommended installation using an immutable tag

For a public release, use a tag rather than the mutable `main` branch. Replace `<TAG>` with the published project tag:

```sh
TAG='<TAG>'
BASE_URL="https://raw.githubusercontent.com/eversonpereira/vtballoon-stats-freebsd-pfsense/${TAG}"

fetch -o /root/install-balloon.sh \
  "${BASE_URL}/scripts/pfsense-2.8.1/install-balloon.sh"

chmod 700 /root/install-balloon.sh
less /root/install-balloon.sh

BASE_URL="${BASE_URL}" /bin/sh /root/install-balloon.sh
```

To install and reboot immediately after all checks succeed:

```sh
BASE_URL="${BASE_URL}" /bin/sh /root/install-balloon.sh --reboot
```

Do not use `--reboot` for the first installation unless the VM console is already open and the recovery procedure has been reviewed.

The current script expects `BASE_URL` to point to the **repository root or tag root**, not directly to the `.ko` file. It appends `/releases/pfsense-2.8.1/vtballoon_stats.ko` automatically.

See [Installation](docs/INSTALL.md) for the complete procedure.

## Verification inside pfSense

After reboot:

```sh
kldstat | grep -i vtballoon_stats
sha256 -q /boot/modules/vtballoon_stats.ko
grep -n 'vtballoon_stats\|kernel="kernel\.vtballoon"' /boot/loader.conf.local
```

Expected loader entry:

```text
vtballoon_stats_load="YES"
```

## Verification from Proxmox VE

Confirm the device:

```sh
qm showcmd <VMID> --pretty | grep -i balloon
```

Open the QEMU monitor:

```sh
qm monitor <VMID>
```

Check and, if necessary, enable polling:

```text
qom-get /machine/peripheral/balloon0 guest-stats-polling-interval
qom-set /machine/peripheral/balloon0 guest-stats-polling-interval 2
```

Read statistics at least twice:

```text
qom-get /machine/peripheral/balloon0 guest-stats
```

Expected result:

- `last-update` changes between samples;
- supported fields contain plausible values;
- supported fields do not remain permanently at `18446744073709551615`.

## Uninstall

The installer has no uninstall option. To remove the module safely:

1. remove `vtballoon_stats_load="YES"` from `/boot/loader.conf.local`;
2. move `/boot/modules/vtballoon_stats.ko` out of `/boot/modules`;
3. reboot;
4. confirm the custom module is absent from `kldstat`.

See [Recovery and uninstall](docs/RECOVERY.md).

## Upgrade warning

Before upgrading pfSense, disable the module and reboot without it. A pfSense update can change the kernel ABI and make the existing `.ko` unsafe or unloadable.

## Security note

A checksum downloaded from the same mutable branch as the binary detects accidental corruption, but does not protect against both files being replaced together. Public releases should use immutable Git tags or GitHub Release assets, and preferably signed checksum metadata.

## Documentation

- [Installation](docs/INSTALL.md)
- [Build](docs/BUILD.md)
- [Testing](docs/TESTING.md)
- [Recovery and uninstall](docs/RECOVERY.md)
- [Troubleshooting](docs/TROUBLESHOOTING.md)
- [Release process](docs/RELEASE.md)

## Reporting issues

Include:

```text
pfSense version:
uname -a:
uname -K:
uname -m:
Module SHA-256:
Proxmox VE version:
VM machine type:
Balloon configuration:
kldstat output:
dmesg balloon-related output:
QEMU guest-stats output:
Installer output:
```

Remove credentials, public IP addresses, customer names and other sensitive data.

## License

BSD 2-Clause License. See [LICENSE](LICENSE). Original third-party copyright and license headers inside source files must be preserved.

---

## Resumo em português

O instalador da versão 2.8.1 valida o pfSense, exige `uname -K=1500029`, baixa o módulo e o checksum, verifica ambos, instala o arquivo em `/boot/modules`, altera `/boot/loader.conf.local` e requer reinicialização. Use uma tag imutável, mantenha acesso ao console e nunca reutilize o módulo após atualização do kernel sem nova compilação e teste.
