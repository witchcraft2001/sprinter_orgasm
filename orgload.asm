; OrgAsm WIN0-owned DSS EXE preloader.
;
; DSS loads only this stage-1 loader to #8100 and leaves the EXE file open
; positioned after the loader. The loader allocates one page for WIN0 code and
; one page for WIN1 runtime/data, streams the appended blobs into those pages,
; writes boot params and the command-line handoff to P0, maps P0/P1, and jumps
; to the OrgAsm entry at #0180.

HeaderSize      equ 512
LoaderLoad      equ #8100
LoaderStack     equ #bfff
Win0Entry       equ #0180
Win0LoadViaW1   equ #4000+Win0Entry
Win1Load        equ #4000
BootParamsViaW1 equ #4040
BootCmdViaW1    equ #4080

Close           equ #12
Read_           equ #13
SetWin1         equ #39
GetMem          equ #3d
Exit            equ #41
PChars          equ #5c

Page0           equ #82
Page1           equ #a2
GSwitchPort     equ #3c

                org LoaderLoad-HeaderSize

ExeHeader       db "EXE"
                db #01
                dw HeaderSize,#0000     ;file offset of preloaded code
                dw LoaderSize           ;bytes to preload at LoaderLoad
                dw #0000,#0000,#0000
                dw LoaderLoad
                dw LoaderEntry
                dw LoaderStack
                ds HeaderSize-($-ExeHeader),0

LoaderEntry
                di
                ld sp,LoaderStack
                ld (LoaderIX),ix
                ld a,(ix-#03)
                ld (FileHandle),a
                in a,(Page0)
                ld (DSSPage),a

                ld hl,Hello
                ld c,PChars
                rst #10

                ld ix,(LoaderIX)
                ld a,(ix+0)
                or a
                jr nz,HaveParams

                ld hl,Help
                ld c,PChars
                rst #10
                ld b,0
                ld c,Exit
                rst #10

HaveParams      ld hl,Win0Size
                ld de,4
                call ReadFull

                call AllocPageW1
                jp c,LoaderError
                ld (Win0BlockID),a
                in a,(Page1)
                ld (Win0Page),a
                ld hl,Win0LoadViaW1
                ld de,(Win0Size)
                call ReadFull

                call AllocPageW1
                jp c,LoaderError
                ld (Win1BlockID),a
                in a,(Page1)
                ld (Win1Page),a
                ld hl,Win1Load
                ld de,(Win1Size)
                call ReadFull

                ld a,(FileHandle)
                ld c,Close
                rst #10
                jp c,LoaderError

                ld a,(Win0BlockID)
                ld b,0
                ld c,SetWin1
                rst #10
                jp c,LoaderError

                ld a,(DSSPage)
                ld (BootParamsViaW1),a
                ld a,(Win0Page)
                ld (BootParamsViaW1+1),a
                ld a,(Win1Page)
                ld (BootParamsViaW1+2),a

                ld ix,(LoaderIX)
                push ix
                pop hl
                ld de,BootCmdViaW1
                ld b,(hl)
                inc b
CopyCmdLine     ld a,(hl)
                ld (de),a
                inc hl
                inc de
                djnz CopyCmdLine
                xor a
                ld (de),a

                di
                xor a
                out (GSwitchPort),a
                ld a,(Win0Page)
                out (Page0),a
                ld a,(Win1Page)
                out (Page1),a
                ld hl,Win0Entry
                jp (hl)

AllocPageW1     ld b,1
                ld c,GetMem
                rst #10
                ret c
                push af
                ld b,0
                ld c,SetWin1
                rst #10
                pop bc
                ld a,b
                ret

ReadFull        ld (ReadPtr),hl
                ld (ReadLen),de
RF1             ld hl,(ReadLen)
                ld a,h
                or l
                ret z
                ld de,(ReadLen)
                ld hl,(ReadPtr)
                ld a,(FileHandle)
                ld c,Read_
                rst #10
                jr c,LoaderError
                ld a,d
                or e
                ret z
                ld hl,(ReadPtr)
                add hl,de
                ld (ReadPtr),hl
                ld hl,(ReadLen)
                or a
                sbc hl,de
                ld (ReadLen),hl
                jr RF1

LoaderError     ld hl,LoadError
                ld c,PChars
                rst #10
                ld b,1
                ld c,Exit
                rst #10

FileHandle      db 0
LoaderIX        dw 0
DSSPage         db 0
Win0BlockID     db 0
Win1BlockID     db 0
Win0Page        db 0
Win1Page        db 0
Win0Size        dw 0
Win1Size        dw 0
ReadPtr         dw 0
ReadLen         dw 0

Hello           db 13,10
                db "OrgAsm v0.30.1",13,10,0
Help            db "by Igor Zhadinets <Alpha Studio> and Dmitry Mikhalchenkov",13,10,10
                db 'OrgAsm [drv:\path\]inFile[.ext] [drv:\path\outFile.ext] [/options]',13,10,10
                db '/E - create EXE-prefix  ',13,10
                db '/C - upper Case significant in symbols',13,10
                db '/L[:file] - create Error log on errors',13,10
                db '/M - create Symbol table   ',13,10
                db '/N - no implicit output file',13,10
                db '/S - clear Screen',13,10,0
LoadError       db 13,10,"Loader error",13,10,0

LoaderEnd
LoaderSize      equ LoaderEnd-LoaderEntry

PayloadTable    dw PayloadWin0End-PayloadStart
                dw PayloadEnd-PayloadWin0End
PayloadStart
                ifdef ORGASM_HOST_BUILD
                incbin "out/win0.bin"
                else
                display "DBG: before incbin win0.bin"
                incbin "OUT\WIN0.BIN"
                display "DBG: after incbin win0.bin"
                endif
PayloadWin0End
                ifdef ORGASM_HOST_BUILD
                incbin "out/win1.bin"
                else
                display "DBG: before incbin win1.bin"
                incbin "OUT\WIN1.BIN"
                display "DBG: after incbin win1.bin"
                endif
PayloadEnd

                ifdef ORGASM_SELF_BUILD
                savebin "OUT\ORGASM.EXE",ExeHeader,PayloadEnd-ExeHeader
                endif
