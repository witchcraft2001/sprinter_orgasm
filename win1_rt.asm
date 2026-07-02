;-----------------------------------------------------------------------------
; WIN1 runtime for the WIN0-owned OrgAsm layout.
;
; WIN0 contains OrgAsm code, so the Z80 RST vectors in #0000..#003F belong to
; us. These stubs switch only WIN0 to the DSS page for the firmware call and
; restore the OrgAsm pages before returning. WIN1 is never repaged and contains
; this code, the page table variables, and the program stack.
;-----------------------------------------------------------------------------

Rst08Tramp
                push af
                ld a,i
                di
                ld a,#00
                jp po,Rst08NoEI
                ld a,#fb
Rst08NoEI       ld (Rst08PreEI),a
                ld (Rst08PostEI),a
                ld a,(WrtDSSPage)
                out (Page0),a
                pop af
Rst08PreEI      nop
                rst #08
                di
                push af
                ld a,(WrtP1Page)
                out (Page1),a
                ld a,(WrtP0Page)
                out (Page0),a
                pop af
Rst08PostEI     nop
                ret

Rst10Tramp
                push af
                ld a,i
                di
                ld a,#00
                jp po,Rst10NoEI
                ld a,#fb
Rst10NoEI       ld (Rst10PreEI),a
                ld (Rst10PostEI),a
                ld a,(WrtDSSPage)
                out (Page0),a
                pop af
Rst10PreEI      nop
                rst #10
                di
                push af
                ld a,(WrtP1Page)
                out (Page1),a
                ld a,(WrtP0Page)
                out (Page0),a
                pop af
Rst10PostEI     nop
                ret

Rst30Tramp
                push af
                ld a,i
                di
                ld a,#00
                jp po,Rst30NoEI
                ld a,#fb
Rst30NoEI       ld (Rst30PreEI),a
                ld (Rst30PostEI),a
                ld a,(WrtDSSPage)
                out (Page0),a
                pop af
Rst30PreEI      nop
                rst #30
                di
                push af
                ld a,(WrtP1Page)
                out (Page1),a
                ld a,(WrtP0Page)
                out (Page0),a
                pop af
Rst30PostEI     nop
                ret

Rst38Tramp
                push af
                push hl
                ld a,(WrtDSSPage)
                out (Page0),a
                ld hl,Rst38Resume
                push hl
                ld hl,#0038
                jp (hl)
Rst38Resume
                di
                ld a,(WrtP1Page)
                out (Page1),a
                ld a,(WrtP0Page)
                out (Page0),a
                pop hl
                pop af
                ei
                reti

InstallVectors
                ld hl,#0008
                ld de,Rst08Tramp
                call InstallVector
                ld hl,#0010
                ld de,Rst10Tramp
                call InstallVector
                ld hl,#0030
                ld de,Rst30Tramp
                call InstallVector
                ld hl,#0038
                ld de,Rst38Tramp
InstallVector   ld (hl),#c3
                inc hl
                ld (hl),e
                inc hl
                ld (hl),d
                ret

WrtDSSPage      db 0
WrtP0Page       db 0
WrtP1Page       db 0
