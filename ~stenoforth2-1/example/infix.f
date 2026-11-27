\ пример инфиксных выражений (i ... ) для StenoForth
\ запуск: devel\~stenoforth2-1\bin\spf486.exe example\infix.f
\ (рабочий каталог -- devel, чтобы нашлись относительные пути REQUIRE)

[DEFINED] (i [IF] [ELSE] S" ~stenoforth2-1\lib\infix.f" INCLUDED [THEN]

: f1 | a\ b\ c\ | (i a + b * c ) . ;
1 2 3 f1 CR                    \ 7

: f2 | a\ b\ | (i ( a + b ) * ( a - b ) ) . ;
5 3 f2 CR                      \ 16

: f3 | a\ | sq( a dup * ) (i sq + 1 ) . ;
5 f3 CR                        \ 26

: f4 | a\ | (i - a + 10 ) . ;
7 f4 CR                        \ 3

: f5 | a\ b\ | (i a < b ) . ;
2 3 f5 CR                      \ -1

: f6 (i 2 * 3 + 4 * 5 ) . ;
f6 CR                          \ 26
\ --- инфикс с плавающей точкой: (fi ... )
\ операнды -- литералы плавучки (2 или 1,5) и локальные вида name$
: g1 | a$ b$ | (fi ( a + b ) / 2 ) ;
1.5E 2.5E g1 F. CR              \ 2.0
: g2 (fi 2 + 3 * 4 ) ;
g2 F. CR                        \ 14.0
: g3 (fi 2 <= 3 ) ;
g3 . CR                         \ -1
: g4 | a$ b$ c$ | (fi ( a + b + c ) / 2 ) p$ (fi ( p - a ) * ( p - b ) * ( p - c ) * p ) ;
1.5E 2.5E 3.0E g4 F. CR         \ 3.5 - квадрат площади по Герону
\ --- логический инфикс (i ... ): AND OR XOR, 㭠рный NOT (��тится как INVERT)
: l1 (i 1 AND 1 ) . ;   1 1 l1 CR
: l2 (i 1 OR 0 ) . ;    1 0 l2 CR
: l3 (i NOT 0 ) . ;     0 l3 CR
: l4 | a\ b\ | (i a AND NOT b ) . ;   -1 0 l4 CR
: l5 (i 1 XOR 0 ) . ; 1 0 l5 CR
: l6 (i 1 AND 0 OR 1 ) . ;   10 1 l6 CR
: l7 (i 1 AND NOT 0 OR 0 ) . ; 1 0 l7 CR

BYE
