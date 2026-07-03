# OrgAsm sjasmplus Compatibility Plan

This file tracks the staged work needed to add practical sjasmplus source compatibility to OrgAsm. Mark items as complete as they are implemented and verified.

## Priority 1: Resident Memory Relief

- [x] Move fatal DSS error handling (`Error`, `ErrorDSS`, `ErrorDSS1`) out of resident win1 into the win2 overlay page.
- [x] Move startup/exit memory service code (`MemInfoTotal`, `MemInfoFree`, `FrMem*`) out of resident win1 into the win2 overlay page.
- [x] Split win2 overlay implementation into `overlay.asm` and resolve overlay entry labels directly from the shared project assembly, without a fixed `jp` table at `OverlayStart`.
- [x] Move remaining text resources that can be addressed outside hot parser paths:
  startup/load/save/include/continue/scanning/pause/abort messages, memory totals, error-count
  summary, and compile-time summary now live in the win2 overlay; resident code prints overlay
  strings through one shared wrapper.
- [ ] Analyze risks for moving final output code (`SaveOutF`, `CreateSub`, `SaveDirectiveFiles`, `SaveRangeFile`, `ClampSaveLen`), `/L` error-log code (`OpenErrLog`, `WriteErrLog`, `CloseErrLog`, `MakeDefaultErrName`, `ErrGetFileName`), include path helpers (`SaveCurPath`, `RestoreCurPath`, `CurSpec`), selected `LoadFile` parts, and remaining UI/formatting helpers (`Hex2Dec`, hot progress-line printing).

## Priority 2: Correct Relative Branch Expressions

- [ ] Fix OrgAsm expression handling for `JR`/`DJNZ` operands, including both current-program-counter forms (`jr $+3`, `jr z,$+5`, `jr $-4`) and ordinary label expressions (`jr z,NumHex1`). The self-hosting failure shows the common relative-offset path is wrong, not only the `$` token. This must be fixed in the calculator/PC accounting and `_jrdjnz` range calculation instead of masking failures by rewriting sources to labels or absolute `JP`. Add regression examples that prove `$+N`/`$-N` and label targets are calculated relative to the Z80 displacement base (`PC+2`).
  - Added `examples/RELJMP` to exercise `$+N`, `$-N`, forward/backward label targets, `DJNZ`, and regular `$` expressions such as `ld ($+5),a`.
  - `_jrdjnz` now performs range validation only on pass 2, after labels and PC accounting are stable. It reads the saved relative operand from the correct operand slot (`JR` uses operand 1, conditional `JR` uses operand 2, `DJNZ` uses operand 1); `$+N`/`$-N` use a local decimal displacement parser, while label operands support direct label targets and short decimal `Label+N`/`Label-N` offsets.

## Stage 1: Documentation Baseline

- [x] Create `docs/ru/` and `docs/en/` for the full OrgAsm manual.
- [x] Use `README` and `README.eng` as source material, but verify all behavior against the current assembler before copying it into the manual.
- [x] Document the current implemented assembler before adding new compatibility features:
  - command-line usage and options
  - legacy output modes, including `/E` and `/L`
  - diagnostics and error log behavior
  - supported directives
  - expressions
  - labels and local labels
  - `INCLUDE` and `INCBIN`
  - examples
  - build, image, and distribution workflow
- [x] Keep README files concise after the full manual exists, with links or pointers to the complete documentation.
- [x] Require every new feature or compatibility addition to update both Russian and English docs in the same change set.
- [x] Store source documentation as UTF-8 in the repository, then convert it to CP866 when copying into the distribution archive.
- [x] Copy documentation into the distribution archive under `DOCS/`, but do not include `DOCS/` in the floppy image.
- [x] Add documentation review to the verification checklist for each completed stage.

## Stage 2: Source-Driven Output Minimum

- [x] Add `SAVE` and `SAVEBIN` directives compatible with the common sjasmplus form:
  - `SAVEBIN "file.bin", start, size`
  - `SAVE "file.bin", start, size`
- [x] Add `OUTPUT "file.bin"` / `OUTEND` as a deferred range output form.
- [x] Defer `SAVE`/`SAVEBIN` writes until assembly succeeds, so failed builds do not leave partial output files.
- [x] Clamp directive output ranges to generated object code, so oversized lengths do not save stale memory or directory data.
- [x] Add a source-driven output mode that disables the implicit command-line output file and writes only files requested by `SAVE`/`SAVEBIN`.
- [x] Add a command-line switch for source-driven output mode, for example `/N`, and document that `/E` remains only for the legacy implicit EXE output path.
- [x] Add data directive aliases used by sjasmplus/TASM-style sources:
  - `BYTE` as `DB`
  - `WORD` as `DW`
  - `BLOCK size[,fill]` as `DS size[,fill]`
- [x] Add ASM examples that verify `SAVE`/`SAVEBIN`, `OUTPUT`/`OUTEND`, source-driven output, and the new data directive aliases.
- [x] Update `orgasm.asm` or add a small compatibility include so OrgAsm can emit executable images explicitly.
- [x] Add sjasmplus-compatible command-line defines so OrgAsm can build conditional sources without wrapper files during self-hosting:
  - [x] accept `-DNAME` and `/DNAME` as command-line defines with value `1`;
  - [x] accept `-DNAME=value` and `/DNAME=value` where `value` is stored as the same text/value form used by the existing source-level `DEFINE`;
  - [x] install these symbols before pass 1, before the first source line is parsed, so `IFDEF`, `IFNDEF`, `IF`, and normal expression evaluation see them exactly like source-level `DEFINE`;
  - [x] keep source-level `DEFINE`/`UNDEFINE` behavior unchanged after startup, so a source can intentionally override or remove a command-line define if it already can do that for any other define;
  - [x] duplicate `-DNAME -DNAME` is a fatal error ("Duplicate command-line define") — explicit, no silent override.
  - [x] add `examples/CMDDEF/` with `MAIN.ASM` + `build.bat` exercising 4 scenarios.
  - [x] support the self-build use case: `orgasm orgload.asm /N -DORGASM_SELF_BUILD`. Wrappers `ORGSELF.ASM`/`ORGLDUP.ASM` removed; `savebin` for `OUT\WIN0.BIN`/`OUT\WIN1.BIN`/`OUT\ORGASM.EXE` now lives in `orgasm.asm`/`orgload.asm` under `ifdef ORGASM_SELF_BUILD` blocks.
  - [x] document the option in both manuals.
- [x] Verify OrgAsm-on-OrgAsm assembly: build OrgAsm with sjasmplus, then assemble the same source with OrgAsm and compare binaries. The historical target self-build produced byte-identical `CORE.BIN`/`OVERLAY.BIN` artifacts before the WIN0 runtime migration; re-verify this checkpoint against `WIN0.BIN`/`WIN1.BIN` after target testing.
- [x] Document `SAVE`/`SAVEBIN`, `OUTPUT`/`OUTEND`, `/N`, and data aliases in `docs/` in Russian and English, then update `README`, `README.eng`, and `HISTORY` as summaries/pointers.

## Stage 3: Conditional Compilation

- [x] Implement a preprocessor-level conditional stack before normal line parsing.
- [x] Support `DEFINE name value`.
- [x] Support `UNDEFINE name`.
- [x] Support `IF expr`, `IFN expr`, `IFDEF name`, and `IFNDEF name`.
- [ ] Add symbol-usage conditionals such as `IFUSED label` and `IFNUSED label` after label reference tracking exists.
- [x] Support `ELSEIF expr`, `ELSE`, and `ENDIF`.
- [x] Ensure inactive branches are skipped without parsing labels, mnemonics, or invalid code.
- [x] Support colon-separated conditional directives, for example:
  - `IFNDEF NEW_VERSION : DEFINE NEW_VERSION 1 : ENDIF`
- [x] Add examples/tests for nested conditions beyond line-oriented inactive branch skipping.
- [x] Add an ASM example that verifies the implemented conditional compilation directives.
- [x] Document conditional compilation syntax and examples in `docs/` in Russian and English.

## Stage 4: TASM Source Compatibility Subset

- [x] Add `DISP` and `ENT`, mapping to `PHASE`/`DEPHASE` after checking TASM relocation semantics.
- [x] Add `DUP` and `EDUP` block repetition.
- [x] Add `DEFD`/`DD`/`DWORD` for little-endian 32-bit data.
- [x] Add numeric compatibility where needed, including grouped binary literals such as `%0100'0000`.
- [ ] Review `/Users/dmitry/dev/zx/sprinter/sources/tasm_071/TASM` after each feature and add focused regression examples. `DISP`/`ENT`, `DD`/`DEFD`/`DWORD`, `DUP`/`EDUP`, `OUTPUT`/`OUTEND`, and grouped binary literals are covered by `examples/TASM`.
- [ ] Add ASM examples that verify every new TASM compatibility directive or syntax form.
- [ ] Document every newly supported compatibility directive and numeric format in `docs/` in Russian and English.

## Stage 5: Banked Project Output

- [x] Introduce an output backend boundary so instruction/data emission goes through shared `EmitByte`/`EmitBlock` routines instead of directly assuming one linear output buffer. (`ObjCopy` is the shared instruction/data path; `_incbin` has a dedicated device branch.)
- [x] Keep the existing linear output backend for current single-buffer builds.
- [x] Add a virtual device memory backend with 16K pages suitable for Sprinter-style banked projects.
- [x] Add minimal page mapping directives:
  - `DEVICE SPRINTER[,pages]`
  - `SLOT n|address`
  - `PAGE n`
  - `MMU slot,page[,address]`
- [x] Accept the full sjasmplus `DEVICE` name set so sources with those
  directives assemble. Table-driven `_device` (`DevNameTab` in `d_cmnd.asm`):
  the 16K-page/4-slot families (`ZXSPECTRUM48/128/256/512/1024/2048`,
  `AMSTRADCPC464/6128/PLUS`) enable the banked backend with sjasmplus page
  counts; `ZXSPECTRUM4096/8192` are clamped to the 128-page cap;
  `ZXSPECTRUMNEXT` (8K/8-slot), `NOSLOT64K` (flat 64K) and `NONE` stay
  linear. Regression: `examples/ZX128`. Follow-ups: per-device default
  power-on slot maps, `ZXSPECTRUMNEXT`/`NOSLOT64K` native models, and
  `SAVESNA`/`SAVETAP`/`SAVENEX` are not implemented.
- [x] Make `ORG` in device mode write to the currently mapped virtual page while preserving the visible Z80 address.
- [ ] Extend regular label metadata with page number, keeping `EQU` labels as pure expression values unless an explicit page is provided.
- [ ] Add page-aware expression helpers compatible with sjasmplus where practical:
  - `$$` for current page
  - `$$label` or `PAGEOF(label)` for a label page
- [x] Add `SAVEDEV "file", page, offset, size` for saving virtual memory across page boundaries.
- [x] Ensure `SAVEBIN` in device mode saves from the currently mapped virtual memory, matching sjasmplus-style usage.
- [x] Ensure `OUTPUT`/`OUTEND` in device mode saves through the slot mapping active at `OUTPUT`.
- [x] Ensure `INCBIN` in device mode writes through the virtual memory backend.
- [x] Add regression examples that assemble one source into multiple 16K page `.bin` files.
- [x] Add an ASM example that verifies banked output, page mapping, and multi-file binary saving.
- [x] Document the implemented banked memory model, page mapping, and output directives in `docs/` in Russian and English.

## Stage 6: Symbol Export and Multi-Stage Builds

- [ ] Add `EXPORT label` for explicitly exported symbols.
- [ ] Add a text symbol export format that can be included by another source, for example:
  - `Label: EQU #C123`
  - `Label.PAGE: EQU 3`
- [ ] Add `IMPORT` or document `INCLUDE` usage for exported symbol files.
- [ ] Add a `LABELSLIST "file"` style output for debugger/emulator tooling, including page and address for regular labels.
- [ ] Add safeguards against stale symbol imports where feasible, such as optional source/version comments in generated symbol files.
- [ ] Document that banked single-project assembly is preferred for tightly coupled code, while exported symbols are intended for libraries or staged builds.
- [ ] Add ASM examples that verify exported symbols and imported/generated symbol files.
- [ ] Document export/import workflows and symbol file formats in `docs/` in Russian and English.

## Stage 7: Extended sjasmplus Subset

- [x] Evaluate `OUTPUT`/`OUTEND` support or map it to the new output-range mechanism.
- [x] Add `DISPLAY "text"` as a useful assembly-time diagnostic directive.
- [x] Add remaining useful diagnostics directives if needed: `ASSERT`, `ERROR`, and `WARNING`.
- [x] Split the Sprinter executable into a small EXE loader and a resident OrgAsm core, with packed and unpacked build modes, to reduce low-memory pressure while restoring `MaxLoadFile` to 64.
- [ ] Decide whether `ALIGN` is needed separately from `BLOCK`.
- [ ] Define a deliberate boundary for unsupported sjasmplus features, especially `LUA`, `ENDLUA`, and `INCLUDELUA`.
- [x] Macro support (sjasmplus form). `MACRO name [params] ... ENDM` +
  invocation `name args`. Implemented via in-place body replay (DUP-style jump
  + return at `ENDM`, `MacroJump*`/`MacroRetStk` in orgasm.asm/d_cmnd.asm) with
  a per-line substitution hook (`MacroExpandLine`): parameters replaced by
  argument text, `.`-labels uniquified per call (deterministic per-pass
  `MacroExpandSeq` suffix), `@` literal-escape, `LOCAL` accepted as no-op,
  nesting to 8 levels. Command tokens now accept digits/underscore after the
  first letter (`ScanCmnd` uses `MacroIdChar` + `CapsLetter`), so macro names may
  contain digits (e.g. `Emit3`), max 9 chars. Regression: `examples/MACRO`.
  Follow-ups: MASM label-first form `name MACRO ...` (needs a `ScanString` hook so
  `name` isn't added as a label), real `LOCAL` uniquification for non-`.` names,
  MASM `&`/`%`/`<...>`/`!` operators, macro names longer than 9 chars, and
  macro-body error diagnostics that show the call site.
- [ ] Revisit low-memory workspace pressure before adding more parser features; the loader/core split restored `MaxLoadFile` to 64, but `ComBuffer` and the stack still share the top of the resident core workspace.
- [x] Add ASM examples for every newly supported extended sjasmplus directive.
- [ ] Document the supported sjasmplus subset and explicitly unsupported features in `docs/` in Russian and English.

## Stage 8: Relocatable Object Output (REL)

Goal: emit linker-ready object modules so OrgAsm sources can be linked together with units produced by other toolchains. Target format is the SDCC/ASxxxx text REL accepted by `sdldz80` (the Sprinter SDK linker), because it is text, documented, and pipeline-relevant. MS REL (M80/L80) is out of scope for the first cut.

- [ ] Decide and document the supported REL flavor and its limits (areas, relocation kinds, expression contexts) before implementation; explicitly call out what we do not support.
- [ ] Add a build mode switch (e.g. `/REL` or directive `MODULE name`) that selects relocatable output instead of absolute `SAVE`/`SAVEBIN`/EXE flow. In REL mode, `ORG` and the implicit output are disabled or redefined.
- [ ] Add symbol visibility directives:
  - `PUBLIC name` / `GLOBAL name` — mark a defined symbol as exported.
  - `EXTERN name` / `EXTRN name` — declare a symbol resolved by the linker; references are allowed without producing an undefined-symbol error.
- [ ] Add area/section directives:
  - `AREA name [(flags)]` — switch the current emission area; flags map to ASxxxx semantics (REL/CON/OVR/ABS/PAG) on a minimal supported subset.
  - Default areas `_CODE`, `_DATA`, `_BSS` available out of the box.
- [ ] Track per-area emission with its own offset counter and per-area object buffer; replace single-buffer assumptions in the emit path with an area-aware backend (overlaps with Stage 5 backend boundary work — share infrastructure).
- [ ] Extend the calc engine to flag expressions that reference an `EXTERN` or area-relative symbol, and restrict where such expressions may appear (allowed contexts only): `dw <sym>`, `ld rr,<sym>`, `jp/call <sym>`, `db <sym>`/`<sym`/`>sym`, with optional `+const`/`-const`. Reject externals in any other expression context with a clear diagnostic.
- [ ] Build a relocation table during pass 2: for every emission that references an area-relative or external symbol, record `(area, offset, fixup-kind, symbol-index, addend)`. Allocate the reloc buffer through `Dss.GetMem` (mirror what the label table already does).
- [ ] Implement the REL writer (cold code, lives in overlay): emit `XL2`/`H`/`M`/`S`/`A`/`T`/`R`/`P` records in the documented order; produce one `.rel` per module; deferred-write at end of compilation like `SAVE`.
- [ ] Add a regression example that produces a `.rel`, links it with `sdldz80` against a stub from the SDCC SDK, and compares the linked binary to a pre-recorded reference. Place sources under `examples/REL/`.
- [ ] Document REL mode in `docs/ru/manual.md` and `docs/en/manual.md`: supported directives, area/visibility model, allowed expression contexts for externals, command-line/mode switch, and limitations vs. full ASxxxx.
- [ ] Add `HISTORY` entry once shipped.

Open questions to resolve before starting implementation:

- Whether to require an explicit mode switch (`/REL`) or auto-detect mode from the presence of `MODULE`/`AREA` directives.
- Whether to support multi-area `.rel` (one module, multiple areas) in MVP, or limit MVP to a single `_CODE` area.
- Memory budget for the reloc table: prefer dynamic page allocation over a fixed buffer, so reloc-heavy modules do not OOM.
- Whether MS REL (M80/L80) joins this stage as a second writer or stays out of scope until requested.

## Long-Term Memory Model

- [x] Replace the current resident-win1 + win2 code-overlay model with the checked
  WIN0-owned runtime used by `sprinter_fido_editor` and
  `sdcc45-sprinter-sdk/lib/win0`:
  - `win0 #0000..#3FFF`: OrgAsm code page, with boot params at `#0040`,
    command-line handoff at `#0080`, RST vector stubs at `#0008/#0010/#0030/#0038`,
    and the main parser/compiler code starting at `#0180`.
  - `win1 #4000..#7FFF`: never-swapped resident page containing RST trampoline
    bodies, page-table variables, stack, command-line copy, mutable compiler
    state, and all DSS/BIOS-visible strings and buffers.
  - `win2 #8000..#BFFF`: primary bank-switched OrgAsm data window, restoring
    its original use for labels/source/object/report data instead of current
    code overlay execution.
  - `win3 #C000..#FFFF`: secondary bank-switched OrgAsm data window for source
    text, labels, object code, report/log data, and large read/write chunks.
- [x] Keep the first migration deliberately non-generic: do not add WIN0 pointer
  staging buffers. Instead, move every object that may be passed to DSS/BIOS
  into win1/win2/win3 by construction:
  - command-line parser buffers: `ComBuffer`, `ErrNameBuf`, `MainFileName`;
  - file/path/spec buffers: include/incbin names, `SaveCurDir`, `SaveReqTable`,
    `ObjSegTable`, `TblLoadFile`, error-log names and line buffers;
  - strings passed to `PChars`, `WrChar`/BIOS helpers, or copied into DSS-visible
    buffers, including the current `overlay.asm` text resources;
  - read/write buffers for `Read_`, `Write`, `CurDir`, `ChDir`, `MkDir`,
    `Create`, `Open`, `Delete`, and deferred `SAVE` output.
- [x] Rework the executable loader around a 512-byte DSS preloader layout:
  - stage-1 loader runs at `#8100` while DSS still owns win0 and the EXE file is
    open;
  - it reads a size table plus `win0.bin` and `win1.bin`, allocates pages via
    `Dss.GetMem`, resolves physical pages, writes boot params to P0, copies the
    PSP command line for handoff, maps P0/P1, and jumps to `#0180`;
  - preserve target-side self-build by keeping an assembly path that can emit
    the complete EXE from `OUT\WIN0.BIN`/`OUT\WIN1.BIN`, not only a host Python
    packer.
- [x] Add a small WIN1 runtime module:
  - RST trampolines for BIOS (`#08`), DSS (`#10`), mouse if needed (`#30`), and
    IM1 (`#38`) that swap only win0 to the DSS page and restore P0/P1 before
    returning;
  - `install_vectors` to write JP stubs into the P0 vector area;
  - checked wrappers for fatal DSS errors and existing `DSS` helper semantics,
    so old call sites can be migrated without losing error handling.
- [x] Fold or relocate the current `overlay.asm` routines:
  - move cold routines that call DSS/BIOS and all their strings into resident
    WIN1/WIN0 code/data as space allows;
  - remove `CallOverlay`, `JumpOverlay`, `MapOverlay`, `OverlayID`, and the
    loader's overlay-page allocation once no caller depends on win2 code;
  - keep a future optional win2/win3 cold-code overlay only if WIN0+WIN1 space
    actually overflows after the pointer audit.
- [x] Introduce layout constants and assertions before moving large blocks:
  - `WIN0_CODE_ORG = #0180`, `WIN1_ORG = #4000`, `WIN1_STACK_TOP` near `#7FF0`,
    and explicit reserves for boot params, command-line handoff, and trampoline
    scratch;
  - host-build asserts for `win0_end <= #4000`, `win1_end < WIN1_STACK_TOP`,
    and enough stack gap above resident data;
  - symbol-build notes replacing the old `Start #4100`, `ComBuffer near #7D00`,
    `TabLabel #8000` checklist.
- [ ] Audit and rewrite direct memory-window assumptions in compiler data paths:
  - `SetWin2`/`SetWin3`, `Page2`/`Page3`, raw `out (Page2/Page3),a`;
  - hard-coded `#8000`, `#BFFF`, `#C000`, `#FFFF`, `TabLabel`, `SaveObjAdr`,
    `AdrOpenFile`, and `bit 6,h` boundary tests;
  - clarify which routines operate on banked project data and which must stay
    resident because they own the current mapping.
  - [x] Remove remaining self-modifying code in the WIN0 code page, currently
    `_adc3+1` patching in `d_mnem.asm`, or prove and document why it is safe.
  - [x] Move the remaining WIN0 string passed to DSS (`DupCmdlineDef`) into
    WIN1 resident data.
  - [x] Introduce explicit `Win2Org`, `Win3Org`, and `Win2Last` constants for
    direct window-boundary assumptions used by source/object load-save paths.
  - [x] Remove unused `OverlayID` state left from the old win2 code-overlay
    loader.
  - [x] Replace remaining `CallOverlay`/`JumpOverlay` indirections with direct
    calls/jumps to resident cold routines.
- [ ] Verification for the migration:
  - [x] `make` builds the new EXE and size asserts pass;
  - [x] `make image` writes a fresh `distr/orgasm.img` for target/emulator testing;
  - self-build still emits byte-identical or intentionally documented
    `WIN0.BIN`/`WIN1.BIN`/`ORGASM.EXE` artifacts;
  - existing examples still assemble on target, including `/L` diagnostics and
    `SAVE`/`SAVEBIN` paths;
  - repository build notes and `HISTORY` describe the new runtime layout; user
    manuals stay focused on assembler behavior.

## Verification Checklist

- [x] `make` builds `out/orgasm.exe`.
- [x] `make dist` builds distribution artifacts.
- [ ] Existing examples still compile as expected.
- [ ] Every stage with compiler behavior changes includes at least one ASM example that exercises the new behavior.
- [ ] `examples/ERRORS` still produces useful `/L` diagnostics only when errors are present.
- [ ] OrgAsm-on-OrgAsm output is byte-for-byte identical or differences are documented.
- [ ] Russian and English documentation in `docs/` is updated for every changed user-visible feature.
- [ ] Distribution archive includes CP866-converted `DOCS/`; floppy image does not include `DOCS/`.
