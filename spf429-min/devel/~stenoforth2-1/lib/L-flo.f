\ L-flo.f -- L-имена (80-бит) для слов плавающей точки SPF.
\ Арифметика SPF идёт на x87 (80 бит), F@/F! читают и пишут TBYTE (10 байт),
\ поэтому L-слова -- те же операции под L-именами; ограничение остаётся
\ только в разборе литералов и в печати (F., FS.).

: LF+      F+ ;
: LF-      F- ;
: LF*      F* ;
: LF/      F/ ;
: LFDUP    FDUP ;
: LFSWAP   FSWAP ;
: LFDROP   FDROP ;
: LFOVER   FOVER ;
: LFROT    FROT ;
: LFABS    FABS ;
: LFSQRT   FSQRT ;
: LFNEGATE FNEGATE ;
: LFMIN    FMIN ;
: LFMAX    FMAX ;
: LF0=     F0= ;
: LF0<     F0< ;
: LF=      F= ;
: LF<      F< ;
: LF@      F@ ;
: LF!      F! ;
: LF. ( F: r -- )  PRECISION >R  19 SET-PRECISION  F.  R> SET-PRECISION ;
: LFS. ( F: r -- )  PRECISION >R  19 SET-PRECISION  FS.  R> SET-PRECISION ;

\ переменная на 12 байт (TBYTE + выравнивание), обнуляется
: LFVARIABLE ( "name" -- )  CREATE 12 ALLOT  HERE 12 - 12 0 FILL ;
