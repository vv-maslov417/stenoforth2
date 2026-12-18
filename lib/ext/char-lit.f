\ =====================================================================
\  char-lit.f -- символьные литералы вида 'c' .. 'cccc'
\  SP-Forth 4.30 (выделено из nf-name.f)
\
\  '3'   -> 51        '*' -> 42
\  'AB'  -> 0x4241    (первый символ в младшем байте)
\  Работают в режиме интерпретации (кладут код на стек) и компиляции
\  (компилируют LIT, в текущее определение).
\  Остальные лексемы передаются предыдущему NOTFOUND.
\  Не переопределяет M:/m: из vc.f.
\ =====================================================================

[UNDEFINED] CLIT-OLD-NOTFOUND [IF]

' NOTFOUND CONSTANT CLIT-OLD-NOTFOUND

: CLIT-CHAR? { a u }
  u 3 7 WITHIN 0= IF 0 EXIT THEN
  a C@ [CHAR] ' = a u + 1- C@ [CHAR] ' = AND ;

: CLIT-PACK { a u }
  0 a 1+ a u + 2- DO 8 LSHIFT I C@ + -1 +LOOP ;

VARIABLE CLIT-WARN
WARNING @ CLIT-WARN !
0 WARNING !
: NOTFOUND { a u }
  a u CLIT-CHAR?
  IF a u CLIT-PACK STATE @ IF LIT, THEN EXIT THEN
  a u CLIT-OLD-NOTFOUND EXECUTE ;
CLIT-WARN @ WARNING !

[ELSE]
  .( char-lit.f: already in the image, skipped ) CR
[THEN]

\ =====================================================================
\ примеры:
\   '3' . CR              \ 51
\   '*' EMIT CR           \ *
\   : c3 '3' ; c3 . CR    \ 51
\ =====================================================================