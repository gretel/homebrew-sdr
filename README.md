# homebrew-sdr

Homebrew tap to keg off additional formulae related to [SDR](https://en.wikipedia.org/wiki/Software-defined_radio).

## Tap

```bash
brew tap gretel/sdr
```

Formulae are then available as `gretel/sdr/<formula>`.

## Drop-in replacement policy

Every formula in this tap is intended as a drop-in replacement for
its homebrew-core or `pothosware/pothos` counterpart. Same formula
names, same install layout (headers, libs, `.pc`, `.cmake`), same
plugin paths — so existing consumers (GNU Radio, SoapySDR utils,
SDRangel) keep working without reconfiguration.

Where two kegs would collide, the replacement is declared with
`conflicts_with` so `brew` refuses cleanly instead of failing at
link time. Switching between stock and this tap therefore looks
like:

```bash
brew uninstall <stock>; brew install gretel/sdr/<replacement>
```

**RPATH caveat:** consumers of `libuhd` (e.g. `soapyuhd`,
`gnuradio`) bake the absolute Cellar path of the keg they were
built against into their RPATH. Two formulae cannot share a Cellar
directory (`Cellar/uhd/...` vs `Cellar/uhd-oc/...`), so switching
between `uhd` and `uhd-oc` requires reinstalling every consumer:

```bash
brew reinstall gretel/sdr/soapyuhd gnuradio
```

## Formulae

Each entry below lists the exact upstream pin (tag or commit). For
fork-tracked formulae the gretel fork is the canonical install
source and the original upstream is noted for reference.

### [`libiio`](https://github.com/analogdevicesinc/libiio) — 1.0.0

**Pinned:** [`analogdevicesinc/libiio` v1.0.0](https://github.com/analogdevicesinc/libiio/releases/tag/v1.0.0)

Analog Devices' C library for reading and writing Linux IIO
(Industrial I/O) devices: ADCs, DACs, sensors, and RF transceivers
that expose themselves through the kernel IIO subsystem. The
foundation for talking to any ADI hardware from userspace — over
USB, over the network, or against a local sysfs tree. Installs the
v0.x compatibility library for existing v0-API consumers.

### [`libiio-v0-headers`](https://github.com/analogdevicesinc/libiio) — 0.26

**Pinned:** [`analogdevicesinc/libiio` v0.26](https://github.com/analogdevicesinc/libiio/releases/tag/v0.26)

libiio v0.x C headers (`include/iio.h`) for consumers that still
compile against the v0 API and link the v1.0 compatibility library.

### [`libad9361-iio`](https://github.com/analogdevicesinc/libad9361-iio) — 0.4.0+git.20261023

**Pinned:** [`analogdevicesinc/libad9361-iio` main @ 7d8e7ca](https://github.com/analogdevicesinc/libad9361-iio/commit/7d8e7cadd07636cafb7a87d6bcdcc4dd4fcca9b3)

The main branch carries the libiio v1.0 port (the v0.4.0 tag targets
libiio v0.26).

*Depends on: `libiio`*

Helper library on top of `libiio` for the AD9361 — the wideband RF
transceiver chip inside the ADALM-PLUTO SDR and many AD9361
development boards. Handles baseband rate setup, filter
programming, and other AD9361-specific configuration that plain
`libiio` can't do.

### [`uhd-oc`](https://github.com/EttusResearch/uhd) — 4.11.0.0-oc

**Pinned:**
[`EttusResearch/uhd` v4.11.0.0](https://github.com/EttusResearch/uhd/releases/tag/v4.11.0.0)
+ overclock patch from
[`MothMaux/uhd-oc` @ 83d6440](https://github.com/MothMaux/uhd-oc/commit/83d6440)

Ettus UHD — the driver suite for USRP radios — patched to raise
the internal AD9361 clock ceiling from 61.44 MS/s to 122.88 MS/s.
Used with B200, B210, and B220 devices to push beyond the
officially supported sample rates. The overclock patch is applied
at build time; no FPGA or firmware changes.

**Conflicts with the stock `uhd` formula** — you must
`brew uninstall uhd` first.

### [`soapyplutopapr`](https://github.com/gretel/SoapyPlutoPAPR) — 0.2.2+git.20260610

**Pinned:**
[`gretel/SoapyPlutoPAPR` @ d48d4b9](https://github.com/gretel/SoapyPlutoPAPR/commit/d48d4b91ec49e5a4cebfe682df3dc85de84c03c3)
on branch [`feat-setts`](https://github.com/gretel/SoapyPlutoPAPR/tree/feat-setts)
(fork of [`F5OEO/SoapyPlutoPAPR`](https://github.com/F5OEO/SoapyPlutoPAPR), synced with
[`pothosware/SoapyPlutoSDR`](https://github.com/pothosware/SoapyPlutoSDR) master @ fa4b7b0 + feat-setts @ e80d3c6)

*Depends on: `libiio`, `libad9361-iio`*

The `feat-setts` branch carries the full set of fixes: pothosware
master (#76, #77), feat-setts (settings API, CS12, MTU adaptation,
streaming improvements), F5OEO upstream (BB-rate ordering fix),
and `tezuka` driver key. No inreplace patches needed.

### [`soapyuhd`](https://github.com/pothosware/SoapyUHD) — 0.4.2

**Pinned:**
[`pothosware/SoapyUHD` @ fd3df58](https://github.com/pothosware/SoapyUHD/commit/fd3df587c84c5ba250741f7633672de17d7e95bf)
(default), [`gretel/SoapyUHD` dev](https://github.com/gretel/SoapyUHD/tree/dev)
(`--HEAD`)

*Depends on: `uhd-oc` (or stock `uhd`)*

SoapySDR plugin that exposes UHD/USRP devices to any SoapySDR
consumer (GNU Radio, CubicSDR, SDRangel). Works with either stock
`uhd` or `gretel/sdr/uhd-oc` — install whichever first.

Default install is pothosware upstream master pinned by SHA (post-0.4.2,
C++17, Boost-free, UHD 4.11 support). `--HEAD` is the gretel fork
(C++20, target-scoped CMake, post-
[gretel `76f6923`](https://github.com/gretel/SoapyUHD/commit/76f6923f4a2f3d1c92171d03b2b2b81022b35185)
hot-path channel-count cache).

### [`debloat`](https://github.com/gretel/homebrew-sdr) — 1.0.0

Disables unnecessary macOS system daemons via a LaunchDaemon that
re-applies `launchctl disable` at boot and hourly (works with SIP
enabled). See `debloat.sh` for the service list.
