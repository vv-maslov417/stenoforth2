\ infix.f -- инфиксные выражения для StenoForth (SP-Forth 4.29 + lib\nloc25.f)
\
\   
\   1 2 3 f                \ -> 7
\
\ (i ... ) читает токены выражения, переводит их в постфиксную запись
\ и выполняет EVALUATE, поэтому локальные переменные и локальные слова
\ разрешает штатный механизм NOTFOUND из lib\nloc25.f.
\
\ Приоритеты: унарный минус 40, * / MOD 30, + - 20, сравнения 10.
\ Скобки ( ) группируют. Операнды -- имена и целые числа.

\ текущий токен
VARIABLE itok
VARIABLE ilen

\ отложенная копия текущего токена (для оператора, который ждёт снятия стека)
CREATE itxt 64 ALLOT
VARIABLE ikeep#
VARIABLE ix

: i-keep ( -- )               \ itok/ilen -> itxt, ilen обнуляется
  0 ikeep# !
  BEGIN ilen @ 0> WHILE
    itok @ C@ itxt ikeep# @ + C!
    itok 1+!  ikeep# 1+!  -1 ilen +!
  REPEAT ;

: i-str ( a u -- )            \ сделать (a u) текущим токеном
  >R itok !  R> ilen ! ;

\ буфер постфиксной записи
CREATE ibuf 8192 ALLOT
VARIABLE iout

: i-put ( -- )                \ дописать текущий токен и пробел
  BEGIN ilen @ 0> WHILE
    itok @ C@ ibuf iout @ + C!
    itok 1+!  iout 1+!  -1 ilen +!
  REPEAT
  BL ibuf iout @ + C!
  1 iout +! ;

\ стек операторов
CREATE iopb 1024 ALLOT
VARIABLE iopb#
CREATE iopofs 64 CELLS ALLOT
CREATE ioplen 64 CELLS ALLOT
CREATE ioppr  64 CELLS ALLOT
VARIABLE iocnt
VARIABLE ipar
VARIABLE ivolt                \ 1 - предыдущий токен был операндом
VARIABLE idone
VARIABLE ithr
VARIABLE ifl

: i-save ( p -- )             \ сохранить отложенный токен как оператор
  ioppr  iocnt @ CELLS + !
  ikeep# @ ioplen iocnt @ CELLS + !
  iopb# @ iopofs iocnt @ CELLS + !
  0 ix !
  BEGIN ix @ ikeep# @ < WHILE
    itxt ix @ + C@  iopb iopb# @ + C!
    iopb# 1+!  1 ix +!
  REPEAT
  1 iocnt +! ;

: i-load ( -- p )             \ снять оператор: текст -> itok/ilen
  -1 iocnt +!
  ioplen iocnt @ CELLS + @ ilen !
  iopofs iocnt @ CELLS + @ iopb + itok !
  ioppr  iocnt @ CELLS + @ ;

: i-peek ( -- p )  ioppr iocnt @ 1- CELLS + @ ;

\ снять в текст операторы с приоритетом >= p; метка "(" имеет приоритет -1
: i-flush ( p -- )
  ithr !  0 ifl !
  BEGIN ifl @ 0= iocnt @ 0> AND WHILE
    i-peek ithr @ <
    IF   1 ifl !
    ELSE i-load DROP i-put
    THEN
  REPEAT ;

\ приоритет оператора по текущему токену
: i-op? ( -- prec f )
  ilen @ 1 = IF
    itok @ C@
    DUP [CHAR] + = IF DROP 20 TRUE EXIT THEN
    DUP [CHAR] - = IF DROP 20 TRUE EXIT THEN
    DUP [CHAR] * = IF DROP 30 TRUE EXIT THEN
    DUP [CHAR] / = IF DROP 30 TRUE EXIT THEN
    DUP [CHAR] = = IF DROP 10 TRUE EXIT THEN
    DUP [CHAR] < = IF DROP 10 TRUE EXIT THEN
    DUP [CHAR] > = IF DROP 10 TRUE EXIT THEN
    DROP 0 FALSE EXIT
  THEN
  ilen @ 2 = IF
    itok @ C@ [CHAR] < = itok @ 1+ C@ [CHAR] = = AND IF 10 TRUE EXIT THEN
    itok @ C@ [CHAR] > = itok @ 1+ C@ [CHAR] = = AND IF 10 TRUE EXIT THEN
    itok @ C@ [CHAR] < = itok @ 1+ C@ [CHAR] > = AND IF 10 TRUE EXIT THEN
    itok @ C@ [CHAR] 0 = IF
      itok @ 1+ C@ [CHAR] = = IF 10 TRUE EXIT THEN
      itok @ 1+ C@ [CHAR] < = IF 10 TRUE EXIT THEN
      itok @ 1+ C@ [CHAR] > = IF 10 TRUE EXIT THEN
    THEN
    itok @ C@ [CHAR] O = itok @ 1+ C@ [CHAR] R = AND IF 15 TRUE EXIT THEN
    0 FALSE EXIT
  THEN
  ilen @ 3 = IF
    itok @ C@ [CHAR] M = itok @ 1+ C@ [CHAR] O = AND
    itok @ 2 + C@ [CHAR] D = AND IF 30 TRUE EXIT THEN
    itok @ C@ [CHAR] A = itok @ 1+ C@ [CHAR] N = AND
    itok @ 2 + C@ [CHAR] D = AND IF 25 TRUE EXIT THEN
    itok @ C@ [CHAR] N = itok @ 1+ C@ [CHAR] O = AND
    itok @ 2 + C@ [CHAR] T = AND IF 40 TRUE EXIT THEN
    itok @ C@ [CHAR] X = itok @ 1+ C@ [CHAR] O = AND
    itok @ 2 + C@ [CHAR] R = AND IF 15 TRUE EXIT THEN
    itok @ C@ [CHAR] 0 = itok @ 1+ C@ [CHAR] < = AND
    itok @ 2 + C@ [CHAR] > = AND IF 10 TRUE EXIT THEN
  THEN
  0 FALSE ;

VARIABLE ifp   0 ifp !
VARIABLE idot  0 idot !
CREATE i-fnum 32 ALLOT

\ текущий токен -- число ( цифры, знак, точка или запятая )
: i-fnum? ( -- fl )
  ilen @ 0= IF FALSE EXIT THEN
  ilen @ 0 DO
    itok @ I + C@
    DUP [CHAR] , = OVER [CHAR] . = OR OVER [CHAR] - = OR OVER [CHAR] + = OR
    OVER [CHAR] 0 [CHAR] 9 1+ WITHIN OR
    0= IF DROP FALSE UNLOOP EXIT THEN DROP
  LOOP TRUE ;

\ число -> литерал плавучки: 2 -> 2.0E, 1,5 -> 1.5E
: i-ftok ( -- )
  i-fnum? 0= IF EXIT THEN
  ilen @ 26 > IF EXIT THEN
  0 idot !
  ilen @ 0 DO
    itok @ I + C@ DUP [CHAR] , = IF DROP [CHAR] . THEN
    DUP [CHAR] . = IF 1 idot ! THEN
    i-fnum I + C!
  LOOP
  idot @ 0= IF
    [CHAR] . i-fnum ilen @ + C!  [CHAR] 0 i-fnum ilen @ 1+ + C!  2 ilen +!
  THEN
  [CHAR] E i-fnum ilen @ + C!  1 ilen +!
  i-fnum itok ! ;

\ имя оператора плавучки по тексту текущего оператора;
\ F> и F<= в этой системе падают, поэтому строгие неравенства
\ выражаются через F< с обратным порядком операндов
: i-fname ( -- a u )
  ilen @ 3 = ABORT" (fi : MOD is not supported for floats"
  ilen @ 2 = IF
    itok @ C@ [CHAR] < = IF S" FSWAP F< 0=" EXIT THEN
    itok @ C@ [CHAR] > = IF S" F< 0=" EXIT THEN
    S" F<>" EXIT
  THEN
  itok @ C@
  CASE
    [CHAR] + OF S" F+" ENDOF
    [CHAR] - OF S" F-" ENDOF
    [CHAR] * OF S" F*" ENDOF
    [CHAR] / OF S" F/" ENDOF
    [CHAR] = OF S" F=" ENDOF
    [CHAR] < OF S" F<" ENDOF
    [CHAR] > OF S" FSWAP F<" ENDOF
    DROP S" ?"
  ENDCASE ;
\ --- инфиксный блок -----------------------------------------------------
: i-not? ( -- f )  \ токен = слово NOT
  ilen @ 3 = itok @ C@ [CHAR] N = AND itok @ 1+ C@ [CHAR] O = AND itok @ 2 + C@ [CHAR] T = AND ;

: i-loop ( -- )
  STATE @ 0= ABORT" (i : compile state only"
  0 iocnt !  0 ipar !  0 ivolt !  0 idone !  0 iout !  0 iopb# !
  BEGIN idone @ 0= WHILE
    NextWord >R itok !  R> ilen !
    ilen @ 0= IF
      1 idone !                     \ кончилась строка: закрывающей ) нет
    ELSE
      ilen @ 1 = itok @ C@ [CHAR] ( = AND IF
        -1 i-save   1 ipar +!   0 ivolt !
      ELSE ilen @ 1 = itok @ C@ [CHAR] ) = AND IF
        ipar @ 0=
        IF   1 idone !  0 i-flush
        ELSE -1 ipar +!  0 i-flush  -1 iocnt +!  0 ivolt !
        THEN
            ELSE i-not? ivolt @ 0= AND IF
        S" INVERT" i-str  i-keep 40 i-save  0 ivolt !
      ELSE i-op?
        IF   ( prec )
             ivolt @ 0= itok @ C@ [CHAR] - = AND
             IF   DROP
                  ifp @ IF S" FNEGATE" ELSE S" NEGATE" THEN i-str
                  i-keep 40 i-save
             ELSE
                  ifp @ IF i-fname i-str THEN
                  i-keep  DUP i-flush  i-save  0 ivolt !
             THEN
        ELSE DROP ifp @ IF i-ftok THEN i-put  1 ivolt !
        THEN
        THEN
      THEN THEN
    THEN
  REPEAT
  iocnt @ 0<> ABORT" (i : unbalanced ("
  ibuf iout @ EVALUATE ;

: (i  0 ifp ! i-loop ; IMMEDIATE
: (fi 1 ifp ! i-loop ; IMMEDIATE




