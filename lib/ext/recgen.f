\ =====================================================================
\  recgen.f -- литеральные имена:  rec: ... gen: ... ;
\  SP-Forth 4.30 (портировано из StenoForth/SP-Forth 4.29 lib\recgen.f)
\
\  rec: задаёт распознаватель лексемы, gen: -- генератор её кода:
\      rec: <распознаватель> gen: <генератор> ;
\  Внутри rec:/gen: предопределены локальные  {: a u :} :
\      a - адрес первого символа лексемы,
\      u - длина лексемы в байтах,
\  и два слова:
\      spos  ( pos -- char )      - код символа в позиции pos лексемы
\      spos? ( char pos -- flag ) - true, если в позиции pos стоит char.
\  Распознаватель кладёт на стек true/false. Если true, выполняется
\  генератор (в нём доступен STATE @ для режима компиляции/интерпретации);
\  если false - лексема отдаётся предыдущему NOTFOUND.
\
\  Пример (лексема n*, где n - цифра от 3 до 9):
\      rec: 0 spos 51 57 1+ WITHIN 42 1 spos? AND u 2 = AND
\      gen: a C@ 48 - STATE @ IF LIT, ['] * COMPILE, ELSE * THEN ;
\      ( 10 6* . -> 60,  : s2 30 8* ; s2 . -> 240 )
\  Вместо кода символа можно использовать [CHAR] ( напр. [CHAR] 3 ).
\
\  rec: ... gen: ... ; - обычное определение NOTFOUND на локалях
\  SP-Forth { a u } (записываются как {: a u :}): распознаватель и
\  генератор - обычный Forth-код, их можно писать в несколько строк.
\  Для записи {: a u :} в обычных определениях переопределяется слово
\  {: (для vcompiler-определений :имя поведение {:% сохранено).
\ =====================================================================

[UNDEFINED] rec: [IF]

\ --- сборка фрагмента кода (для gen:) ----------------------------------
VARIABLE RG-OLD-XT        \ xt предыдущего NOTFOUND на момент rec:
CREATE    RG-BUF 256 ALLOT
VARIABLE  RG-LEN
: RG-APP ( a u -- )
  DUP >R  RG-BUF RG-LEN @ +  SWAP MOVE  R> RG-LEN +! ;
: RG-NUM ( n -- )
  BASE @ >R  DECIMAL  0 <# #S #> RG-APP  R> BASE !
  32 RG-BUF RG-LEN @ + C!  1 RG-LEN +! ;

\ --- {: a b :} в обычных определениях (стандартные локали) -------------
' {: CONSTANT RG-OLD-{:
CREATE    RG-LBUF 256 ALLOT
VARIABLE  RG-LLEN
VARIABLE  RG-LDONE
: RG-LAPP ( a u -- )
  DUP >R  RG-LBUF RG-LLEN @ +  SWAP MOVE  R> RG-LLEN +!
  32 RG-LBUF RG-LLEN @ + C!  1 RG-LLEN +! ;
VARIABLE RG-WARN
WARNING @ RG-WARN !
0 WARNING !
: {: ( -- )
  V-HOOK @ IF RG-OLD-{: EXECUTE EXIT THEN     \ vcompiler: по-старому
  STATE @ 0= ABORT" {: only inside a definition"
  0 RG-LLEN ! 0 RG-LDONE !
  S" { " RG-LAPP
  BEGIN RG-LDONE @ 0= WHILE
    PARSE-NAME DUP 0= IF 2DROP S" {: missing :}" TYPE CR ABORT THEN
    2DUP S" :}" COMPARE 0= IF 2DROP 1 RG-LDONE !
    ELSE RG-LAPP THEN
  REPEAT
  S" }" RG-LAPP
  RG-LBUF RG-LLEN @ EVALUATE ;
IMMEDIATE
RG-WARN @ WARNING !

\ --- rec: / gen: ---------------------------------------------------------
: RG-CUR-NOTFOUND ( -- xt )
  S" NOTFOUND" FORTH-WORDLIST SEARCH-WORDLIST
  IF EXIT THEN DROP S" NOTFOUND not found" TYPE CR ABORT ;
: rec: ( -- )
  STATE @ ABORT" rec: only at top level"
  RG-CUR-NOTFOUND RG-OLD-XT !
  WARNING @ >R 0 WARNING !
  S" : NOTFOUND {: a u :}" EVALUATE
  R> WARNING ! ;
: spos ( pos -- char ) S" a + C@" EVALUATE ; IMMEDIATE
: spos? ( char pos -- flag ) S" spos =" EVALUATE ; IMMEDIATE
: gen: ( -- )
  0 RG-LEN !
  S" 0= IF a u " RG-APP
  RG-OLD-XT @ RG-NUM
  S" EXECUTE EXIT THEN" RG-APP
  RG-BUF RG-LEN @ EVALUATE ;
IMMEDIATE

[ELSE]
  .( recgen.f: already in the image, skipped ) CR
[THEN]

\ =====================================================================
\ примеры (раскомментировать для проверки):
\
\ 10 6* . CR                \ 60
\ : s2 30 8* ; s2 . CR      \ 240
\ : st {: a b :} a b - ;    \ {: :} в обычном определении
\ 9 4 st . CR               \ 5
\ :vt {: a u :} a u + ;     \ {: :} в vcompiler-определении
\ 3 4 vt . CR               \ 7
\ =====================================================================