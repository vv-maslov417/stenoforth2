\ vcfp.f - FP-сравнения vcompiler (таблица + inline-проверка в V-DISPATCH)
\ V-FCMP2,/V-FCMP0: ( setcc cmp mask -- )
: V-FCMP2, ( setcc cmp mask -- )
  V-LFP @ 0= IF S" v: FP-сравнение требует {f-локалей" TYPE CR ABORT THEN
  0xDE C, 0xD9 C, 0xDF C, 0xE0 C,
  0x80 C, 0xE4 C, C, 0x80 C, 0xFC C, C,
  0x0F C, C, 0xC0 C, 0x0F C, 0xB6 C, 0xC0 C, 0xF7 C, 0xD8 C, SAVE, 1 V+ ;
: V-FCMP0, ( setcc cmp mask -- )
  V-LFP @ 0= IF S" v: FP-сравнение требует {f-локалей" TYPE CR ABORT THEN
  0xD9 C, 0xE4 C, 0xDD C, 0xD8 C, 0xDF C, 0xE0 C,
  0x80 C, 0xE4 C, C, 0x80 C, 0xFC C, C,
  0x0F C, C, 0xC0 C, 0x0F C, 0xB6 C, 0xC0 C, 0xF7 C, 0xD8 C, SAVE, 1 V+ ;
: v-f<-a, 0x94 0x00 0x45 V-FCMP2, ;
: v-f=-a, 0x94 0x40 0x45 V-FCMP2, ;
: v-f>-a, 0x94 0x01 0x45 V-FCMP2, ;
: v-f<=-a, 0x94 0x00 0x05 V-FCMP2, ;
: V-FGE, ( -- )   \ строгое a>=b: (a>b) OR (a=b); на NaN ложь
  V-LFP @ 0= IF S" v: FP-сравнение требует {f-локалей" TYPE CR ABORT THEN
  0xDE C, 0xD9 C, 0xDF C, 0xE0 C,        \ FCOMPP ; FNSTSW AX
  0x88 C, 0xE1 C,                        \ MOV CL,AH
  0x80 C, 0xE1 C, 0x45 C,                \ AND CL,45
  0x80 C, 0xF9 C, 0x01 C,                \ CMP CL,1  (a>b)
  0x0F C, 0x94 C, 0xC0 C,                \ SETE AL
  0x80 C, 0xE4 C, 0x45 C,                \ AND AH,45
  0x80 C, 0xFC C, 0x40 C,                \ CMP AH,40 (a=b)
  0x0F C, 0x94 C, 0xC2 C,                \ SETE DL
  0x08 C, 0xD0 C,                        \ OR AL,DL
  0x0F C, 0xB6 C, 0xC0 C, 0xF7 C, 0xD8 C, \ MOVZX EAX,AL ; NEG EAX
  SAVE, 1 V+ ;
\ F>= строгое: (a>b) OR (a=b), на NaN ложь (ANS)
: v-f>=-a, V-FGE, ;
: v-f<>-a, 0x95 0x40 0x45 V-FCMP2, ;
: v-f0<-a, 0x94 0x01 0x45 V-FCMP0, ;
: v-f0=-a, 0x94 0x40 0x45 V-FCMP0, ;
: v-f0>-a, 0x94 0x00 0x45 V-FCMP0, ;
: v-f0<>-a, 0x95 0x40 0x45 V-FCMP0, ;
: v-funordered-a, 0x94 0x04 0x04 V-FCMP0, ;
\ S" в interpret-режиме отдаёт временный буфер: его адрес нельзя хранить
\ в таблице - после SAVE он указывает в мусор. Копируем имя в словарь.
CREATE V-FPNAMES 512 ALLOT
VARIABLE V-FPNP  0 V-FPNP !
VARIABLE V-FPA
VARIABLE V-FPL
VARIABLE V-FPX
: V-FP-ADD ( a u xt -- )
  V-FPX !                             \ xt обработчика
  V-FPL !                             \ длина имени
  V-FPNP @ V-FPNAMES + DUP V-FPA !    \ адрес копии в словаре
  V-FPL @ CMOVE
  V-FPL @ V-FPNP +!
  \ раскладка записи: +0 xt, +4 длина, +8 адрес имени
  \ (так их читает V-DISPATCH: COMPARE ( токен ) ( адрес@+8 длина@+4 ))
  V-FPTN @ 3 * CELLS V-FPTAB +
  DUP V-FPX @ SWAP !
  DUP CELL+ V-FPL @ SWAP !
  2 CELLS + V-FPA @ SWAP !
  1 V-FPTN +! ;
S" F<" ['] v-f<-a, V-FP-ADD
S" F=" ['] v-f=-a, V-FP-ADD
S" F>" ['] v-f>-a, V-FP-ADD
S" F<=" ['] v-f<=-a, V-FP-ADD
S" F>=" ['] v-f>=-a, V-FP-ADD
S" F<>" ['] v-f<>-a, V-FP-ADD
S" F0<" ['] v-f0<-a, V-FP-ADD
S" F0=" ['] v-f0=-a, V-FP-ADD
S" F0>" ['] v-f0>-a, V-FP-ADD
S" F0<>" ['] v-f0<>-a, V-FP-ADD
S" FUNORDERED" ['] v-funordered-a, V-FP-ADD