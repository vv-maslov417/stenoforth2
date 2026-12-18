\ =====================================================================
\  ctx.f -- общий контекст для группы глобальных слов (+:)
\  SP-Forth 4.30 (портировано из StenoForth/SP-Forth 4.29 example\ctx.f)
\
\  Доступ к полям (qx, qx!, qx@) разрешается через NOTFOUND и не создаёт
\  слов в словаре:
\      : g1 ( a b -- ) CTX{ qx qy } ;
\      +: g2 ( -- sum ) qx qy + ;
\      +: g4 ( x -- ) qx! ;
\      +: g3 ( -- ) CTX-FREE ;
\  +: в SP-Forth 4.30 -- синоним : (поля видны последующим словам,
\  пока их не переопределит следующий CTX{).
\  Для vcompiler первое слово группы пишется :name, продолжения -- слитно
\  +:name (создаёт vcompiler-заголовок, как :name; поля CTX{ сохраняются).
\
\  CTX{ a b }       поля a,b; инициализируются со стека (a -- нижнее, b -- верхнее)
\  CTX{ a b \ c }   a,b со стека, c = 0
\  CTX{ \ c }       c = 0, стек не потребляется
\  a  a!  a@        чтение поля / запись / адрес
\  CTX-FREE         освободить текущий контекст
\  CTX-PUSH CTX-POP сохранить/восстановить контекст (вложенность)
\
\  CTX{ работает в обычных определениях SP-Forth 4.30 (: имя ... ;),
\  не в vcompiler-определениях (:имя ... ;).
\ =====================================================================

[UNDEFINED] CTX-PTR [IF]
VARIABLE CTX-PTR 0 CTX-PTR !

: CTX@ ( -- addr ) CTX-PTR @ ;
: CTX! ( addr -- ) CTX-PTR ! ;

: CTX-NEW ( n -- )
  DUP 0= ABORT" ctx: size 0"
  CTX@ 0<> ABORT" ctx: context already exists"
  CELLS DUP >R
  ALLOCATE THROW
  DUP CTX!
  R> 0 FILL ;

: CTX-FREE ( -- )
  CTX@ 0= ABORT" ctx: no context"
  CTX@ FREE THROW
  0 CTX! ;

: CTX-GET ( i -- x ) CELLS CTX@ + @ ;
: CTX-PUT ( x i -- ) CELLS CTX@ + ! ;
: CTX-ADDR ( i -- addr ) CELLS CTX@ + ;

CREATE CTX-STACK 64 CELLS ALLOT
VARIABLE CTX-DEPTH 0 CTX-DEPTH !
: CTX-PUSH ( -- )
  CTX-DEPTH @ 64 < 0= ABORT" ctx: stack overflow"
  CTX@ CTX-DEPTH @ CELLS CTX-STACK + !
  1 CTX-DEPTH +!
  0 CTX! ;
: CTX-POP ( -- )
  CTX-DEPTH @ 0= ABORT" ctx: stack empty"
  -1 CTX-DEPTH +!
  CTX-DEPTH @ CELLS CTX-STACK + @ CTX! ;

\ --- таблица полей текущего CTX{ --------------------------------------
32 CONSTANT CTX-MAXF
CREATE CTX-NAMES CTX-MAXF 64 * ALLOT
VARIABLE CTX-N# 0 CTX-N# !
CREATE CTX-INS CTX-MAXF CELLS ALLOT
VARIABLE CTX-IN# 0 CTX-IN# !
VARIABLE CTX-FIELD#
VARIABLE CTX-ZERO?
VARIABLE CTX-DONE

: CTX-FIND { a u \ i res na nu }
  -1 TO res
  0 TO i
  BEGIN i CTX-N# @ < res 0< AND WHILE
    CTX-NAMES i 64 * + DUP C@ TO nu 1+ TO na
    nu u = IF na nu a u COMPARE 0= IF i TO res THEN THEN
    i 1+ TO i
  REPEAT
  res 0< 0= IF res TRUE ELSE 0 FALSE THEN ;

\ ( a u -- idx kind flag ): kind 0 - чтение, 1 - запись (!), 2 - адрес (@)
: CTX-RESOLVE { a u \ idx kind }
  -1 TO kind
  0 TO idx
  a u CTX-FIND
  IF TO idx 0 TO kind
  ELSE DROP
    u 1 > IF
      a u 1- CTX-FIND
      IF TO idx
        a u + 1- C@
        DUP [CHAR] ! = IF DROP 1 TO kind
        ELSE [CHAR] @ = IF 2 TO kind ELSE -1 TO kind THEN
        THEN
      ELSE DROP THEN
    THEN
  THEN
  kind 0< IF 0 0 FALSE ELSE idx kind TRUE THEN ;

: CTX-ACT { idx kind }
  STATE @
  IF
    idx LIT,
    kind 0= IF ['] CTX-GET COMPILE,
    ELSE kind 1 = IF ['] CTX-PUT COMPILE,
    ELSE ['] CTX-ADDR COMPILE,
    THEN THEN
  ELSE
    kind 0= IF idx CTX-GET
    ELSE kind 1 = IF idx CTX-PUT
    ELSE idx CTX-ADDR
    THEN THEN
  THEN ;

' NOTFOUND CONSTANT CTX-OLD-NOTFOUND
: NOTFOUND { a u \ idx kind }
  u 2 > IF
    a C@ [CHAR] + = a 1+ C@ [CHAR] : = AND STATE @ 0= AND
    IF a 2 + u 2 - V-HEADER EXIT THEN
  THEN
  a u CTX-RESOLVE
  IF TO kind TO idx idx kind CTX-ACT
  ELSE 2DROP a u CTX-OLD-NOTFOUND EXECUTE
  THEN ;

: CTX-STORE-NAME { a u \ dst }
  u 60 > ABORT" ctx: name too long"
  CTX-N# @ CTX-MAXF < 0= ABORT" ctx: too many fields"
  CTX-N# @ 64 * CTX-NAMES + TO dst
  u dst C!
  a dst 1+ u CMOVE
  CTX-N# 1+! ;

: +: ['] : EXECUTE ;

: CTX{ ( "field..." -- )
  STATE @ 0= ABORT" ctx: CTX{ only inside : definition"
  0 CTX-FIELD# ! 0 CTX-N# ! 0 CTX-IN# ! 0 CTX-ZERO? ! 0 CTX-DONE !
  BEGIN CTX-DONE @ 0= WHILE
    PARSE-NAME DUP 0= ABORT" ctx: bad syntax"
    2DUP S" }" COMPARE 0= IF 2DROP 1 CTX-DONE !
    ELSE 2DUP S" \" COMPARE 0= IF 2DROP 1 CTX-ZERO? !
    ELSE 2DUP S" |" COMPARE 0= IF 2DROP 1 CTX-ZERO? !
    ELSE
      CTX-ZERO? @ 0= IF
        CTX-IN# @ CTX-MAXF < 0= ABORT" ctx: too many fields"
        CTX-FIELD# @ CTX-INS CTX-IN# @ CELLS + !
        CTX-IN# 1+!
      THEN
      CTX-STORE-NAME
      CTX-FIELD# 1+!
    THEN THEN THEN
  REPEAT
  CTX-FIELD# @ 0= ABORT" ctx: no fields"
  CTX-FIELD# @ LIT, ['] CTX-NEW COMPILE,
  CTX-IN# @ 0 ?DO
    CTX-IN# @ 1- I - CELLS CTX-INS + @
    LIT, ['] CTX-PUT COMPILE,
  LOOP ;
IMMEDIATE
[ELSE]
   .( ctx.f: names are already in the image, skipped ) CR
[THEN]

\ =====================================================================
\ примеры (раскомментировать для проверки):
\
\ : g1 ( a b -- ) CTX{ qx qy } ;
\ +: g2 ( -- sum ) qx qy + ;
\ +: g4 ( x -- ) qx! ;
\ +: g3 ( -- ) CTX-FREE ;
\ 2 5 g1  g2 . CR          \ 7
\ 99 g4   g2 . CR          \ 104
\ g3
\
\ : h1 ( a -- ) CTX{ qx \ tmp } ;
\ +: h2 ( -- x y ) qx tmp ;
\ 5 h1  h2 . . CR          \ 0 5  (tmp затем qx)
\ CTX-FREE
\
\ : r1 ( n -- )
\   CTX-PUSH DUP CTX{ qn }
\   qn . qn 0> IF qn 1- RECURSE THEN
\   DROP CTX-FREE CTX-POP ;
\ 3 r1 CR                  \ 3 2 1 0
\
\ : cinit ( n -- ) CTX{ qn } ;
\ +: crec qn . qn 0> IF qn 1- qn! RECURSE THEN ;
\ 3 cinit crec CR          \ 3 2 1 0
\ CTX-FREE
