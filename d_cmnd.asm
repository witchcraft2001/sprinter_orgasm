;-----------------------------------------------------------------------------
;--		       Разбор операторов компилятора			    --
;-----------------------------------------------------------------------------
;
;DEFINE name [value]
_define	cp #20
		jr z,DFN0
		cp #09
		jp nz,CondSyntax
DFN0		call SkipSpace
		call ScanLabel1
		ld (CondDelim),a
		push hl
		ld hl,WordBuf
		ld de,DataBuf
		ld bc,255
		ldir
		pop hl
		ld de,1
		ld a,(CondDelim)
		cp #20
		jr z,DFN1
		cp #09
		jr z,DFN1
		call CondEndOnly
		jr DFN2
DFN1		call SkipSpace
		call GetVar2
		ld (CondDelim),a
		call CondEndOnly
DFN2		push hl
		push de
		ld hl,DataBuf
		ld de,WordBuf
		ld bc,255
		ldir
		pop de
		pop hl
		ld a,(Pass)
		or a
		call z,CondNewLabel
		ld a,(CondDelim)
		ld b,0
		ret
;
;UNDEFINE name
_undefine	cp #20
		jr z,UDF0
		cp #09
		jp nz,CondSyntax
UDF0		call SkipSpace
		call ScanLabel1
		ld (CondDelim),a
		call CondEndOnly
		ld (CondDelim),a
		ld a,(Pass)
		or a
		call z,DeleteLabel
		ld a,(CondDelim)
		ld b,0
		ret
;
;IF expr / IFN expr
_if		call CondEval
		call CondPushA
		ld a,(CondDelim)
		ld b,0
		ret
_ifn		call CondEval
		or a
		jr z,IFN1
		xor a
		jr IFN2
IFN1		dec a
IFN2		call CondPushA
		ld a,(CondDelim)
		ld b,0
		ret
;
;IFDEF name / IFNDEF name
_ifdef		call CondLabelDefined
		call CondPushA
		ld a,(CondDelim)
		ld b,0
		ret
_ifndef	call CondLabelDefined
		or a
		jr z,IFND1
		xor a
		jr IFND2
IFND1		dec a
IFND2		call CondPushA
		ld a,(CondDelim)
		ld b,0
		ret
;
;ELSEIF expr / ELSE / ENDIF
_elseif	ld (CondDelim),a
		call CondElseIfNeed
		or a
		jr z,ELIF1
		ld a,(CondDelim)
		call CondEval
		call CondElseIfSet
		ld a,(CondDelim)
		ld b,0
		ret
ELIF1		ld a,(CondDelim)
		call CondSkipExpr
		ld (CondDelim),a
		xor a
		call CondElseIfSet
		ld a,(CondDelim)
		ld b,0
		ret
_else		call CondEndOnly
		ld (CondDelim),a
		call CondDoElse
		ld a,(CondDelim)
		ld b,0
		ret
_endif		call CondEndOnly
		ld (CondDelim),a
		call CondPop
		ld a,(CondDelim)
		ld b,0
		ret
;
;MACRO name [params] ... ENDM
;1-й проход: захватываем имя и ССЫЛКУ на тело (страница/адрес/строка
;первой строки тела в резидентном исходнике) в таблицу макросов, затем
;пропускаем тело (MacroSkipLine) до ENDM. 2-й проход: только пропуск.
;Параметры пока не сохраняются (подстановка — следующий этап).
_macro		ld a,(Pass)
		or a
		jp nz,_macroSkip	;2-й проход — только пропуск тела
		ld a,(MacroCount)
		cp MaxMacro
		jp nc,_macroFull
		call SkipSpace		;A=1-й символ имени, HL=2-й
		call ScanLabel1		;WordBuf=имя макроса, HL после имени
		push hl			;сохранить позицию исходника
		ld hl,MacroTbl		;адрес записи = MacroTbl + Count*RecSize
		ld a,(MacroCount)
		or a
		jr z,_macRecOK
		ld bc,MacroRecSize
_macRecL	add hl,bc
		dec a
		jr nz,_macRecL
_macRecOK	ld (MacroRecPtr),hl
		ex de,hl		;DE = запись
		ld hl,WordBuf		;копируем имя, приводя к верхнему регистру
		ld b,MacroNameLen-1
_macNmL		ld a,(hl)
		or a
		jr z,_macNmEnd
		call CapsLetter
		ld (de),a
		inc de
		inc hl
		djnz _macNmL
_macNmEnd	xor a
		ld (de),a		;0-терминатор имени
		pop hl			;HL = исходник (после имени)
		;--- разобрать список параметров в поле params записи ---
		push hl			;сохранить исходник
		ld de,(MacroRecPtr)
		ld hl,MacroNameLen
		add hl,de		;-> поле params
		ex de,hl		;DE -> params
		pop hl			;HL = исходник
		push hl			;сохранить для MacroSkipEol
		call MacroParseParams	;HL исходник, DE params
		pop hl			;HL = исходник (после имени)
		call MacroSkipEol	;пропустить строку MACRO -> HL на теле
		ld de,(MacroRecPtr)	;записать ссылку на тело
		push hl			;body: адрес
		ld hl,MacroBodyOff
		add hl,de
		ex de,hl		;DE -> bodyPage
		ld a,(TextPage)
		ld (de),a
		inc de
		pop hl			;body: адрес
		ld a,l
		ld (de),a
		inc de
		ld a,h
		ld (de),a
		inc de
		push hl
		ld hl,(NumString)	;номер строки MACRO (+1 добавит главный цикл)
		ld a,l
		ld (de),a
		inc de
		ld a,h
		ld (de),a
		pop hl			;HL = начало тела
		ld a,(MacroCount)
		inc a
		ld (MacroCount),a
		ld a,(MacroSkip)
		inc a
		ld (MacroSkip),a	;пропустить тело до ENDM
		ld sp,(RetAddres)
		ret			;в главный цикл, HL на теле
_macroSkip	ld a,(MacroSkip)
		inc a
		ld (MacroSkip),a
		jp SkipStr
_macroFull	ld b,SyntaxEr		;слишком много макросов
		jp SkipStrC
;LOCAL name[,...] — принимается для совместимости (MASM). Механизм
;локальности в OrgAsm — .-метки (уникальны на вызов), поэтому LOCAL
;просто пропускается.
_local		jp SkipStr
;ENDM: во время расширения (MacroDepth>0) — возврат из макроса; иначе
;это ENDM без MACRO — ошибка (в теле определения его ловит MacroSkipLine).
_endm		ld a,(MacroDepth)
		or a
		jp nz,MacroReturn
		ld b,SyntaxEr
		jp SkipStrC
;Вызов макроса: сюда попадаем, когда мнемоника не найдена в таблице
;команд. Если имя в CmndBuf — макрос, «прыгаем» на его тело (как DUP),
;сохранив адрес возврата; иначе обычная синтаксическая ошибка.
MacroInvokeChk	push hl			;позиция исходника (после имени команды)
		call MacroFind
		pop hl
		jp nc,SC10		;не макрос — синтаксическая ошибка
		ld a,(MacroDepth)
		cp MaxMacroDepth
		jr nc,_macroDeep
		ld de,(MacroArgTop)	;argOff вызова = текущий верх MacroArgBuf
		ld (MacroArgOffTmp),de
		call MacroParseArgs	;HL исходник -> аргументы в MacroArgBuf
		call MacroSkipEol	;пропустить строку вызова -> HL на возврате
		call MacroPushRet	;контекст: retPos + recPtr + argOff + seq
		ld hl,(MacroExpandSeq)	;следующий номер расширения
		inc hl
		ld (MacroExpandSeq),hl
		ld a,(MacroDepth)
		inc a
		ld (MacroDepth),a
		ld a,(MacroBodyPage)	;цель перехода = тело макроса
		ld (MacroJumpPage),a
		ld hl,(MacroBodyAddr)
		ld (MacroJumpAddr),hl
		ld hl,(MacroBodyLine)
		ld (MacroJumpLine),hl
		ld a,1
		ld (MacroJumpFlag),a
		ld sp,(RetAddres)
		ret
_macroDeep	ld b,SyntaxEr		;слишком глубокая вложенность макросов
		jp SkipStrC
;Возврат из макроса (по ENDM): восстановить позицию после вызова и
;освободить аргументы этого расширения (MacroArgTop = ctx.argOff).
MacroReturn	ld a,(MacroDepth)
		dec a
		ld (MacroDepth),a
		call MacroRetSlot	;HL -> запись стека контекста
		ld a,(hl)		;retPage
		ld (MacroJumpPage),a
		inc hl
		ld a,(hl)		;retAddr lo
		ld (MacroJumpAddr),a
		inc hl
		ld a,(hl)		;retAddr hi
		ld (MacroJumpAddr+1),a
		inc hl
		ld a,(hl)		;retLine lo
		ld (MacroJumpLine),a
		inc hl
		ld a,(hl)		;retLine hi
		ld (MacroJumpLine+1),a
		inc hl			;recPtr lo
		inc hl			;recPtr hi
		inc hl			;-> argOff lo
		ld a,(hl)
		ld (MacroArgTop),a
		inc hl
		ld a,(hl)		;argOff hi
		ld (MacroArgTop+1),a	;освободить аргументы
		ld a,1
		ld (MacroJumpFlag),a
		ld sp,(RetAddres)
		ret
;Сохранить контекст в MacroRetStk[MacroDepth]:
;retPage,retAddr(HL),retLine,recPtr(MacroRecFound),argOff(MacroArgOffTmp).
MacroPushRet	push hl
		ld a,(MacroDepth)
		call MacroRetSlot
		ld a,(TextPage)
		ld (hl),a
		inc hl
		pop de			;DE = адрес возврата
		ld (hl),e
		inc hl
		ld (hl),d
		inc hl
		ld de,(NumString)
		ld (hl),e
		inc hl
		ld (hl),d
		inc hl
		ld de,(MacroRecFound)	;recPtr
		ld (hl),e
		inc hl
		ld (hl),d
		inc hl
		ld de,(MacroArgOffTmp)	;argOff
		ld (hl),e
		inc hl
		ld (hl),d
		inc hl
		ld de,(MacroExpandSeq)	;seq — номер этого расширения
		ld (hl),e
		inc hl
		ld (hl),d
		ret
;Пропуск остатка текущей строки -> HL на начале следующей.
;Учитывает случай, когда CR уже прочитан сканером (HL стоит на LF).
MacroSkipEol	ld a,(hl)
		cp #0a
		jr nz,MSEol1
		inc hl			;одинокий LF — CR уже за нами
		ret
MSEol1		ld a,#20
		jp SStrC2		;скан до CR, затем LF -> следующая строка
;HL = MacroRetStk + A*MacroCtxSize
MacroRetSlot	ld hl,MacroRetStk
		or a
		ret z
		ld bc,MacroCtxSize
MRSlot		add hl,bc
		dec a
		jr nz,MRSlot
		ret
;Поиск макроса по имени в CmndBuf. CF=1 если найден, MacroBody* заполнено.
MacroFind	ld a,(MacroCount)
		or a
		ret z
		ld b,a
		ld hl,MacroTbl
MFind1		push bc
		push hl
		ld de,CmndBuf
MFind2		ld a,(de)
		cp (hl)
		jr nz,MFindNx
		or a
		jr z,MFindOk
		inc de
		inc hl
		jr MFind2
MFindNx		pop hl
		ld bc,MacroRecSize
		add hl,bc
		pop bc
		djnz MFind1
		or a			;NC — не найден
		ret
MFindOk		pop hl			;начало записи
		ld (MacroRecFound),hl
		ld de,MacroBodyOff
		add hl,de		;-> bodyPage
		ld a,(hl)
		ld (MacroBodyPage),a
		inc hl
		ld a,(hl)
		ld (MacroBodyAddr),a
		inc hl
		ld a,(hl)
		ld (MacroBodyAddr+1),a
		inc hl
		ld a,(hl)
		ld (MacroBodyLine),a
		inc hl
		ld a,(hl)
		ld (MacroBodyLine+1),a
		pop bc
		scf
		ret
;Разбор параметров MACRO. HL=исходник (после имени), DE=поле params
;записи. Копирует имена параметров как packed ASCIIZ с двойным 0.
MacroParseParams
MPP1		ld a,(hl)
		cp #20
		jr z,MPPadv
		cp #09
		jr z,MPPadv
		cp ","
		jr z,MPPadv
		cp #0d
		jr z,MPPend
		cp #0a
		jr z,MPPend
		cp ";"
		jr z,MPPend
		call MacroIdChar	;начало идентификатора?
		jr nc,MPPend
MPP2		ld (de),a
		inc de
		inc hl
		ld a,(hl)
		call MacroIdChar
		jr c,MPP2
		xor a
		ld (de),a		;0 после имени параметра
		inc de
		jr MPP1
MPPadv		inc hl
		jr MPP1
MPPend		xor a
		ld (de),a		;двойной 0 — конец списка параметров
		ret
;Разбор аргументов вызова. HL=исходник (после имени), аргументы пишутся
;в MacroArgBuf с (MacroArgTop) как packed ASCIIZ; строки копируются
;целиком. Верх MacroArgTop сдвигается. HL -> конец списка (CR/;).
MacroParseArgs	ld de,(MacroArgTop)
MPArg		ld a,(hl)		;пропуск ведущих пробелов
		cp #20
		jr z,MPAsp
		cp #09
		jr nz,MPAbody
MPAsp		inc hl
		jr MPArg
MPAbody		cp #0d
		jr z,MPAfin
		cp #0a
		jr z,MPAfin
		cp ";"
		jr z,MPAfin
MPAc		ld a,(hl)
		cp #0d
		jr z,MPAlast
		cp #0a
		jr z,MPAlast
		cp ";"
		jr z,MPAlast
		cp ","
		jr z,MPAnext
		cp "'"
		jr z,MPAq
		cp '"'
		jr z,MPAq
		ld (de),a
		inc de
		inc hl
		jr MPAc
MPAq		ld c,a			;копировать строку целиком
		ld (de),a
		inc de
		inc hl
MPAq1		ld a,(hl)
		cp #0d
		jr z,MPAlast
		cp #0a
		jr z,MPAlast
		ld (de),a
		inc de
		inc hl
		cp c
		jr nz,MPAq1
		jr MPAc
MPAnext		xor a
		ld (de),a		;терминатор аргумента
		inc de
		inc hl			;съесть запятую
		jr MPArg
MPAlast		xor a
		ld (de),a		;терминатор последнего аргумента
		inc de
MPAfin		ld (MacroArgTop),de
		ret
;Подстановка одной строки тела макроса. Вход: HL=строка тела (в окне).
;Выход: HL=MacroSubBuf (подставленная строка), MacroSrcNext=след.строка.
;Заменяются идентификаторы, совпадающие с именами параметров активного
;вызова; строки в кавычках копируются без изменений.
MacroExpandLine	ld de,MacroSubBuf
MEL1		ld a,(hl)
		cp #0d
		jp z,MELeol
		cp #0a
		jp z,MELeol
		cp "'"
		jp z,MELstr
		cp '"'
		jp z,MELstr
		cp "."			;.метка — локальная, суффикс на вызов
		jr z,MELdot
		cp "@"			;@имя — literal-escape (без суффикса)
		jr z,MELat
		call MacroIdChar	;начало идентификатора?
		jr c,MELid
		ld (de),a		;прочий символ — копируем
		inc de
		inc hl
		jp MEL1
;.метка: копируем '.'+идентификатор и добавляем суффикс расширения.
MELdot		inc hl			;за '.'
		ld a,(hl)
		call MacroIdChar
		jr nc,MELdotLone	;одиночная '.' — как есть
		ld a,"."
		ld (de),a
		inc de
MELdot1		ld a,(hl)
		call MacroIdChar
		jr nc,MELdotSfx
		ld (de),a
		inc de
		inc hl
		jr MELdot1
MELdotSfx	call MacroEmitSuffix
		jp MEL1
MELdotLone	ld a,"."
		ld (de),a
		inc de
		jp MEL1
;@имя / @.имя: снять '@', скопировать имя без суффикса и без подстановки.
MELat		inc hl			;за '@'
		ld a,(hl)
		cp "."
		jr nz,MELat1
		ld a,"."
		ld (de),a
		inc de
		inc hl			;за '.'
MELat1		ld a,(hl)
		call MacroIdChar
		jp nc,MEL1
		ld (de),a
		inc de
		inc hl
		jr MELat1
MELstr		ld c,a			;копировать строку в кавычках целиком
		ld (de),a
		inc de
		inc hl
MELs1		ld a,(hl)
		cp #0d
		jr z,MELeol
		cp #0a
		jr z,MELeol
		ld (de),a
		inc de
		inc hl
		cp c
		jr nz,MELs1
		jp MEL1
MELid		push de			;собрать идентификатор в MacroTokBuf
		ld de,MacroTokBuf
MELid1		ld (de),a
		inc de
		inc hl
		ld a,(hl)
		call MacroIdChar
		jr c,MELid1
		xor a
		ld (de),a		;0-терминатор токена
		pop de			;DE = позиция вывода
		call MacroMatchParam	;токен — параметр?
		jr c,MELsubst
		;не параметр — копируем токен как есть
		push hl
		ld hl,MacroTokBuf
MELcp		ld a,(hl)
		or a
		jr z,MELcpEnd
		ld (de),a
		inc de
		inc hl
		jr MELcp
MELcpEnd	pop hl
		jp MEL1
MELsubst	;HL2 (в BC) = аргумент; копируем его
		push hl
		ld h,b
		ld l,c			;HL = аргумент
MELsb		ld a,(hl)
		or a
		jr z,MELsbEnd
		ld (de),a
		inc de
		inc hl
		jr MELsb
MELsbEnd	pop hl
		jp MEL1
MELeol		;конец строки: завершить SubBuf, продвинуть исходник
		ld a,#0d
		ld (de),a
		inc de
		ld a,#0a
		ld (de),a
		inc de
		xor a
		ld (de),a		;SubBuf = ...CR LF 0
		;продвинуть HL исходника за CR(+LF) -> MacroSrcNext
		ld a,(hl)		;терминатор строки (CR или LF)
		inc hl
		cp #0a
		jr z,MELsetnext		;был LF — готово
		ld a,(hl)		;был CR — пропустить возможный LF
		cp #0a
		jr nz,MELsetnext
		inc hl
MELsetnext	ld (MacroSrcNext),hl
		ld hl,MacroSubBuf
		ret
;Токен MacroTokBuf — имя параметра активного вызова? Если да: CF=1 и
;BC = адрес соответствующего аргумента в MacroArgBuf. Иначе NC.
MacroMatchParam	push hl
		push de
		ld a,(MacroDepth)	;активный контекст = верх стека
		dec a
		call MacroRetSlot	;HL -> ctx
		push hl			;ctx база
		ld de,5
		add hl,de
		ld e,(hl)
		inc hl
		ld d,(hl)		;DE = recPtr
		pop hl			;ctx база
		ld bc,7
		add hl,bc
		ld c,(hl)
		inc hl
		ld b,(hl)		;BC = argOff (аргументы)
		ld hl,MacroNameLen
		add hl,de		;HL = список параметров (recPtr + NameLen)
MMPloop		ld a,(hl)
		or a
		jr z,MMPnomatch		;конец списка параметров
		call MacroCmpTok	;Z если параметр@HL == токен; HL -> его 0
		jr z,MMPmatch
		inc hl			;за 0 имени параметра
		call MacroSkipArg	;BC -> следующий аргумент
		jr MMPloop
MMPmatch	pop de			;BC уже = адрес аргумента
		pop hl
		scf
		ret
MMPnomatch	pop de
		pop hl
		or a
		ret
;Сравнить имя параметра (HL) с MacroTokBuf. Z=равны. HL -> 0-терминатор
;имени параметра. BC сохраняется.
MacroCmpTok	push bc
		push de
		ld de,MacroTokBuf
MCT1		ld a,(hl)
		or a
		jr z,MCTpend		;имя параметра кончилось
		ld c,a
		ld a,(de)
		cp c
		jr nz,MCTadv
		inc hl
		inc de
		jr MCT1
MCTpend		ld a,(de)		;оба ASCIIZ кончились?
		or a
		jr z,MCTeq
		pop de
		pop bc
		or 1			;NZ, HL на 0 параметра
		ret
MCTeq		pop de
		pop bc
		xor a			;Z
		ret
MCTadv		ld a,(hl)		;доскан имени параметра до 0
		or a
		jr z,MCTne
		inc hl
		jr MCTadv
MCTne		pop de
		pop bc
		or 1			;NZ
		ret
;BC -> следующий аргумент (пропустить текущий ASCIIZ).
MacroSkipArg	ld a,(bc)
		inc bc
		or a
		jr nz,MacroSkipArg
		ret
;Добавить в (DE) суффикс расширения "_XXXX" (seq активного вызова).
;HL и BC сохраняются, DE продвигается.
MacroEmitSuffix	push hl
		push bc
		ld a,(MacroDepth)
		dec a
		call MacroRetSlot	;HL -> ctx
		ld bc,9
		add hl,bc		;-> seq
		ld c,(hl)
		inc hl
		ld b,(hl)		;BC = seq активного расширения
		ld a,"_"
		ld (de),a
		inc de
		ld a,b
		call MacroEmitHex
		ld a,c
		call MacroEmitHex
		pop bc
		pop hl
		ret
;Записать A как 2 hex-цифры в (DE), DE += 2.
MacroEmitHex	push af
		rrca
		rrca
		rrca
		rrca
		call MacroEmitNib
		pop af
MacroEmitNib	and #0f
		add a,#30
		cp #3a
		jr c,MEHok
		add a,7
MEHok		ld (de),a
		inc de
		ret
_dup		ld c,a
		ld a,(DupActive)
		or a
		jp nz,CondSyntax
		ld a,c
		call CondEval
		ld a,d
		or e
		jp z,CondSyntax
		ld (DupCount),de
		ld a,(CondDelim)
		call DupEndLine
		ld (CondDelim),a
		ld a,#ff
		ld (DupActive),a
		ld (DupPendingFlag),a
		ld a,(CondDelim)
		ld b,0
		ret
_edup		ld c,a
		ld a,(DupActive)
		or a
		jp z,CondSyntax
		ld a,c
		call DupEndLine
		ld (CondDelim),a
		push hl
		ld hl,(DupCount)
		dec hl
		ld (DupCount),hl
		ld a,h
		or l
		jr z,EDUP1
		ld a,#ff
		ld (DupJumpFlag),a
		ld hl,(DupStartAdr)
		ld (DupJumpAdr),hl
		ld a,(DupStartPage)
		ld (DupJumpPage),a
		ld hl,(DupStartLine)
		ld (DupJumpLine),hl
		jr EDUP2
EDUP1		xor a
		ld (DupActive),a
EDUP2		pop hl
		ld a,(CondDelim)
		ld b,0
		ret
;DISPLAY "text"[, expr | "text2" ...]
;Печатает разделённый запятыми список строк/выражений.
;Выражения печатаются как 4-х значное HEX-число.
_display	ld de,DataBuf
		call OutputSpec
DspLoop		ld (CondDelim),a
		cp ","
		jr nz,DspEnd
DspSkip		ld a,(hl)
		cp #20
		jr z,DspSkip1
		cp #09
		jr nz,DspNoSkip
DspSkip1	inc hl
		jr DspSkip
DspNoSkip	cp '"'
		jr z,DspStr
		cp "'"
		jr z,DspStr
		inc hl		;GetVar ждёт A=1-й символ, HL=за ним
		push de		;сохранили буфер
		call GetVar	;DE=значение, HL=src, A=символ конца
		ld (CondDelim),a
		ex (sp),hl	;HL=буфер из стека, в стеке теперь src
		ex de,hl	;DE=буфер, HL=значение
		call DspHex	;DE+=4, HL без изменений
		pop hl		;HL=src
		ld a,(CondDelim)
		jr DspLoop
DspStr		call OutputSpec	;OutputSpec прочитает кавычку через SkipSpace
		jr DspLoop
DspEnd		xor a
		ld (de),a	;окончательный 0 в конец строки
;DEBUG: печатаем в обоих проходах, чтобы видеть pass1-маркеры
;		ld a,(Pass)
;		inc a
;		jr nz,DSP1
		push hl
		ld hl,DataBuf
		ld c,PChars
		rst #10
		ld hl,CRLF
		ld c,PChars
		rst #10
		pop hl
DSP1		ld a,(CondDelim)
		ld b,0
		ret
;Дописать 4 HEX-цифры HL в буфер (DE), DE двигается вперёд
DspHex		ld a,h
		call DspByte
		ld a,l
DspByte		push af
		rrca
		rrca
		rrca
		rrca
		call DspNib
		pop af
DspNib		and #0F
		add a,#30
		cp #3A
		jr c,DspPut
		add a,#07
DspPut		ld (de),a
		inc de
		ret
;ERROR "text"
_error		push af
		ld a,(CondActive)
		or a
		jr nz,ERR0
		pop af
		call CondSkipExpr
		ld b,0
		ret
ERR0		pop af
		ld de,DataBuf
		call OutputSpec
		ld (CondDelim),a
		push hl
		call DiagPrint
		pop hl
		ld b,UserError+#80
		jp SkipStrC
;ASSERT expr[, "text"]
_assert		ld c,a
		xor a
		ld (CondPage2),a
		push hl
		ld a,c
		call AssertHasEqual
		pop hl
		ld a,(Pass)
		inc a
		jr z,ASRT1
		ld a,c
		call GetVar
		ld (CondDelim),a
		call AssertMsg
		jp DSP1
ASRT1		ld a,c
		call GetVar2
		ld (CondDelim),a
		ld a,d
		or e
		ld (CondValue),a
		ld a,(CondDelim)
		call AssertMsg
		ld (CondDelim),a
		ld a,(CondValue)
		or a
		jp nz,DSP1
		ld a,(CondPage3)
		or a
		jr z,ASRT2
		push hl
		call DiagPrint
		pop hl
ASRT2		ld b,AssertionEr
		jp SkipStrC
AssertMsg	xor a
		ld (CondPage3),a
		ld a,(CondDelim)
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp ","
		jr z,ASMSG1
		jp CondEndOnly
ASMSG1		ld a,(hl)
		ld de,DataBuf
		call OutputSpec
		ld (CondDelim),a
		ld a,#ff
		ld (CondPage3),a
		ld a,(CondDelim)
		ret
AssertHasEqual	cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
AHE1		cp #0d
		ret z
		cp ","
		ret z
		cp ":"
		ret z
		cp ";"
		ret z
		cp "="
		jr z,AHE3
		cp "'"
		jr z,AHE2
		cp '"'
		jr z,AHE2
		ld a,(hl)
		inc hl
		jr AHE1
AHE2		ld b,a
AHE2A		ld a,(hl)
		inc hl
		cp #0d
		ret z
		cp b
		jr nz,AHE2A
		ld a,(hl)
		inc hl
		jr AHE1
AHE3		ld a,#ff
		ld (CondPage2),a
		ret
DiagPrint	ex de,hl
		ld b,19
DP1		ld (hl),#20
		inc hl
		djnz DP1
		ld (hl),#0a
		inc hl
		ld (hl),#0d
		inc hl
		ld (hl),0
		ld hl,DataBuf
		ld c,PChars
		jp DSS
DupEndLine	cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0d
		ret z
		cp ";"
		jr nz,DELERR
DEL1		ld a,(hl)
		inc hl
		cp #0d
		jr nz,DEL1
		ret
DELERR		ld b,SyntaxEr
		jp SkipStrC
;
;Общие процедуры условной компиляции.
CondEval	cp #20
		jr z,CEV1
		cp #09
		jr nz,CondSyntax
CEV1		call SkipSpace
		call GetVar2
		ld (CondDelim),a
CondBool	ld a,d
		or e
		ret z
		ld a,#ff
		ret
CondLabelDefined cp #20
		jr z,CLD1
		cp #09
		jr nz,CondSyntax
CLD1		call SkipSpace
		call ScanLabel1
		ld (CondDelim),a
		push hl
		call SearchLabel
		pop hl
		jp m,CLD1A
		ld a,#ff
		jr CLD2
CLD1A		xor a
CLD2		ld (CondValue),a
		ld a,(CondDelim)
		call CondEndOnly
		ld (CondDelim),a
		ld a,(CondValue)
		ret
CondEndOnly	cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0d
		ret z
		cp ":"
		ret z
		cp ";"
		ret z
CondSyntax	ld b,SyntaxEr
		jp SkipStrC
CondSkipExpr	cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
CSE1		cp #0d
		ret z
		cp ":"
		ret z
		cp ";"
		ret z
		cp "'"
		jr z,CSE2
		cp '"'
		jr z,CSE2
		ld a,(hl)
		inc hl
		jr CSE1
CSE2		ld c,a
CSE3		ld a,(hl)
		inc hl
		cp #0d
		ret z
		cp c
		jr nz,CSE3
		ld a,(hl)
		inc hl
		jr CSE1
CondPushInactive xor a
CondPushA	push hl
		push bc
		push de
		ld c,a
		ld a,(CondDepth)
		cp MaxCond
		jr nc,CondStackErr
		ld e,a
		ld d,0
		inc a
		ld (CondDepth),a
		ld hl,CondParent
		add hl,de
		ld a,(CondActive)
		ld (hl),a
		ld a,c
		or a
		jr z,CPA1
		ld a,#ff
CPA1		ld hl,CondSeen
		add hl,de
		ld (hl),a
		ld a,(CondActive)
		or a
		jr z,CPA2
		ld a,c
		or a
		jr z,CPA2
		ld a,#ff
		jr CPA3
CPA2		xor a
CPA3		ld hl,CondAct
		add hl,de
		ld (hl),a
		ld (CondActive),a
		pop de
		pop bc
		pop hl
		ret
CondStackErr	pop de
		pop bc
		pop hl
		ld b,SyntaxEr
		jp SkipStrC
CondNewLabel	exx
		push bc
		push de
		push hl
		exx
		ex af,af' ;'
		push af
		ex af,af' ;'
		call NL6
		ex af,af' ;'
		pop af
		ex af,af' ;'
		exx
		pop hl
		pop de
		pop bc
		exx
		ret
DeleteLabel	push hl
		in a,(Page2)
		ld (CondPage2),a
		in a,(Page3)
		ld (CondPage3),a
		ld a,(MapLabelID)
		ld b,0
		ld c,a
		push bc
		ld c,SetWin2
		call DSS
		pop bc
		ld a,c
		inc b
		ld c,SetWin3
		call DSS
		ld hl,TabLabel
DLF1		ld a,(hl)
		dec a
		jp m,DL6
		push hl
		ld b,a
		inc b
		dec a
		dec a
		ld c,a
		inc hl
		ld de,WordBuf
DLF2		push bc
		ld b,(hl)
		res 7,b
		ld a,(CapsLabel)
		inc a
		ld a,(de)
		res 7,a
		jr nz,DLF3
		ld c,a
		ld a,b
		call CapsLetter
		ld b,a
		ld a,c
		call CapsLetter
DLF3		cp b
		pop bc
		jr nz,DLF5
		inc de
		inc hl
		dec c
		jr nz,DLF2
		ld a,(de)
		or a
		jr z,DLF4
DLF5		pop hl
		ld c,b
		ld b,0
		add hl,bc
		jr DLF1
DLF4		pop hl
		ld a,(hl)
		ld e,a
		ld d,0
		push hl
		add hl,de
		push hl
DLD1		ld a,(hl)
		or a
		jr z,DLD2
		ld e,a
		ld d,0
		add hl,de
		jr DLD1
DLD2		inc hl
		pop de
		or a
		sbc hl,de
		ld b,h
		ld c,l
		pop hl
		ex de,hl
		ldir
DL6		ld a,(CondPage2)
		out (Page2),a
		ld a,(CondPage3)
		out (Page3),a
		pop hl
		ret
CondNeedTop	ld a,(CondDepth)
		or a
		jp z,CondSyntax
		dec a
		ld e,a
		ld d,0
		ret
CondElseIfNeed	push hl
		push bc
		push de
		call CondNeedTop
		ld hl,CondParent
		add hl,de
		ld a,(hl)
		or a
		jr z,CEIN0
		ld hl,CondSeen
		add hl,de
		ld a,(hl)
		or a
		jr nz,CEIN0
		dec a
		jr CEIN1
CEIN0		xor a
CEIN1		pop de
		pop bc
		pop hl
		ret
CondElseIfSet	push hl
		push bc
		push de
		ld c,a
		call CondNeedTop
		ld a,c
		or a
		jr z,CEIS0
		ld hl,CondSeen
		add hl,de
		ld a,#ff
		ld (hl),a
		ld hl,CondAct
		add hl,de
		ld (hl),a
		ld (CondActive),a
		jr CEIS1
CEIS0		ld hl,CondAct
		add hl,de
		xor a
		ld (hl),a
		ld (CondActive),a
CEIS1		pop de
		pop bc
		pop hl
		ret
CondDoElse	push hl
		push bc
		push de
		call CondNeedTop
		ld hl,CondParent
		add hl,de
		ld a,(hl)
		or a
		jr z,CDE0
		ld hl,CondSeen
		add hl,de
		ld a,(hl)
		or a
		jr nz,CDE0
		dec a
		ld (hl),a
		ld hl,CondAct
		add hl,de
		ld (hl),a
		ld (CondActive),a
		jr CDE1
CDE0		ld hl,CondSeen
		add hl,de
		ld a,#ff
		ld (hl),a
		ld hl,CondAct
		add hl,de
		xor a
		ld (hl),a
		ld (CondActive),a
CDE1		pop de
		pop bc
		pop hl
		ret
CondPop	push hl
		push bc
		push de
		ld a,(CondDepth)
		or a
		jp z,CondStackErr
		dec a
		ld (CondDepth),a
		jr z,CPOP1
		dec a
		ld e,a
		ld d,0
		ld hl,CondAct
		add hl,de
		ld a,(hl)
		jr CPOP2
CPOP1		dec a
CPOP2		ld (CondActive),a
		pop de
		pop bc
		pop hl
		ret
;
;ORG ...
_org		ex af,af' ;'
		ld b,InadmisORG ;недопустим ORG в блоке PHASE/DEPHASE
		ld a,(PhaseFlag)
		inc a
		jp z,SkipStrC
		ex af,af' ;'
		call GetVar2	;вызов калькулятора
		ld (PCAddres),de
		call RegisterObjSegment
		ex af,af' ;';начало доработки для v0.2X
		ld a,(Pass)
		inc a
		jr nz,_org1
		ld bc,(SaveObjAdr)
		ld a,#80
		sub b
		or c
		jr nz,_org1
		ld (New1),de
		ld (New2),de
_org1		ex af,af' ;';конец доработки для v0.2X
		ld b,0
		ret
;ENTRY...
_entry		call GetVar ; добавлено целиком в v0.2X
		ld (New2), de
		ld b,0
		ret
;STACK...
_stack		call GetVar ; добавлено целиком в v0.2X
		ld (New3), de
		ld b,0
		ret
;PHASE...
_phase		ex af,af' ;'
		ld b,PhaseEr	;ошибка "Вложенный Phase"
		ld a,(PhaseFlag)
		dec a
		inc a
		jp nz,SkipStrC
		dec a
		ld (PhaseFlag),a;устанавливаем флаг Phase
		ex af,af' ;'
		push hl
		ld hl,(PCAddres);сохраняем текущий адрес ассемблирования
		ld (OrgAddres),hl
		pop hl
		call GetVar2	;расчет адреса
		ld (PCAddres),de
		ld (PhaseAddres),de
		ld b,0
		ret
;DEPHASE...
_dephase	ex af,af' ;'
		ld b,PhaseEr	;ошибка "Не было Phase"
		ld a,(PhaseFlag)
		inc a
		jp nz,SkipStrC
		ld (PhaseFlag),a;сбрасываем флаг Phase
		ex af,af' ;'
		push hl
		ld de,(PhaseAddres)
		ld hl,(PCAddres)
		or a
		sbc hl,de
		ld de,(OrgAddres)
		add hl,de
		ld (PCAddres),hl
		pop hl
		ld b,0
		ret
;DB ...
_db		ld (SaveSP),sp ; добавлено в v0.2X
		jr _db2
_db1		ld a,(hl)
		inc hl
_db2		cp " "
		call z,SkipSpace
		cp #09
		call z,SkipSpace

		cp "'"		;символьное выражение
		jr z,CharVar
		cp '"'		;символьное выражение
		jr z,CharVar
_db0		push de
		call GetVar
		ld c,a
		ld a,e		;значение после калькулятора
		pop de
		ld (de),a	;в буфер
		ld a,c
		inc de
		inc b
		jr nz,CV3
		ld b,DBInstrEr	;"В DB, DW болше 255 байт"
		jp SkipStrC

CharVar		ld c,a		;запомнили тип кавычки
		push bc ; добавлено в v0.2X
		push de ; добавлено в v0.2X
		push hl ; добавлено в v0.2X
CV2		ld a,(hl)	;следующий символ
		inc hl
		cp #09		;проверка табуляции - добавлено в v0.2X
		jr z,CV2A ; +9
		cp #20		;код символа меньше пробела?
		jr nc,CV2A
		ld b,1
		jp SkipStrC
CV2A		cp c
		jr z,CV1
		ld (de),a	;символ в буфер
		inc de
		inc b
		jr nz,CV2
		ld b,DBInstrEr	;"В DB, DW болше 255 байт"
		jp SkipStrC

CV1		ld a,(hl)
		inc hl
CV3		cp " "
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0d
		jr z,SV4
		cp ":"
		jr z,SV4
		cp ";"
		jr z,SV4
		cp ","
		jr z,_db1
		ld a,c ; добавлено в v0.2X
		pop hl
		pop de
		pop bc
		jr _db0
SV4		ld sp,(SaveSP)
		ret
;DW ...
_dw1		ld a,(hl)
		inc hl
_dw		cp " "		;пропуск начальных пробелов
		call z,SkipSpace
		cp #09		;и табуляции
		call z,SkipSpace

		push de
		call GetVar
		ex af,af' ;'
		ld c,d
		ld a,e		;значение после калькулятора
		pop de
		ld (de),a	;в буфер
		inc de
		inc b
		jr nz,_dw2
		ex af,af' ;'
		ld b,DBInstrEr	;"В DB, DW болше 255 байт"
		jp SkipStrC

_dw2		ld a,c
		ld (de),a	;в буфер
		inc de
		inc b
		ex af,af' ;'

		cp " "
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0d
		ret z
		cp ":"
		ret z
		cp ";"
		ret z
		cp ","
		jr z,_dw1

		ld b,SyntaxEr	;"Синтаксическая ошибка"
		jp SkipStrC	;выход с ошибкой
;DD/DEFD ...
_dd1		ld a,(hl)
		inc hl
_dd		cp " "		;пропуск начальных пробелов
		call z,SkipSpace
		cp #09		;и табуляции
		call z,SkipSpace

		push de
		call GetVar
		ex af,af' ;'
		ld c,d
		ld a,e		;младшее слово после калькулятора
		pop de
		call _ddput
		ld a,c
		call _ddput
		xor a		;старшее слово равно 0 для 16-битных выражений
		call _ddput
		xor a
		call _ddput
		ex af,af' ;'
_ddend		cp " "
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0d
		ret z
		cp ":"
		ret z
		cp ";"
		ret z
		cp ","
		jp z,_dd1
		ld b,SyntaxEr	;"Синтаксическая ошибка"
		jp SkipStrC

_ddput		ld (de),a
		inc de
		inc b
		ret nz
		ld b,DBInstrEr	;"В DB, DW болше 255 байт"
		jp SkipStrC
;DS ...
_ds ; нижеследующее закомменчено для v0.2X
;		push hl
;		ld hl,WordBuf	;спрятать метку из буфера
;		 ld de,DataBuf
;		ld bc,255
;		ldir
;		pop hl
		call GetVar2

		push de
		push hl
;		ld hl,DataBuf	;востановить метку из буфера
;		ld de,WordBuf
;		ld bc,255
;		ldir
		ld de,DataBuf
		ex af,af' ;'
		xor a
		ld (de),a	;зануляем 1-ый байт буф.(конст.по умолчанию)
		ex af,af' ;'
		pop hl
		ld b,1

		cp " "		;пропуск пробелов
		call z,SkipSpace
		cp #09		;и табуляции
		call z,SkipSpace
		cp ","		;есть второй операнд?
		jr nz,_ds1

		dec b
		ld a,(hl)
		inc hl
		call _db	;повторяемые байты

_ds1		pop de
		ld a,d
		or e
		jr z,_ds2	;если кол-во повторов 0, то выход
		push hl
_ds3		push bc
		push de
		ld de,DataBuf
		call ObjCopy
		pop de
		pop bc
		dec de
		ld a,d
		or e
		jr nz,_ds3

		pop hl
_ds2		dec hl
		ld a,(hl)
		inc hl
		ld b,0
		ret
;SAVE/SAVEBIN "file",start,size
_savebin	ld c,a
		ld a,(Pass)
		inc a
		jr z,SVBPass2Entry
		ld a,c
		jp SkipStr
SVBPass2Entry	ld a,c
		call SpecFile
		cp #2C
		jp nz,SkipStrC
		ld a,(hl)
		inc hl
		call GetVar
		ld (SaveStartTmp),de
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #2C
		jp nz,SkipStrC
		ld a,(hl)
		inc hl
		call GetVar
		ld (SaveLenTmp),de
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0D
		jr z,SVB1
		cp ":"
		jr z,SVB1
		cp ";"
		jp nz,SkipStrC
SVB1		ld (CondDelim),a
		ld a,(DeviceMode)
		or a
		jr z,SVBLinear
		ld a,SaveReqTypeDevMap
		ld e,0
		jr SVBStore
SVBLinear	xor a
		ld e,a
SVBStore	call StoreSaveReq
		or a
		jr z,SVB5
		ld a,(CondDelim)
		ld b,SyntaxEr
		jp SkipStrC
SVB5		ld a,(CondDelim)
		ld b,0
		ret
;SAVEDEV "file",page,offset,size
_savedev	ld c,a
		ld a,(Pass)
		inc a
		jr z,SVDPass2Entry
		ld a,c
		jp SkipStr
SVDPass2Entry	ld a,c
		call SpecFile
		cp #2C
		jp nz,SkipStrC
		ld a,(hl)
		inc hl
		call GetVar2
		ld (CondDelim),a
		ld a,e
		ld (SaveReqPageTmp),a
		ld a,(CondDelim)
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #2C
		jp nz,SkipStrC
		ld a,(hl)
		inc hl
		call GetVar
		ld (SaveStartTmp),de
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #2C
		jp nz,SkipStrC
		ld a,(hl)
		inc hl
		call GetVar
		ld (SaveLenTmp),de
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #0D
		jr z,SVD1
		cp ":"
		jr z,SVD1
		cp ";"
		jp nz,SkipStrC
SVD1		ld (CondDelim),a
		ld a,(SaveReqPageTmp)
		ld e,a
		ld a,SaveReqTypeDevPage
		call StoreSaveReq
		or a
		jr z,SVD2
		ld a,(CondDelim)
		ld b,SyntaxEr
		jp SkipStrC
SVD2		ld a,(CondDelim)
		ld b,0
		ret
StoreSaveReq	ld (SaveReqTypeTmp),a
		ld a,e
		ld (SaveReqPageTmp),a
		ld a,(Pass)
		inc a
		jr z,SSRPass2
		xor a
		ret
SSRPass2
		ld a,(SaveReqCount)
		cp MaxSaveReq
		jr nc,SSRFull
		inc a
		ld (SaveReqCount),a
		push hl
		ld hl,(SaveReqPtr)
		push hl
		call WriteSaveReqAtHL
		pop hl
		ld de,SaveReqSize
		add hl,de
		ld (SaveReqPtr),hl
		pop hl
		xor a
		ret
SSRFull	ld a,#ff
		ret
WriteSaveReqAtHL
		ld de,(SaveStartTmp)
		ld (hl),e
		inc hl
		ld (hl),d
		inc hl
		ld de,(SaveLenTmp)
		ld (hl),e
		inc hl
		ld (hl),d
		inc hl
		ld a,(SaveReqTypeTmp)
		ld (hl),a
		inc hl
		ld a,(SaveReqPageTmp)
		ld (hl),a
		inc hl
		ld a,(SaveReqTypeTmp)
		cp SaveReqTypeDevMap
		jr z,WSRSlots
		xor a
		ld b,4
WSRZero	ld (hl),a
		inc hl
		djnz WSRZero
		jr WSRName
WSRSlots	ld de,DevSlotPage
		ld b,4
WSRSlot1	ld a,(de)
		ld (hl),a
		inc hl
		inc de
		djnz WSRSlot1
WSRName	ld de,DataBuf
		ld b,SaveReqNameLen
WSRName1	ld a,(de)
		ld (hl),a
		inc hl
		inc de
		or a
		ret z
		djnz WSRName1
		dec hl
		xor a
		ld (hl),a
		ret
	;OUTPUT "file" / OUTEND
_output		ld de,DataBuf
		call OutputSpec
		ld (CondDelim),a
		ld a,(OutputActive)
		or a
		jp nz,CondSyntax
		push hl
		ld hl,(PCAddres)
		ld (OutputStart),hl
		ld a,#ff
		ld (OutputActive),a
		ld a,(Pass)
		inc a
		jr nz,OUT4
		ld a,(SaveReqCount)
		cp MaxSaveReq
		jr c,OUT1
		pop hl
		ld a,(CondDelim)
		ld b,SyntaxEr
		jp SkipStrC
OUT1		ld hl,(SaveReqPtr)
		ld (OutputReqPtr),hl
		ld de,2
		add hl,de
		ld (OutputReqLenPtr),hl
		ld de,(OutputStart)
		ld (SaveStartTmp),de
		ld de,0
		ld (SaveLenTmp),de
		ld a,(DeviceMode)
		or a
		jr z,OUTLinear
		ld a,SaveReqTypeDevMap
		jr OUTType
OUTLinear	xor a
OUTType		ld (SaveReqTypeTmp),a
		xor a
		ld (SaveReqPageTmp),a
		ld hl,(SaveReqPtr)
		call WriteSaveReqAtHL
OUT3
OUT4		pop hl
		ld a,(CondDelim)
		ld b,0
		ret
_outend	call CondEndOnly
		ld (CondDelim),a
		ld a,(OutputActive)
		or a
		jp z,CondSyntax
		push hl
		ld hl,(PCAddres)
		ld de,(OutputStart)
		or a
		sbc hl,de
		ld a,(Pass)
		inc a
		jr nz,OUTE1
		ld de,(OutputReqLenPtr)
		ex de,hl
		ld (hl),e
		inc hl
		ld (hl),d
		ld a,(SaveReqCount)
		inc a
		ld (SaveReqCount),a
		ld hl,(OutputReqPtr)
		ld de,SaveReqSize
		add hl,de
		ld (SaveReqPtr),hl
OUTE1		xor a
		ld (OutputActive),a
		pop hl
		ld a,(CondDelim)
		ld b,0
		ret
OutputSpec	call SkipSpace
		ld b,SyntaxEr
		ld c,a
		cp "'"
		jr z,OSPC1
		cp '"'
		jp nz,SkipStrC
OSPC1		ld a,(hl)
		inc hl
		cp #20
		jp c,SkipStrC
		ld (de),a
		inc de
		cp c
		jr nz,OSPC1
		ld a,(hl)
		inc hl
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		ld c,a
		cp #0d
		jr z,OSPC2
		cp ":"
		jr z,OSPC2
		cp ";"
		jr z,OSPC2
		cp ","		;разделитель внутри display списка
		jp nz,SkipStrC
OSPC2		dec de
		xor a
		ld (de),a
		ld a,c
		ret
;INCLUDE...
_include	push hl
		call SpecFile
		cp #2C ; добавлено в v0.2X
		jp z,SkipStrC
		call AddExtAsm

		ld a,(CurrentFile)
		call GoSpec
;		 ld de,#0005
;		 add hl,de
		inc hl
		inc hl
		inc hl
		pop de
		ld a,(TextPage) ;текущий лог.N банки с текстом
		ld (FileNamePage),a
		ld (FileNameAdr),de
		ld (hl),a
		inc hl
		ld (hl),e	;запоминаем начало имени файла в исходнике
		inc hl
		ld (hl),d
		inc hl
		ld de,(NumString)
		ld (hl),e	;запоминаем номер строки компиляции
		inc hl
		ld (hl),d
		ld de,#0000	;и обнуляем его
		ld (NumString),de

		ld de,OverlayIncluding
		call PrintOverlayString

		call SaveCurPath
		ld hl,DataBuf
		call LoadFile
		push hl
		call RestoreCurPath
		pop hl

		ld b,#00
		ld a,#0d
		ret
;INCBIN...
_incbin		call SpecFile ;добавлено целиком в v0.2X
		ld de,0
		cp #2C
		push af
		push de
		jr nz,IB2A
		pop de
		pop af
		ld a,(hl)
		inc hl
		call GetVar2
		cp #2C
		push af
		push de
		jr nz,IB1
		ld a,(hl)
		inc hl
		call GetVar2
		ex de,hl
		ex (sp),hl
		ex de,hl
IB1		ld b,1
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		cp #3b
		jr z,IB2
		cp #0d
		jp nz,SkipStrC
IB2		call SStrC2
IB2A		push hl
		push de
		ld de,OverlayIncludingBin
		call PrintOverlayString
		ld hl,DataBuf
		push hl
		call PrString
		pop hl
		push hl		;HL=DataBuf
		call SaveCurPath
		pop hl
		call PrepareReadSpec
		jp c,IBErrorDSS
		ld hl,(SaveNamePtr)
		ld a,1
		ld c,Open
		rst #10
		jp c,IBErrorDSS
		ld (OpenFile),a
		ld ix,0
		ld hl,0
		ld b,2
		ld c,Move_FP
		rst #10
		jp c,IBErrorDSS
		ld b,h
		ld c,l
		push ix
		pop hl
		pop de
		or a
		sbc hl,de
		jr nc,IB3
		ld a,b
		or c
		jr nz,IB3A
		ld h,b
		ld l,c
		inc bc
IB3A		dec bc
IB3		db #DD,#62
		db #DD,#6B
		pop iy
		pop de
		pop af
		push iy
		jr nz,IB4
		or a
		push hl
		sbc hl,de
		pop hl
		jr nc,IB5
		ld a,b
		or c
		jr z,IB4
IB5		ld bc,0
		ex de,hl
IB4		push bc
		push hl
		ld hl,0
		ld b,0
		ld a,(OpenFile)
		ld c,Move_FP
		rst #10
		jp c,IBErrorDSS
		pop de
		pop bc
		ld a,e
		or d
		jr nz,IB7
		ld a,c
		or b
		jp z,IB14
IB7		inc bc
		ld a,(DeviceMode)
		or a
		jp nz,IBDev
		ld hl,(PCAddres)
		add hl,de
		ld (PCAddres),hl
IB13		ld a,(Pass)
		or a
		jr z,IB0
		push bc
		in a,(Page3)
		push af
		push de
		ld de,(SaveObjAdr)
		set 6,d
		ld bc,(OutFileID)
		dec b
IB12		ld a,c
		push de
		ld c,SetWin3
		rst #10
		jp c,IBErrorDSS
		ld hl,0
		or a
		pop bc
		sbc hl,bc
		pop de
		ex  de,hl
		push hl
		ld a,h
		or l
		jr nz,IB9
		sbc hl,de
		jr IB10
IB9		sbc hl,de
		jr c,IB11
IB10		pop ix
		push hl
		ld h,b
		ld l,c
		ld a,(OpenFile)
		ld c,Read_
		rst #10
		jp c,IBErrorDSS
		ld bc,(OutFileID)
		push bc
		inc b
		ld (OutFileID),bc
		ld a,c
		ld c,SetMem
		rst #10
		jp c,IBErrorDSS
		pop bc
		ld  de,Win3Org
		jr IB12
IB11		res 6,h
		ld (SaveObjAdr),hl
		pop de
		ld h,b
		ld l,c
		ld a,(OpenFile)
		ld c,Read_
		rst #10
		jp c,IBErrorDSS
		pop af
		out (Page3),a
		pop bc
IB0		ld de,0
		dec bc
		ld a,b
		or c
		jr nz,IB13
IB14		ld a,(OpenFile)
		ld c,Close
		rst #10
		jp c,IBErrorDSS
		xor a
		ld (OpenFile),a
		call RestoreCurPath
		pop hl
		ld b,0
		ld a,#0D
		ret

IBDev		ld (IncBinLoopTmp),bc
		ld (IncBinRemainTmp),de
		ld a,(Pass)
		or a
		jr nz,IBDevPass2
		ld hl,(PCAddres)
		add hl,de
		ld (PCAddres),hl
		jp IB14

IBDevPass2	ld hl,(IncBinRemainTmp)
		call IBDevWriteLen
IBDevNext	ld hl,(IncBinLoopTmp)
		dec hl
		ld (IncBinLoopTmp),hl
		ld a,h
		or l
		jp z,IB14
		ld hl,0
		call IBDevWriteLen
		jr IBDevNext

;Write one INCBIN segment. HL=length, 0 means 64K as in DSS Read.
IBDevWriteLen	ld a,h
		or l
		jr nz,IBDevWL1
		ld b,1
		call IBDevReadChunk
		ld hl,#ffff
IBDevWL1	ld (IncBinRemainTmp),hl
IBDevWL2	ld hl,(IncBinRemainTmp)
		ld a,h
		or l
		ret z
		ld b,#ff
		ld a,h
		or a
		jr nz,IBDevWL3
		ld a,l
		cp #ff
		jr nc,IBDevWL3
		ld b,a
IBDevWL3	call IBDevReadChunk
		ld hl,(IncBinRemainTmp)
		ld de,(SaveChunkTmp)
		or a
		sbc hl,de
		jr IBDevWL1

IBDevReadChunk	ld a,b
		or a
		ret z
		ld e,a
		ld d,0
		ld (SaveChunkTmp),de
		ld hl,DataBuf
		ld a,(OpenFile)
		ld c,Read_
		rst #10
		jp c,IBErrorDSS
		ld de,(SaveChunkTmp)
		ld b,e			;B = длина блока
		ld de,DataBuf		;DE = источник (прочитанный блок)
		ld hl,(PCAddres)	;HL = адрес записи (слот берётся из старших бит)
		call DevWriteBlock
		ld hl,(PCAddres)
		ld de,(SaveChunkTmp)
		add hl,de
		ld (PCAddres),hl
		ret

IBErrorDSS	call RestoreCurPath
		jp ErrorDSS
;
;----- DEVICE / SLOT / MMU / PAGE -------------------------------------
;DEVICE SPRINTER[,N] — переключает emit-backend в banked-режим.
;DEVICE NONE — возвращает линейный режим (поведение по умолчанию).
;Без DEVICE-директивы поведение совпадает с предыдущими версиями.
;
;SLOT n      — выбирает текущий слот для последующих PAGE (0..3 либо
;              Z80-адрес, slot = (addr>>14)).
;MMU s,p[,a] — назначает виртуальную страницу p слоту s, опционально
;              ставит ORG в a.
;PAGE n      — назначает страницу n текущему слоту (после SLOT).
;
;DEVICE <name>[,<param>]
;Имя ищется в DevNameTab (полное совпадение до разделителя, без учёта
;регистра). Устройства с моделью «16К-страница × 4 слота» (все
;ZXSPECTRUM до 2048 включительно и все AMSTRADCPC) включают
;банкированный backend с корректным числом страниц. Модели, не
;укладывающиеся в этот backend (ZXSPECTRUMNEXT — 8К/8 слотов,
;NOSLOT64K — плоские 64К, ZXSPECTRUM4096/8192 — >128 страниц) и NONE
;принимаются для совместимости, но работают в линейном режиме.
;DEVICE SPRINTER[,N] — N задаёт число виртуальных страниц (1..MaxDevPages).
_device		call SkipSpace
		dec hl
		ld (DevNamePtr),hl	;начало имени устройства в исходнике
		ld hl,DevNameTab
_devNext	ld a,(hl)
		or a
		jp z,_devSyntax		;имя не распознано
		ld de,(DevNamePtr)
_devCmp		ld a,(hl)		;символ имени из таблицы
		or a
		jr z,_devNameEnd	;имя из таблицы кончилось
		ld c,a
		ld a,(de)		;символ имени из исходника
		inc de
		call CapsLetter
		cp c
		jr nz,_devSkipRec	;не совпало — к следующей записи
		inc hl
		jr _devCmp
_devNameEnd	ld a,(de)		;символ после совпавшего имени
		call _devIsNameChar
		jr c,_devSkipRec	;токен длиннее записи — не то устройство
		inc hl			;HL → байт flags
		ld c,(hl)
		inc hl			;HL → байт pages
		ld b,(hl)
		ex de,hl		;HL = исходник на разделителе
		ld a,c
		ld (DevFlagsTmp),a
		and 1			;банкированный режим?
		jr z,_devLinear
		ld a,b
		ld (DeviceMaxPages),a
		ld a,1
		ld (DeviceMode),a
		jr _devParam
_devLinear	xor a
		ld (DeviceMode),a
		ld (DeviceMaxPages),a
_devParam	ld a,(hl)		;разделитель после имени
		inc hl
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		ld (CondDelim),a
		cp ","
		jr nz,_devDone
		ld a,(hl)
		inc hl
		call GetVar2		;значение параметра → DE
		ld (CondDelim),a
		ld a,(DevFlagsTmp)
		and 2			;параметр = число страниц? (только SPRINTER)
		jr z,_devDone		;иначе (sjasmplus RAMTOP и т.п.) — игнор
		ld a,d
		or a
		jr nz,_devDone		;>255 → оставить умолчание
		ld a,e
		or a
		jr z,_devDone		;0 → умолчание
		cp MaxDevPages+1
		jr nc,_devDone		;>MaxDevPages → умолчание
		ld (DeviceMaxPages),a
_devDone	ld a,(CondDelim)
		ld b,0
		ret
;Пропуск текущей записи таблицы до начала следующей.
_devSkipRec	ld a,(hl)
		inc hl
		or a
		jr nz,_devSkipRec	;до нуля-терминатора имени
		inc hl			;пропустить flags
		inc hl			;пропустить pages → следующая запись
		jr _devNext
_devSyntax	ld b,SyntaxEr
		jp SkipStrC
;Буква/цифра/подчёркивание? → C=1 (символ входит в идентификатор).
_devIsNameChar	cp "_"
		jr z,_devICyes
		cp "0"
		jr c,_devICno
		cp "9"+1
		jr c,_devICyes
		call CapsLetter
		cp "A"
		jr c,_devICno
		cp "Z"+1
		jr c,_devICyes
_devICno	or a
		ret
_devICyes	scf
		ret
;Таблица устройств: <имя ASCIIZ>, flags(1), pages(1).
;flags bit0 = банкированный backend (16К×4 слота);
;flags bit1 = параметр «,N» задаёт число страниц (только SPRINTER).
;pages — число виртуальных страниц для DevCheckPage (капы: OrgAsm
;поддерживает максимум MaxDevPages=128).
DevNameTab	db "SPRINTER",0
		db 3,MaxDevPages
		db "ZXSPECTRUM48",0
		db 1,4
		db "ZXSPECTRUM128",0
		db 1,8
		db "ZXSPECTRUM256",0
		db 1,16
		db "ZXSPECTRUM512",0
		db 1,32
		db "ZXSPECTRUM1024",0
		db 1,64
		db "ZXSPECTRUM2048",0
		db 1,128
		db "ZXSPECTRUM4096",0
		db 1,128		;sjasmplus: 256 страниц — ограничено 128
		db "ZXSPECTRUM8192",0
		db 1,128		;sjasmplus: 512 страниц — ограничено 128
		db "ZXSPECTRUMNEXT",0
		db 0,0			;8К/8 слотов — линейный режим
		db "AMSTRADCPC464",0
		db 1,4
		db "AMSTRADCPC6128",0
		db 1,8
		db "AMSTRADCPCPLUS",0
		db 1,32
		db "NOSLOT64K",0
		db 0,0			;плоские 64К — линейный режим
		db "NONE",0
		db 0,0
		db 0			;конец таблицы
;
;SLOT expr — слот 0..3 либо Z80-адрес. Если значение < 4, это индекс
;слота. Если значение >= 4, трактуется как Z80-адрес и слот
;вычисляется как (addr>>14).
_slot		call GetVar2		;DE = value, A = terminator
		ld (CondDelim),a
		ld a,d
		or a
		jr nz,_slotFromAddr	;d!=0 → точно адрес
		ld a,e
		cp 4
		jr c,_slotStore		;0..3 — индекс
_slotFromAddr	ld a,d
		rlca
		rlca
		and 3
_slotStore	ld (DevCurSlot),a
		ld a,(CondDelim)
		ld b,0
		ret
;
;MMU slot, page[, address] — назначает страницу слоту, опц. ставит ORG.
_mmu		call GetVar2		;DE = slot, A = terminator
		cp #20
		call z,SkipSpace
		cp #09
		call z,SkipSpace
		ld (CondDelim),a
		cp ","
		jp nz,_devSyntax
		ld a,e
		and 3
		ld (DevCurSlot),a
		ld a,(hl)
		inc hl
		call GetVar2		;DE = page
		ld (CondDelim),a
		push hl
		ld a,(DevCurSlot)
		ld c,a
		ld b,0
		ld hl,DevSlotPage
		add hl,bc
		ld a,e
		ld (hl),a
		pop hl
		ld a,(CondDelim)
		cp ","
		jr nz,_mmuDone
		ld a,(hl)
		inc hl
		call GetVar2		;DE = address
		ld (CondDelim),a
		ld (PCAddres),de
_mmuDone	ld a,(CondDelim)
		ld b,0
		ret
;
;PAGE expr — назначает страницу текущему слоту.
_page		call GetVar2		;DE = page
		ld (CondDelim),a
		push hl
		ld a,(DevCurSlot)
		ld c,a
		ld b,0
		ld hl,DevSlotPage
		add hl,bc
		ld a,e
		ld (hl),a
		pop hl
		ld a,(CondDelim)
		ld b,0
		ret
