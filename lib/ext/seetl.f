\ stenoforth32
\ SEETL.F - измеритель времени исполнения слова.
\ Порт lib\seetl.f (SP-Forth 4.29, ~stenoforth2-1) на SP-Forth 4.30.
\ Время снимается командой RDTSC (счётчик тактов процессора).
\
\ Использование:   SEET ИМЯ
\   NRUNS   - десятичный логарифм числа повторов: 0 -> 1, 3 -> 1000, 5 -> 100000.
\             сохраняется между вызовами SEET (задать, например: 2 TO NRUNS).
\   TSC-MHZ - частота TSC в МГц (по умолчанию 4400), можно менять: 3600 TO TSC-MHZ
\
\ Замер идёт порциями, а результаты слова сбрасываются словами DISCARD
\ (целые, сдвиг указателя стека) и FDISCARD (float, n FDROP) уже ПОСЛЕ каждой
\ порции, поэтому очистка не входит в измеренное время, а стеки не растут
\ при любом NRUNS.

ONLY FORTH DEFINITIONS

REQUIRE [IF]    lib/include/tools.f
REQUIRE DEFER   lib/include/defer.f

\ В некоторых сборках DEFER есть, а IS - нет; ассемблеру IS нужен.
[UNDEFINED] IS [IF]
  : IS ( xt "name" -- ) ' >BODY ! ;
[THEN]
[UNDEFINED] ACTION-OF [IF]
  : ACTION-OF ( "name" -- xt ) ' @ ;
[THEN]
REQUIRE ASSEMBLER lib\ext\spf-asm.f

ALSO ASSEMBLER
CODE GET-TSC ( -- lo hi )
  MOV -4 [EBP], EAX
  RDTSC
  MOV -8 [EBP], EAX
  LEA EBP, -8 [EBP]
  MOV EAX, EDX
  RET
END-CODE

\ discard ( ... n -- ... ): снять n ячеек со стека сдвигом указателя.
\ Вершина стека в EAX, [EBP] - следующая ячейка.
CODE DISCARD ( ... n -- ... )
  SHL EAX, 2
  ADD EBP, EAX
  MOV EAX, [EBP]
  LEA EBP, 4 [EBP]
  RET
END-CODE
PREVIOUS

\ fdiscard ( n -- ) ( F: ... -- ): снять n значений с FP-стека
: FDISCARD ( n -- ) 0 MAX 0 ?DO FDROP LOOP ;

: 2VALUE ( d "name" -- ) CREATE HERE 2! 2 CELLS ALLOT DOES> 2@ ;
: 2TO ( "name" -- )
  ' >BODY STATE @ IF POSTPONE LITERAL POSTPONE 2! ELSE 2! THEN ;
IMMEDIATE

: V0 0 VALUE ;

V0 NRUNS
4400 VALUE TSC-MHZ

0. 2VALUE T1
0. 2VALUE T2
0. 2VALUE OVH
0. 2VALUE TICS
0. 2VALUE TOTAL

V0 XT
V0 DELTA
V0 D1
V0 D2
V0 LEFT
V0 CHUNK
V0 MAXC
V0 US
V0 REM
V0 FD1
V0 FD2
V0 FDELTA

: XT-OF-NAME ( a u -- xt|0 )
  2DUP FORTH-WORDLIST SEARCH-WORDLIST ?DUP IF DROP NIP NIP EXIT THEN
  2DUP GET-CURRENT SEARCH-WORDLIST ?DUP IF DROP NIP NIP EXIT THEN
  2DROP 0 ;

: RUNS ( -- n ) 1 NRUNS 0 ?DO 10 * LOOP ;

: SEET ( "name" -- )
  BL WORD COUNT XT-OF-NAME ?DUP 0= IF S" seet: слово не найдено" TYPE CR EXIT THEN
  TO XT
  XT NEAR_NFA DROP ID.
  ."  (10**" NRUNS . ." runs)" CR

  \ оверхед пары подряд идущих чтений TSC
  GET-TSC 2TO T1  GET-TSC 2TO T2
  T2 T1 D- 2TO OVH

  \ чистый эффект стека: сколько ячеек и сколько float остаётся после вызова
  DEPTH TO D1
  FDEPTH TO FD1
  XT EXECUTE
  DEPTH TO D2
  FDEPTH TO FD2
  D2 D1 - TO DELTA
  FD2 FD1 - TO FDELTA
  DELTA 0 > IF DELTA DISCARD THEN
  FDELTA 0 > IF FDELTA FDISCARD THEN

  DELTA 0 > FDELTA 0 > OR IF
    \ результаты есть: сбрасываем их после порции/вызова
    0. 2TO TOTAL
    RUNS TO LEFT
    FDELTA 0 > IF
      \ слово оставляет float: по одному вызову и FDISCARD после каждого
      \ (внутри вызова пик FP-стека больше FDELTA: литералы, промежуточные)
      BEGIN LEFT 0 > WHILE
        GET-TSC 2TO T1
        XT EXECUTE
        GET-TSC 2TO T2
        T2 T1 D- OVH D- TOTAL D+ 2TO TOTAL
        DELTA 0 > IF DELTA DISCARD THEN
        FDELTA FDISCARD
        LEFT 1- TO LEFT
      REPEAT
    ELSE
      \ только целые результаты: порции до 800 байт
      800 DELTA / 1 MAX TO MAXC
      BEGIN LEFT 0 > WHILE
        LEFT MAXC MIN TO CHUNK
        GET-TSC 2TO T1
        CHUNK 0 ?DO XT EXECUTE LOOP
        GET-TSC 2TO T2
        T2 T1 D- OVH D- TOTAL D+ 2TO TOTAL
        CHUNK DELTA * DISCARD
        LEFT CHUNK - TO LEFT
      REPEAT
    THEN
    TOTAL 2TO TICS
  ELSE
    GET-TSC 2TO T1
    RUNS 0 ?DO XT EXECUTE LOOP
    GET-TSC 2TO T2
    T2 T1 D- OVH D- 2TO TICS
  THEN

  TICS DUP 0< IF
    ." T = " D. ." tics (меньше накладных расходов)" CR
  ELSE
    2DROP
    TICS TSC-MHZ UM/MOD TO US TO REM
    ." T = " TICS D. ." tics "
    US 1000 /MOD . ." ms " . ." us "
    REM 1000 * TSC-MHZ / . ." ns" CR
  THEN ;

: SSEET ;
: seet SEET ;
