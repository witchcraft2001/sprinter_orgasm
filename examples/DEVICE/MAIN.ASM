; Sprinter DEVICE smoke test: page mapping, banked save, and INCBIN.

        device sprinter,8

        mmu 0,0,#0000
Page0:  byte #f3              ; di
Page0End:
        savebin "PAGE0.BIN",0,1

        mmu 1,1,#4000
Page1:  byte #3e,#42          ; ld a,#42
        incbin "MAIN.ASM",0,1
Page1End:
        savedev "PAGE1.BIN",1,0,Page1End-Page1

        mmu 2,2,#8000
Page2:  word Page1
        block 4,#55
Page2End:
        savebin "PAGE2.BIN",32768,6

        mmu 3,3,#c000
        output "PAGE3.BIN"
Page3:  byte #c9              ; ret
        outend
