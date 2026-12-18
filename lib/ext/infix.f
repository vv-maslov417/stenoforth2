\ =====================================================================
\  infix.f -- инфиксные выражения для SP-Forth 4.30
\  (портировано из ~stenoforth2-1\lib\infix.f, SP-Forth 4.29 + nloc25.f)
\
\  (i ... )  -- целочисленное инфиксное выражение
\  (fi ... ) -- плавающее (float) инфиксное выражение
\
\  Пример:
\      : f1 { a b c } (i a + b * c ) . ;
\      1 2 3 f1                                \ 7
\      : g1 (fi ( 1.5 + 2.5 ) / 2 ) ;
\      g1 F.                                   \ 2.0
\
\  (i ... ) читает токены выражения, переводит их в постфиксную запись
\  и выполняет EVALUATE на этапе компиляции слова, поэтому локальные
\  переменные SP-Forth 4.30 (объявляются через { ... }) доступны в выражении.
\  В (fi ... ) операндами могут быть литералы (2, 1.5) и слова, кладущие float
\  (например, F@ от FVARIABLE): f-локали vcompiler с immediate-словом (fi)
\  несовместимы.
\
\  Приоритеты: унарный минус/NOT 40, * / MOD 30, AND 25, + - 20, OR/XOR 15,
\  сравнения 10. Скобки ( ) группируют. Операнды -- имена, числа, слова.
\  Логика: AND OR XOR NOT (NOT -> INVERT).
\ =====================================================================
\ текущий токен
VARIABLE itok
VARIABLE ilen

\ макросы: сокращают повторяющиеся последовательности
M: IC@   itok @ C@ ;
M: IC1@  itok @ 1+ C@ ;
M: IC2@  itok @ 2 + C@ ;
M: IL@   ilen @ ;
M: IOC@  iocnt @ ;
M: I-TRUE TRUE EXIT ;

\ отложенная копия текущего токена (для оператора, который ждёт снятия стека)
CREATE itxt 64 ALLOT
VARIABLE ikeep#
VARIABLE ix

: i-keep ( -- )               \ itok/ilen -> itxt, ilen обнуляется
  0 ikeep# !
  BEGIN IL@ 0> WHILE
    IC@ itxt ikeep# @ + C!
    itok 1+!  ikeep# 1+!  -1 ilen +!
  REPEAT ;

: i-str ( a u -- )            \ сделать (a u) текущим токеном
  >R itok !  R> ilen ! ;

\ буфер постфиксной записи
CREATE ibuf 8192 ALLOT
VARIABLE iout

: i-put ( -- )                \ дописать текущий токен и пробел
  BEGIN IL@ 0> WHILE
    IC@ ibuf iout @ + C!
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
  ioppr  IOC@ CELLS + !
  ikeep# @ ioplen IOC@ CELLS + !
  iopb# @ iopofs IOC@ CELLS + !
  0 ix !
  BEGIN ix @ ikeep# @ < WHILE
    itxt ix @ + C@  iopb iopb# @ + C!
    iopb# 1+!  1 ix +!
  REPEAT
  1 iocnt +! ;

: i-load ( -- p )             \ снять оператор: текст -> itok/ilen
  -1 iocnt +!
  ioplen IOC@ CELLS + @ ilen !
  iopofs IOC@ CELLS + @ iopb + itok !
  ioppr  IOC@ CELLS + @ ;

: i-peek ( -- p )  ioppr IOC@ 1- CELLS + @ ;

\ снять в текст операторы с приоритетом >= p; метка "(" имеет приоритет -1
: i-flush ( p -- )
  ithr !  0 ifl !
  BEGIN ifl @ 0= IOC@ 0> AND WHILE
    i-peek ithr @ <
    IF   1 ifl !
    ELSE i-load DROP i-put
    THEN
  REPEAT ;

\ приоритет оператора по текущему токену
: i-op? ( -- prec f )
  IL@ 1 = IF
    IC@
    DUP '+' = IF DROP 20 I-TRUE THEN
    DUP '-' = IF DROP 20 I-TRUE THEN
    DUP '*' = IF DROP 30 I-TRUE THEN
    DUP '/' = IF DROP 30 I-TRUE THEN
    DUP '=' = IF DROP 10 I-TRUE THEN
    DUP '<' = IF DROP 10 I-TRUE THEN
    DUP '>' = IF DROP 10 I-TRUE THEN
    DROP 0 FALSE EXIT
  THEN
  IL@ 2 = IF
    IC@ '<' = IC1@ '=' = AND IF 10 I-TRUE THEN
    IC@ '>' = IC1@ '=' = AND IF 10 I-TRUE THEN
    IC@ '<' = IC1@ '>' = AND IF 10 I-TRUE THEN
    IC@ '0' = IF
      IC1@ '=' = IF 10 I-TRUE THEN
      IC1@ '<' = IF 10 I-TRUE THEN
      IC1@ '>' = IF 10 I-TRUE THEN
    THEN
    IC@ 'O' = IC1@ 'R' = AND IF 15 I-TRUE THEN
    0 FALSE EXIT
  THEN
  IL@ 3 = IF
    IC@ 'M' = IC1@ 'O' = AND
    IC2@ 'D' = AND IF 30 I-TRUE THEN
    IC@ 'A' = IC1@ 'N' = AND
    IC2@ 'D' = AND IF 25 I-TRUE THEN
    IC@ 'N' = IC1@ 'O' = AND
    IC2@ 'T' = AND IF 40 I-TRUE THEN
    IC@ 'X' = IC1@ 'O' = AND
    IC2@ 'R' = AND IF 15 I-TRUE THEN
    IC@ '0' = IC1@ '<' = AND
    IC2@ '>' = AND IF 10 I-TRUE THEN
  THEN
  0 FALSE ;

VARIABLE ifp   0 ifp !
VARIABLE idot  0 idot !
CREATE i-fnum 32 ALLOT

\ текущий токен -- число ( цифры, знак, точка или запятая )
: i-fnum? ( -- fl )
  IL@ 0= IF FALSE EXIT THEN
  IL@ 0 DO
    itok @ I + C@
    DUP ',' = OVER '.' = OR OVER '-' = OR OVER '+' = OR
    OVER '0' '9' 1+ WITHIN OR
    0= IF DROP FALSE UNLOOP EXIT THEN DROP
  LOOP TRUE ;

\ число -> литерал плавучки: 2 -> 2.0E, 1,5 -> 1.5E
: i-ftok ( -- )
  i-fnum? 0= IF EXIT THEN
  IL@ 26 > IF EXIT THEN
  0 idot !
  IL@ 0 DO
    itok @ I + C@ DUP ',' = IF DROP '.' THEN
    DUP '.' = IF 1 idot ! THEN
    i-fnum I + C!
  LOOP
  idot @ 0= IF
    '.' i-fnum IL@ + C!  '0' i-fnum IL@ 1+ + C!  2 ilen +!
  THEN
  'E' i-fnum IL@ + C!  1 ilen +!
  i-fnum itok ! ;

\ имя оператора плавучки по тексту текущего оператора;
\ F> и F<= в этой системе падают, поэтому строгие неравенства
\ выражаются через F< с обратным порядком операндов
: i-fname ( -- a u )
  IL@ 3 = ABORT" (fi : MOD is not supported for floats"
  IL@ 2 = IF
    IC@ '<' = IF S" FSWAP F< 0=" EXIT THEN
    IC@ '>' = IF S" F< 0=" EXIT THEN
    S" F<>" EXIT
  THEN
  IC@
  CASE
    '+' OF S" F+" ENDOF
    '-' OF S" F-" ENDOF
    '*' OF S" F*" ENDOF
    '/' OF S" F/" ENDOF
    '=' OF S" F=" ENDOF
    '<' OF S" F<" ENDOF
    '>' OF S" FSWAP F<" ENDOF
    DROP S" ?"
  ENDCASE ;
\ --- инфиксный блок -----------------------------------------------------
: i-not? ( -- f )  \ токен = слово NOT
  IL@ 3 = IC@ 'N' = AND IC1@ 'O' = AND IC2@ 'T' = AND ;

: i-parse-body ( -- )
  0 iocnt !  0 ipar !  0 ivolt !  0 idone !  0 iout !  0 iopb# !
  BEGIN idone @ 0= WHILE
    NextWord >R itok !  R> ilen !
    IL@ 0= IF
      1 idone !                     \ кончилась строка: закрывающей ) нет
    ELSE
      IL@ 1 = IC@ '(' = AND IF
        -1 i-save   1 ipar +!   0 ivolt !
      ELSE IL@ 1 = IC@ ')' = AND IF
        ipar @ 0=
        IF   1 idone !  0 i-flush
        ELSE -1 ipar +!  0 i-flush  -1 iocnt +!  0 ivolt !
        THEN
            ELSE i-not? ivolt @ 0= AND IF
        S" INVERT" i-str  i-keep 40 i-save  0 ivolt !
      ELSE i-op?
        IF   ( prec )
             ivolt @ 0= IC@ '-' = AND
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
  IOC@ 0<> ABORT" (i : unbalanced ("
  ;

: i-loop ( -- )
  i-parse-body ibuf iout @ EVALUATE ;

: (i  0 ifp ! i-loop ; IMMEDIATE
: (fi 1 ifp ! i-loop ; IMMEDIATE

\ Для vcompiler: раскрыть (i ... ) / (fi ... ) в постфиксную запись.
\ float?=1 - плавающее выражение. Результат ( a u ) возвращается вызывающему.
: i-lex ( float? -- a u )
  ifp ! i-parse-body ibuf iout @ ;

[DEFINED] V-INFIX-HOOK [IF]
  ' i-lex V-INFIX-HOOK !
[THEN]




