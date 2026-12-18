\ fext.f - дополнение к float2.f: FP-слова, которых нет в SPF
\ (аналоги FVALUE-набора NTF). Все слова работают со стеком сопроцессора.

: FNIP   ( F: r1 r2 -- r2 )  FSWAP FDROP ;
: FTUCK  ( F: r1 r2 -- r2 r1 r2 ) FSWAP FOVER ;
: F2DUP  ( F: r1 r2 -- r1 r2 r1 r2 ) FOVER FOVER ;
: F2*    ( F: r -- r*2 )  2.0e F* ;
: F2/    ( F: r -- r/2 )  2.0e F/ ;
: F>     ( F: r1 r2 -- ) ( -- f ) FSWAP F< ;
: F<=    ( F: r1 r2 -- ) ( -- f ) F> 0= ;
: F>=    ( F: r1 r2 -- ) ( -- f ) F< 0= ;
: F<>    ( F: r1 r2 -- ) ( -- f ) F= 0= ;
: F0>    ( F: r -- ) ( -- f ) F0< 0= ;
: F0<>   ( F: r -- ) ( -- f ) F0= 0= ;
: FUNORDERED ( F: r -- ) ( -- f ) FDUP F0= >R FDUP F0< R> OR 0= FDROP ;
: F0.0   ( F: -- 0.0 ) 0.0e ;
: F1.0   ( F: -- 1.0 ) 1.0e ;