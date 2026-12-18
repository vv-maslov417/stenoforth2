\ =====================================================================
\  local-str.f -- локальные именованные строки name" ... "
\  SP-Forth 4.30 (перенесено из nloc25.f / stef.md)
\
\  Внутри обычного определения : имя ... ;
\      tx" Привет, мир "      \ объявление локальной строки tx
\      tx TYPE                \ обращение: кладёт ( addr u ) на стек
\  Текст может занимать несколько строк, заканчивается отдельным
\  токеном " (пробел перед ним обязателен). Непрерывные пробелы и
\  переводы строк сворачиваются в один пробел.
\  Поддерживается и суффикс nloc25:  tx!s Привет "
\
\  Имя строки видно только в том определении, где объявлено (до ;),
\  и не должно совпадать с именами словаря Forth или другой локальной
\  строкой этого определения. Работает в режиме компиляции.
\  Данные строки размещаются через ALLOCATE и живут до конца сеанса.
\  Остальные лексемы передаются предыдущему NOTFOUND.
\ =====================================================================

[UNDEFINED] LS-OLD-NOTFOUND [IF]

63 CONSTANT LS-NAMEMAX
32 CONSTANT LS-MAX
4096 CONSTANT LS-TEXTMAX

CREATE   LS-NAMES LS-MAX 64 * ALLOT    \ длина + имя (до 63 байт)
CREATE   LS-ADDRS LS-MAX CELLS ALLOT
CREATE   LS-LENS  LS-MAX CELLS ALLOT
VARIABLE LS-N 0 LS-N !
VARIABLE LS-DEF 0 LS-DEF !
CREATE   LS-TBUF LS-TEXTMAX ALLOT
VARIABLE LS-TLEN
VARIABLE LS-DONE
CREATE   LS-NAMEBUF 64 ALLOT

: LS-SLOT ( i -- addr ) 64 * LS-NAMES + ;

\ Таблица относится к текущему определению; при смене заголовка
\ (следующее :) локальные строки предыдущего определения забываются.
: LS-SYNC ( -- )
  LAST @ LS-DEF @ <> IF 0 LS-N ! LAST @ LS-DEF ! THEN ;

: LS-FIND { na nu \ i res slot na2 nu2 }
  -1 TO res  0 TO i
  BEGIN i LS-N @ < res 0< AND WHILE
    i LS-SLOT TO slot
    slot C@ TO nu2  slot 1+ TO na2
    nu2 nu = IF na nu na2 nu2 COMPARE 0= IF i TO res THEN THEN
    i 1+ TO i
  REPEAT res ;

: LS-HAS-QUOTE? { a u \ i f }
  0 TO i  0 TO f
  BEGIN i u < f 0= AND WHILE
    a i + C@ 34 = IF 1 TO f THEN
    i 1+ TO i
  REPEAT f ;

\ Конец лексемы: name" (кавычка) или name!s (суффикс nloc25).
: LS-DECL? { a u }
  u 2 < IF a u FALSE EXIT THEN
  a C@ 34 = IF a u FALSE EXIT THEN
  a u + 1- C@ 34 = IF
    a u 1- LS-HAS-QUOTE? IF a u FALSE EXIT THEN
    a u 1- TRUE EXIT
  THEN
  u 3 < IF a u FALSE EXIT THEN
  a u + 2 - C@ [CHAR] ! = a u + 1- C@ [CHAR] s = AND
  IF
    a u 2 - LS-HAS-QUOTE? IF a u FALSE EXIT THEN
    a u 2 - TRUE
  ELSE a u FALSE THEN ;

: LS-QUOTE? ( a u -- f )
  DUP 1 = IF DROP C@ 34 = ELSE 2DROP 0 THEN ;

\ Следующий токен текста; при необходимости дочитывает строку.
: LS-NEXT-TOK ( -- a u )
  BEGIN
    PARSE-NAME
    DUP 0= WHILE
      2DROP
      REFILL 0= IF S" local-str: missing closing quote" TYPE CR ABORT THEN
    REPEAT ;

: LS-APPEND { taddr tlen \ len sep }
  LS-TLEN @ TO len
  LS-TLEN @ 0<> TO sep
  len tlen + sep + LS-TEXTMAX > IF S" local-str: string too long" TYPE CR ABORT THEN
  sep IF 32 LS-TBUF len + C! len 1+ TO len THEN
  taddr LS-TBUF len + tlen MOVE
  len tlen + LS-TLEN ! ;

: LS-COLLECT ( -- )
  0 LS-TLEN ! 0 LS-DONE !
  BEGIN LS-DONE @ 0= WHILE
    LS-NEXT-TOK
    2DUP LS-QUOTE? IF 2DROP 1 LS-DONE ! ELSE LS-APPEND THEN
  REPEAT ;

: LS-ALLOC-COPY { a u \ dst }
  u 0= IF 1 ALLOCATE THROW TO dst dst 0 EXIT THEN
  u ALLOCATE THROW TO dst
  a dst u MOVE dst u ;

: LS-GLOBAL? { na nu -- flag }
  na nu SFIND IF DROP TRUE ELSE 2DROP FALSE THEN ;

: LS-CHECK-NEW { na nu }
  nu 0= IF S" local-str: empty name" TYPE CR ABORT THEN
  nu LS-NAMEMAX > IF S" local-str: name too long" TYPE CR ABORT THEN
  na nu LS-GLOBAL? IF S" local-str: name already exists: " TYPE na nu TYPE CR ABORT THEN
  na nu LS-FIND 0< 0= IF S" local-str: duplicate name: " TYPE na nu TYPE CR ABORT THEN
  na nu ;

: LS-SAVE-NAME { na nu }
  nu LS-NAMEBUF C!  na LS-NAMEBUF 1+ nu MOVE ;

: LS-ADDCUR { saddr slen \ idx slot }
  LS-N @ LS-MAX < 0= IF S" local-str: too many strings" TYPE CR ABORT THEN
  LS-N @ TO idx  idx LS-SLOT TO slot
  LS-NAMEBUF C@ slot C!
  LS-NAMEBUF 1+ slot 1+ LS-NAMEBUF C@ MOVE
  saddr idx CELLS LS-ADDRS + !
  slen  idx CELLS LS-LENS + !
  1 LS-N +! ;

: LS-COMPILE-USE { idx }
  LS-ADDRS idx CELLS + @ LIT,
  LS-LENS  idx CELLS + @ LIT, ;

' NOTFOUND CONSTANT LS-OLD-NOTFOUND
VARIABLE LS-WARN
WARNING @ LS-WARN !
0 WARNING !
: NOTFOUND { a u }
  STATE @ 0<> IF
    LS-SYNC
    a u LS-DECL?
    IF
      LS-CHECK-NEW
      LS-SAVE-NAME
      LS-COLLECT
      LS-TBUF LS-TLEN @ LS-ALLOC-COPY
      LS-ADDCUR
      EXIT
    ELSE
      LS-FIND DUP 0< 0= IF
        LS-COMPILE-USE EXIT
      ELSE DROP THEN
    THEN
  THEN
  a u LS-OLD-NOTFOUND EXECUTE ;
LS-WARN @ WARNING !

[ELSE]
  .( local-str.f: already in the image, skipped ) CR
[THEN]

\ =====================================================================
\ примеры:
\   : t1 tx" Hello " tx TYPE CR ;
\   t1
\   : t2 tx" Первая строка
\       вторая строка " tx TYPE CR ;
\   t2
\ =====================================================================