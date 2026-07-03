; sjasmplus DEVICE ZXSPECTRUM128 compatibility smoke test.
; 8 banked 16K pages, 4 slots. Verifies SLOT/PAGE and MMU mapping plus
; per-page SAVEBIN (through the active slot map) and SAVEDEV.

        device zxspectrum128        ; 8 pages x 16K, slots 0..3

        slot 3                      ; slot 3 = #C000..#FFFF
        page 0                      ; map page 0 into slot 3
        org #c000
Start:  byte #f3                    ; di   -> page 0, offset 0
        byte #af                    ; xor a -> page 0, offset 1
StartEnd:
        savebin "P0.BIN",#c000,StartEnd-Start

        mmu 3,5,#c000               ; slot 3 <- page 5, org #C000
P5:     word Start                  ; #00,#C0 -> page 5, offset 0
        block 3,#aa                 ; #AA x3  -> page 5, offset 2..4
P5End:
        savedev "P5.BIN",5,0,P5End-P5

        mmu 1,2,#4000               ; slot 1 <- page 2, org #4000
P2:     byte #c9                    ; ret  -> page 2, offset 0
P2End:
        savebin "P2.BIN",#4000,P2End-P2
