\ perms.f - перестановки символов строки без повторов, итеративно.
\ Одно слово perms0, всё внутри его области видимости:
\   локальные переменные  | sid\ num\ prn\ ... |
\   локальные макросы     c@k[ ] c!k[ ] swp[ ] srt[ ] nxt[ ]
\ Требует загруженного nloc25.f (локальные имена StenoForth).
\
\ Имена локальных (переменных, макросов, а также name( и name" ):
\   - не длиннее 3 символов;
\   - не совпадают со словами Forth (i j k I J K, PI, SWP, NIP, ...)
\     и не являются их префиксами;
\   - глобальные имена (perms0, perms, perms.) длиннее 3 символов,
\     поэтому конфликт локального с глобальным в одном определении
\     невозможен.
\
\ swp, srt, nxt - макросы: текст компилируется в точке вызова, без CALL/RET.
\ На 10! перестановках это ~19% быстрее, чем те же тела локальными словами
\ (1281 мс против 1578 мс на 50 прогонов). Плата - код дублируется в каждом
\ месте вызова; здесь вызов один.
\ В макросе нельзя писать EXIT: он вышел бы из самого perms, поэтому в nxt
\ вместо EXIT стоит ветка IF ... ELSE ... THEN.
\
\ Печать:
\     perms   - только считает перестановки и выводит число перестановок
\     perms.  - печатает каждый вариант перестановки (type + cr) и выводит число перестановок
\
\ Пример:
\     s" abc" perms.


: perms0 | sid\ num\ prn\ |
   0 0 0 0 0 | kix\ kjx\ klo\ khi\ knt\ |
   c@k[ sid + C@ ]
   c!k[ sid + C! ]
   \ ( i1 i2 -- ) обмен байтов по индексам
   swp[ OVER c@k >R DUP c@k ROT c!k R> SWAP c!k ]

   \ ( -- ) сортировка вставками, один раз
   srt[
       1 -> kix
       BEGIN kix num < WHILE
          kix c@k  kix 1- -> kjx
          BEGIN kjx 0 >= OVER kjx c@k < AND WHILE
             kjx c@k  kjx 1+ c!k
             kjx 1- -> kjx
          REPEAT
          kjx 1+ c!k
          kix 1+ -> kix
       REPEAT
   ]
   \ ( -- f ) следующая перестановка, 0 - кончились
   nxt[
      num 2 - -> kix
      BEGIN kix 0 >= IF kix c@k  kix 1+ c@k >= ELSE 0 THEN WHILE
         kix 1- -> kix
      REPEAT
      kix 0 < IF 0 ELSE
         num 1- -> kjx
         BEGIN kix c@k  kjx c@k >= WHILE  kjx 1- -> kjx  REPEAT
         kix kjx swp
         kix 1+ -> klo
         num 1- -> khi
         BEGIN klo khi < WHILE
            klo khi swp
            klo 1+ -> klo
            khi 1- -> khi
         REPEAT
         -1
      THEN
   ]
   num 0= IF 0 EXIT THEN
   srt
   0 -> knt
   BEGIN
      knt 1+ -> knt
      prn IF sid num TYPE CR THEN
      nxt 0=
   UNTIL
   knt
;

: perms  ( c-addr u -- cnt_perms ) 0 perms0 ;
: perms. ( c-addr u -- 'type_perms'  cnt_perms )  1 perms0 ;
