# OrgAsm Repository

This repository contains the OrgAsm Sprinter/Z80 assembler source.
`README`, `README.eng`, `HISTORY`, and `docs/` are user-facing distribution
files. Build and repository maintenance notes live here.

## Build Requirements

- `sjasmplus`
- `mtools`, `zip`, and `iconv` for distribution artifacts

## Build Targets

```sh
make
```

Builds the Sprinter executable:

```text
out/orgasm.exe
```

The build first creates the two runtime blobs:

```text
out/win0.bin
out/win1.bin
```

`orgasm.asm`, `win1_rt.asm`, and `overlay.asm` are assembled as one sjasmplus
project with `ORGASM_HOST_BUILD` defined. `win0.bin`
contains the compiler code page loaded at `#0180`; `win1.bin` contains the
resident runtime/data page loaded at `#4000`.

Finally `orgload.asm` builds the Sprinter EXE with a 512-byte DSS PRELOAD
header. At runtime the stage-1 loader runs at `#8100` while DSS still owns
win0, allocates one page for win0 code and one page for win1 runtime/data,
streams `win0.bin` and `win1.bin` from the EXE, writes boot parameters and the
command-line handoff to P0, maps P0/P1, and jumps to the compiler entry at
`#0180`.

```sh
make unpacked
```

Builds a compatibility copy:

```text
out/orgunpk.exe
```

The current WIN0 runtime no longer has separate packed/unpacked loader modes,
so this target writes the same executable image as `out/orgasm.exe`.

Target-side self-hosting reuses the regular `orgasm.asm` and `orgload.asm`
sources via OrgAsm command-line defines (`-DNAME[=value]` / `/DNAME[=value]`),
so no wrapper files are needed. `SELFBLD.BAT` runs the two steps:

```
..\ORGASM.EXE orgasm.asm /N /L=ORGSELF.ERR -DORGASM_SELF_BUILD
..\ORGASM.EXE orgload.asm /N /L=ORGLDUP.ERR -DORGASM_SELF_BUILD
```

The first call writes `OUT\WIN0.BIN` and `OUT\WIN1.BIN`; the second assembles
those into `OUT\ORGASM.EXE`.

```sh
make dist
```

Builds the packed executable and writes:

```text
distr/orgasm.img
distr/orgasm.zip
```

The floppy image does not include `DOCS/`. The zip distribution includes
CP866-converted user documentation under `DOCS/`.

## Memory Layout

OrgAsm now owns win0 for compiler code. The loader writes boot parameters to
P0:`#0040`, copies the DSS PSP command line to P0:`#0080`, maps P0 into win0
and P1 into win1, then jumps to `#0180`. Startup copies the command line into
win1 at `#4000`, installs RST vector stubs in P0, and switches the stack to
win1 near `#7FF0`.

The resident runtime/data page at `#4000..#7FFF` contains RST trampoline
bodies, page-table variables, mutable compiler state, the command-line buffers,
and all strings/buffers passed directly to DSS/BIOS. The trampolines swap only
win0 to the DSS page for `RST #08/#10/#30/#38`; win1, win2, and win3 stay mapped
as OrgAsm left them. The old `overlay.asm` routines are currently folded into
win1, so win2 is again available as a bank-switched compiler data window
starting at `#8000`.

Current core layout should be checked with a symbol build when memory-sensitive
changes are made:

```sh
sjasmplus -DORGASM_HOST_BUILD --sym=/tmp/orgasm.sym orgasm.asm
```

Important symbols:

```text
Start       #0180
Win0End     below #4000
Win1Start   #4000
CoreEnd     below #7FF0
ComBuffer   in win1
TabLabel    #8000
```

## Notes

Do not try to run `ORGASM.EXE` locally. It is a Sprinter/DSS binary. Build
`distr/orgasm.img` and test it on the target Sprinter environment or emulator.
