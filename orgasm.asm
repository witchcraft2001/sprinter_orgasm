;                  ┌╦═══╦┐              ┌╦═══╦┐
;                  │║   ║│┌╦═══╦┐┌╦═══╦┐│║   ║│┌╦═══╦┐┌╦═╦═╦┐
;                  │║   ║│├╬══╦╩┤│║  ─╦┬├╬═══╬┤└╩═══╦┐│║ ║ ║│
;                  └╩═══╩┘└╩  ╚═┘└╩═══╩┘└╩   ╩┘└╩═══╩┘└╩   ╩┘
;
; OrgAsm v0.30.1 is 2-pass assembler for Sprinter computer that was created
; by Igor Zhadinets in late 2002 - early 2003. Source code of historical v0.28 was
; reverse-engineered back from binary v0.28beta and based on availavle
; source code of older version 0.15 (newer source codes were lost).
; Recreation work was done by Shaos <me@shaos.net> in December 2020.
; Most actual source code for OrgAsm will be always available on GitLab:
;
; https://gitlab.com/sprinter-computer/apps/-/tree/master/OrgAsm
;
; to build the repository version use Makefile targets documented in README.md

;Deb             equ 1           ;1 - асемблить отладочный код
                                ;0 - не асемблить

                ifdef ORGASM_HOST_BUILD
                device zxspectrum128
                endif

Win0CodeOrg     equ #0180
Win1Org         equ #4000
Win2Org         equ #8000
Win3Org         equ #c000
Win2Last        equ Win3Org-1
Win1StackTop    equ #7ff0
BootDSSPage     equ #0040
BootP0Page      equ #0041
BootP1Page      equ #0042
BootCommandLine equ #0080
Start           equ Win0CodeOrg
CoreCommandLine equ Win1Org
                org Start

;
;Функции DSS Estex
;
CurDisk         equ #02
ChDisk          equ #01
Create          equ #0a
Delete          equ #0e
Open            equ #11
Close           equ #12
Read_           equ #13
Write           equ #14
Move_FP         equ #15
CurDir          equ #1e
ChDir           equ #1d
MkDir           equ #1b
SysTime         equ #21
WaitKey         equ #30
ScanKey         equ #31
ScanCKey        equ #ac
CtrlKeyMask     equ #2a
SetWin          equ #38
SetWin1         equ #39
SetWin2         equ #3a
SetWin3         equ #3b
InfoMem         equ #3c
GetMem          equ #3d
FreeMem         equ #3e
SetMem          equ #3f
Exit            equ #41
GSwitch         equ #43
ExCmdLn         equ #45
Locate          equ #52
Cursor          equ #53
Clear           equ #56
WrChar          equ #58
PutChar         equ #5b
PChars          equ #5c
;
;Функции BIOS
;
LP_Print_Atr    equ #83
EMM_Fn4         equ #c4
EMM_Fn5         equ #c5
EMM_Fn6         equ #c6
;
;Номера портов
;
Page0           equ #82
Page1           equ #a2
Page2           equ #c2
Page3           equ #e2

Main
                di
                ld sp,Win1StackTop
                ld a,(BootDSSPage)
                ld (WrtDSSPage),a
                ld a,(BootP0Page)
                ld (WrtP0Page),a
                ld a,(BootP1Page)
                ld (WrtP1Page),a
                call InstallVectors
                ld hl,BootCommandLine
                ld de,CoreCommandLine
                ld bc,128
                ldir
                ei
                ld c,SysTime
                rst #10         ;время начала компиляции
                ld (TimeComp+1),hl
                ld a,b
                ld (TimeComp),a

;                ld hl,Hello     ;приветствие программы
;                ld c,PChars
;                rst #10

                ld hl,CoreCommandLine
                ld a,(hl)       ;длина параметров командной строки
                or a
                jp z,ExitDSS

                inc hl          ;пропускаем длину параметров
                ld de,ComBuffer-1
                ld b,a
                dec b
ComStr2         inc hl
                inc de
                ld a,(hl)       ;очередной байт из ком.строки
                ld (de),a
                cp #20          ;пробел - разделитель параметров
                jr z,ComStr1
                djnz ComStr2
                inc de

ComStr1         call AddExtAsm  ;проверка наличия расширения
                xor a
                ld (de),a       ;0 - окончание первого параметра
                inc de
                ld (OutFAdr),de ;адрес имени выходного файла
                inc b
ComStr5         dec b
                jp z,ComStr4    ;больше нет параметров
                ld a,(hl)
                inc hl
                cp #20
                jr z,ComStr5    ;пропускаем пробелы

                ld ix,ComStr4
                push ix         ;на стек адрес возврата после обработки параметров
                cp "/"          ;установочные параметры
                jp z,ComStr10
                cp "-"
                jp z,ComStr10
                pop ix          ;востанавливаем стек

                dec de
                dec hl
                dec hl
ComStr6         inc hl          ;считываем имя выходного файла из ком.строки
                inc de
                ld a,(hl)       ;очередной байт из ком.строки
                ld (de),a
                cp #20          ;пробел - разделитель параметров
                jr z,ComStr7
                djnz ComStr6
                inc de

ComStr7         xor a
                ld (de),a       ;0 - окончание второго параметра
                inc de
                ld (RepFAdr),de ;адрес имени выходного файла
                inc b
ComStr8         dec b
                jp z,ComStr9    ;больше нет параметров
                ld a,(hl)
                inc hl
                cp #20
                jr z,ComStr8    ;пропускаем пробелы

                ld ix,ComStr9
                push ix         ;продолжение после обработки параметров

ComStr10        ld c,#ff
                cp "/"
                jr z,$+5
                cp "-"
                ret nz
                ld a,(hl)
                inc hl
                and #df
                cp "R"
                jr z,ComStr11
                cp "C"
                jr z,ComStr12
                cp "S" ; добавлено в v0.2X
                jp z,ComStr14
                cp "M" ; добавлено в v0.2X
                jr z,ComStr15
                cp "L"
                jr z,ComStr16
                cp "N"
                jp z,ComStr23
                cp "D"
                jp z,ComStrDef  ;sjasmplus-совместимый -DNAME[=value]
                cp "E"
                ret nz
                ld a,c
                ld (GlBufer),a

ComStr13        ld a,(hl)
                inc hl
                cp #20
                ret nz
                ld a,(hl)
                inc hl
                cp #20
                jr z,$-4
                jr ComStr10+2

ComStr11        ld a,c
                ld (RepFile),a
                jr ComStr13

ComStr12        ld a,c
                ld (CapsLabel),a
                jr ComStr13

ComStr15        ld a,c ; новое в v0.2X
                ld (SymFlag),a
                jr ComStr13

ComStr16        ld a,c
                ld (ErrFile),a
                ld a,(hl)
                or a
                jr z,ComStr13
                cp #20
                jr z,ComStr13
                cp ':'
                jr z,ComStr17
                cp '='
                jr nz,ComStr18
ComStr17        inc hl
                ld a,(hl)
                or a
                jr z,ComStr13
                cp #20
                jr z,ComStr13
ComStr18        ld de,ErrNameBuf
                xor a
                ld (ErrNameExt),a
ComStr19        ld a,(hl)
                or a
                jr z,ComStr21
                cp #20
                jr z,ComStr21
                cp '.'
                jr nz,ComStr20
                push af
                ld a,c
                ld (ErrNameExt),a
                pop af
ComStr20        ld (de),a
                inc de
                inc hl
                jr ComStr19
ComStr21        ld a,(ErrNameExt)
                or a
                jr nz,ComStr22
                ld a,'.'
                ld (de),a
                inc de
                ld a,'e'
                ld (de),a
                inc de
                ld a,'r'
                ld (de),a
                inc de
                ld (de),a
                inc de
ComStr22        xor a
                ld (de),a
                dec a
                ld (ErrNameFlag),a
                jr ComStr13

ComStr23        ld a,c
                ld (NoOutFlag),a
                jr ComStr13

;-DNAME[=value]: пишем в CmdlineDefBuf запись формата NAME\0VALUE<CR>.
;CR — терминатор выражения для калькулятора (NV1 в calc.asm), так что
;после GetVar2 HL автоматически указывает на следующую запись. Конец
;всех записей — \0 в позиции NAME (нулевой исходный init буфера).
ComStrDef       push de
                ld de,(CmdlineDefPtr)
                ;Копируем NAME до '=' / пробела / 0
ComStrDefName   ld a,(hl)
                or a
                jr z,ComStrDefNoVal
                cp #20
                jr z,ComStrDefNoVal
                cp '='
                jr z,ComStrDefHasEq
                ld (de),a
                inc de
                inc hl
                jr ComStrDefName
;'=' встречен — терминируем NAME и копируем VALUE
ComStrDefHasEq  xor a
                ld (de),a
                inc de
                inc hl          ;пропускаем '='
ComStrDefVal    ld a,(hl)
                or a
                jr z,ComStrDefValEnd
                cp #20
                jr z,ComStrDefValEnd
                ld (de),a
                inc de
                inc hl
                jr ComStrDefVal
ComStrDefValEnd ld a,#0d        ;CR — терминатор выражения для GetVar2
                ld (de),a
                inc de
                ld (CmdlineDefPtr),de
                pop de
                jp ComStr13
;Нет '=' — value по умолчанию = "1"
ComStrDefNoVal  xor a
                ld (de),a
                inc de
                ld a,'1'
                ld (de),a
                inc de
                ld a,#0d
                ld (de),a
                inc de
                ld (CmdlineDefPtr),de
                pop de
                jp ComStr13

ComStr14        push bc ; новое в v0.2X
                push hl
                ld c,Clear
                ld de,0
                ld hl,#2050
                ld b,7
                ld a,#20
                rst #10
                ld c,Locate
                ld de,#1F00
                rst #10
                pop hl
                pop bc
                jp ComStr13

;InitDeviceState: однократная инициализация state'а DEVICE-режима.
;Вызывается из Main перед ApplyCmdlineDefs. Сбрасывает DeviceMode в 0
;(линейный backend, текущее поведение OrgAsm один-в-один), помечает
;все слоты как unmapped (#FF) и обнуляет таблицу выделенных DSS-страниц
;на виртуальные. Pass-2 этот state не трогает — только директивы
;DEVICE/SLOT/MMU/PAGE.
InitDeviceState xor a
                ld (DeviceMode),a
                ld (DeviceMaxPages),a
                ld (DevCurSlot),a
                ld hl,DevSlotPage
                ld (hl),#ff
                inc hl
                ld (hl),#ff
                inc hl
                ld (hl),#ff
                inc hl
                ld (hl),#ff
                ld hl,DevPageDSSId
                ld de,DevPageDSSId+1
                ld bc,MaxDevPages-1
                ld (hl),0
                ldir
                ret

;ApplyCmdlineDefs: проходит по CmdlineDefBuf и заносит каждую запись
;NAME\0VALUE<CR> в таблицу меток через CondNewLabel. После GetVar2
;HL автоматически указывает на следующую запись (CR — терминатор
;выражения для калькулятора). Дубликат — fatal ошибка: на этапе init
;ErrorAsm-инфраструктура ещё непригодна, поэтому печатаем сами и
;выходим через DSS Exit.
ApplyCmdlineDefs
                ld hl,CmdlineDefBuf
ACDLoop         ld a,(hl)
                or a
                ret z           ;конец списка
                ;Копируем NAME в WordBuf
                ld de,WordBuf
ACDName         ld a,(hl)
                ld (de),a
                inc hl
                inc de
                or a
                jr nz,ACDName
                ;HL теперь на VALUE. Вычисляем выражение через GetVar2,
                ;который завершится на CR-терминаторе и оставит HL за CR.
                ld a,(hl)
                inc hl
                call GetVar2
                ld (LabelVar),de
                ;Проверяем дубликат через SearchLabel
                push hl
                call SearchLabel
                jp m,ACDAdd     ;не найдено → добавляем
                ;Найдено → ошибка
                ld hl,DupCmdlineDef
                ld c,PChars
                rst #10
                ld b,1
                ld c,Exit
                rst #10
ACDAdd          pop hl
                push hl
                ld de,(LabelVar)
                call CondNewLabel
                pop hl
                jr ACDLoop

ComStr4         ld hl,(OutFAdr)
                call CurSpec    ;создаем имя выходного файла
                ld a,"e"
                ld (hl),a
                inc hl
                ld a,"x"
                ld (hl),a
                inc hl
                ld a,"e"
                ld (hl),a
                inc hl
                xor a
                ld (hl),a
                inc hl
                ld (RepFAdr),hl ;адрес начала имени файла-репорта в буфере

ComStr9         ld hl,(RepFAdr) ;создаем имя файла-репорта
                call CurSpec
                ; новое в v0.2X
                ld (SomeAdr),hl
                ld a,' '
;                ld a,"r"
                ld (hl),a
                inc hl
;                ld a,"e"
                ld (hl),a
                inc hl
;                ld a,"p"
                ld (hl),a
                inc hl
                xor a
                ld (hl),a

;                if Deb
;                call PrintParam
;                endif
;
;Определение текущей конфигурации портов и включенных страниц ОЗУ
;
                ld c,EMM_Fn6
                xor a
                rst 8           ;параметры 0-го окна
;                ld hl,PageW0
                ld a,c
                cp Page0
                jp nz,ErrorDSS1
;                ld (hl),b       ;физ.номер страницы, включенной в 0-е окно
;                inc hl
;                push hl

                ld c,EMM_Fn6
                ld a,1
                rst 8           ;параметры 1-го окна
;                pop hl
                ld a,c
                cp Page1
                jp nz,ErrorDSS1
;                ld (hl),b       ;физ.номер страницы, включенной в 1-е окно
;                inc hl
;                push hl

                ld c,EMM_Fn6
                ld a,2
                rst 8           ;параметры 2-го окна
;                pop hl
                ld a,c
                cp Page2
                jp nz,ErrorDSS1
;                ld (hl),b       ;физ.номер страницы, включенной в 2-е окно
;                inc hl
;                push hl

                ld c,EMM_Fn6
                ld a,3
                rst 8           ;параметры 3-го окна
;                pop hl
                ld a,c
                cp Page3
                jp nz,ErrorDSS1
;                ld (hl),b       ;физ.номер страницы, включенной в 3-е окно

                ;ld sp,#7fff — теперь делается в самом начале Main,
                ;до любых cold resident-вызовов из cmdline-парсинга.
                call MemInfoTotal
                call MemInfoFree

                ld b,2          ;выделение памяти под таблицу меток
                ld c,GetMem
                rst #10
                jp c,Error
                ld b,2
                ld c,a
                ld (MapLabelID),bc
                ld b,0
                ld c,SetWin2
                rst #10
                jp c,Error
                xor a
                ld (TabLabel),a ;инициализация таблицы меток
                ld (MacroCount),a ;таблица макросов пуста (заполняется на 1-м проходе)

                call InitDeviceState ;DEVICE-режим выключен, слоты не назначены

                call ApplyCmdlineDefs ;вносим cmdline -DNAME[=value] метки

                ld b,1          ;выделение памяти под объектный код
                ld c,GetMem
                rst #10
                jp c,Error
                ld b,1
                ld c,a
                ld (OutFileID),bc

                ld c,GetMem     ;выделение памяти под загружаемые файлы
                rst #10
                jp c,Error
                ld b,1
                ld c,a
                ld (InFileID),bc

                ld de,OverlayLoading
                call PrintOverlayString ;печать сообщения о загрузке
                ld hl,ComBuffer
                ld de,MainFileName
                ld bc,128
                ldir
                ld hl,MainFileName
                ld (FileNameAdr),hl
                ld a,#ff
                ld (FileNamePage),a
                ld hl,MainFileName
                call LoadFile   ;загрузка исходника в память
;
;Основной цикл компиляции исходника
;
AsmF2           ld hl,CRLF
                ld c,PChars
                rst #10
                ld hl,PassText  ;печать сообщения о номере прохода
                ld c,PChars
                rst #10

                ld hl,0         ;инициализация переменных
                ld (NumString),hl
                ld (ErrorPass),hl
                xor a
                ld (CondDepth),a
                ld (MacroSkip),a
                ld (MacroDepth),a
                ld (MacroJumpFlag),a
                ld hl,MacroArgBuf
                ld (MacroArgTop),hl
                ld hl,0
                ld (MacroExpandSeq),hl
                xor a
                ld (DupActive),a
                ld (DupPendingFlag),a
                ld (DupJumpFlag),a
                ld (OutputActive),a
                dec a
                ld (CondActive),a
                ld hl,Win2Org
                ld (SaveObjAdr),hl
                call ResetObjMap
                ld hl,#8100
                ld (PCAddres),hl
                ld (RetAddres),sp
                ld hl,(RetAddres)
                dec hl
                dec hl
                ld (RetAddres),hl
                xor a
                ld (CurrentFile),a
                ld (SomeBuf),a ; новый буфер добавленный в v0.2X
                inc a
                ld (NumOpenFile),a
                ld hl,Win2Org
                xor a

NextOnPage      ld (TextPage),a ;лог.номер банки с исходником
                call SetBankAsm

AsemblFile      ld (BegString),hl
                push hl
                ld hl,(NumString)
                inc hl
                ld (NumString),hl
                ld de,Asembling+14
                call Hex2Dec    ;вычисление номера текущей строки
                ld hl,Asembling
                ld c,PChars
                rst #10         ;печать сообщения о текущей строке
                pop hl

                ld a,(MacroDepth) ;идёт расширение макроса?
                or a
                call nz,MacroExpandLine ;HL -> подставленная строка, MacroSrcNext
                call ScanString ;компиляция строки
                ld a,(MacroJumpFlag) ;если был переход/возврат макроса - HL за ним
                or a
                jr nz,AsmMacDone
                ld a,(MacroDepth)
                or a
                jr z,AsmMacDone
                ld hl,(MacroSrcNext) ;продолжить со следующей строки тела
AsmMacDone
                ld a,(DupPendingFlag)
                or a
                jr z,AsmNoDupPending
                xor a
                ld (DupPendingFlag),a
                ld (DupStartAdr),hl
                ld a,(TextPage)
                ld (DupStartPage),a
                push hl
                ld hl,(NumString)
                ld (DupStartLine),hl
                pop hl
AsmNoDupPending
                ld a,(DupJumpFlag)
                or a
                jr z,MacroJumpChk
                xor a
                ld (DupJumpFlag),a
                ld a,(DupJumpPage)
                ld (TextPage),a
                call SetBankAsm
                ld hl,(DupJumpLine)
                ld (NumString),hl
                ld hl,(DupJumpAdr)
                jp AsemblFile
MacroJumpChk    ld a,(MacroJumpFlag)    ;переход на тело/возврат макроса
                or a
                jr z,AsmNoDupJump
                xor a
                ld (MacroJumpFlag),a
                ld a,(MacroJumpPage)
                ld (TextPage),a
                call SetBankAsm
                ld hl,(MacroJumpLine)
                ld (NumString),hl
                ld hl,(MacroJumpAddr)
                jp AsemblFile
AsmNoDupJump
                push af
                push hl
                ld c,ScanKey
                rst #10         ;сканирование клавиатуры
                jr z,AsmF7
                call IsCancelKey
                jr c,AsmAbortKey
AsmPauseKey
                ld c,Cursor
                rst #10         ;положение курсора на экране
                ld e,25
                push de
                ld c,Locate
                rst #10         ;новые координаты курсора
                ld de,OverlayPrPause
                call PrintOverlayString ;печать сообщения о паузе
                ld b,0
                ld d,b
                ld e,b
                ld c,WaitKey
                rst #10         ;ожидание нажатия клавиши
                ld a,e
                cp #1b          ;нажата <Esc>?
                jp z,ExitDSS    ;принудительное завершение работы
                call IsCancelKey
                jr c,AsmAbortPauseKey
AsmContinueKey
                pop de
                ld c,Locate
                rst #10         ;текущие координаты
                ld b,50
                ld c,PutChar
AsmF8           push bc
                ld a,#20
                rst #10         ;печать пробела в текущей позиции
                pop bc
                djnz AsmF8
                ld a,#0d
                rst #10         ;в начало строки
AsmF7           pop hl
                pop af
                jr AsmNoAbort

AsmAbortKey     pop hl
                pop af
                jp UserAbort

AsmAbortPauseKey
                pop de
                jr AsmAbortKey

AsmNoAbort

AsmF5           ld a,(hl)
                or a
                jr z,AsmF1

                bit 6,h         ;проверка перехода адреса в 3-е окно
                jp z,AsemblFile
                res 6,h

                ld a,(TextPage)
                inc a           ;подключение очередных банок
                jp NextOnPage

AsmF1           ld a,(CurrentFile)
                call GoSpec     ;спецификация текущего файла
                ld de,#0008
                add hl,de
                ld a,(hl)       ;файл-родитель
                inc a
                jr z,AsmF4      ;нет include-файлов

                dec a
                ld (CurrentFile),a
                call GoSpec     ;спецификация файла-родителя
                push hl
                push hl
                ld hl,CRLF
                ld c,PChars
                rst #10         ;переход на новую строку
                ld de,OverlayContinue
                call PrintOverlayString ;печать сообщения о возврате к файлу-родителю
                pop hl
                ld de,#0009
                add hl,de
                ld a,(hl)       ;банк строки с именем файла или #ff
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                cp #ff
                jr z,AsmF6
                push de
                call SetBankAsm
                pop hl
                ld de,DataBuf
                call ErrCopySpecName
                ld hl,DataBuf
                jr AsmF6a
AsmF6           ex de,hl
AsmF6a
                call PrString   ;печать имени файла

                pop hl
                inc hl
                inc hl
                inc hl
                ld a,(hl)       ;лог.N банки, в которой был встречен include
                ld (TextPage),a
                inc hl
                call SetBankAsm ;включаем исходник-родитель
                ld e,(hl)
                inc hl
                ld d,(hl)       ;адрес строки
                inc hl
                ld c,(hl)
                inc hl
                ld b,(hl)       ;номер строки компиляции
                ld (NumString),bc
                inc hl
                ld b,(hl)
                ex de,hl        ;в hl - адрес строки со специф. файла
                ld a,#20        ;код пробела
                call SStrC2     ;пропускаем строку
                jp AsmF5

AsmF4           ld a,(PhaseFlag);вначале проверяем все флаги
                ld hl,(BegString)
                ld b,DephaseEr  ;код ошибки "Отсутствует оператор DEPHASE"
                or a
                call nz,ErrorAsm;вывод сообщения об ошибке
                ld a,(CondDepth)
                ld hl,(BegString)
                ld b,SyntaxEr
                or a
                call nz,ErrorAsm;вывод сообщения об ошибке
                ld a,(MacroSkip)
                ld hl,(BegString)
                ld b,SyntaxEr   ;тело MACRO без ENDM
                or a
                call nz,ErrorAsm
                ld a,(DupActive)
                ld hl,(BegString)
                ld b,SyntaxEr
                or a
                call nz,ErrorAsm;вывод сообщения об ошибке
                ld a,(OutputActive)
                ld hl,(BegString)
                ld b,SyntaxEr
                or a
                call nz,ErrorAsm;вывод сообщения об ошибке

                ld hl,(ErrorPass)
                ld a,l
                or h            ;проверка наличия ошибок
                jr z,AsmF3
                push hl
                ld hl,CRLF
                ld c,PChars
                rst #10         ;перевод строки
                pop hl
                call OverlayPrintErrors ;печать сообщения о кол-ве ошибок
                jp ExitDSS

AsmF3           ld c,Cursor
                rst #10         ;текущие координаты
                ld e,30
                ld c,Locate
                rst #10         ;установка координат
                ld hl,OkText
                ld c,PChars
                rst #10         ;печать сообщения о успешном завершении
                ld a,(Pass)
                or a
                jr nz,SaveOutF
                dec a           ;установка 2-го прохода
                ld (Pass),a
                ld a,"2"
                ld (PassText+5),a
                jp AsmF2
;
;Запись выходного файла
;Запись производится страницами по 16к через 3-е окно
;
SaveOutF        call SaveDirectiveFiles
                ld a,(DeviceMode)
                or a
                jp nz,TimeCalc
                ld a,(NoOutFlag)
                or a
                jr nz,SOF02
                ld de,OverlaySaving
                call PrintOverlayString ;сообшение о записи файла
                ld hl,(OutFAdr)
                call PrString   ;печать имени файла
;                ld hl,CRLF
;                ld c,PChars
;                rst #10         ;перевод строки

                ; новое в v0.2X

                ld hl,(OutFAdr)
                call CreateSub    ;вызов подпрограммы создания файла
                ld hl,(SomeAdr)
                ld a,'l'
                ld (hl),a
                inc hl
                ld a,'a'
                ld (hl),a
                inc hl
                ld a,'b'
                ld (hl),a
                xor a
                ld (GlBufer),a
                dec a
                ld (Operand1),a
                ld de,OverlayScanning
                call PrintOverlayString ;сообшение о сканировании
                call NewSub
                ld a,(OutFileID+1) ; ???
                dec a
                jr nz,SOF01
                ld de,(SaveObjAdr)
                ld a,#80
                sub d
                or e
                jr z,SOF02
SOF01           ld de,OverlaySavingText ;пропускаем CRLF
                call PrintOverlayString ;сообщение о сохранении
                ld hl,(RepFAdr)
                call PrString
                ld hl,(RepFAdr)
                call CreateSub
SOF02           ld a,(SymFlag)
                or a
                jr z,TimeCalc
                ld hl,(SomeAdr)
                ld a,'m'
                ld (hl),a
                inc hl
                ld a,'a'
                ld (hl),a
                inc hl
                ld a,'p'
                ld (hl),a
                xor a
                ld (Operand1),a
                call NewSub
                ld a,(OutFileID+1) ; ???
                dec a
                jr nz,SOF04
                ld de,(SaveObjAdr)
                ld a,#80
                sub d
                or e
                jr z,TimeCalc
SOF04           ld de,OverlaySavingText ;пропускаем CRLF
                call PrintOverlayString
                ld hl,(RepFAdr)
                call PrString
                ld hl,(RepFAdr)
                call CreateSub
;
;Расчет времени компиляции
;
TimeCalc        call OverlayTimeCalc
                jp ExitDSS

;Error infrastructure (PrintErrLocation/WriteErrLog/...) живёт в win1:
;она работает с source-памятью через win2/win3 (через SetBankAsm) и
;вызывает DSS (Cursor/WrChar/Write), которые местами трогают win-mapping.
;В cold resident-блоке остались только строки сообщений + lookup+print
;(OverlayPrintErrMsg). Сама ErrorAsm в error.asm зовёт overlay только
;для печати строки сообщения, всё остальное (location, log, source-line,
;underline) делает в win1.
;
;ErrCopySpecName также остаётся в win1 (шарится с горячим путём
;AsmF6 для печати "Return to file:").

OpenErrLog      ld a,(ErrFile)
                or a
                ret z
                ld a,(ErrOpenFile)
                or a
                ret nz
                ld a,(ErrNameFlag)
                or a
                jr z,OpenErrLog1
                ld hl,ErrNameBuf
                jr OpenErrLog2
OpenErrLog1     call MakeDefaultErrName
                ld hl,ErrNameBuf
OpenErrLog2     ld a,00100000b
                ld c,Create
                rst #10
                ret c
                ld (ErrOpenFile),a
                ret

MakeDefaultErrName
                ld hl,ComBuffer
                ld de,ErrNameBuf
MDEN1           ld a,(hl)
                ld (de),a
                inc hl
                inc de
                or a
                jr nz,MDEN1
                dec de
                dec de
                ld a,'r'
                ld (de),a
                dec de
                ld (de),a
                dec de
                ld a,'e'
                ld (de),a
                ret

CloseErrLog     ld a,(ErrOpenFile)
                or a
                ret z
                ld c,Close
                rst #10
                xor a
                ld (ErrOpenFile),a
                ret

WriteErrLog     ld a,(ErrOpenFile)
                or a
                jr nz,WriteErrLog1
                ld a,(ErrFile)
                or a
                ret z
WriteErrLog1
                push af
                push bc
                push de
                push hl
                call OpenErrLog
                ld a,(ErrOpenFile)
                or a
                jr z,WriteErrLog2
                call ErrWriteLocation
                ld hl,(ErrMsgPtr)
                call ErrWriteZ
                ld hl,ErrCRLF
                call ErrWriteZ
                ld hl,(BegString)
                call ErrWriteLine
                ld hl,ErrCRLF
                call ErrWriteZ
WriteErrLog2
                pop hl
                pop de
                pop bc
                pop af
                ret

ErrWriteLocation
                ld hl,(NumString)
                ld de,ErrLineBuf
                call Hex2Dec
                call ErrGetFileName
                call ErrWriteZ
                ld hl,ErrColon
                call ErrWriteZ
                call ErrLineStart
                call ErrWriteZ
                ld hl,ErrColonSpace
                call ErrWriteZ
                ret

PrintErrLocation
                push af
                push bc
                push de
                push hl
                ld hl,(NumString)
                ld de,ErrLineBuf
                call Hex2Dec
                call ErrGetFileName
                call ErrPrintZ
                ld a,':'
                ld c,PutChar
                rst #10
                call ErrLineStart
                call ErrPrintZ
                ld a,':'
                ld c,PutChar
                rst #10
                ld hl,CRLF
                ld c,PChars
                rst #10
                pop hl
                pop de
                pop bc
                pop af
                ret

ErrGetFileName  ld a,(CurrentFile)
                call GoSpec
                ld de,#0009
                add hl,de
                ld a,(hl)
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                cp #ff
                jr z,ErrGetFileName1
                push de
                call SetBankAsm
                pop hl
                ld de,DataBuf
                call ErrCopySpecName
                ld a,(TextPage)
                call SetBankAsm
                ld hl,DataBuf
                ret
ErrGetFileName1 ex de,hl
                ret

ErrLineStart    ld hl,ErrLineBuf
ErrLineStart1   ld a,(hl)
                cp #20
                ret nz
                inc hl
                jr ErrLineStart1

ErrPrintZ       ld a,(hl)
                or a
                ret z
                inc hl
                push hl
                ld c,PutChar
                rst #10
                pop hl
                jr ErrPrintZ

ErrWriteZ       push hl
                ld de,0
ErrWriteZ1      ld a,(hl)
                or a
                jr z,ErrWriteZ2
                inc hl
                inc de
                jr ErrWriteZ1
ErrWriteZ2      pop hl
                ld a,d
                or e
                ret z
                ld a,(ErrOpenFile)
                ld c,Write
                rst #10
                ret

ErrWriteLine    push hl
                ld de,0
ErrWriteLine1   ld a,(hl)
                or a
                jr z,ErrWriteLine2
                cp #0d
                jr z,ErrWriteLine2
                cp #0a
                jr z,ErrWriteLine2
                inc hl
                inc de
                jr ErrWriteLine1
ErrWriteLine2   pop hl
                ld a,d
                or e
                ret z
                ld a,(ErrOpenFile)
                ld c,Write
                rst #10
                ret

ErrCopySpecName
                ld a,(hl)
                inc hl
                cp #09
                jr z,ErrCopySpecName
                cp #20
                jr z,ErrCopySpecName
                cp '"'
                jr z,ErrCopyQuoted
                cp "'"
                jr z,ErrCopyQuoted
ErrCopyPlain    or a
                jr z,ErrCopyDone
                cp #09
                jr z,ErrCopyDone
                cp #20
                jr z,ErrCopyDone
                cp #0d
                jr z,ErrCopyDone
                cp #0a
                jr z,ErrCopyDone
                cp ','
                jr z,ErrCopyDone
                cp ';'
                jr z,ErrCopyDone
                ld (de),a
                inc de
                ld a,(hl)
                inc hl
                jr ErrCopyPlain
ErrCopyQuoted   ld c,a
ErrCopyQuoted1  ld a,(hl)
                inc hl
                or a
                jr z,ErrCopyDone
                cp c
                jr z,ErrCopyDone
                cp #0d
                jr z,ErrCopyDone
                cp #0a
                jr z,ErrCopyDone
                ld (de),a
                inc de
                jr ErrCopyQuoted1
ErrCopyDone     xor a
                ld (de),a
                ret

CreateSub ;в v0.2X это теперь подпрограмма
                ld a,00100000b  ;атрибут файла
                ld c,Create
                rst #10         ;создание выходного файла
                jp c,Error      ;открываем файл для записи
                ld (OpenFile),a ;файловый манипулятор
                ld bc,(OutFileID)
                ld (SaveOutID),bc
                ld hl,(PCAddres)
                ld bc,(New1)
                or a
                sbc hl,bc
                ld (SaveOutLen),hl
                ld a,(GlBufer)  ;добавлено в v0.2X
                ld (SaveExeFlag),a
                or a
                jr z,SOF1A
                ld hl,DataBuf
                ld bc,#0200
                ld d,h
                ld e,l
                inc de
                xor a
                ld (hl),a
                push hl
                push bc
                push hl
                ldir
                pop hl
                ld a,"E"
                ld (hl),a
                inc hl
                ld (hl),"X"
                inc hl
                ld (hl),a
                inc hl
                ld (hl),#01
                inc hl
                inc hl
                ld (hl),#02
                ld hl,DataBuf+16 ; ???
                ld de,(New1)
                ld (hl),e
                inc hl
                ld (hl),d
                ld de,(New2)
                inc hl
                ld (hl),e
                inc hl
                ld (hl),d
                ld de,(New3)
                inc hl
                ld (hl),e
                inc hl
                ld (hl),d
                pop de
                pop hl

                ld a,(OpenFile) ;файловый манипулятор
                ld c,Write
                rst #10         ;запись блока в память
                jp c,Error

SOF1A           ld bc,(SaveOutID)
                ld a,c          ;ID блока памяти с выходным кодом
                ld c,b          ;кол-во записываемых банок
                ld b,0

SOF1            push af
                push bc
                call CheckUserAbort
                ld c,SetWin3
                rst #10         ;банку в 3-тье окно
                jp c,Error

                pop bc
                push bc
                dec c           ;проверка на наличие еще не записанных банок
                jr z,SOF100

                ld de,16384     ;объем записываемого кода
                ld hl,Win3Org   ;начало в памяти
                ld a,(OpenFile) ;файловый манипулятор
                ld c,Write
                rst #10         ;запись блока в память
                jp c,Error

                pop bc
                pop af
                inc b
                dec c
                jr SOF1

SOF100          pop bc
                pop af
                ld a,(SaveExeFlag) ;для /E длина тела = текущий PC - адрес загрузки
                or a
                jr z,SOF102
                ld hl,(SaveOutLen)
                jr SOF101
SOF102
                or a
                ld bc,Win2Org
                ld hl,(SaveObjAdr)
                sbc hl,bc       ;вычисление объема хвоста файла
SOF101
                ex de,hl
                ld hl,Win3Org   ;начало кода
                ld a,(OpenFile) ;файловый манипулятор
                ld c,Write
                rst #10         ;запись остатка файла
                jp c,Error

                ;новое в v0.2X
                ld a,(OpenFile)
                ld c,Close
                rst #10
                jp c,Error

                xor a
                ld (OpenFile),a
                ret

;SaveDirectiveFiles, SaveRangeFile, MapSaveRange, PrepareSaveSpec,
;PrepareReadSpec, CurSpec, SaveCurPath, RestoreCurPath перенесены
;в overlay.asm. ClampSaveLen удалён (мёртвый код, не вызывался).
;В win1 остаются только тонкие трамплины (см. ниже) для callers,
;которые живут вне overlay (SaveOutF, _include, _incbin, ComStr*).

SaveDirectiveFiles
                jp OvSaveDirectiveFiles

;Трамплины SaveCurPath/RestoreCurPath — без аргументов.
SaveCurPath     jp OvSaveCurPath

RestoreCurPath  jp OvRestoreCurPath

;PrepareReadSpec и CurSpec получают входной HL через SaveNamePtr —
;перед прямым переходом аргумент пробрасываем через win1-переменную.
PrepareReadSpec
                ld (SaveNamePtr),hl
                jp OvPrepareReadSpec

CurSpec         ld (SaveNamePtr),hl
                jp OvCurSpec

ResetObjMap    xor a
                ld (ObjSegCount),a
                ld hl,ObjSegTable
                ld (ObjSegPtr),hl
                ld hl,0
                ld (ObjSegCur),hl
                ld de,#8100
                jp RegisterObjSegment

RegisterObjSegment
                push af
                push bc
                push de
                push hl
                ld a,(Pass)
                or a
                jr z,ROS9
                ld a,(ObjSegCount)
                cp MaxObjSeg
                jr nc,ROS9
                ld hl,(ObjSegPtr)
                ld (ObjSegCur),hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                push hl
                call CurrentObjOffset
                ex de,hl
                pop hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld (ObjSegPtr),hl
                ld a,(ObjSegCount)
                inc a
                ld (ObjSegCount),a
ROS9            pop hl
                pop de
                pop bc
                pop af
                ret

UpdateObjSegmentEnd
                push af
                push bc
                push de
                push hl
                ld hl,(ObjSegCur)
                ld a,h
                or l
                jr z,UOSE9
                inc hl
                inc hl
                inc hl
                inc hl
                push hl
                call CurrentObjOffset
                ex de,hl
                pop hl
                ld (hl),e
                inc hl
                ld (hl),d
UOSE9           pop hl
                pop de
                pop bc
                pop af
                ret

DevObjCopy
                ld a,(Pass)
                or a
                jp z,OC2
                push hl
                push bc
                push de
                call DevWriteBlock
                pop de
                pop bc
                pop hl
                jp OC2

DevWriteBlock
DevWB1          ld a,b
                or a
                ret z
                push hl
                call DevMapPcWrite
                ld c,b
                ld a,h
                cp #ff
                jr nz,DevWB2
                ld a,l
                add a,b
                jr nc,DevWB2
                xor a
                sub l
                ld c,a
DevWB2          ld a,b
                sub c
                push af
                ld a,c
                push af
                ld b,0
                ex de,hl
                ldir
                ex de,hl
                pop af
                ld c,a
                ld b,0
                pop af
                ex af,af' ;'
                pop hl
                add hl,bc
                ex af,af' ;'
                ld b,a
                jr DevWB1

DevMapPcWrite
                push bc
                push de
                push hl
                ld a,h
                rlca
                rlca
                and 3
                ld c,a
                ld b,0
                ld hl,DevSlotPage
                add hl,bc
                ld a,(hl)
                cp #ff
                jr nz,DevMPW1
                ld a,c
                ld (hl),a
DevMPW1         call DevMapPageWrite
                pop hl
                ld a,h
                and #3f
                or #c0
                ld h,a
                pop de
                pop bc
                ret

DevMapPageWrite
                call DevCheckPage
                ld c,a
                ld b,0
                ld hl,DevPageDSSId
                add hl,bc
                ld a,(hl)
                or a
                jr nz,DevMPWHave
                push hl
                ld b,1
                ld c,GetMem
                rst #10
                jp c,Error
                pop hl
                ld (hl),a
                call DevMapIdWin3
                jp DevZeroWin3
DevMPWHave      jp DevMapIdWin3

DevCheckPage
                ld c,a
                ld a,(DeviceMaxPages)
                or a
                jr z,DevPageError
                cp c
                jr z,DevPageError
                jr c,DevPageError
                ld a,c
                ret
DevPageError    ld a,#1f
                jp Error

DevMapIdWin3
                ld b,0
                ld c,SetWin3
                rst #10
                jp c,Error
                ret

DevZeroWin3
                ld hl,Win3Org
                ld de,Win3Org+1
                ld bc,#3fff
                ld (hl),0
                ldir
                ret

DevFreePages
                ld hl,DevPageDSSId
                ld b,MaxDevPages
DevFree1        ld a,(hl)
                or a
                jr z,DevFree2
                push hl
                push bc
                ld c,FreeMem
                rst #10
                jp c,Error
                pop bc
                pop hl
                xor a
                ld (hl),a
DevFree2        inc hl
                djnz DevFree1
                ret

CurrentObjOffset
                ld hl,(SaveObjAdr)
                ld de,Win2Org
                or a
                sbc hl,de
                ld a,(OutFileID+1)
                dec a
                ret z
COO1            ld de,#4000
                add hl,de
                dec a
                jr nz,COO1
                ret

SetBankMap      ld de,(MapLabelID)
                jr SetBankAsm1
;
;Включение банок с исходниками во 2-е и 3-е окна
;Вход: A - лог.номер банки
;
SetBankAsm
;                push hl
                ld de,(InFileID);id блока памяти с исходниками и размер блока
SetBankAsm1     ld b,a
                ld a,d
                sub b
                ld c,a          ;оставшееся кол-во страниц
                ld a,e          ;ID блока памяти
                push hl ;добавлено в v0.2X
                push af
                push bc

                ld c,SetWin2
                rst #10         ;включили страницу во второе окно
                jp c,Error

                pop bc
                pop af
                pop hl
                dec c
                ret z
                inc b
                push hl

                ld c,SetWin3
                rst #10         ;включили страницу в третье окно
                jp c,Error

                pop hl
                ret
;
;Расчет адреса начала спецификации файла
;Вход: A - номер файла
;Выход: HL - адрес начала спецификации
;
GoSpec          ld h,0
                ld l,a
                add hl,hl       ;*2
                add hl,hl       ;*4
                ld d,h
                ld e,l
                add hl,hl       ;*8
                add hl,de       ;*12
                ld de,TblLoadFile
                add hl,de       ;начало описателя файла в таблице
                ret
;
;Загрузка файла в память
;Вход:HL - строка с именем файла
;Выход: HL - адрес загрузки файла
;Загрузка производится блоками по 16к через 3-е окно
;
LoadFile
                push hl
                call PrString   ;имя загружаемого файла на экран
                pop hl

                ld a,(Pass)     ;номер прохода
                or a
                jr z,LF5        ;переход на загрузку файла в память

                ld a,(NumOpenFile);номер загружаемого файла
                inc a           ;номер для слдующего файла
                ld (NumOpenFile),a
                dec a
                ld (CurrentFile),a
                call GoSpec     ;спецификация включаемого файла
                ld a,(hl)
                ld (TextPage),a ;1-ая лог.банка с исходником
                inc hl
                ld e,(hl)       ;адрес загрузки в страницу
                inc hl
                ld d,(hl)
                ex de,hl
                push hl
                jp LF6

LF5             ld a,1
                ld c,Open
                rst #10         ;открываем файл на чтение
                jp c,Error
                ld (OpenFile),a ;файловый манипулятор
                xor a
                ld (LastLineCR),a

                ld bc,(InFileID);ID блока с исходниками
                ld hl,(AdrOpenFile);адрес начала загрузки файла
                inc hl
                dec b           ;номер последней лог.страницы в блоке
                call ExtMemLF   ;расширить блок, если нужно

                push hl         ;адрес загрузки файла в 3 окно
                push hl
                push hl
                ld a,(NumOpenFile)
                inc a
                cp MaxLoadFile+1
                jr c,LF1

                ld hl,(BegString)
                ld b,IncludeEr  ;ошибка "Слишком много include файлов"
                call ErrorAsm   ;печать сообщения об ошибке
                jp ExitDSS      ;выход из программы

LF1             ld (NumOpenFile),a
                dec a
                call GoSpec     ;начало спецификации файла
                pop de
                push af
                ld a,b
                dec a
                ld (hl),a       ;лог.номер банки в блоке -1
                ld (TextPage),a ;лог.банка с началом загруженного файла -1
                inc hl
                ld (hl),e       ;адрес загрузки файла, мл.байт
                inc hl
                ld (hl),d       ;адрес загрузки файла, ст.байт
                ld de,#0006
                add hl,de
                ld a,(CurrentFile)
                ld (hl),a       ;файл-родитель
                inc hl
                ld a,(FileNamePage)
                ld (hl),a       ;банк строки с именем файла или #ff
                inc hl
                ld de,(FileNameAdr)
                ld (hl),e       ;адрес строки с именем файла
                inc hl
                ld (hl),d
                pop af
                ld (CurrentFile),a

LF4             call CheckUserAbort
                push bc
                ld a,c
                ld c,SetWin3
                rst #10         ;банку в 3-е окно
                jp c,Error
                pop bc
                pop de
                ld hl,#0000
                or a
                sbc hl,de
                ex de,hl        ;DE - кол-во загружаемых байт
                push bc
                push hl
                ld a,(OpenFile) ;файловый манипулятор
                ld c,Read_
                rst #10         ;читаем файл в память
                jp c,Error

                ;конвертация LF в CR для исходников с unix line endings
                ex (sp),hl      ;HL=начало прочитанного блока
                push hl
                push de
                push af
                ld b,d
                ld c,e
LFconv1         ld a,b
                or c
                jr z,LFconv2
                ld a,(hl)
                cp #0d
                jr z,LFconv4
                cp #0a
                jr nz,LFconv5
                ld a,(LastLineCR)
                or a
                jr nz,LFconv6
                ld (hl),#0d
                jr LFconv6
LFconv4         ld a,1
                ld (LastLineCR),a
                jr LFconv3
LFconv5         xor a
                ld (LastLineCR),a
                jr LFconv3
LFconv6         xor a
                ld (LastLineCR),a
LFconv3         inc hl
                dec bc
                jr LFconv1
LFconv2         pop af
                pop de
                pop hl
                ex (sp),hl

                or a            ;прочитаны все байты?
                jr nz,LF3

                pop hl
                pop bc
                call ExtMemLF1  ;расширяем блок памяти
                push hl
                jr LF4

LF3             pop hl          ;адрес начала загрузки
                pop bc          ;номер последней лог.страницы и id-блока
                add hl,de       ;первый байт после загруженного файла
                push hl
                ld a,#0d        ;символ окончания строки
                dec hl
                cp (hl)         ;есть символы окончания строки?
                jr z,LF7
                dec hl
                cp (hl)
                jr z,LF7
                pop hl
                ld (hl),a       ;записываем код окончания строки
                inc hl
                call ExtMemLF   ;расширяем, если нужно блок
                push hl
LF7             pop hl
                xor a           ;ноль в конец файла
                ld (hl),a
                ld (AdrOpenFile),hl;адрес загрузки следующего файла
                inc b
                ld a,b
                ld (InFileID+1),a;новый размер блока памяти
                ld a,(OpenFile) ;файловый манипулятор
                ld c,Close
                rst #10         ;закрываем файл
                jp c,Error

                xor a
                ld (OpenFile),a ;обнуляем файловый манипулятор
                call MemInfoFree;сообщение об оставшейся свободной памяти
LF6             ld a,(TextPage)
                ld b,a
                inc b           ;номер банки с началом файла
                ld a,(InFileID) ;id блока с исходниками
                ld c,SetWin3
                rst #10         ;включаем в 3-е окно
                jp c,Error

                pop hl
                ret
;
;Расширение блока памяти для загружаемых листингов
;HL - адрес загрузки; BC - лог.номер последней страницы и id блока
;
ExtMemLF        xor a
                cp h            ;нужна ли новая банка?
                ret nz

ExtMemLF1       inc b
                inc b
                ld a,c
                push bc         ;размер блока и его id
                ld c,SetMem
                rst #10         ;расширить блок
                jp c,Error

                pop bc
                dec b
                ld hl,Win3Org   ;корректируем адрес загрузки
                ret

;Вывод на экран строки с информацией о свободной памяти
;
MemInfoFree     jp OverlayMemInfoFree
;
;Выводит на экран строку с информацией об общей памяти
;
MemInfoTotal    jp OverlayMemInfoTotal

PrintOverlayString
                jp OverlayPrintString
;
;Производит перевод кол-ва банок в кБ с преобразованием в строку символов
;
CalcMem         add hl,hl       ;вычисление размера памяти в кБ
                add hl,hl       ;x4
                add hl,hl       ;x8
                add hl,hl       ;x16

Hex2Dec         push de
                ld bc,-10000
                ld a,#ff
                inc a
                add hl,bc
                jr c,$-2
                sbc hl,bc
                add a,#30
                ld (de),a
                inc de

                ld bc,-1000
                ld a,#ff
                inc a
                add hl,bc
                jr c,$-2
                sbc hl,bc
                add a,#30
                ld (de),a
                inc de

                ld bc,-100
                ld a,#ff
                inc a
                add hl,bc
                jr c,$-2
                sbc hl,bc
                add a,#30
                ld (de),a
                inc de

Hex2Dec2        ld bc,-10
                ld a,#ff
                inc a
                add hl,bc
                jr c,$-2
                sbc hl,bc

                add a,#30
                ld (de),a
                inc de

                ld a,l
                add a,#30
                ld (de),a

                pop hl
                ld a,#30
                ld bc,#0420
H2D1            cp (hl)
                ret nz
                ld (hl),c
                inc hl
                djnz H2D1
                ret

IsCancelKey     ld a,e
                cp #1b
                jr z,IsCancelKey2
                ld a,b
                and CtrlKeyMask
                jr z,IsCancelKey1
                ld a,d
                cp ScanCKey
                scf
                ret z
IsCancelKey1    or a
                ret
IsCancelKey2    scf
                ret

CheckUserAbort  push af
                push bc
                push de
                push hl
                ld c,ScanKey
                rst #10
                jr z,CUA1
                call IsCancelKey
                jr c,CUA2
CUA1            pop hl
                pop de
                pop bc
                pop af
                ret
CUA2            pop hl
                pop de
                pop bc
                pop af

UserAbort       ld hl,1
                ld (ErrorPass),hl
                ld de,OverlayAbortMsg
                call PrintOverlayString
                jp ExitDSS
;
;Вызов функций DSS с установкой стека и страницы.
;
DSS;             ld (StackPr),sp ;запоминаем текущий стек программы
;                push af
;                in a,(#c2)      ;номер страницы, включенной во 2-е окно
;                ld (PageN),a    ;запоминаем в переменной
;                ld a,(PageW2)   ;востанавливаем системную страницу
;                out (#c2),a     ;установили страницу
;                pop af
;                ld sp,#bfff     ;установили стек
                ex af,af' ;'
                exx
                push af
                push bc
                push de
                push hl
                ex af,af' ;'
                exx
                rst #10         ;выполнение функции DSS
                jp c,Error      ;выход, если произошла ошибка
                ex af,af' ;'
                exx
                pop hl
                pop de
                pop bc
                pop af
                ex af,af' ;'
                exx
;                ld sp,(StackPr) ;установили стек программы
;                push af
;                ld a,(PageN)    ;востановили страницу программы
;                out (#c2),a
;                pop af
                ret
;
;Вызов функций BIOS с установкой стека и страницы.
;
;BIOS            ld (StackPr),sp ;запоминаем текущий стек программы
;                push af
;                in a,(#c2)      ;номер страницы, включенной во 2-е окно
;                ld (PageN),a    ;запоминаем в переменной
;                ld a,(PageW2)   ;востанавливаем системную страницу
;                out (#c2),a     ;установили страницу
;                pop af
;                ld sp,#bfff     ;установили стек
;                ex af,af' ;'
;                exx
;                push af
;                push bc
;                push de
;                push hl
;                ex af,af' ;'
;                exx
;                rst #08         ;выполнение функции DSS
;                jp c,Error      ;выход, если произошла ошибка
;                ex af,af' ;'
;                exx
;                pop hl
;                pop de
;                pop bc
;                pop af
;                ex af,af' ;'
;                exx
;                ld sp,(StackPr) ;установили стек программы
;                push af
;                ld a,(PageN)    ;востановили страницу программы
;                out (#c2),a
;                pop af
;                ret

;
;Выход в DSS с освобождением занятой памяти и закрытием файла
;
ExitDSS         jp OverlayExitDSS
;
;Выход из программы с ошибкой
;
ErrorDSS1       jp OverlayErrorDSS1
ErrorDSS
;                push af
;                ld a,(PageW2)
;                out (#c2),a     ;установили страницу
;                pop af
;                ld sp,#bfff     ;установили стек
;
Error           jp OverlayError

;                include scanstr
;                include scancmnd
;                include d_mnem
;                include d_cmnd
;                include d_oprnd
;                include d_label
;                include calc
;                include util
;                include error

                include "scanstr.asm"
                include "scancmnd.asm"
                include "d_mnem.asm"
                include "d_cmnd.asm"
                include "d_oprnd.asm"
                include "d_label.asm"
                include "calc.asm"
                include "util.asm"
                include "error.asm"

;                include "debug.asm"
;
;
Win0End

                org Win1Org
Win1Start
                ds 256         ;CoreCommandLine/ErrNameBuf/MainFileName
                include "win1_rt.asm"

ErrorPort       db "Invalid RAM-port",13,10,0
PassText        db "Pass 1",13,10,0
Asembling       db "Current line: 00000",13,0
;PrPCAddres      db "(00000)",13,0
ErrLineBuf      db "00000",0
ErrColon        db ":",0
ErrColonSpace   db ": ",0
ErrCRLF         db 13,10,0
CRLF            db 10,13,0
ErrMsgBuf       ds 48           ;буфер под копию сообщения ошибки
                                ;(cold-блок кладёт сюда строку для WriteErrLog)
OkText          db "O'Key!",13,10,0
DupCmdlineDef   db 13,10,"Duplicate command-line define",13,10,0

OpenFile        db 0            ;признак откр.файла (<>0 - есть откр.файл)
;OpenMem         db 0            ;кол-во занятых блоков памяти
Pass            db 0            ;номер прохода компилятора
InFileID        dw 0            ;ID и размер блока памяти под исходники (2)
OutFileID       dw 0            ; -"- под выходной код (2)
MapLabelID      dw 0            ; -"- под таблицу меток (2)
RepFileID       dw 0            ; -"- под файл репорта (2)
CapsLabel       db 0            ;#ff - все символы метки переводятся в
                                ;верхний регистр; #00 - нет
GlBufer         db 0            ;#ff - единый буфер для всех меток
                                ;#00 - локальный буфер для каждого листинга
RepFile         db 0            ;#ff - создавать файл репорт
                                ;#00 - не создавать
SymFlag         db 0            ;#ff - создавать таблицу символов (новое в v0.28)
                                ;#00 - не создавать
ErrFile         db 0            ;#ff - создавать файл ошибок
ErrOpenFile     db 0            ;манипулятор файла ошибок
ErrNameFlag     db 0            ;#ff - имя файла ошибок задано явно
ErrNameExt      db 0            ;#ff - в имени файла ошибок есть расширение
ErrMsgPtr       dw 0            ;адрес текста последней ошибки
PCExpr1First    db 0            ;первый символ выражения 1-го операнда
PCExpr1Adr      dw 0            ;адрес выражения 1-го операнда
PCExpr2First    db 0            ;первый символ выражения 2-го операнда
PCExpr2Adr      dw 0            ;адрес выражения 2-го операнда
PCExprIndex     db 0            ;номер разбираемого операнда
RelExprIndex    db 0            ;номер операнда относительного перехода
AdcEmitPtr      dw 0            ;emit-рутина для ADD/ADC/SBC
;ErrNameBuf и MainFileName переиспользуют память CoreCommandLine
;(#4000-#40FF). Командная строка нужна только в Main для парсинга
;и копируется в ComBuffer; после этого область #4000 свободна.
;ErrNameBuf пишется ещё во время разбора /L=name — это безопасно,
;т.к. запись идёт линейно от #4000, а HL читает /L=name уже из
;#400D+. Расстояние HL-DE остаётся положительным.
ErrNameBuf      equ CoreCommandLine        ;128 байт #4000-#407F
MainFileName    equ CoreCommandLine+128    ;128 байт #4080-#40FF
NoOutFlag       db 0            ;#ff - не создавать неявный выходной файл
FileNamePage    db 0            ;банк строки с именем загружаемого файла
FileNameAdr     dw 0            ;адрес строки с именем загружаемого файла
PhaseFlag       db 0            ;#00 - не было PHASE
                                ;#ff - установлен PHASE
New1            dw #8100        ; появилось в v0.2X
New2            dw #8100        ; появилось в v0.2X
New3            dw Win2Last     ; появилось в v0.2X

EndLabel        db #00          ;старший байт конца таблицы меток

SaveObjAdr      dw Win2Org      ;адрес записи байта obj-кода в память
SaveOutID       dw 0            ;сохраненный ID/размер выходного кода
SaveOutLen      dw 0            ;сохраненная длина EXE-кода
SaveExeFlag     db 0            ;сохраненный признак генерации EXE-префикса
SaveReqCount    db 0            ;количество директив SAVE/SAVEBIN
SaveReqPtr      dw SaveReqTable ;следующая запись SAVE/SAVEBIN
SaveReqCur      dw 0            ;текущая запись при сохранении
SaveReqTypeTmp  db 0            ;тип текущей записи SAVE*
SaveReqPageTmp  db 0            ;страница текущей SAVEDEV-записи
SaveReqSlotsTmp ds 4            ;snapshot slot->page для device SAVEBIN
SaveStartTmp    dw 0            ;рабочий адрес SAVE/SAVEBIN
SaveLenTmp      dw 0            ;рабочая длина SAVE/SAVEBIN
SaveChunkTmp    dw 0            ;рабочая длина очередного device-блока
IncBinLoopTmp   dw 0            ;оставшиеся 64K-сегменты INCBIN
IncBinRemainTmp dw 0            ;оставшиеся байты текущего сегмента INCBIN
SaveObjOffTmp   dw 0            ;смещение SAVE/SAVEBIN в объектном блоке
SaveOff         dw 0            ;рабочее смещение в окне #c000
SaveCurPage     db 0            ;рабочая страница выходного блока
SaveDirPtr      dw 0            ;каталог для SAVE/SAVEBIN
SaveNamePtr     dw 0            ;имя файла после перехода в каталог SAVE
SaveSpecSlash   db 0            ;разделитель пути, временно заменяемый на #00
SaveCurDisk     db 0            ;диск перед загрузкой INCLUDE
SaveCurDir      ds 128          ;каталог перед загрузкой INCLUDE
CmdlineDefPtr   dw CmdlineDefBuf ;следующая свободная позиция в CmdlineDefBuf
CmdlineDefBuf   ds 128          ;cmdline -DNAME[=value] записи NAME\0VALUE\0...
                                ;терминатор — \0 в позиции NAME (т.е. два
                                ;\0 подряд после последней записи)
ObjSegCount     db 0            ;количество сегментов объектного кода
ObjSegPtr       dw ObjSegTable  ;следующая запись сегмента
ObjSegCur       dw 0            ;текущий сегмент для ObjCopy
ObjSegPcTmp     dw 0
ObjSegObjTmp    dw 0
ObjSegLenTmp    dw 0
ObjSegDeltaTmp  dw 0
ObjSegNextTmp   dw 0
LastLineCR      db 0            ;предыдущий прочитанный байт был CR
CondActive      db #ff          ;#ff - текущий блок активен, #00 - пропуск
CondDepth       db 0            ;глубина условной компиляции
MacroSkip       db 0            ;>0 - идёт пропуск тела MACRO (глубина вложенности)
MacroDepth      db 0            ;глубина активного расширения макроса
MacroJumpFlag   db 0            ;#01 - главному циклу перейти на MacroJump*
MacroJumpPage   db 0            ;цель перехода: лог.страница исходника
MacroJumpAddr   dw 0            ;цель перехода: адрес строки
MacroJumpLine   dw 0            ;цель перехода: номер строки
MacroBodyPage   db 0            ;результат MacroFind: старт тела (страница)
MacroBodyAddr   dw 0            ;результат MacroFind: старт тела (адрес)
MacroBodyLine   dw 0            ;результат MacroFind: старт тела (номер строки)
MacroRecPtr     dw 0            ;адрес записи макроса при захвате (парсинг)
CondDelim       db 0            ;текущий разделитель условной директивы
CondValue       db 0            ;рабочее значение условия
CondPage2       db 0            ;рабочее сохранение окна Page2
CondPage3       db 0            ;рабочее сохранение окна Page3
DupActive       db 0            ;#ff - идет блок DUP
DupPendingFlag  db 0            ;#ff - сохранить начало DUP-блока после строки
DupJumpFlag     db 0            ;#ff - вернуться к началу DUP-блока
DupCount        dw 0            ;оставшееся количество повторов
DupStartAdr     dw 0            ;адрес первой строки DUP-блока
DupStartLine    dw 0            ;номер строки перед первой строкой блока
DupStartPage    db 0            ;страница первой строки DUP-блока
DupJumpAdr      dw 0            ;адрес перехода к началу блока
DupJumpLine     dw 0            ;номер строки для перехода
DupJumpPage     db 0            ;страница перехода
OutputActive    db 0            ;#ff - открыт диапазон OUTPUT
OutputStart     dw 0            ;начальный адрес диапазона OUTPUT
OutputReqPtr    dw 0            ;адрес записи OUTPUT в таблице SAVE
OutputReqLenPtr dw 0            ;адрес длины в записи SAVE для OUTEND
SaveSP          dw 0            ;сохранение SP при разборе DB/DW
NumOpenFile     db #00          ;порядковый номер открываемого файла
CurrentFile     db #ff          ;номер текущего ассемблируемого файла
AdrOpenFile     dw Win2Last     ;адрес начала загрузки очередного файла -1
MaxLoadFile     equ 64          ;максимальное количество исходных файлов
LoadFileRecSize equ 12          ;размер записи TblLoadFile
                ;+0 - номер банки загрузки файла -1 (1)
                ;+1 - адрес загрузки файла в 3-е окно (2)
                ;+3 - номер банки с include-строкой (1)
                ;+4 - адрес строки с именем подключаемого файла (2)
                ;+6 - номер include-строки (2)
                ;+8 - номер файла возврата (1)
                ;+9 - банк строки с именем файла или #ff для основного файла (1)
                ;+10 - адрес строки с именем файла (2)
TabLabel        equ Win2Org     ;начало таблицы меток
;Таблица макросов (Stage: макросы). Заполняется на 1-м проходе, живёт до
;конца компиляции. Тело хранится ПО ССЫЛКЕ на резидентный исходник.
;Запись фиксированного размера:
;  имя (ASCIIZ, MacroNameLen)
;  параметры (packed ASCIIZ-список, двойной 0 в конце, MacroParmsLen)
;  bodyPage(1) + bodyAddr(2) + bodyLine(2)
MaxMacro        equ 16          ;максимум определений макросов
MacroNameLen    equ 20          ;имя макроса с 0-терминатором
MacroParmsLen   equ 40          ;packed-список имён параметров
MacroBodyOff    equ MacroNameLen+MacroParmsLen
MacroRecSize    equ MacroBodyOff+5
MacroCount      db 0            ;число определённых макросов
MacroTbl        ds MacroRecSize*MaxMacro
MaxMacroDepth   equ 8           ;максимальная вложенность расширений
;Стек контекста на каждый активный вызов:
;  retPage(1)+retAddr(2)+retLine(2)+recPtr(2)+argOff(2)+seq(2) = 11 байт.
;recPtr — запись макроса (для имён параметров), argOff — смещение
;аргументов текущего вызова в MacroArgBuf, seq — номер расширения для
;суффикса локальных .-меток.
MacroCtxSize    equ 11
MacroRetStk     ds MacroCtxSize*MaxMacroDepth
MacroArgBuf     ds 256          ;аргументы вызовов (packed ASCIIZ, стек по offset)
MacroArgTop     dw 0            ;след.свободное смещение в MacroArgBuf
MacroSubBuf     ds 256          ;строка тела после подстановки (для ScanString)
MacroTokBuf     ds 40           ;текущий идентификатор при подстановке
MacroSrcNext    dw 0            ;адрес следующей строки исходника при расширении
MacroRecFound   dw 0            ;запись макроса, найденного MacroFind
MacroArgOffTmp  dw 0            ;argOff текущего вызова (для MacroPushRet)
MacroExpandSeq  dw 0            ;счётчик расширений (суффикс .-меток); сброс на проход
MaxSaveReq      equ 8
SaveReqTypeLinear equ 0
SaveReqTypeDevMap equ 1
SaveReqTypeDevPage equ 2
SaveReqNameLen  equ 64
SaveReqNameOff  equ 10          ;start,len,type,page,slots[4]
SaveReqSize     equ SaveReqNameOff+SaveReqNameLen
SaveReqTable    ds SaveReqSize*MaxSaveReq
MaxObjSeg       equ 32
ObjSegSize      equ 6
ObjSegTable     ds ObjSegSize*MaxObjSeg
TblLoadFile     ds LoadFileRecSize*MaxLoadFile
MaxCond         equ 16
CondParent      ds MaxCond      ;активность родительского блока
CondSeen        ds MaxCond      ;истинная ветка текущего IF уже была
CondAct         ds MaxCond      ;активность текущего уровня
;DEVICE-режим (Stage 5 — banked output). По умолчанию DeviceMode=0
;и весь backend работает в линейном режиме (один OutFileID-блок,
;поведение байт-в-байт с предыдущими версиями). Включается директивой
;DEVICE SPRINTER[,N]; выключается DEVICE NONE.
DeviceMode      db 0            ;0=linear (default), 1=SPRINTER banked
DeviceMaxPages  db 0            ;N из DEVICE SPRINTER,N (1..MaxDevPages)
DevCurSlot      db 0            ;текущий слот, выбранный директивой SLOT
DevSlotPage     ds 4            ;виртуальная страница, привязанная к слоту
                                ;(#FF — слот не назначен)
DevNamePtr      dw 0            ;начало имени в директиве DEVICE (парсинг)
DevFlagsTmp     db 0            ;флаги найденного устройства (парсинг)
MaxDevPages     equ 128         ;максимум поддерживаемых виртуальных страниц
                                ;(2 МБ банкированного output'а)
DevPageDSSId    ds MaxDevPages  ;DSS block ID на каждую вирт.страницу
                                ;(0 — страница ещё не аллоцирована)

                include "overlay.asm"
CoreEnd
;FileID          equ $           ;id открытого файла (1)
;MemID           equ FileID+1    ;адрес таблицы выделенной памяти (2)
;MemID           equ $           ;адрес таблицы выделенной памяти (2)

RepFAdr         equ $          ;адрес начала имени файла репорта (2)
SomeAdr         equ RepFAdr+2  ;новый адрес в v0.28 (2)
OutFAdr         equ SomeAdr+2  ;адрес начала имени выходного файла (2)
Operand1        equ OutFAdr+2   ;код первого операнда (1)
Operand2        equ Operand1+1  ;код второго операнда (1)
Var1            equ Operand2+1  ;2-х байтное значение переменной (2)
Var2            equ Var1+2      ;значение смещения в командах с инд.рег. (1)
SPOp            equ Var2+1      ;вершина стека операций (1)
SPNum           equ SPOp+1      ;вершина стека значений (1)
TextPage        equ SPNum+3     ;оставшееся кол-во банок с текстом (1)
RetAddres       equ TextPage+1  ;адрес возврата при возникновении ошибки (2)
NumString       equ RetAddres+2 ;номер обрабатываемой строки (2)
BegString       equ NumString+2 ;адрес начала текущей строки в памяти (2)
LabelVar        equ BegString+2 ;значение метки (2)
ErrorPass       equ LabelVar+2  ;кол-во ошибок компиляции (2)
PCAddres        equ ErrorPass+2 ;адрес компиляции (2)
OrgAddres       equ PCAddres+2  ;адрес ассемб. при переходе на PHASE (2)
PhaseAddres     equ OrgAddres+2 ;значение PHASE адреса (2)
TimeComp        equ PhaseAddres+2;время начала компиляции (3)
CmndBuf         equ TimeComp+3  ;буфер команды или мнемоники (10)
WordBuf         equ CmndBuf+10  ;буфер калькулятора, буфер под мету и др.(255)
SomeBuf         equ WordBuf+255 ;добавлено для совместимости с v0.2X (255)
DataBuf         equ SomeBuf+255 ;буфер под объектный код (255)
StackOp         equ DataBuf+255 ;стек операций калькулятора (96)
StackNum        equ StackOp+96  ;стек членов выражения (96)
ComBuffer       equ StackNum+96 ;начало буфера параметров ком.строки
                ;данные распологаются следующим образом:
                ;диск, путь ,имя и расширение входного файла
                ;#00 - признак окончания 1-го параметра
                ;диск, путь ,имя и расширение выходного файла
                ;#00 - признак окончания 2-го параметра
                ;диск, путь ,имя и расширение файла-репорта
                ;#00 - признак окончания 3-го параметра
;Далее размещается таблица выделенных блоков памяти (2 байта на каждый блок,
;1-ый ббайт - idблока памяти, 2-ой - размер блока в банках)
;
; 1 блок - таблица меток
; 2 блок - объектный код
; 3 блок - исходный листинг
; 4 блок - репорт о процессе компиляции (?)

                ; ComBuffer должен полностью помещаться в win1 (#4000-#7FFF),
                ; иначе записи в командную строку и спецификации файлов уходят
                ; в win2 поверх таблицы меток. См. инцидент 2026-05-07.
                ifdef ORGASM_HOST_BUILD
                assert Start = #0180, "ASRT Start"
                assert Win0End <= #4000, "ASRT Win0End"
                assert Win1Start = #4000, "ASRT Win1Start"
                assert CoreCommandLine = #4000, "ASRT CoreCommandLine"
                assert CoreEnd < Win1StackTop, "ASRT CoreEnd"
                assert ComBuffer + 128 <= Win1StackTop, "ASRT ComBuffer overflows win1"
                endif

                ifdef ORGASM_HOST_BUILD
                savebin "out/win0.bin",Start,Win0End-Start
                savebin "out/win1.bin",Win1Start,CoreEnd-Win1Start
                endif
                ifdef ORGASM_SELF_BUILD
                savebin "OUT\WIN0.BIN",Start,Win0End-Start
                savebin "OUT\WIN1.BIN",Win1Start,CoreEnd-Win1Start
                endif

;                END
