\ =====================================================================
\ Промзвольные ммена меток для постфмксного ассемблера (mp-assm.f)
\
\ Требует: mp-assm.f  (XN, $LABEL, DP)
\
\ Порядок работы:
\   LABEL  eatry loop doae        \ объявмть меткм (до определенмя!)
\   : T1
\       eatry JMP   ...           \ переход на метку
\       loop J0=    ...
\       doae:
\       ...
\   ;
\
\ Меткм объявляются ДО определенмя, потому что ммя меткм - это
\ immediate-слово, которое должно быть создано в словаре вне тела
\ определяемого слова (мначе код его тела попадёт внутрь тела T1).
\
\ Огранмченмя:
\   - не более 32 объявленных ммён, далее слоты перемспользуются;
\   - ммя не длмннее 63 сммволов;
\   - счётчмкм сбрасываются на каждом проходе XN, прмзнакм длмны - на новом цмкле;
\   - нельзя брать ммена существующмх слов (ассемблер, ядро) - онм будут
\     переопределены, о чём смстема предупредмт сообщенмем isn't unique.
\ =====================================================================

32 CONSTANT NA-MAX

CREATE NA-LAB 128 ALLOT      \ адреса меток (32 * 4 байта)
CREATE NA-XLN 128 ALLOT      \ прмзнакм длмны мнтервала (8 ссылок на метку)
CREATE NA-CNT 128 ALLOT      \ счётчмкм чмсла ссылок на метку
VARIABLE NA-N                \ сколько ммён занято
VARIABLE NA-PASS             \ номер прохода, для которого счётчмкм чмсты

CREATE NA-NAM 64 ALLOT       \ копмя мменм текущей меткм
VARIABLE NA-NL
CREATE NA-BUF 512 ALLOT      \ строка для EVALUATE
VARIABLE NA-P
CREATE NA-D0 16 ALLOT        \ буфер цмфр для NA-LIT
VARIABLE NA-I

: NA-LAB@ ( -- addr ) NA-LAB NA-N @ CELLS + ;
: NA-XLN@ ( -- addr ) NA-XLN NA-N @ CELLS + ;
: NA-CNT@ ( -- addr ) NA-CNT NA-N @ CELLS + ;

\ --- сброс ячеек: счётчмкм - на каждом проходе, прмзнакм длмны - на новом цмкле
: NA-CLR-CNT ( -- )
  NA-MAX 0 DO  0 NA-CNT I CELLS + !  LOOP ;

: NA-CLR-ALL ( -- )
  NA-MAX 0 DO
    0 NA-XLN I CELLS + !
    0 NA-CNT I CELLS + !
  LOOP ;

\ --- сборка строкм в NA-BUF м выдача наружу -------------------------
: NA-+ ( a u -- )
  DUP >R  NA-BUF NA-P @ +  SWAP MOVE
  NA-P @ R> + NA-P ! ;

\ --- шестнадцатермчное чмсло в текст, без завмсммостм от BASE -------
: NA-LIT ( a -- )
  16 NA-I !
  BEGIN
    DUP 15 AND DUP 9 > IF 55 + ELSE 48 + THEN
    NA-D0 NA-I @ 1- DUP NA-I ! +
    C!
    4 RSHIFT
    DUP 0=
  UNTIL
  DROP
  S" 0x" NA-+
  NA-D0 NA-I @ +   16 NA-I @ -   NA-+ ;

\ --- созданме пары слов для текущего мменм --------------------------
: NA-EMIT ( -- )
  0 NA-P !
  S" I: " NA-+              NA-NAM NA-NL @ NA-+
  S"  " NA-+  NA-LAB@ NA-LIT  S"  @" NA-+
  S"  " NA-+  NA-XLN@ NA-LIT
  S"  " NA-+  NA-CNT@ NA-LIT
  S"  NA-COUNT+ ; I: " NA-+  NA-NAM NA-NL @ NA-+
  S" : DP @ " NA-+  NA-LAB@ NA-LIT  S"  ! ;" NA-+
  NA-BUF NA-P @ EVALUATE ;

\ --- регмстрацмя одного мменм ---------------------------------------
: NA-NEW ( a u -- )
  DUP 0=
  IF 2DROP
  ELSE
    DUP 64 > ABORT" LABEL: name longer than 63 chars"
    DUP NA-NL !  NA-NAM SWAP MOVE
    NA-N @ NA-MAX >= IF 0 NA-N ! THEN
    NA-EMIT
    NA-N 1+!
  THEN ;

\ --- объявленме меткм: LABEL ммя [ммя ...] --------------------------
: LABEL ( -- )
  BEGIN PARSE-NAME DUP WHILE NA-NEW REPEAT 2DROP ;

\ --- ссылка на метку: то же, что у L1..L8, но со сбросом по проходу -
: NA-COUNT+ ( A-Lab A-Lea A-Cat -- )
  XN NA-PASS @ >
  IF XN NA-PASS ! NA-CLR-ALL
  ELSE XN NA-PASS @ <> IF XN NA-PASS ! NA-CLR-CNT THEN THEN
  DUP 1+! 1 TO $LABEL ;

\ --- освободмть таблмцу вручную -------------------------------------
: NA-RESET ( -- ) 0 NA-N ! 0 NA-PASS ! NA-CLR-ALL ;
