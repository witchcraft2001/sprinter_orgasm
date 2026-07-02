@echo off
rem Self-build: ассемблируем сами себя через cmdline -D defines, без
rem отдельных wrapper-файлов. Шаг 1 даёт OUT\WIN0.BIN и OUT\WIN1.BIN,
rem шаг 2 собирает из них OUT\ORGASM.EXE.
..\ORGASM.EXE orgasm.asm /N /L=ORGSELF.ERR -DORGASM_SELF_BUILD
..\ORGASM.EXE orgload.asm /N /L=ORGLDUP.ERR -DORGASM_SELF_BUILD
