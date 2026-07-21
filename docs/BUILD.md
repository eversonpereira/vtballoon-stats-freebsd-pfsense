# Build guide

`vtballoon_stats.ko` is a FreeBSD kernel module. It must be built against a source tree and kernel build environment that match the exact target pfSense release and kernel ABI.

A module built against a different FreeBSD branch, kernel configuration, compiler environment or ABI may fail to load or may crash the system.

## Build principles

For every published binary, record:

- pfSense CE version;
- output of `uname -a` and `uname -K` on the target;
- source repository and exact commit;
- compiler version;
- architecture;
- build host version;
- source file SHA-256;
- module SHA-256;
- test environment and result.

## Required source layout

The repository stores the version-specific source files in:

```text
src/pfsense-2.7.2/vtballoon_stats.c
src/pfsense-2.8.1/vtballoon_stats.c
```

Do not assume these files are interchangeable. Compare them before attempting to consolidate the source tree.

## Example module Makefile

A minimal FreeBSD kernel module Makefile commonly has this form:

```make
KMOD=vtballoon_stats
SRCS=vtballoon_stats.c

.include <bsd.kmod.mk>
```

The actual module may require additional source files, include paths, generated interface files or kernel options. Use the Makefile that was validated for the target source tree.

## Example build workspace

```sh
mkdir -p /root/build-vtballoon
cd /root/build-vtballoon
cp /path/to/vtballoon_stats.c .
cp /path/to/Makefile .
make clean
make
```

Expected artifacts commonly include:

```text
vtballoon_stats.o
vtballoon_stats.ko
```

The `.o` file is an intermediate artifact and should not be published.

## Kernel and source matching

Capture target information inside pfSense:

```sh
cat /etc/version
uname -a
uname -K
uname -m
```

Capture build information:

```sh
freebsd-version -kru 2>/dev/null || true
cc --version
make --version 2>/dev/null || true
git rev-parse HEAD
```

The source revision used to build the module must be stated in the release notes.

## Clean build requirement

Before producing a release binary:

```sh
make clean
rm -f vtballoon_stats.ko vtballoon_stats.o
make
```

Do not publish a module left over from an earlier source revision.

## Generate checksums

On FreeBSD/pfSense:

```sh
sha256 vtballoon_stats.ko > vtballoon_stats.ko.sha256
sha256 vtballoon_stats.c > vtballoon_stats.c.sha256
```

On Linux:

```sh
sha256sum vtballoon_stats.ko > vtballoon_stats.ko.sha256
sha256sum vtballoon_stats.c > vtballoon_stats.c.sha256
```

Make sure the filename stored inside the checksum file matches the released filename.

## Recommended release filenames

```text
vtballoon_stats-pfsense-ce-2.7.2-amd64.ko
vtballoon_stats-pfsense-ce-2.7.2-amd64.ko.sha256
vtballoon_stats-pfsense-ce-2.8.1-amd64.ko
vtballoon_stats-pfsense-ce-2.8.1-amd64.ko.sha256
```

Versioned filenames reduce the risk of installing a module on the wrong guest.

## Reproducibility notes

For a reproducible or auditable build, publish:

- exact source commit;
- complete Makefile;
- toolchain version;
- build commands;
- any local patch files;
- source and output hashes;
- whether the build occurred inside pfSense, FreeBSD, a jail, a VM, or another environment.

## Validation before release

A binary is not ready for publication until it passes the procedure in `TESTING.md` on the exact stated pfSense version.
