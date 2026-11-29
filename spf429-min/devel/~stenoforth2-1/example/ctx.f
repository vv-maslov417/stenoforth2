\ example\ctx.f -- общий контекст для группы глобальных слов +:
\ загружается в образ через REQUIRE CTX-STORES; демо ниже \eof закомментировано
\ для проверки скопируйте демо в консоль и снимите ведущие "\ ".
\
\ CTX{ a b } объявляет поля a,b, выделяет контекст и инициализирует
\ a,b со стека (a -- нижнее значение, b -- верхнее).
\ CTX{ a b \ c } -- a,b со стека, c = 0.
\ CTX{ \ c }     -- c = 0, стек не потребляется.
\ Аксессоры: a (чтение), a! (запись), a@ (адрес).
\ CTX-FREE освобождает контекст; CTX-PUSH/CTX-POP -- вложенность.
\ ctx.f -- общий контекст для группы глобальных слов (+:)
\
\ Текущий контекст -- блок ячеек в куче; поля -- ячейки.
\
\   CTX{ a b }        объявить поля a,b, скомпилировать "2 CTX-NEW qy! qx!",
\                     то есть a,b инициализируются со стека:
\                     a получает нижнее значение, b -- верхнее.
\   CTX{ a b \ c }    a,b со стека, c = 0.
\   CTX{ \ c }        c = 0, стек не потребляется.
\   a b               чтение поля (локальные слова, видны в группе +:)
\   a! b!             запись поля
\   a@ b@             адрес поля
\   CTX-FREE          освободить текущий контекст
\   CTX-PUSH CTX-POP  сохранить/восстановить контекст (вложенность)
\
\ Аксессоры -- обычные локальные слова nloc25: они живут в lvoc, поэтому +:
\ сохраняет их для следующих слов группы. Они читают глобальный указатель
\ текущего контекста, поэтому работают в любом слове группы.

[UNDEFINED] CTX-PTR [IF]
VARIABLE CTX-PTR 0 CTX-PTR !

: CTX@ ( -- addr ) CTX-PTR @ ;
: CTX! ( addr -- ) CTX-PTR ! ;

: CTX-NEW ( n -- )
  DUP 0= ABORT" ctx: size 0"
  CTX-PTR @ 0<> ABORT" ctx: context already exists"
  CELLS DUP >R
  ALLOCATE THROW
  DUP CTX-PTR !
  R> 0 FILL ;

: CTX-FREE ( -- )
  CTX-PTR @ 0= ABORT" ctx: no context"
  CTX-PTR @ FREE THROW
  0 CTX-PTR ! ;

: CTX-GET ( i -- x ) CELLS CTX-PTR @ + @ ;
: CTX-PUT ( x i -- ) CELLS CTX-PTR @ + ! ;
: CTX-ADDR ( i -- addr ) CELLS CTX-PTR @ + ;

CREATE CTX-STACK 64 CELLS ALLOT
VARIABLE CTX-DEPTH 0 CTX-DEPTH !
: CTX-PUSH ( -- )
  CTX-DEPTH @ 64 >= ABORT" ctx: stack overflow"
  CTX-PTR @ CTX-DEPTH @ CELLS CTX-STACK + !
  1 CTX-DEPTH +!
  0 CTX-PTR ! ;
: CTX-POP ( -- )
  CTX-DEPTH @ 0= ABORT" ctx: stack empty"
  -1 CTX-DEPTH +!
  CTX-DEPTH @ CELLS CTX-STACK + @ CTX-PTR ! ;

\ --- построение имён и текста ------------------------------------------

CREATE CTX-BUF 512 ALLOT
VARIABLE CTX-POS
VARIABLE CTX-FIELD#
VARIABLE CTX-DONE
VARIABLE CTX-ZERO?

CREATE CTX-NAMES 32 64 * ALLOT
VARIABLE CTX-N# 0 CTX-N# !

: CTX-CLEAR 0 CTX-POS ! ;
: CTX-APPEND ( a u -- )
  DUP CTX-POS @ + 512 > ABORT" ctx: text overflow"
  DUP >R
  CTX-POS @ CTX-BUF +
  SWAP MOVE
  R> CTX-POS +! ;
: CTX-NUM ( n -- ) 0 <# #S #> CTX-APPEND ;

\ скопировать имя инициализируемого поля в CTX-NAMES (counted string)
: CTX-STORE+ ( a u -- )
  DUP 60 > ABORT" ctx: name too long"
  CTX-N# @ 32 >= ABORT" ctx: too many fields"
  DUP >R
  CTX-N# @ 64 * CTX-NAMES +
  DUP >R
  SWAP OVER C! 1+ R> DROP R> MOVE
  CTX-N# 1+! ;

\ ( a u i -- ) определить: name( i CTX-GET ) name!( i CTX-PUT ) name@( i CTX-ADDR )
: CTX-FIELD ( a u i -- )
  >R
  CTX-CLEAR 2DUP CTX-APPEND  S" ( " CTX-APPEND   R@ CTX-NUM  S"  CTX-GET )" CTX-APPEND
  CTX-BUF CTX-POS @ EVALUATE
  CTX-CLEAR 2DUP CTX-APPEND  S" !( " CTX-APPEND  R@ CTX-NUM  S"  CTX-PUT )" CTX-APPEND
  CTX-BUF CTX-POS @ EVALUATE
  CTX-CLEAR 2DUP CTX-APPEND  S" @( " CTX-APPEND  R@ CTX-NUM  S"  CTX-ADDR )" CTX-APPEND
  CTX-BUF CTX-POS @ EVALUATE
  2DROP R> DROP ;

\ скомпилировать записи инициализации: последнее инициализируемое поле -- первым
: CTX-STORES ( -- )
  CTX-CLEAR
  CTX-N# @ 0 ?DO
    CTX-N# @ 1- I - 64 * CTX-NAMES +
    DUP C@ >R 1+ R@ CTX-APPEND
    S" ! " CTX-APPEND
    R> DROP
  LOOP
  CTX-BUF CTX-POS @ EVALUATE ;

: CTX{ ( "field..." -- )
  0 CTX-FIELD# ! 0 CTX-N# ! 0 CTX-DONE ! 0 CTX-ZERO? !
  BEGIN CTX-DONE @ 0= WHILE
    PARSE-NAME DUP 0= ABORT" ctx: bad syntax"
    2DUP S" }" COMPARE 0=
    IF   2DROP 1 CTX-DONE !
    ELSE 2DUP S" \" COMPARE 0=
    IF   2DROP 1 CTX-ZERO? !
    ELSE 2DUP S" |" COMPARE 0=
    IF   2DROP 1 CTX-ZERO? !
    ELSE
      CTX-ZERO? @ 0= IF 2DUP CTX-STORE+ THEN
      CTX-FIELD# @ CTX-FIELD  1 CTX-FIELD# +!
    THEN THEN THEN
  REPEAT
  CTX-FIELD# @ 0= ABORT" ctx: no fields"
  CTX-FIELD# @ LIT, ['] CTX-NEW _COMPILE,
  CTX-STORES
; IMMEDIATE
[ELSE]
   .( ctx.f: names are already in the image, skipped ) CR
[THEN]

\eof
\ \ ===================== примеры =====================

\ \ --- группа +: с общим контекстом ---
\ : g1 ( a b -- ) CTX{ qx qy } ;
\ +: g2 ( -- sum ) qx qy + ;
\ +: g4 ( x -- ) qx! ;
\ +: g3 ( -- ) CTX-FREE ;

\ 2 5 g1
\ g2 . CR          \ 7
\ 99 g4
\ g2 . CR          \ 104
\ g3

\ \ --- смешанное объявление: qx со стека, tmp = 0 ---
\ : h1 ( a -- ) CTX{ qx \ tmp } ;
\ +: h2 ( -- x y ) qx tmp ;

\ 5 h1
\ h2 . . CR        \ 0 5
\ CTX-FREE

\ \ --- рекурсия: своя копия контекста на уровень ---
\ : r1 ( n -- )
\   CTX-PUSH
\   DUP CTX{ qn }
\   qn .
\   qn 0> IF qn 1- RECURSE THEN
\   DROP CTX-FREE CTX-POP ;

\ 3 r1 CR          \ 3 2 1 0

\ \ --- рекурсия с одним общим контекстом ---
\ : cinit ( n -- ) CTX{ qn } ;
\ +: crec qn . qn 0> IF qn 1- qn! RECURSE THEN ;

\ 3 cinit crec CR  \ 3 2 1 0
\ CTX-FREE

\ BYE
