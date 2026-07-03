; MACRO: определение/вызов, подстановка параметров и локальные .-метки.
; Макрос Emit3 имеет параметр val и локальную метку .p; вызывается дважды
; без ошибки "повторная метка", у каждого вызова своя .p.
; Ожидаемый вывод MACRO.BIN (11 байт):
;   01 AA AA AA 01 80 BB BB BB 06 80

                org #8000
Start:  byte #01

                macro Emit3 val         ; параметр val, локальная метка .p
.p      byte val
                byte val
                byte val
                word .p                 ; адрес блока этого вызова
                endm

                Emit3 #aa               ; .p=#8001 -> AA AA AA 01 80
                Emit3 #bb               ; .p=#8006 -> BB BB BB 06 80
End:
                savebin "MACRO.BIN",Start,End-Start
