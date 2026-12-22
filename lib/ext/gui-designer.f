\ =====================================================================
\  gui-designer.f - MVP визуального редактора форм для gui-kit.f
\  Запуск: spf430.exe lib\ext\gui-designer.f
\  Редактор рисует компоненты мышью и экспортирует готовый .f-файл.
\ =====================================================================

REQUIRE WINDOW gui-kit.f

: >= ( a b -- f ) < 0= ;
: <= ( a b -- f ) > 0= ;
: 0>= ( n -- f ) 0 < 0= ;
0x000F CONSTANT WM_PAINT
0x0100 CONSTANT WM_KEYDOWN

\ =====================================================================
\  Форма самого дизайнера (gui-kit.f)
\ =====================================================================
S" GUI-дизайнер форм"            WINDOW gdesign 803 621
S" Компонент:"                   TEXT   gd-l1 544 6 128 15
                               LISTBOX gdtypes 544 22 237 120 on-gd-pick
S" Текст / заголовок:"           TEXT   gd-l2 544 149 160 15
                               EDIT   gd-text 544 163 237 20
S" Имя:"                         TEXT   gd-l3 544 187 80 15
S" Обработчик:"                  TEXT   gd-l4 666 187 96 15
                               EDIT   gd-name 544 202 115 20
                               EDIT   gd-handler 666 202 115 20
S" X:"                           TEXT   gd-lx 544 229 13 15
                               EDIT   gd-x 560 225 38 20
S" Y:"                           TEXT   gd-ly 605 229 13 15
                               EDIT   gd-y 619 225 38 20
S" Ш:"                           TEXT   gd-lw 664 229 16 15
                               EDIT   gd-w 680 225 43 20
S" В:"                           TEXT   gd-lh 730 229 13 15
                               EDIT   gd-h 744 225 37 20
S" Применить"                    BUTTON gdapply 544 251 115 24 on-gd-apply
S" Удалить"                      BUTTON gddel   666 251 115 24 on-gd-del
S" ЛКМ по пустому месту + протяжка - создать." TEXT gd-h1 544 278 237 13
S" ЛКМ по компоненту - выбрать / перетащить." TEXT gd-h2 544 291 237 13
S" Уголок справа-снизу - изменить размер."    TEXT gd-h3 544 304 237 13
S" Del - удалить; Ctrl+Z/Y - отмена/повтор." TEXT gd-h4 544 317 237 13
S" Заголовок окна:"              TEXT   gd-lwt 544 331 160 13
                               EDIT   gd-wtitle 544 346 237 18
S" Ширина окна:"                 TEXT   gd-lww 544 368 72 13
                               EDIT   gd-ww 621 365 48 18
S" Высота:"                      TEXT   gd-lwh 677 368 48 13
                               EDIT   gd-wh 726 365 48 18
S" Сохранить .f"                 BUTTON gdsave 544 387 115 21 on-gd-save
S" Выход"                        BUTTON gdexit 666 387 115 21 on-gd-quit
S" Готово."                      TEXT   gdstatus 544 411 237 13
S" Сохранить .gd"                BUTTON gdsavegd 544 427 115 19 on-gd-save-gd
S" Открыть .gd"                  BUTTON gdopengd 666 427 115 19 on-gd-open-gd
S" Отмена"                       BUTTON gdundo  544 450 115 19 on-gd-undo
S" Повтор"                       BUTTON gdredo  666 450 115 19 on-gd-redo
S" Выше"                         BUTTON gdraise 544 472 115 19 on-gd-raise
S" Ниже"                         BUTTON gdlower 666 472 115 19 on-gd-lower
S" REQUIRE"                      CHECK  gdcg-head 544 494 74 14 on-gd-opt
S" Заглушки"                     CHECK  gdcg-stubs 621 494 74 14 on-gd-opt
S" SHOW/BYE"                     CHECK  gdcg-tail 698 494 80 14 on-gd-opt
S" Копировать код"               BUTTON gdcopy 544 512 115 19 on-gd-copy
S" Предпросмотр F5"              BUTTON gdprev 666 512 115 19 on-gd-preview
                               COMBO  gdtmpl 544 534 115 72 on-gd-tmpl
S" Новый"                        BUTTON gdnew 666 534 115 19 on-gd-new
                               COMBO  gdform 544 557 102 72 on-gd-form
S" + Форма"                      BUTTON gdformadd 650 557 50 19 on-gd-form-add
S" - Форма"                      BUTTON gdformdel 702 557 75 19 on-gd-form-del
S" Свойства типа"                TEXT   gd-pt 10 509 144 13
S" Группа:"                      TEXT   gd-lgrp 10 526 45 13
                                 EDIT   gd-group 58 523 48 18
S" Флажок 0/1 / знач.:"          TEXT   gd-lval 118 526 110 13
                                 EDIT   gd-val 232 523 56 18
S" Мин:"                         TEXT   gd-lmin 301 526 29 13
                                 EDIT   gd-min 333 523 45 18
S" Макс:"                        TEXT   gd-lmax 386 526 34 13
                                 EDIT   gd-max 422 523 45 18
S" H/V:"                         TEXT   gd-lor 475 526 30 13
                                 EDIT   gd-orient 509 523 29 18
S" Пункты (через ;):"            TEXT   gd-litems 10 547 110 13
                                 EDIT   gd-items 123 544 411 18
S" Свойства типа применяются кнопкой <Применить>." TEXT gd-thint 10 565 400 13
S" Справка F1"                    BUTTON gdhelp 413 563 122 16 on-gd-help

FORM-END



\ ------------------------------- дополнительные WinAPI для холста
W32 BeginPaint              USER32.DLL
W32 EndPaint                USER32.DLL
W32 InvalidateRect          USER32.DLL
W32 SetCapture              USER32.DLL
W32 ReleaseCapture          USER32.DLL
W32 SetFocus                USER32.DLL
W32 LoadCursorW             USER32.DLL
W32 FillRect                USER32.DLL
W32 FrameRect               USER32.DLL
W32 DrawTextW               USER32.DLL
W32 CreateSolidBrush        GDI32.DLL
W32 SetBkMode               GDI32.DLL
W32 SetTextColor            GDI32.DLL
W32 SystemParametersInfoW   USER32.DLL
W32 CreateFontIndirectW     GDI32.DLL
W32 SelectObject            GDI32.DLL
W32 MessageBoxW             USER32.DLL
W32 GetKeyState             USER32.DLL
W32 GetModuleFileNameW      KERNEL32.DLL
W32 ShellExecuteW           SHELL32.DLL
W32 OpenClipboard           USER32.DLL
W32 EmptyClipboard          USER32.DLL
W32 SetClipboardData        USER32.DLL
W32 CloseClipboard          USER32.DLL
W32 GlobalAlloc             KERNEL32.DLL
W32 GlobalLock              KERNEL32.DLL
W32 GlobalUnlock            KERNEL32.DLL
W32 GlobalFree             KERNEL32.DLL
W32 DestroyAcceleratorTable USER32.DLL
1 CONSTANT GD-ACC-FVIRTKEY

\ ------------------------------------------------------------ модель
64  CONSTANT GD-MAX
512 CONSTANT GD-RECSZ
528 CONSTANT CW
496 CONSTANT CH

CREATE GD-COMPS GD-MAX GD-RECSZ * ALLOT
VARIABLE GD-COUNT 0 GD-COUNT !
VARIABLE GD-SEL   -1 GD-SEL !
VARIABLE GD-MODE  0 GD-MODE !
VARIABLE GD-EDGE  0 GD-EDGE !
VARIABLE GD-INITED 0 GD-INITED !
VARIABLE GD-NAME-N 0 GD-NAME-N !

VARIABLE GD-SX VARIABLE GD-SY
VARIABLE GD-OX VARIABLE GD-OY VARIABLE GD-OW VARIABLE GD-OH
VARIABLE GD-PX VARIABLE GD-PY VARIABLE GD-PW VARIABLE GD-PH

VARIABLE GD-BR-BG VARIABLE GD-BR-WHITE VARIABLE GD-BR-BLACK
VARIABLE GD-BR-GRID VARIABLE GD-BR-RED
VARIABLE GD-CANVAS
VARIABLE GD-PEND-MSG VARIABLE GD-PEND-WP VARIABLE GD-PEND-LP VARIABLE GD-PEND-HW

CREATE GD-PS 64 ALLOT
CREATE GD-RC 16 ALLOT
CREATE GD-NBUF 32 ALLOT
CREATE GD-HBUF 64 ALLOT
CREATE GD-ED-NAME 64 ALLOT
CREATE GD-ED-TEXT 128 ALLOT
CREATE GD-ED-HAND 64 ALLOT
CREATE GD-ED-WT 128 ALLOT
CREATE GD-ED-NBUF 32 ALLOT
CREATE GD-OUT 32768 ALLOT
CREATE GD-PATH 1024 ALLOT
VARIABLE GD-OLEN

CREATE GD-TITLE 128 ALLOT
VARIABLE GD-WW 660
VARIABLE GD-WH 620
VARIABLE GD-DIRTY 0
CREATE GD-PPATH 1024 ALLOT
CREATE GD-FPATH 1024 ALLOT
CREATE GD-TBUF 1280 ALLOT
CREATE GD-BAK-COMPS GD-MAX GD-RECSZ * ALLOT
CREATE GD-BAK-TITLE 128 ALLOT
VARIABLE GD-BAK-CNT VARIABLE GD-BAK-WW VARIABLE GD-BAK-WH VARIABLE GD-BAK-DIRTY
VARIABLE GD-MOVED 0
VARIABLE GD-BND-L VARIABLE GD-BND-T VARIABLE GD-BND-R VARIABLE GD-BND-B
CREATE GD-MX GD-MAX 4 * ALLOT
CREATE GD-MY GD-MAX 4 * ALLOT
CREATE GD-BAK-SELS GD-MAX ALLOT
VARIABLE GD-BAK-SELN 0
VARIABLE GD-BAK-SEL -1
CREATE GD-T-GRP 40 ALLOT
CREATE GD-T-ITEMS 256 ALLOT
VARIABLE GD-T-MN VARIABLE GD-T-MX VARIABLE GD-T-VAL VARIABLE GD-T-OR VARIABLE GD-T-CHK
VARIABLE GD-FVER 1
VARIABLE GD-CG-HEADER 1 GD-CG-HEADER !
VARIABLE GD-CG-STUBS 1 GD-CG-STUBS !
VARIABLE GD-CG-TAIL 1 GD-CG-TAIL !
CREATE GD-MODW 540 ALLOT
CREATE GD-PREVBUF 320 ALLOT
CREATE GD-PREVW 640 ALLOT
VARIABLE GD-PREV-ON 0 GD-PREV-ON !
VARIABLE GD-PREV-TICK 0 GD-PREV-TICK !
VARIABLE GD-TICKVAL 0 GD-TICKVAL !
CREATE GD-CLIPW 66000 ALLOT
8 CONSTANT GD-MAXF
GD-MAX GD-RECSZ * 224 + CONSTANT GD-USTATE
CREATE GD-FSTORE GD-MAXF GD-USTATE * ALLOT
CREATE GD-BAK-FORMS GD-MAXF GD-USTATE * ALLOT
VARIABLE GD-CUR 0
VARIABLE GD-FCOUNT 1
VARIABLE GD-BAK-FCOUNT 1
VARIABLE GD-BAK-CUR 0

CREATE GD-CLSNAME 32 ALLOT
CREATE GD-WCLS /WNDCLASSEXW ALLOT

: GD-COMP ( i -- p ) GD-RECSZ * GD-COMPS + ;
: GD-TYPEA ( i -- a ) GD-COMP ;
: GD-XA   ( i -- a ) GD-COMP 4  + ;
: GD-YA   ( i -- a ) GD-COMP 8  + ;
: GD-WA   ( i -- a ) GD-COMP 12 + ;
: GD-HA   ( i -- a ) GD-COMP 16 + ;
: GD-NAME-A ( i -- a ) GD-COMP 20  + ;
: GD-TEXT-A ( i -- a ) GD-COMP 52  + ;
: GD-HAND-A ( i -- a ) GD-COMP 164 + ;
: GD-TYPE ( i -- t ) GD-TYPEA @ ;
: GD-X ( i -- n ) GD-XA @ ;
: GD-Y ( i -- n ) GD-YA @ ;
: GD-W ( i -- n ) GD-WA @ ;
: GD-H ( i -- n ) GD-HA @ ;
: GD-GROUP-A ( i -- a ) GD-COMP 212 + ;
: GD-MINA ( i -- a ) GD-COMP 244 + ;
: GD-MAXA ( i -- a ) GD-COMP 248 + ;
: GD-ORIENTA ( i -- a ) GD-COMP 252 + ;
: GD-CHECKEDA ( i -- a ) GD-COMP 256 + ;
: GD-VALUEA ( i -- a ) GD-COMP 260 + ;
: GD-ITEMS-A ( i -- a ) GD-COMP 264 + ;

\ ------------------------------------------------------------ строки
: GD-STRLEN { a \ n } 0 TO n
  BEGIN a n + C@ 0= IF n EXIT THEN n 1+ TO n AGAIN ;
: GD-CLEARZ { a } 0 a C! ;
: GD-STORE { a u dst max \ n }
  u max 1- MIN TO n
  a dst n CMOVE 0 dst n + C! ;
: GD-ZEQ { z a u \ n ok }
  z GD-STRLEN TO n n u <> IF FALSE EXIT THEN TRUE TO ok
  u 0 ?DO z I + C@ a I + C@ <> IF FALSE TO ok THEN LOOP ok ;
: GD-ZEQ2 { a b \ na nb ok }
  a GD-STRLEN TO na b GD-STRLEN TO nb na nb <> IF FALSE EXIT THEN TRUE TO ok
  na 0 ?DO a I + C@ b I + C@ <> IF FALSE TO ok THEN LOOP ok ;
: GD-FMT { n dst \ a u }
  n 0 <# #S #> TO u TO a a dst u CMOVE 0 dst u + C! ;
: GD-HBUF-CLR 0 GD-HBUF C! ;
: GD-HBUF-ADD { a u \ n }
  GD-HBUF GD-STRLEN TO n a GD-HBUF n + u CMOVE 0 GD-HBUF n + u + C! ;
: GD-HBUF-ADDZ { addr } addr addr GD-STRLEN GD-HBUF-ADD ;
: GD-TOKENCHAR? { c }
  c 48 >= c 57 <= AND IF TRUE EXIT THEN
  c 65 >= c 90 <= AND IF TRUE EXIT THEN
  c 97 >= c 122 <= AND IF TRUE EXIT THEN
  c 45 = c 95 = OR ;
: GD-VALID-TOKEN? { a u \ ok i c }
  u 0= IF FALSE EXIT THEN u 32 > IF FALSE EXIT THEN
  a C@ 48 >= a C@ 57 <= AND IF FALSE EXIT THEN
  TRUE TO ok
  u 0 ?DO a I + C@ GD-TOKENCHAR? 0= IF FALSE TO ok THEN LOOP ok ;
: GD-NUM ( a u -- n f )
  NUMBER? IF DROP TRUE ELSE 2DROP 0 FALSE THEN ;
: GD-NS> ( n -- a u ) 0 <# #S #> ;
: GD-NUM->EDIT { n h }
  n GD-NBUF GD-FMT GD-NBUF DUP GD-STRLEN h TEXT! ;
: GD-READ-EDIT { h dst max \ a u }
  h TEXT@ TO u TO a a u dst max GD-STORE ;
: GD-READ-NUM { h \ a u } h TEXT@ TO u TO a a u GD-NUM ;
: GD-STATUS { a u } a u gdstatus @ TEXT! ;

: GD-TYPENAME ( t -- a u )
  DUP 0 = IF DROP S" TEXT" EXIT THEN
  DUP 1 = IF DROP S" EDIT" EXIT THEN
  DUP 2 = IF DROP S" BUTTON" EXIT THEN
  DUP 3 = IF DROP S" CHECK" EXIT THEN
  DUP 4 = IF DROP S" RADIO" EXIT THEN
  DUP 5 = IF DROP S" SLIDER" EXIT THEN
  DUP 6 = IF DROP S" GROUPBOX" EXIT THEN
  DUP 7 = IF DROP S" LISTBOX" EXIT THEN
  DUP 8 = IF DROP S" COMBO" EXIT THEN
  DUP 9 = IF DROP S" MENU" EXIT THEN
  DUP 10 = IF DROP S" SUBMENU" EXIT THEN
  DROP S" ITEM" ;
: GD-ISCAP? ( t -- f )
  DUP 0 = IF DROP TRUE EXIT THEN
  DUP 2 = IF DROP TRUE EXIT THEN
  DUP 3 = IF DROP TRUE EXIT THEN
  DUP 4 = IF DROP TRUE EXIT THEN
  DUP 6 = IF DROP TRUE EXIT THEN
  DUP 9 = IF DROP TRUE EXIT THEN
  DUP 10 = IF DROP TRUE EXIT THEN
  11 = ;
: GD-NEEDS-HAND? ( t -- f )
  DUP 2 = IF DROP TRUE EXIT THEN
  DUP 3 = IF DROP TRUE EXIT THEN
  DUP 4 = IF DROP TRUE EXIT THEN
  DUP 5 = IF DROP TRUE EXIT THEN
  DUP 7 = IF DROP TRUE EXIT THEN
  DUP 8 = IF DROP TRUE EXIT THEN
  11 = ;
: GD-DEFCAP ( t -- a u )
  DUP 0 = IF DROP S" Текст" EXIT THEN
  DUP 2 = IF DROP S" Кнопка" EXIT THEN
  DUP 3 = IF DROP S" Флажок" EXIT THEN
  DUP 4 = IF DROP S" Вариант" EXIT THEN
  DUP 6 = IF DROP S" Группа" EXIT THEN
  DUP 9 = IF DROP S" Меню" EXIT THEN
  DUP 10 = IF DROP S" Подменю" EXIT THEN
  DUP 11 = IF DROP S" Пункт" EXIT THEN
  DROP S" " ;
: GD-ISLIST? ( t -- f ) DUP 7 = SWAP 8 = OR ;
: GD-ISMENU? ( t -- f ) DUP 9 = SWAP 10 = OR ;
: GD-ISITEM? ( t -- f ) 11 = ;

\ ---------------------------------------------- служебные для модели
: GD-NAME-TAKEN? { a u idx \ f }
  FALSE TO f
  GD-COUNT @ 0 ?DO
    I idx <> IF I GD-NAME-A a u GD-ZEQ IF TRUE TO f THEN THEN
  LOOP f ;
: GD-AUTO-NAME { idx \ done }
  0 TO done
  BEGIN
    GD-NAME-N @ 1+ GD-NAME-N !
    GD-HBUF-CLR S" c" GD-HBUF-ADD
    GD-NAME-N @ GD-NBUF GD-FMT
    GD-NBUF DUP GD-STRLEN GD-HBUF-ADD
    GD-HBUF DUP GD-STRLEN idx GD-NAME-TAKEN? 0=
  UNTIL
  GD-HBUF DUP GD-STRLEN idx GD-NAME-A 31 GD-STORE ;
: GD-DEFAULT-HANDLER { idx }
  GD-HBUF-CLR S" on-" GD-HBUF-ADD
  idx GD-NAME-A GD-HBUF-ADDZ
  GD-HBUF DUP GD-STRLEN idx GD-HAND-A 47 GD-STORE ;

: GD-GROUP@ ( i -- a u ) GD-GROUP-A DUP GD-STRLEN ;
: GD-ITEMS@ ( i -- a u ) GD-ITEMS-A DUP GD-STRLEN ;
: GD-MIN@ ( i -- n ) GD-MINA @ ;
: GD-MAX@ ( i -- n ) GD-MAXA @ ;
: GD-ORIENT@ ( i -- n ) GD-ORIENTA @ ;
: GD-CHECKED@ ( i -- n ) GD-CHECKEDA @ ;
: GD-VALUE@ ( i -- n ) GD-VALUEA @ ;

: GD-FILL-TYPE { \ i t }
  GD-SEL @ TO i
  S" " gd-group @ TEXT! S" " gd-val @ TEXT! S" " gd-min @ TEXT!
  S" " gd-max @ TEXT! S" " gd-orient @ TEXT! S" " gd-items @ TEXT!
  i 0< IF S" Выберите компонент на холсте." gd-thint @ TEXT! EXIT THEN
  i GD-TYPE TO t
  S" Для этого типа дополнительных свойств нет." gd-thint @ TEXT!
  t 3 = IF
    i GD-CHECKED@ GD-NBUF GD-FMT GD-NBUF DUP GD-STRLEN gd-val @ TEXT!
    S" CHECK: 0/1 - начальное состояние флажка." gd-thint @ TEXT!
  THEN
  t 4 = IF
    i GD-GROUP-A DUP GD-STRLEN gd-group @ TEXT!
    i GD-CHECKED@ GD-NBUF GD-FMT GD-NBUF DUP GD-STRLEN gd-val @ TEXT!
    S" RADIO: группа G - начало, - - продолжение; 0/1 - состояние." gd-thint @ TEXT!
  THEN
  t 5 = IF
    i GD-MIN@ gd-min @ GD-NUM->EDIT
    i GD-MAX@ gd-max @ GD-NUM->EDIT
    i GD-ORIENT@ IF S" V" ELSE S" H" THEN gd-orient @ TEXT!
    i GD-VALUE@ GD-NBUF GD-FMT GD-NBUF DUP GD-STRLEN gd-val @ TEXT!
    S" SLIDER: мин, макс, H/V; знач. - начальная позиция." gd-thint @ TEXT!
  THEN
  t GD-ISLIST? IF
    i GD-ITEMS-A DUP GD-STRLEN gd-items @ TEXT!
    S" LISTBOX/COMBO: строки списка через ;" gd-thint @ TEXT!
  THEN
  t GD-ISMENU? IF
    i GD-ITEMS-A DUP GD-STRLEN gd-items @ TEXT!
    S" MENU/SUBMENU: пункты ;, ^X - ускоритель, =обработчик, @:имя - подменю." gd-thint @ TEXT!
  THEN
  t GD-ISITEM? IF
    S" ITEM: ускоритель ^X в конце текста, обработчик - в поле «Обработчик»." gd-thint @ TEXT!
  THEN ;

: GD-FILL-PROPS { \ i }
  GD-SEL @ TO i
  i 0< IF
    S" " gd-name @ TEXT! S" " gd-text @ TEXT!
    S" " gd-handler @ TEXT! S" " gd-x @ TEXT!
    S" " gd-y @ TEXT! S" " gd-w @ TEXT! S" " gd-h @ TEXT!
    GD-FILL-TYPE
    EXIT
  THEN
  i GD-TYPE gdtypes @ SEL!
  i GD-NAME-A DUP GD-STRLEN gd-name @ TEXT!
  i GD-TEXT-A DUP GD-STRLEN gd-text @ TEXT!
  i GD-HAND-A DUP GD-STRLEN gd-handler @ TEXT!
  i GD-X gd-x @ GD-NUM->EDIT
  i GD-Y gd-y @ GD-NUM->EDIT
  i GD-W gd-w @ GD-NUM->EDIT
  i GD-H gd-h @ GD-NUM->EDIT
  GD-FILL-TYPE ;

\ ------------------------------------------------------ выделение
CREATE GD-SELS GD-MAX ALLOT
VARIABLE GD-SELN 0
: GD-SELS-ZERO ( -- ) GD-MAX 0 ?DO 0 GD-SELS I + C! LOOP ;
: GD-SEL? { i }
  i 0 >= i GD-COUNT @ < AND IF GD-SELS i + C@ 0<> ELSE FALSE THEN ;
: GD-SEL-CLEAR ( -- ) GD-SELS-ZERO 0 GD-SELN ! -1 GD-SEL ! ;
: GD-SEL-ADD { i }
  i 0 >= i GD-COUNT @ < AND 0= IF EXIT THEN
  GD-SELS i + C@ 0<> IF i GD-SEL ! EXIT THEN
  1 GD-SELS i + C!
  GD-SELN 1+!
  i GD-SEL ! ;
: GD-SEL-FALLBACK ( -- )
  -1 GD-SEL !
  GD-COUNT @ 0 ?DO I GD-SEL? IF I GD-SEL ! THEN LOOP ;
: GD-SEL-REMOVE { i }
  i 0 >= i GD-COUNT @ < AND 0= IF EXIT THEN
  GD-SELS i + C@ 0= IF EXIT THEN
  0 GD-SELS i + C!
  GD-SELN @ 1- 0 MAX GD-SELN !
  GD-SEL @ i = IF GD-SEL-FALLBACK THEN ;
: GD-SEL-SET { i }
  GD-SELS-ZERO 0 GD-SELN ! -1 GD-SEL !
  i GD-SEL-ADD ;
: GD-SEL-TOGGLE { i }
  i GD-SEL? IF i GD-SEL-REMOVE ELSE i GD-SEL-ADD THEN ;

\ ------------------------------------------------------- публичный API
: GD-EQ? { a u b v \ ok }
  u v <> IF FALSE EXIT THEN TRUE TO ok
  u 0 ?DO a I + C@ b I + C@ <> IF FALSE TO ok THEN LOOP ok ;
: GD-CHANGED ( -- ) 1 GD-DIRTY ! ;
: GD-DIRTY? ( -- f ) GD-DIRTY @ 0<> ;
: GD-IDX? ( i -- f ) DUP 0 >= SWAP GD-COUNT @ < AND ;

: GD-TITLE! { a u }
  a u GD-TITLE 127 GD-STORE GD-CHANGED ;
: GD-TITLE@ ( -- a u ) GD-TITLE DUP GD-STRLEN ;
: GD-SIZE! { w h }
  w 100 MAX GD-WW ! h 100 MAX GD-WH ! GD-CHANGED ;
: GD-SIZE@ ( -- w h ) GD-WW @ GD-WH @ ;

: GD-CLEAR ( -- )
  0 GD-COUNT ! GD-SEL-CLEAR 0 GD-MODE ! 0 GD-EDGE ! 0 GD-NAME-N !
  S" Моя форма" GD-TITLE 127 GD-STORE
  660 GD-WW ! 620 GD-WH ! 0 GD-DIRTY ! ;

: GD-SNAPSHOT ( -- )
  GD-COUNT @ GD-BAK-CNT !
  GD-COMPS GD-BAK-COMPS GD-COUNT @ GD-RECSZ * CMOVE
  GD-TITLE GD-BAK-TITLE 128 CMOVE
  GD-WW @ GD-BAK-WW ! GD-WH @ GD-BAK-WH ! GD-DIRTY @ GD-BAK-DIRTY !
  GD-SEL @ GD-BAK-SEL ! GD-SELN @ GD-BAK-SELN ! GD-SELS GD-BAK-SELS GD-MAX CMOVE
  GD-FCOUNT @ GD-BAK-FCOUNT ! GD-CUR @ GD-BAK-CUR !
  GD-FSTORE GD-BAK-FORMS GD-MAXF GD-USTATE * CMOVE ;
: GD-RESTORE ( -- )
  0 GD-MODE ! 0 GD-EDGE !
  GD-BAK-CNT @ GD-COUNT !
  GD-BAK-COMPS GD-COMPS GD-BAK-CNT @ GD-RECSZ * CMOVE
  GD-BAK-TITLE GD-TITLE 128 CMOVE
  GD-BAK-WW @ GD-WW ! GD-BAK-WH @ GD-WH ! GD-BAK-DIRTY @ GD-DIRTY !
  GD-BAK-SEL @ GD-SEL ! GD-BAK-SELN @ GD-SELN ! GD-BAK-SELS GD-SELS GD-MAX CMOVE
  GD-BAK-FCOUNT @ GD-FCOUNT ! GD-BAK-CUR @ GD-CUR !
  GD-BAK-FORMS GD-FSTORE GD-MAXF GD-USTATE * CMOVE ;

: GD-NAME@ ( i -- a u ) GD-NAME-A DUP GD-STRLEN ;
: GD-TEXT@ ( i -- a u ) GD-TEXT-A DUP GD-STRLEN ;
: GD-HANDLER@ ( i -- a u ) GD-HAND-A DUP GD-STRLEN ;
: GD-RECT@ { i } i GD-X i GD-Y i GD-W i GD-H ;
: GD-FIND { a u \ idx }
  -1 TO idx
  GD-COUNT @ 0 ?DO I GD-NAME-A a u GD-ZEQ IF I TO idx THEN LOOP
  idx ;

: GD-NAME! { i a u \ ok }
  i GD-IDX? 0= IF FALSE EXIT THEN
  u 0= u 30 > OR IF FALSE EXIT THEN
  a u GD-VALID-TOKEN? 0= IF FALSE EXIT THEN
  a u i GD-NAME-TAKEN? IF FALSE EXIT THEN
  a u i GD-NAME-A 31 GD-STORE GD-CHANGED TRUE ;
: GD-TEXT! { i a u }
  i GD-IDX? 0= IF EXIT THEN
  a u i GD-TEXT-A 111 GD-STORE GD-CHANGED ;
: GD-HANDLER! { i a u \ ok }
  i GD-IDX? 0= IF FALSE EXIT THEN
  u 46 > IF FALSE EXIT THEN
  u 0<> IF a u GD-VALID-TOKEN? 0= IF FALSE EXIT THEN THEN
  i GD-HAND-A GD-CLEARZ
  u 0<> IF a u i GD-HAND-A 47 GD-STORE
  ELSE i GD-TYPE GD-NEEDS-HAND? IF i GD-DEFAULT-HANDLER THEN THEN
  GD-CHANGED TRUE ;
: GD-GROUP! { i a u \ ok }
  i GD-IDX? 0= IF FALSE EXIT THEN
  u 1 <> IF FALSE EXIT THEN
  a C@ GD-TOKENCHAR? 0= IF FALSE EXIT THEN
  a u i GD-GROUP-A 31 GD-STORE GD-CHANGED TRUE ;
: GD-SLIDER! { i mn mx va orv \ ov cv }
  i GD-IDX? 0= IF FALSE EXIT THEN
  mx mn <= IF FALSE EXIT THEN
  orv 0<> IF 1 ELSE 0 THEN TO ov
  va mn MAX mx MIN TO cv
  mn i GD-MINA ! mx i GD-MAXA ! ov i GD-ORIENTA ! cv i GD-VALUEA !
  GD-CHANGED TRUE ;
: GD-CHECKED! { i n \ v }
  i GD-IDX? 0= IF EXIT THEN
  n 0<> IF 1 ELSE 0 THEN TO v
  v i GD-CHECKEDA ! GD-CHANGED ;
: GD-ITEMS! { i a u }
  i GD-IDX? 0= IF EXIT THEN
  a u i GD-ITEMS-A 248 GD-STORE GD-CHANGED ;
: GD-RECT! { i x y w h \ nx ny nw nh }
  i GD-IDX? 0= IF FALSE EXIT THEN
  x 0 MAX TO nx y 0 MAX TO ny
  w 8 MAX TO nw h 8 MAX TO nh
  nw CW nx - > IF CW nx - TO nw THEN
  nh CH ny - > IF CH ny - TO nh THEN
  nw 8 < nh 8 < OR IF FALSE EXIT THEN
  nx i GD-XA ! ny i GD-YA ! nw i GD-WA ! nh i GD-HA ! GD-CHANGED TRUE ;

: GD-ADD { t x y w h \ idx }
  GD-COUNT @ GD-MAX >= IF -1 EXIT THEN
  t 0 MAX 11 MIN TO t
  GD-COUNT @ TO idx
  GD-COUNT 1+!
  t idx GD-TYPEA !
  idx x y w h GD-RECT! 0= IF GD-COUNT 1-! -1 EXIT THEN
  idx GD-NAME-A GD-CLEARZ
  idx GD-TEXT-A GD-CLEARZ
  idx GD-HAND-A GD-CLEARZ
  S" G" idx GD-GROUP-A 31 GD-STORE
  0 idx GD-MINA ! 100 idx GD-MAXA ! 0 idx GD-ORIENTA ! 0 idx GD-CHECKEDA ! 0 idx GD-VALUEA !
  idx GD-ITEMS-A GD-CLEARZ
  idx GD-AUTO-NAME
  t GD-NEEDS-HAND? IF idx GD-DEFAULT-HANDLER THEN
  idx ;
: GD-DELETE { i \ n sel }
  i GD-IDX? 0= IF FALSE EXIT THEN
  GD-COUNT @ 1- i - TO n
  GD-SELS i + C@ TO sel
  n 0> IF i 1+ GD-COMP i GD-COMP n GD-RECSZ * CMOVE
          GD-SELS i 1+ + GD-SELS i + n CMOVE
  THEN
  0 GD-SELS GD-COUNT @ 1- + C!
  sel IF GD-SELN @ 1- 0 MAX GD-SELN ! THEN
  GD-COUNT 1-!
  GD-SEL @ i = IF GD-SEL-FALLBACK
  ELSE GD-SEL @ i > IF -1 GD-SEL +! THEN THEN
  GD-CHANGED TRUE ;

: GD-SIZE-EDIT { h old \ n }
  h GD-READ-NUM IF 100 MAX ELSE DROP old THEN
  DUP old <> IF 1 GD-DIRTY ! THEN ;
: GD-UI->MODEL ( -- )
  gd-wtitle @ GD-ED-WT 127 GD-READ-EDIT
  GD-ED-WT C@ 0= IF S" Моя форма" GD-ED-WT 127 GD-STORE THEN
  GD-ED-WT GD-TITLE GD-ZEQ2 0= IF GD-ED-WT DUP GD-STRLEN GD-TITLE! THEN
  gd-ww @ GD-WW @ GD-SIZE-EDIT GD-WW !
  gd-wh @ GD-WH @ GD-SIZE-EDIT GD-WH ! ;
: GD-MODEL->UI ( -- )
  GD-TITLE DUP GD-STRLEN gd-wtitle @ TEXT!
  GD-WW @ gd-ww @ GD-NUM->EDIT
  GD-WH @ gd-wh @ GD-NUM->EDIT
  GD-FILL-PROPS ;

\ ------------------------------------------------------------- GDI
: GD-WIDE-ASCII { a u dst \ i }
  u 0 ?DO
    a I + C@ dst I 2* + C!
    0 dst I 2* + 1+ C!
  LOOP
  0 dst u 2* + C! 0 dst u 2* + 1+ C! ;
: GD-SETRECT { x y w hh }
  x GD-RC ! y GD-RC 4 + ! x w + GD-RC 8 + ! y hh + GD-RC 12 + ! ;
: GD-FILL-AT { hdc x y w hh br }
  x y w hh GD-SETRECT br GD-RC hdc FillRect DROP ;
\ Шрифт интерфейса: 80% системного, жирный (SPI_GETNONCLIENTMETRICS -> lfMessageFont)
CREATE GD-NCM 508 ALLOT
CREATE GD-LF  96 ALLOT
VARIABLE GD-FONT 0

: GD-FONT-SCALE ( n -- n' )
  DUP 0< IF ABS 8 * 5 + 10 / NEGATE ELSE 8 * 5 + 10 / THEN ;

: GD-FONT-APPLY { \ ch }
  GD-FONT @ 0= IF EXIT THEN
  1 GD-FONT @ 0x0030 gdesign @ SendMessageW DROP
  GW_CHILD gdesign @ GetWindow TO ch
  BEGIN ch 0<> WHILE
    1 GD-FONT @ 0x0030 ch SendMessageW DROP
    GW_HWNDNEXT ch GetWindow TO ch
  REPEAT ;

: GD-FONT-INIT ( -- )
  GD-FONT @ 0<> IF EXIT THEN
  GD-NCM 508 0 FILL
  504 GD-NCM !
  0 GD-NCM 504 0x0029 SystemParametersInfoW 0= IF EXIT THEN
  GD-NCM 408 + GD-LF 92 CMOVE
  GD-LF @ GD-FONT-SCALE GD-LF !
  700 GD-LF 16 + !
  GD-LF CreateFontIndirectW GD-FONT !
  GD-FONT @ 0= IF EXIT THEN
  GD-FONT-APPLY ;

: GD-DRAW-TXT { hdc x y w hh a u gray \ wptr old }
  a u >WIDE TO wptr
  x 4 + y 2 + w 8 - 0 MAX hh 4 - 0 MAX GD-SETRECT
  1 hdc SetBkMode DROP
  gray IF 0x00808080 ELSE 0 THEN hdc SetTextColor DROP
  GD-FONT @ 0<> IF GD-FONT @ hdc SelectObject TO old ELSE 0 TO old THEN
  0x0824 GD-RC -1 wptr hdc DrawTextW DROP
  old 0<> IF old hdc SelectObject DROP THEN ;
: GD-CAPTION { i \ a u t }
  i GD-TYPE TO t
  t GD-ISCAP?
  IF
    i GD-TEXT-A DUP GD-STRLEN
    DUP 0= IF 2DROP t GD-TYPENAME THEN
  ELSE
    t GD-TYPENAME
  THEN ;
: GD-CAP-GRAY? { i \ t }
  i GD-TYPE TO t
  t GD-ISCAP? 0= IF TRUE EXIT THEN
  i GD-TEXT-A C@ 0= ;
: GD-BASENAME { a u \ k }
  0 TO k
  u 0 ?DO
    a I + C@ DUP 92 = SWAP 47 = OR IF I 1+ TO k THEN
  LOOP
  k 0> IF a k + u k - ELSE a u THEN ;

: GD-FILE-BASE ( -- a u )
  GD-PPATH C@ 0<> IF GD-PPATH DUP GD-STRLEN GD-BASENAME EXIT THEN
  GD-FPATH C@ 0<> IF GD-FPATH DUP GD-STRLEN GD-BASENAME EXIT THEN
  0 0 ;

: GD-TAPPEND { a u \ n p m }
  GD-TBUF GD-STRLEN TO n
  n 1279 >= IF EXIT THEN
  1279 n - TO m
  u m MIN TO m
  GD-TBUF n + TO p
  a p m CMOVE
  0 p m + C! ;

: GD-SHOW-TITLE ( -- )
  0 GD-TBUF C!
  S" GUI-дизайнер форм" GD-TAPPEND
  GD-DIRTY? IF S"  *" GD-TAPPEND THEN
  GD-FILE-BASE DUP 0> IF
    S"  — " GD-TAPPEND
    GD-TAPPEND
  ELSE 2DROP THEN
  GD-TBUF DUP GD-STRLEN gdesign @ TEXT! ;
: GD-REFRESH ( -- )
  GD-SHOW-TITLE
  GD-CANVAS @ DUP IF TRUE 0 ROT InvalidateRect DROP ELSE DROP THEN ;

\ ------------------------------------------------------- отмена/повтор
16 CONSTANT GD-UNDO-MAX
CREATE GD-UNDO-BUF GD-UNDO-MAX GD-USTATE * ALLOT
CREATE GD-USTMP GD-USTATE ALLOT
VARIABLE GD-UNDO-TOP 0
VARIABLE GD-UNDO-LEN 1
: GD-USBUF ( k -- a ) GD-USTATE * GD-UNDO-BUF + ;
: GD-MEMEQ? { a1 a2 u \ ok }
  TRUE TO ok
  u 0 ?DO a1 I + C@ a2 I + C@ <> IF FALSE TO ok THEN LOOP ok ;
: GD-UNDO-CAPTURE { dst }
  GD-COUNT @ dst !
  GD-WW @ dst 4 + !
  GD-WH @ dst 8 + !
  GD-SEL @ dst 12 + !
  GD-TITLE dst 16 + 128 CMOVE
  GD-SELS dst 144 + GD-MAX CMOVE
  GD-SELN @ dst 208 + !
  GD-COMPS dst 224 + GD-MAX GD-RECSZ * CMOVE ;
: GD-UNDO-APPLY { src }
  src @ GD-COUNT !
  src 4 + @ GD-WW !
  src 8 + @ GD-WH !
  src 12 + @ GD-SEL !
  src 16 + GD-TITLE 128 CMOVE
  src 144 + GD-SELS GD-MAX CMOVE
  src 208 + @ GD-SELN !
  src 224 + GD-COMPS GD-MAX GD-RECSZ * CMOVE
  0 GD-MODE ! 0 GD-EDGE ! ;
: GD-UNDO-RESET ( -- )
  0 GD-UNDO-TOP !
  GD-UNDO-BUF GD-UNDO-CAPTURE
  1 GD-UNDO-LEN ! ;
: GD-UNDO-COMMIT { \ d }
  GD-USTMP GD-UNDO-CAPTURE
  GD-UNDO-TOP @ GD-USBUF TO d
  GD-USTMP d GD-USTATE GD-MEMEQ? IF EXIT THEN
  GD-UNDO-TOP @ 1+ GD-UNDO-MAX >= IF
    GD-UNDO-BUF GD-USTATE + GD-UNDO-BUF GD-UNDO-MAX 1- GD-USTATE * CMOVE
    GD-UNDO-MAX 1- GD-UNDO-TOP !
  ELSE
    GD-UNDO-TOP @ 1+ GD-UNDO-TOP !
  THEN
  GD-USTMP GD-UNDO-TOP @ GD-USBUF GD-USTATE CMOVE
  GD-UNDO-TOP @ 1+ GD-UNDO-LEN ! ;
: GD-UNDO-RESTORE { k }
  k GD-USBUF GD-UNDO-APPLY
  1 GD-DIRTY !
  GD-MODEL->UI
  GD-REFRESH ;
: GD-UNDO ( -- )
  GD-UNDO-TOP @ 0> IF
    GD-UNDO-TOP @ 1- GD-UNDO-TOP !
    GD-UNDO-TOP @ GD-UNDO-RESTORE
    S" Отменено" GD-STATUS
  ELSE S" Отменять нечего" GD-STATUS THEN ;
: GD-REDO ( -- )
  GD-UNDO-TOP @ 1+ GD-UNDO-LEN @ < IF
    GD-UNDO-TOP @ 1+ GD-UNDO-TOP !
    GD-UNDO-TOP @ GD-UNDO-RESTORE
    S" Повторено" GD-STATUS
  ELSE S" Повторять нечего" GD-STATUS THEN ;

\ ------------------------------------------------- многоформный проект
: GD-FBUF ( k -- a ) GD-USTATE * GD-FSTORE + ;
: GD-FORMS-SYNC ( -- ) GD-CUR @ GD-FBUF GD-UNDO-CAPTURE ;
: GD-FORM-LOAD { k } k GD-FBUF GD-UNDO-APPLY ;
: GD-FORMS-UI ( -- )
  GD-FORMS-SYNC
  0 0 0x014B gdform @ SendMessageW DROP
  GD-FCOUNT @ 0 ?DO
    I GD-FBUF 16 + DUP GD-STRLEN gdform @ ITEM+
  LOOP
  GD-CUR @ gdform @ SEL! ;
: GD-FORM-SWITCH { k }
  k 0 < k GD-FCOUNT @ >= OR IF FALSE EXIT THEN
  k GD-CUR @ = IF TRUE EXIT THEN
  GD-FORMS-SYNC
  k GD-CUR !
  k GD-FORM-LOAD
  GD-UNDO-RESET
  GD-MODEL->UI
  GD-FORMS-UI
  S" Форма переключена" GD-STATUS
  GD-REFRESH
  TRUE ;
: GD-FORM-ADD { \ k }
  GD-FCOUNT @ GD-MAXF >= IF S" Достигнут предел форм" GD-STATUS FALSE EXIT THEN
  GD-FORMS-SYNC
  GD-FCOUNT @ TO k
  k GD-CUR !
  GD-CLEAR
  GD-HBUF-CLR S" Форма " GD-HBUF-ADD
  k 1+ GD-NBUF GD-FMT
  GD-NBUF DUP GD-STRLEN GD-HBUF-ADD
  GD-HBUF DUP GD-STRLEN GD-TITLE!
  GD-FCOUNT 1+!
  k GD-FBUF GD-UNDO-CAPTURE
  GD-UNDO-RESET
  GD-CHANGED
  GD-MODEL->UI
  GD-FORMS-UI
  S" Форма добавлена" GD-STATUS
  GD-REFRESH
  TRUE ;
: GD-FORM-DELETE { \ n }
  GD-FCOUNT @ 1 <= IF S" Нельзя удалить единственную форму" GD-STATUS FALSE EXIT THEN
  GD-FORMS-SYNC
  GD-FCOUNT @ 1- GD-CUR @ - TO n
  n 0> IF
    GD-CUR @ 1+ GD-FBUF GD-CUR @ GD-FBUF n GD-USTATE * CMOVE
  THEN
  GD-FCOUNT 1-!
  GD-CUR @ GD-FCOUNT @ >= IF GD-FCOUNT @ 1- GD-CUR ! THEN
  GD-CUR @ GD-FORM-LOAD
  GD-UNDO-RESET
  GD-CHANGED
  GD-MODEL->UI
  GD-FORMS-UI
  S" Форма удалена" GD-STATUS
  GD-REFRESH
  TRUE ;

: GD-PAINT { hw \ hdc x y w hh t a u gray }
  GD-PS hw BeginPaint TO hdc
  hdc 0= IF GD-PS hw EndPaint DROP EXIT THEN
  hdc 0 0 CW CH GD-BR-BG @ GD-FILL-AT
  CW 16 DO hdc I 0 1 CH GD-BR-GRID @ GD-FILL-AT 16 +LOOP
  CH 16 DO hdc 0 I CW 1 GD-BR-GRID @ GD-FILL-AT 16 +LOOP
  GD-COUNT @ 0 ?DO
    I GD-X TO x I GD-Y TO y I GD-W TO w I GD-H TO hh
    hdc x y w hh GD-BR-WHITE @ GD-FILL-AT
    x y w hh GD-SETRECT GD-BR-BLACK @ GD-RC hdc FrameRect DROP
    I GD-TYPE TO t
    I GD-CAPTION TO u TO a
    I GD-CAP-GRAY? TO gray
    hdc x y w hh a u gray GD-DRAW-TXT
    I GD-SEL? IF
      hdc x y 2 hh GD-BR-RED @ GD-FILL-AT
      hdc x w + 2 - y 2 hh GD-BR-RED @ GD-FILL-AT
      hdc x y w 2 GD-BR-RED @ GD-FILL-AT
      hdc x y hh + 2 - w 2 GD-BR-RED @ GD-FILL-AT
      I GD-SEL @ = IF
        hdc x w + 10 - y hh + 10 - 10 10 GD-BR-RED @ GD-FILL-AT
      THEN
    THEN
  LOOP
  GD-MODE @ 1 = IF
    GD-PW @ 0> GD-PH @ 0> AND IF
      hdc GD-PX @ GD-PY @ GD-PW @ GD-PH @ GD-BR-WHITE @ GD-FILL-AT
      GD-PX @ GD-PY @ GD-PW @ GD-PH @ GD-SETRECT
      GD-BR-RED @ GD-RC hdc FrameRect DROP
    THEN
  THEN
  GD-PS hw EndPaint DROP ;

\ ------------------------------------------------------- действия UI
: GD-APPLY-TYPE { \ idx t }
  GD-SEL @ TO idx
  idx GD-TYPE TO t
  t 4 = IF
    gd-group @ GD-T-GRP 32 GD-READ-EDIT
    GD-T-GRP DUP GD-STRLEN 1 <> IF
      S" Группа: один символ (G или -)" GD-STATUS FALSE EXIT THEN
    GD-T-GRP C@ GD-TOKENCHAR? 0= IF
      S" Группа: один символ (G или -)" GD-STATUS FALSE EXIT THEN
  THEN
  t 3 = t 4 = OR IF
    gd-val @ GD-READ-NUM 0= IF DROP S" Флажок: введите 0 или 1" GD-STATUS FALSE EXIT THEN
    DUP 0 <> OVER 1 <> AND IF DROP S" Флажок: введите 0 или 1" GD-STATUS FALSE EXIT THEN
    GD-T-CHK !
  THEN
  t 5 = IF
    gd-min @ GD-READ-NUM 0= IF DROP S" Мин.: нужно целое число" GD-STATUS FALSE EXIT THEN GD-T-MN !
    gd-max @ GD-READ-NUM 0= IF DROP S" Макс.: нужно целое число" GD-STATUS FALSE EXIT THEN GD-T-MX !
    GD-T-MX @ GD-T-MN @ <= IF S" Мин. должен быть меньше макс." GD-STATUS FALSE EXIT THEN
    gd-orient @ GD-ED-NBUF 8 GD-READ-EDIT
    GD-ED-NBUF C@ 0<> IF
      GD-ED-NBUF C@ 86 = GD-ED-NBUF C@ 118 = OR IF 1 GD-T-OR ! ELSE
      GD-ED-NBUF C@ 72 = GD-ED-NBUF C@ 104 = OR IF 0 GD-T-OR ! ELSE
        S" H/V: введите H или V" GD-STATUS FALSE EXIT THEN THEN
    ELSE 0 GD-T-OR ! THEN
    gd-val @ GD-READ-NUM 0= IF DROP S" Знач.: нужно целое число" GD-STATUS FALSE EXIT THEN
    GD-T-MN @ MAX GD-T-MX @ MIN GD-T-VAL !
  THEN
  t GD-ISLIST? t GD-ISMENU? OR IF
    gd-items @ GD-T-ITEMS 248 GD-READ-EDIT
  THEN
  TRUE ;

: GD-APPLY { \ idx nx ny nw nh t }
  GD-SEL @ TO idx
  idx 0< IF S" Выберите компонент" GD-STATUS EXIT THEN
  gd-name @ GD-ED-NAME 63 GD-READ-EDIT
  gd-handler @ GD-ED-HAND 63 GD-READ-EDIT
  gd-text @ GD-ED-TEXT 127 GD-READ-EDIT
  GD-ED-NAME GD-STRLEN 0= IF S" Имя не может быть пустым" GD-STATUS EXIT THEN
  GD-ED-NAME DUP GD-STRLEN GD-VALID-TOKEN? 0=
    IF S" Имя: латиница, цифры, _ и -" GD-STATUS EXIT THEN
  GD-ED-NAME DUP GD-STRLEN idx GD-NAME-TAKEN?
    IF S" Такое имя уже есть" GD-STATUS EXIT THEN
  gd-x @ GD-READ-NUM IF TO nx ELSE DROP S" X: нужно целое число" GD-STATUS EXIT THEN
  gd-y @ GD-READ-NUM IF TO ny ELSE DROP S" Y: нужно целое число" GD-STATUS EXIT THEN
  gd-w @ GD-READ-NUM IF TO nw ELSE DROP S" Ширина: нужно целое число" GD-STATUS EXIT THEN
  gd-h @ GD-READ-NUM IF TO nh ELSE DROP S" Высота: нужно целое число" GD-STATUS EXIT THEN
  nx 0 < IF 0 TO nx THEN ny 0 < IF 0 TO ny THEN
  nw 8 < IF 8 TO nw THEN nh 8 < IF 8 TO nh THEN
  nx nw + CW > IF CW nx - TO nw THEN
  ny nh + CH > IF CH ny - TO nh THEN
  nw 8 < nh 8 < OR IF S" Не помещается на холсте" GD-STATUS EXIT THEN
  GD-ED-HAND C@ 0<> IF
    GD-ED-HAND DUP GD-STRLEN GD-VALID-TOKEN? 0=
      IF S" Обработчик: латиница, цифры, _ и -" GD-STATUS EXIT THEN
  THEN
  GD-APPLY-TYPE 0= IF EXIT THEN
  GD-ED-HAND C@ 0= IF
    idx GD-TYPE GD-NEEDS-HAND? IF idx GD-DEFAULT-HANDLER THEN
  THEN
  GD-ED-NAME DUP GD-STRLEN idx GD-NAME-A 31 GD-STORE
  GD-ED-TEXT DUP GD-STRLEN idx GD-TEXT-A 111 GD-STORE
  GD-ED-HAND C@ 0<> IF
    GD-ED-HAND DUP GD-STRLEN idx GD-HAND-A 47 GD-STORE
  THEN
  idx GD-TYPE TO t
  t 4 = IF GD-T-GRP idx GD-GROUP-A 31 GD-STORE THEN
  t 5 = IF GD-T-MN @ idx GD-MINA ! GD-T-MX @ idx GD-MAXA ! GD-T-OR @ idx GD-ORIENTA ! GD-T-VAL @ idx GD-VALUEA ! THEN
  t 3 = t 4 = OR IF GD-T-CHK @ idx GD-CHECKEDA ! THEN
  t GD-ISLIST? t GD-ISMENU? OR IF GD-T-ITEMS idx GD-ITEMS-A 248 GD-STORE THEN
  nx idx GD-XA ! ny idx GD-YA ! nw idx GD-WA ! nh idx GD-HA !
  GD-CHANGED
  GD-FILL-PROPS
  S" Применено" GD-STATUS
  GD-UNDO-COMMIT
  GD-REFRESH ;

: GD-DELETE-SEL { \ i }
  GD-SELN @ 0= IF S" Нет выбранного компонента" GD-STATUS EXIT THEN
  GD-COUNT @ 1- TO i
  BEGIN i 0 >= WHILE
    i GD-SEL? IF i GD-DELETE DROP THEN
    i 1- TO i
  REPEAT
  GD-FILL-PROPS
  S" Удалено" GD-STATUS
  GD-UNDO-COMMIT
  GD-REFRESH ;

\ ------------------------------------------------------------ Z-order
CREATE GD-TMPREC GD-RECSZ ALLOT
: GD-ORDER-SWAP { a b \ t }
  b a = IF EXIT THEN
  a GD-COMP GD-TMPREC GD-RECSZ CMOVE
  b GD-COMP a GD-COMP GD-RECSZ CMOVE
  GD-TMPREC b GD-COMP GD-RECSZ CMOVE
  GD-SELS a + C@ TO t
  GD-SELS b + C@ GD-SELS a + C!
  t GD-SELS b + C!
  GD-SEL @ a = IF b GD-SEL !
  ELSE GD-SEL @ b = IF a GD-SEL ! THEN THEN ;
: GD-RAISE { i }
  i GD-IDX? 0= IF FALSE EXIT THEN
  i GD-COUNT @ 1- >= IF FALSE EXIT THEN
  i i 1+ GD-ORDER-SWAP
  GD-CHANGED TRUE ;
: GD-LOWER { i }
  i GD-IDX? 0= IF FALSE EXIT THEN
  i 0 <= IF FALSE EXIT THEN
  i i 1- GD-ORDER-SWAP
  GD-CHANGED TRUE ;
: GD-RAISE-SEL ( -- )
  GD-SEL @ 0< IF S" Нет выбранного компонента" GD-STATUS EXIT THEN
  GD-SEL @ GD-RAISE
  IF S" Поднят выше" GD-STATUS ELSE S" Уже выше всех" GD-STATUS THEN
  GD-UNDO-COMMIT GD-REFRESH ;
: GD-LOWER-SEL ( -- )
  GD-SEL @ 0< IF S" Нет выбранного компонента" GD-STATUS EXIT THEN
  GD-SEL @ GD-LOWER
  IF S" Опущен ниже" GD-STATUS ELSE S" Уже ниже всех" GD-STATUS THEN
  GD-UNDO-COMMIT GD-REFRESH ;

5 CONSTANT GD-EDGE-M
: GD-HIT-TEST { x y \ res i l t r b }
  -1 TO res
  GD-COUNT @ 0 ?DO
    I GD-X TO l  I GD-Y TO t
    l I GD-W + TO r  t I GD-H + TO b
    x l GD-EDGE-M - >= x r GD-EDGE-M + < AND
    y t GD-EDGE-M - >= y b GD-EDGE-M + < AND
    AND
    IF I TO res THEN
  LOOP res ;
: GD-EDGE-BITS { i x y \ l t r b bits }
  i GD-X TO l  i GD-Y TO t  l i GD-W + TO r  t i GD-H + TO b
  0 TO bits
  x l GD-EDGE-M + <= IF 1 bits OR TO bits THEN
  x r GD-EDGE-M - >= IF 2 bits OR TO bits THEN
  y t GD-EDGE-M + <= IF 4 bits OR TO bits THEN
  y b GD-EDGE-M - >= IF 8 bits OR TO bits THEN
  bits ;

: GD-SHIFT? ( -- f ) 16 GetKeyState 0< ;
: GD-CTRL?  ( -- f ) 17 GetKeyState 0< ;
: GD-MXA ( i -- a ) 4 * GD-MX + ;
: GD-MYA ( i -- a ) 4 * GD-MY + ;
: GD-DRAG-BEGIN { \ l t r b }
  CW TO l CH TO t 0 TO r 0 TO b
  GD-COUNT @ 0 ?DO
    I GD-SEL? IF
      I GD-X I GD-MXA !
      I GD-Y I GD-MYA !
      I GD-X l MIN TO l
      I GD-Y t MIN TO t
      I GD-X I GD-W + r MAX TO r
      I GD-Y I GD-H + b MAX TO b
    THEN
  LOOP
  l GD-BND-L ! t GD-BND-T ! r GD-BND-R ! b GD-BND-B ! ;
: GD-DOWN { x y \ hit bits multi single }
  x y GD-HIT-TEST TO hit
  GD-SHIFT? GD-CTRL? OR TO multi
  hit 0>= IF
    multi IF
      hit GD-SEL-TOGGLE
      GD-FILL-PROPS
      0 GD-MODE ! 0 GD-EDGE ! 0 GD-MOVED !
      GD-REFRESH EXIT
    THEN
    hit GD-SEL? 0= IF hit GD-SEL-SET THEN
    hit GD-SEL !
    GD-FILL-PROPS
    x GD-SX ! y GD-SY !
    GD-SELN @ 1 = TO single
    single IF
      hit x y GD-EDGE-BITS TO bits
      bits GD-EDGE !
      bits 0<> IF 3 ELSE 2 THEN GD-MODE !
    ELSE
      0 GD-EDGE !
      2 GD-MODE !
    THEN
    hit GD-X GD-OX ! hit GD-Y GD-OY ! hit GD-W GD-OW ! hit GD-H GD-OH !
    0 GD-MOVED !
    GD-MODE @ 2 = IF GD-DRAG-BEGIN THEN
  ELSE
    0 GD-EDGE ! 0 GD-MOVED !
    1 GD-MODE !
    x GD-SX ! y GD-SY !
    x GD-PX ! y GD-PY ! 0 GD-PW ! 0 GD-PH !
    GD-SEL-CLEAR
    GD-FILL-PROPS
  THEN
  GD-REFRESH ;

: GD-MOVE { x y \ nx ny nw nh w hh i }
  GD-MODE @ CASE
    1 OF
      x GD-SX @ MIN TO nx  y GD-SY @ MIN TO ny
      x GD-SX @ - ABS TO nw  y GD-SY @ - ABS TO nh
      nx GD-PX ! ny GD-PY ! nw GD-PW ! nh GD-PH !
    ENDOF
    2 OF
      x GD-SX @ - TO nx  y GD-SY @ - TO ny
      0 GD-BND-L @ - nx MAX TO nx
      CW GD-BND-R @ - nx MIN TO nx
      0 GD-BND-T @ - ny MAX TO ny
      CH GD-BND-B @ - ny MIN TO ny
      nx 0<> ny 0<> OR IF 1 GD-MOVED ! THEN
      GD-COUNT @ 0 ?DO
        I GD-SEL? IF
          I GD-MXA @ nx + I GD-XA !
          I GD-MYA @ ny + I GD-YA !
        THEN
      LOOP
    ENDOF
    3 OF
      GD-SEL @ TO i
      GD-OX @ TO nx GD-OY @ TO ny GD-OW @ TO nw GD-OH @ TO nh
      GD-EDGE @ 1 AND IF
        GD-OX @ x GD-SX @ - + TO nx
        nx 0 < IF 0 TO nx THEN
        GD-OX @ GD-OW @ + nx - TO nw
        nw 8 < IF GD-OX @ GD-OW @ + 8 - TO nx 8 TO nw THEN
      THEN
      GD-EDGE @ 2 AND IF
        GD-OW @ x GD-SX @ - + TO nw
        nw 8 < IF 8 TO nw THEN
        CW nx - nw < IF CW nx - TO nw THEN
      THEN
      GD-EDGE @ 4 AND IF
        GD-OY @ y GD-SY @ - + TO ny
        ny 0 < IF 0 TO ny THEN
        GD-OY @ GD-OH @ + ny - TO nh
        nh 8 < IF GD-OY @ GD-OH @ + 8 - TO ny 8 TO nh THEN
      THEN
      GD-EDGE @ 8 AND IF
        GD-OH @ y GD-SY @ - + TO nh
        nh 8 < IF 8 TO nh THEN
        CH ny - nh < IF CH ny - TO nh THEN
      THEN
      nx GD-OX @ <> ny GD-OY @ <> OR nw GD-OW @ <> OR nh GD-OH @ <> OR
      IF 1 GD-MOVED ! THEN
      nx i GD-XA ! ny i GD-YA ! nw i GD-WA ! nh i GD-HA !
    ENDOF
  ENDCASE
  GD-REFRESH ;

: GD-FINALIZE-CREATE { \ idx t px py pw ph }
  GD-PX @ TO px GD-PY @ TO py GD-PW @ TO pw GD-PH @ TO ph
  pw 8 < ph 8 < AND IF
    GD-SX @ TO px GD-SY @ TO py 80 TO pw 24 TO ph
  ELSE
    pw 8 < IF 8 TO pw THEN
    ph 8 < IF 8 TO ph THEN
  THEN
  px 0 < IF 0 TO px THEN py 0 < IF 0 TO py THEN
  px pw + CW > IF CW px - TO pw THEN
  py ph + CH > IF CH py - TO ph THEN
  pw 8 < ph 8 < OR IF S" Слишком маленький компонент" GD-STATUS EXIT THEN
  GD-COUNT @ GD-MAX >= IF S" Достигнут предел 64 компонента" GD-STATUS EXIT THEN
  gdtypes @ SEL@ DUP 0< IF DROP 0 THEN 11 MIN TO t
  gd-text @ GD-ED-TEXT 127 GD-READ-EDIT
  GD-ED-TEXT GD-STRLEN 0= IF
    t GD-DEFCAP GD-ED-TEXT 127 GD-STORE
  THEN
  gd-handler @ GD-ED-HAND 63 GD-READ-EDIT
  GD-ED-HAND C@ 0<> IF
    GD-ED-HAND DUP GD-STRLEN GD-VALID-TOKEN? 0=
      IF S" Обработчик: латиница, цифры, _ и -" GD-STATUS EXIT THEN
  THEN
  t px py pw ph GD-ADD TO idx
  idx 0< IF S" Не удалось создать компонент" GD-STATUS EXIT THEN
  idx GD-ED-TEXT DUP GD-STRLEN GD-TEXT!
  GD-ED-HAND C@ 0<> IF
    idx GD-ED-HAND DUP GD-STRLEN GD-HANDLER! DROP
  THEN
  idx GD-SEL-SET
  GD-FILL-PROPS
  S" Компонент создан" GD-STATUS GD-REFRESH ;

: GD-UP { x y \ moved }
  GD-MODE @
  DUP 1 = IF DROP 0 GD-MODE ! GD-FINALIZE-CREATE GD-UNDO-COMMIT EXIT THEN
  DUP 0 = IF DROP EXIT THEN
  DUP 2 = IF
    GD-MOVED @ 0= IF GD-SEL @ 0>= IF GD-SEL @ GD-SEL-SET THEN THEN
  THEN
  DROP
  GD-MOVED @ TO moved
  moved IF GD-CHANGED THEN
  0 GD-MODE !
  GD-FILL-PROPS
  S" Готово" GD-STATUS
  moved IF GD-UNDO-COMMIT THEN
  GD-REFRESH ;

: GD-DEFSIZE { t \ w h }
  t 0 = IF 120 22 EXIT THEN
  t 1 = IF 160 24 EXIT THEN
  t 2 = IF 110 30 EXIT THEN
  t 3 = IF 160 24 EXIT THEN
  t 4 = IF 160 24 EXIT THEN
  t 5 = IF 180 30 EXIT THEN
  t 6 = IF 220 140 EXIT THEN
  t 7 = IF 200 120 EXIT THEN
  t 9 = IF 180 24 EXIT THEN
  t 10 = IF 180 24 EXIT THEN
  t 11 = IF 180 24 EXIT THEN
  200 120 ;
: GD-PLACE-AT { x y \ t w h px py }
  gdtypes @ SEL@ DUP 0< IF DROP 0 THEN 11 MIN TO t
  t GD-DEFSIZE TO h TO w
  x w 2 / - TO px
  y h 2 / - TO py
  px 0 MAX TO px
  py 0 MAX TO py
  CW w - px < IF CW w - TO px THEN
  CH h - py < IF CH h - TO py THEN
  px GD-SX ! py GD-SY !
  px GD-PX ! py GD-PY ! w GD-PW ! h GD-PH !
  GD-FINALIZE-CREATE
  GD-UNDO-COMMIT ;
\ ----------------------------------------------------------- экспорт
: GD-OUT-CH { c }
  c GD-OUT GD-OLEN @ + C! GD-OLEN @ 1+ GD-OLEN ! ;
: GD-OUT+ { a u }
  a GD-OUT GD-OLEN @ + u CMOVE GD-OLEN @ u + GD-OLEN ! ;
: GD-CR 13 GD-OUT-CH 10 GD-OUT-CH ;
: GD-OUT-NUM { n } n GD-NBUF GD-FMT GD-NBUF DUP GD-STRLEN GD-OUT+ ;
: GD-OUT-NS ( n -- ) GD-OUT-NUM 32 GD-OUT-CH ;
: GD-OUT-QSTR { a u \ i c }
  83 GD-OUT-CH 34 GD-OUT-CH 32 GD-OUT-CH
  u 0 ?DO
    a I + C@ DUP 34 = IF DROP 39 THEN GD-OUT-CH
  LOOP
  34 GD-OUT-CH 32 GD-OUT-CH ;
: GD-OUT-ZSTR { addr } addr DUP GD-STRLEN GD-OUT+ 32 GD-OUT-CH ;
: GD-OUT-QZ { addr } addr DUP GD-STRLEN GD-OUT-QSTR ;

\ ------------------------------------------------- экспорт меню/подменю
CREATE GD-MBUF 256 ALLOT
CREATE GD-ITBUF 256 ALLOT
VARIABLE GD-MEXP-D 0

: GD-TRIM { a u \ s e }
  a TO s
  a u + TO e
  BEGIN s e < IF s C@ 32 <= ELSE FALSE THEN WHILE s 1+ TO s REPEAT
  BEGIN s e < IF e 1- C@ 32 <= ELSE FALSE THEN WHILE e 1- TO e REPEAT
  s e s - ;

: GD-EXPORT-MENU-LEAF { a u i \ k ca cu ha hu ai acc ml }
  -1 TO k
  u 0 ?DO a I + C@ 61 = IF I TO k THEN LOOP
  k 0>= IF
    a k + 1+ u k - 1- GD-TRIM TO hu TO ha
    a k GD-TRIM TO cu TO ca
  ELSE
    a u GD-TRIM TO cu TO ca
    0 TO hu
  THEN
  hu 0> IF ha hu GD-VALID-TOKEN? 0= IF 0 TO hu THEN THEN
  -1 TO ai 0 TO acc
  cu 0 ?DO
    ca I + C@ 94 = I 1+ cu < AND IF
      ca I 1+ + C@ TO acc
      I TO ai
    THEN
  LOOP
  acc 32 <= IF -1 TO ai 0 TO acc THEN
  acc 97 >= acc 122 <= AND IF acc 32 - TO acc THEN
  0 TO ml
  cu 0 ?DO
    I ai = ai 0>= AND I ai 1+ = ai 0>= AND OR
    IF ELSE ca I + C@ GD-MBUF ml + C! ml 1+ TO ml THEN
  LOOP
  BEGIN ml 0> IF GD-MBUF ml 1- + C@ 32 <= ELSE FALSE THEN WHILE ml 1- TO ml REPEAT
  ml 0= IF EXIT THEN
  GD-MBUF ml GD-OUT-QSTR
  S" ITEM " GD-OUT+
  ai 0>= IF 94 GD-OUT-CH acc GD-OUT-CH 32 GD-OUT-CH
  ELSE 45 GD-OUT-CH 32 GD-OUT-CH THEN
  hu 0> IF ha hu GD-OUT+ 32 GD-OUT-CH
  ELSE
    i GD-HAND-A C@ 0<> IF i GD-HAND-A GD-OUT-ZSTR
    ELSE S" NOOP " GD-OUT+ THEN
  THEN
  GD-CR ;

: GD-EXPORT-ITEM-COMP { j \ n a u }
  j GD-TEXT-A DUP GD-STRLEN GD-ITBUF 200 GD-STORE
  GD-ITBUF GD-STRLEN TO n
  j GD-HAND-A C@ 0<> IF
    61 GD-ITBUF n + C!
    n 1+ TO n
    j GD-HAND-A DUP GD-STRLEN TO u TO a
    a GD-ITBUF n + u CMOVE
    n u + TO n
  THEN
  0 GD-ITBUF n + C!
  GD-ITBUF n j GD-EXPORT-MENU-LEAF ;

DEFER GD-EXPORT-MENU
: GD-EXPORT-MENU-ONE { a u i \ sn su j }
  u 0= IF EXIT THEN
  u 2 >= a C@ 64 = AND a 1+ C@ 58 = AND IF
    a 2 + u 2 - GD-TRIM TO su TO sn
    su 0= IF EXIT THEN
    sn su GD-FIND TO j
    j 0< IF EXIT THEN
    j GD-TYPE 11 = IF
      j GD-EXPORT-ITEM-COMP
      EXIT
    THEN
    j GD-TYPE 10 <> IF EXIT THEN
    GD-MEXP-D @ 8 >= IF EXIT THEN
    j GD-TEXT-A GD-OUT-QZ S" SUBMENU" GD-OUT+ GD-CR
    GD-MEXP-D @ 1+ GD-MEXP-D !
    j GD-EXPORT-MENU
    GD-MEXP-D @ 1- GD-MEXP-D !
    S" MENU-END" GD-OUT+ GD-CR
    EXIT
  THEN
  a u i GD-EXPORT-MENU-LEAF ;
: GD-EXPORT-MENU-REAL { i \ a u st }
  i GD-ITEMS@ TO u TO a
  0 TO st
  u 1+ 0 ?DO
    I u = IF
      a st + I st - GD-TRIM i GD-EXPORT-MENU-ONE
    ELSE
      a I + C@ 59 = IF
        a st + I st - GD-TRIM i GD-EXPORT-MENU-ONE
        I 1+ TO st
      THEN
    THEN
  LOOP ;
' GD-EXPORT-MENU-REAL IS GD-EXPORT-MENU

: GD-EXPORT-COMP { i \ t }
  i GD-TYPE TO t
  t 0 = IF
    i GD-TEXT-A GD-OUT-QZ S" TEXT " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NUM GD-CR
  THEN
  t 1 = IF
    S" EDIT " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NUM GD-CR
  THEN
  t 2 = IF
    i GD-TEXT-A GD-OUT-QZ S" BUTTON " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
    i GD-HAND-A GD-OUT-ZSTR GD-CR
  THEN
  t 3 = IF
    i GD-TEXT-A GD-OUT-QZ S" CHECK " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
    i GD-HAND-A GD-OUT-ZSTR GD-CR
  THEN
  t 4 = IF
    i GD-TEXT-A GD-OUT-QZ S" RADIO " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
    i GD-GROUP-A C@ 0<> IF i GD-GROUP-A GD-OUT-ZSTR ELSE S" G " GD-OUT+ THEN
    i GD-HAND-A GD-OUT-ZSTR GD-CR
  THEN
  t 5 = IF
    S" SLIDER " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
    i GD-MIN@ GD-OUT-NS i GD-MAX@ GD-OUT-NS
    i GD-ORIENT@ IF S" V " GD-OUT+ ELSE S" H " GD-OUT+ THEN
    i GD-HAND-A GD-OUT-ZSTR GD-CR
  THEN
  t 6 = IF
    i GD-TEXT-A GD-OUT-QZ S" GROUPBOX " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NUM GD-CR
  THEN
  t 7 = IF
    S" LISTBOX " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
    i GD-HAND-A GD-OUT-ZSTR GD-CR
  THEN
  t 8 = IF
    S" COMBO " GD-OUT+ i GD-NAME-A GD-OUT-ZSTR
    i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
    i GD-HAND-A GD-OUT-ZSTR GD-CR
  THEN
  t 9 = IF
    i GD-TEXT-A GD-OUT-QZ S" MENU" GD-OUT+ GD-CR
    0 GD-MEXP-D !
    i GD-EXPORT-MENU
  THEN ;

: GD-HAND-SEEN? { i \ j f }
  FALSE TO f
  i 0 ?DO
    I GD-TYPE GD-NEEDS-HAND? IF I GD-HAND-A i GD-HAND-A GD-ZEQ2 IF TRUE TO f THEN THEN
  LOOP f ;
: GD-EXPORT-STUBS ( -- )
  GD-COUNT @ 0 ?DO
    I GD-TYPE GD-NEEDS-HAND? IF
      I GD-HAND-A C@ 0<> I GD-HAND-SEEN? 0= AND IF
        S" : " GD-OUT+ I GD-HAND-A GD-OUT-ZSTR
        I GD-HAND-A S" on-quit" GD-ZEQ
        IF S" QUIT-APP ;" GD-OUT+ ELSE S" ;" GD-OUT+ THEN GD-CR
      THEN
    THEN
  LOOP ;
: GD-EXPORT-ITEM { a u i }
  u 0= IF EXIT THEN
  a u GD-OUT-QSTR
  i GD-NAME-A GD-OUT-ZSTR
  S" @ ITEM+" GD-OUT+ GD-CR ;

: GD-EXPORT-ITEMS { i \ a u st k }
  i GD-ITEMS@ TO u TO a
  0 TO st
  u 1+ 0 ?DO
    I u = IF
      a st + I st - i GD-EXPORT-ITEM
    ELSE
      a I + C@ 59 = IF
        a st + I st - i GD-EXPORT-ITEM
        I 1+ TO st
      THEN
    THEN
  LOOP ;

: GD-EXPORT-INIT { \ t }
  GD-COUNT @ 0 ?DO
    I GD-TYPE TO t
    t 3 = t 4 = OR IF
      I GD-CHECKED@ IF
        1 GD-OUT-NS I GD-NAME-A GD-OUT-ZSTR S" @ STATE!" GD-OUT+ GD-CR
      THEN
    THEN
    t 5 = IF
      I GD-VALUE@ I GD-MIN@ <> IF
        I GD-VALUE@ GD-OUT-NS I GD-NAME-A GD-OUT-ZSTR S" @ POS!" GD-OUT+ GD-CR
      THEN
    THEN
    t GD-ISLIST? IF
      I GD-EXPORT-ITEMS
    THEN
  LOOP ;

: GD-BUILD-CODE ( -- )
  0 GD-OLEN !
  GD-CG-HEADER @ IF S" REQUIRE WINDOW gui-kit.f" GD-OUT+ GD-CR THEN
  GD-TITLE DUP GD-STRLEN GD-OUT-QSTR
  S" WINDOW mainform " GD-OUT+ GD-WW @ GD-OUT-NS GD-WH @ GD-OUT-NUM GD-CR
  GD-COUNT @ 0 ?DO I GD-EXPORT-COMP LOOP
  S" FORM-END" GD-OUT+ GD-CR
  GD-EXPORT-INIT
  GD-CG-STUBS @ IF GD-EXPORT-STUBS THEN
  GD-CG-TAIL @ IF
    GD-CR S" HIDE-CONSOLE" GD-OUT+ GD-CR
    S" SHOW mainform" GD-OUT+ GD-CR S" BYE" GD-OUT+ GD-CR
  THEN ;

: GD-WRITE-OUT { a u \ fh }
  a u GD-PATH 1023 GD-STORE
  GD-PATH DUP GD-STRLEN W/O CREATE-FILE THROW
  DUP GD-OUT GD-OLEN @ ROT WRITE-FILE THROW
  CLOSE-FILE THROW ;

: GD-EXPORT-TO { a u }
  GD-BUILD-CODE
  a u GD-WRITE-OUT ;

\ -------------------------------------------------- буфер, предпросмотр
: GD-COPY-CODE { \ n h dst r }
  GD-UI->MODEL
  GD-BUILD-CODE
  GD-OLEN @ 0= IF S" Нет кода для копирования" GD-STATUS EXIT THEN
  33000 GD-CLIPW GD-OLEN @ GD-OUT 0 65001 MultiByteToWideChar TO n
  n 0= IF S" Ошибка преобразования кода" GD-STATUS EXIT THEN
  n 1+ 2* 2 GlobalAlloc TO h
  h 0= IF S" Нет памяти для буфера" GD-STATUS EXIT THEN
  h GlobalLock TO dst
  dst 0= IF h GlobalFree DROP S" Нет памяти для буфера" GD-STATUS EXIT THEN
  GD-CLIPW dst n 1+ 2* CMOVE
  h GlobalUnlock DROP
  0 OpenClipboard 0= IF h GlobalFree DROP S" Буфер обмена недоступен" GD-STATUS EXIT THEN
  EmptyClipboard DROP
  h 13 SetClipboardData TO r
  CloseClipboard DROP
  r 0= IF S" Ошибка копирования в буфер" GD-STATUS EXIT THEN
  S" Код скопирован в буфер" GD-STATUS ;

: GD-PREV-FILE-PATH { fa fu \ n a u k }
  260 GD-MODW 0 GetModuleFileNameW TO n
  n 0= IF fa fu GD-PREVBUF 280 GD-STORE GD-PREVBUF DUP GD-STRLEN EXIT THEN
  GD-MODW n W>TEXT TO u TO a
  0 TO k
  u 0 ?DO a I + C@ 92 = IF I 1+ TO k THEN LOOP
  a k GD-PREVBUF 280 GD-STORE
  fa GD-PREVBUF k + fu CMOVE
  0 GD-PREVBUF k + fu + C!
  GD-PREVBUF DUP GD-STRLEN ;

: GD-PREV-PATH S" gd-preview.f" GD-PREV-FILE-PATH ;
: GD-PREV-HOST-PATH S" lib\ext\gui-preview.f" GD-PREV-FILE-PATH ;

: GD-BUILD-PREVIEW ( -- )
  GD-CG-HEADER @ GD-CG-STUBS @ GD-CG-TAIL @
  0 GD-CG-HEADER ! 1 GD-CG-STUBS ! 0 GD-CG-TAIL !
  GD-BUILD-CODE
  GD-CG-TAIL ! GD-CG-STUBS ! GD-CG-HEADER ! ;

: GD-PREV-WRITE-CODE ( -- )
  GD-UI->MODEL
  GD-BUILD-PREVIEW
  GD-PREV-PATH GD-WRITE-OUT ;

: GD-PREV-TOUCH ( -- )
  GD-PREV-TICK @ 1+ DUP GD-PREV-TICK ! GD-TICKVAL !
  S" gd-preview.tick" GD-PREV-FILE-PATH GD-PATH 1023 GD-STORE
  GD-PATH DUP GD-STRLEN W/O CREATE-FILE THROW
  DUP GD-TICKVAL 4 ROT WRITE-FILE THROW
  CLOSE-FILE THROW ;

: GD-SHELL { a u \ n r }
  316 GD-PREVW 2 + u a 0 65001 MultiByteToWideChar TO n
  n 0= IF FALSE EXIT THEN
  34 GD-PREVW W-STORE
  34 GD-PREVW 2 + n 2* + W-STORE
  0 GD-PREVW 4 + n 2* + W-STORE
  5 0 GD-PREVW GD-MODW S" open" >WIDE gdesign @ ShellExecuteW TO r
  r 32 > ;

: GD-PREVIEW ( -- )
  1 GD-PREV-ON !
  GD-PREV-WRITE-CODE
  GD-PREV-TOUCH
  GD-PREV-HOST-PATH GD-SHELL
  IF S" Предпросмотр запущен" GD-STATUS ELSE S" Не удалось запустить предпросмотр" GD-STATUS THEN
  GD-REFRESH ;

: GD-SAVE ( -- )
  GD-UI->MODEL
  GD-UNDO-COMMIT
  S" form.f" FILE-NAME!
  S" Файлы форм (*.f)|*.f|Все файлы|*.*|" SAVE-FILE-DLG
  DUP IF DROP
    2DUP GD-FPATH 1023 GD-STORE
    ['] GD-EXPORT-TO CATCH
    IF S" Ошибка сохранения файла" GD-STATUS
    ELSE S" Файл сохранён" GD-STATUS
      GD-PREV-ON @ IF GD-PREV-WRITE-CODE GD-PREV-TOUCH THEN
    THEN
  ELSE DROP 2DROP S" Сохранение отменено" GD-STATUS THEN
  GD-REFRESH ;

\ ------------------------------------------------------- проект .gd
: GD-CONFIRM { a u \ r }
  0x24 S" Подтверждение" >WIDE a u >WIDE gdesign @ MessageBoxW TO r
  r 6 = ;

: GD-OUT-QUOTED { a u \ i c }
  34 GD-OUT-CH
  u 0 ?DO
    a I + C@ TO c
    c 10 = c 13 = OR IF 32 TO c THEN
    c 34 = IF 39 TO c THEN
    c GD-OUT-CH
  LOOP
  34 GD-OUT-CH ;

: GD-GD-COMP { i }
  i GD-TYPE GD-TYPENAME GD-OUT+ 32 GD-OUT-CH
  i GD-TEXT-A DUP GD-STRLEN GD-OUT-QUOTED 32 GD-OUT-CH
  i GD-NAME-A GD-OUT-ZSTR
  i GD-X GD-OUT-NS i GD-Y GD-OUT-NS i GD-W GD-OUT-NS i GD-H GD-OUT-NS
  i GD-HAND-A C@ 0<> IF
    i GD-HAND-A GD-OUT-ZSTR
  ELSE
    34 GD-OUT-CH 34 GD-OUT-CH 32 GD-OUT-CH
  THEN
  i GD-GROUP-A C@ 0<> IF i GD-GROUP-A GD-OUT-ZSTR ELSE S" G " GD-OUT+ THEN
  i GD-MIN@ GD-OUT-NS i GD-MAX@ GD-OUT-NS i GD-ORIENT@ GD-OUT-NS
  i GD-CHECKED@ GD-OUT-NS i GD-VALUE@ GD-OUT-NS
  i GD-ITEMS-A DUP GD-STRLEN GD-OUT-QUOTED
  GD-CR ;

: GD-BUILD-FORM ( -- )
  S" FORM " GD-OUT+
  GD-TITLE DUP GD-STRLEN GD-OUT-QUOTED 32 GD-OUT-CH
  GD-WW @ GD-OUT-NS GD-WH @ GD-OUT-NUM GD-CR
  GD-COUNT @ 0 ?DO I GD-GD-COMP LOOP
  S" END" GD-OUT+ GD-CR ;

: GD-BUILD-GD ( -- )
  GD-FORMS-SYNC
  GD-USTMP GD-UNDO-CAPTURE
  0 GD-OLEN !
  S" GD 3" GD-OUT+ GD-CR
  GD-FCOUNT @ 0 ?DO
    I GD-FBUF GD-UNDO-APPLY
    GD-BUILD-FORM
  LOOP
  GD-USTMP GD-UNDO-APPLY ;

: (GD-WRITE-GD) { a u \ fh }
  a u W/O CREATE-FILE THROW TO fh
  GD-OUT GD-OLEN @ fh WRITE-FILE THROW
  fh CLOSE-FILE THROW ;

: GD-SAVE-GD { a u \ ok }
  GD-BUILD-GD
  a u ['] (GD-WRITE-GD) CATCH IF FALSE TO ok ELSE TRUE TO ok THEN
  ok IF 0 GD-DIRTY ! THEN
  ok ;

CREATE GD-IN 65537 ALLOT
VARIABLE GD-IP 0
VARIABLE GD-IEND 0

: GD-LEX { \ c p a }
  BEGIN GD-IP @ GD-IEND @ < WHILE
    GD-IN GD-IP @ + C@ 32 > IF
      GD-IN GD-IP @ + C@ 34 = IF
        GD-IP @ 1+ TO p
        GD-IN p + TO a
        p GD-IP !
        BEGIN GD-IP @ GD-IEND @ < WHILE
          GD-IN GD-IP @ + C@ 34 = IF
            a GD-IP @ p - GD-IP @ 1+ GD-IP !
            EXIT
          THEN
          GD-IP @ 1+ GD-IP !
        REPEAT
        a GD-IP @ p - EXIT
      ELSE
        GD-IP @ TO p
        GD-IN p + TO a
        BEGIN GD-IP @ GD-IEND @ < WHILE
          GD-IN GD-IP @ + C@ 32 <= IF a GD-IP @ p - EXIT THEN
          GD-IP @ 1+ GD-IP !
        REPEAT
        a GD-IP @ p - EXIT
      THEN
    THEN
    GD-IP @ 1+ GD-IP !
  REPEAT 0 0 ;

: GD-TYPE-OF { a u }
  a u S" TEXT" GD-EQ? IF 0 EXIT THEN
  a u S" EDIT" GD-EQ? IF 1 EXIT THEN
  a u S" BUTTON" GD-EQ? IF 2 EXIT THEN
  a u S" CHECK" GD-EQ? IF 3 EXIT THEN
  a u S" RADIO" GD-EQ? IF 4 EXIT THEN
  a u S" SLIDER" GD-EQ? IF 5 EXIT THEN
  a u S" GROUPBOX" GD-EQ? IF 6 EXIT THEN
  a u S" LISTBOX" GD-EQ? IF 7 EXIT THEN
  a u S" COMBO" GD-EQ? IF 8 EXIT THEN
  a u S" MENU" GD-EQ? IF 9 EXIT THEN
  a u S" SUBMENU" GD-EQ? IF 10 EXIT THEN
  a u S" ITEM" GD-EQ? IF 11 EXIT THEN
  -1 ;

: GD-PARSE-COMP { t \ ca cu na nu ha hu x y w h idx ga gu }
  GD-LEX TO cu TO ca
  GD-LEX TO nu TO na
  GD-LEX GD-NUM IF TO x ELSE DROP FALSE EXIT THEN
  GD-LEX GD-NUM IF TO y ELSE DROP FALSE EXIT THEN
  GD-LEX GD-NUM IF TO w ELSE DROP FALSE EXIT THEN
  GD-LEX GD-NUM IF TO h ELSE DROP FALSE EXIT THEN
  GD-LEX TO hu TO ha
  GD-FVER @ 2 >= IF
    GD-LEX TO gu TO ga
    ga gu GD-T-GRP 31 GD-STORE
    GD-LEX GD-NUM IF GD-T-MN ! ELSE DROP FALSE EXIT THEN
    GD-LEX GD-NUM IF GD-T-MX ! ELSE DROP FALSE EXIT THEN
    GD-LEX GD-NUM IF GD-T-OR ! ELSE DROP FALSE EXIT THEN
    GD-LEX GD-NUM IF GD-T-CHK ! ELSE DROP FALSE EXIT THEN
    GD-LEX GD-NUM IF GD-T-VAL ! ELSE DROP FALSE EXIT THEN
    GD-LEX GD-T-ITEMS 248 GD-STORE
  THEN
  t x y w h GD-ADD TO idx
  idx 0< IF FALSE EXIT THEN
  idx na nu GD-NAME! 0= IF FALSE EXIT THEN
  idx ca cu GD-TEXT!
  idx ha hu GD-HANDLER! 0= IF FALSE EXIT THEN
  GD-FVER @ 2 >= IF
    idx GD-T-GRP DUP GD-STRLEN GD-GROUP! 0= IF FALSE EXIT THEN
    idx GD-T-MN @ GD-T-MX @ GD-T-VAL @ GD-T-OR @ GD-SLIDER! 0= IF FALSE EXIT THEN
    idx GD-T-CHK @ GD-CHECKED!
    idx GD-T-ITEMS DUP GD-STRLEN GD-ITEMS!
  THEN
  TRUE ;

: GD-PARSE-FORM-BODY { \ a u t }
  BEGIN
    GD-LEX TO u TO a
    u 0= IF FALSE EXIT THEN
    a u S" END" GD-EQ? IF TRUE EXIT THEN
    a u GD-TYPE-OF TO t
    t 0< IF FALSE EXIT THEN
    t GD-PARSE-COMP 0= IF FALSE EXIT THEN
  AGAIN ;

: GD-PARSE-GD { \ a u k }
  GD-LEX S" GD" GD-EQ? 0= IF FALSE EXIT THEN
  GD-LEX GD-NUM IF DUP 1 >= OVER 3 <= AND IF GD-FVER ! ELSE DROP FALSE EXIT THEN ELSE DROP FALSE EXIT THEN
  0 TO k
  BEGIN
    GD-LEX TO u TO a
    u 0= IF k 0= IF FALSE EXIT THEN k GD-FCOUNT ! TRUE EXIT THEN
    a u S" FORM" GD-EQ? 0= IF FALSE EXIT THEN
    k GD-MAXF >= IF FALSE EXIT THEN
    GD-CLEAR
    GD-LEX TO u TO a
    a u GD-TITLE 127 GD-STORE
    GD-LEX GD-NUM IF 100 MAX GD-WW ! ELSE DROP FALSE EXIT THEN
    GD-LEX GD-NUM IF 100 MAX GD-WH ! ELSE DROP FALSE EXIT THEN
    GD-PARSE-FORM-BODY 0= IF FALSE EXIT THEN
    k GD-FBUF GD-UNDO-CAPTURE
    k 1+ TO k
  AGAIN ;

: (GD-READ-GD) { a u \ fh total n room done }
  a u R/O OPEN-FILE THROW TO fh
  0 TO total
  BEGIN
    total 65536 < IF
      65536 total - TO room
      GD-IN total + room fh READ-FILE THROW TO n
      n total + TO total
      n room < IF TRUE TO done THEN
    ELSE TRUE TO done THEN
    done
  UNTIL
  GD-IN 65536 + 1 fh READ-FILE THROW 0<> IF fh CLOSE-FILE THROW 1 THROW THEN
  fh CLOSE-FILE THROW
  0 GD-IP ! total GD-IEND ! ;

: GD-LOAD-GD { a u \ ok }
  a u ['] (GD-READ-GD) CATCH IF FALSE EXIT THEN
  GD-SNAPSHOT
  GD-CLEAR
  GD-PARSE-GD TO ok
  ok IF
    0 GD-CUR !
    0 GD-FORM-LOAD
    GD-UNDO-RESET
    0 GD-DIRTY !
  ELSE GD-RESTORE THEN
  ok ;

: GD-SAVE-GD-UI ( -- )
  GD-UI->MODEL
  GD-UNDO-COMMIT
  GD-PPATH C@ 0<> IF GD-PPATH DUP GD-STRLEN FILE-NAME! ELSE S" form.gd" FILE-NAME! THEN
  S" Проекты .gd (*.gd)|*.gd|Все файлы|*.*|" SAVE-FILE-DLG
  DUP IF DROP
    2DUP GD-PPATH 1023 GD-STORE
    GD-SAVE-GD
    IF S" Проект сохранён" GD-STATUS
      GD-PREV-ON @ IF GD-PREV-WRITE-CODE GD-PREV-TOUCH THEN
    ELSE S" Ошибка сохранения проекта" GD-STATUS THEN
    GD-FORMS-UI
  ELSE DROP 2DROP S" Сохранение отменено" GD-STATUS THEN
  GD-REFRESH ;

: GD-OPEN-GD-UI { \ a u f }
  GD-PPATH C@ 0<> IF GD-PPATH DUP GD-STRLEN FILE-NAME! ELSE S" form.gd" FILE-NAME! THEN
  S" Проекты .gd (*.gd)|*.gd|Все файлы|*.*|" OPEN-FILE-DLG TO f TO u TO a
  f 0= IF S" Открытие отменено" GD-STATUS GD-REFRESH EXIT THEN
  GD-DIRTY? IF S" Есть несохранённые изменения. Открыть проект?" GD-CONFIRM 0=
    IF S" Открытие отменено" GD-STATUS GD-REFRESH EXIT THEN THEN
  a u GD-LOAD-GD
  IF a u GD-PPATH 1023 GD-STORE
     GD-MODEL->UI
     GD-FORMS-UI
     S" Проект открыт" GD-STATUS
  ELSE S" Ошибка открытия проекта .gd" GD-STATUS THEN
  GD-REFRESH ;

\ ------------------------------------------------------------ шаблоны
: GD-TEMPLATE-BUILD { n \ i }
  GD-CLEAR
  n 1 = IF
    S" Диалог" GD-TITLE!
    360 180 GD-SIZE!
    0 24 20 312 20 GD-ADD TO i  i S" Сообщение" GD-TEXT!
    1 24 48 312 24 GD-ADD TO i
    2 48 120 120 30 GD-ADD TO i  i S" OK" GD-TEXT!  i S" on-quit" GD-HANDLER! DROP
    2 192 120 120 30 GD-ADD TO i  i S" Отмена" GD-TEXT!  i S" on-quit" GD-HANDLER! DROP
  THEN
  n 2 = IF
    S" Форма ввода" GD-TITLE!
    480 300 GD-SIZE!
    0 24 20 200 18 GD-ADD TO i  i S" Имя:" GD-TEXT!
    1 24 44 240 24 GD-ADD TO i
    0 24 84 200 18 GD-ADD TO i  i S" Комментарий:" GD-TEXT!
    1 24 108 420 24 GD-ADD TO i
    0 24 144 200 18 GD-ADD TO i  i S" Список:" GD-TEXT!
    7 24 166 240 90 GD-ADD TO i  i S" on-pick" GD-HANDLER! DROP
    2 24 264 120 28 GD-ADD TO i  i S" OK" GD-TEXT!  i S" on-ok" GD-HANDLER! DROP
    2 324 264 120 28 GD-ADD TO i  i S" Отмена" GD-TEXT!  i S" on-quit" GD-HANDLER! DROP
  THEN
  GD-CHANGED ;

: GD-TEMPLATE-APPLY { \ n }
  gdtmpl @ SEL@ TO n
  n 0 < n 2 > OR IF S" Выберите шаблон" GD-STATUS EXIT THEN
  GD-DIRTY? IF S" Заменить текущую форму шаблоном?" GD-CONFIRM 0=
    IF S" Отменено" GD-STATUS GD-REFRESH EXIT THEN THEN
  n GD-TEMPLATE-BUILD
  GD-MODEL->UI
  GD-UNDO-RESET
  GD-FORMS-UI
  S" Шаблон применён" GD-STATUS
  GD-REFRESH ;

: GD-FORM-DELETE-UI ( -- )
  GD-FCOUNT @ 1 <= IF S" Нельзя удалить единственную форму" GD-STATUS EXIT THEN
  S" Удалить текущую форму?" GD-CONFIRM 0= IF S" Отменено" GD-STATUS EXIT THEN
  GD-FORM-DELETE DROP ;

\ ----------------------------------------------------- окно холста
: GD-LO16 ( v -- n ) 65535 AND DUP 32768 >= IF 65536 - THEN ;
: GD-HI16 ( v -- n ) 16 RSHIFT 65535 AND DUP 32768 >= IF 65536 - THEN ;
CREATE GD-CRLF 13 C, 10 C,
CREATE GD-HTXT 1024 ALLOT
VARIABLE GD-HLEN
: GD-HAPP { a u }
  a GD-HTXT GD-HLEN @ + u CMOVE
  u GD-HLEN +! ;
: GD-HELP ( -- )
  0 GD-HLEN !
  0x40 S" Справка GUI-дизайнер" >WIDE
  S" ЛКМ пусто+протяжка - создать; ЛКМ по компоненту - выбрать/тащить." GD-HAPP
  GD-CRLF 2 GD-HAPP
  S" Shift/Ctrl+ЛКМ - добавить к выбору; уголок - размер." GD-HAPP
  GD-CRLF 2 GD-HAPP
  S" Del - удалить; Ctrl+Z/Y - отмена/повтор; Ctrl+Up/Down - Z-order." GD-HAPP
  GD-CRLF 2 GD-HAPP
  S" F5 - предпросмотр; F1 - справка." GD-HAPP
  GD-CRLF 2 GD-HAPP
  S" Проект .gd: GD 3, блоки FORM ... END (v1/v2 читаются)." GD-HAPP
  GD-HTXT GD-HLEN @ >WIDE gdesign @ MessageBoxW DROP ;

: GD-KEY { wp }
  wp 112 = IF GD-HELP EXIT THEN
  wp 116 = IF GD-PREVIEW EXIT THEN
  wp 46 = IF GD-DELETE-SEL EXIT THEN
  GD-CTRL? 0= IF EXIT THEN
  wp 90 = IF GD-UNDO EXIT THEN
  wp 89 = IF GD-REDO EXIT THEN
  wp 38 = IF GD-RAISE-SEL EXIT THEN
  wp 40 = IF GD-LOWER-SEL EXIT THEN ;
: GD-PUMP ( -- )
  GD-PEND-MSG @
  DUP WM_PAINT = IF DROP GD-PEND-HW @ GD-PAINT EXIT THEN
  DUP 0x0014 = IF DROP EXIT THEN
  DUP 0x0201 = IF
    DROP GD-PEND-HW @ SetFocus DROP GD-PEND-HW @ SetCapture DROP
    GD-PEND-LP @ GD-LO16 GD-PEND-LP @ GD-HI16 GD-DOWN EXIT
  THEN
  DUP 0x0200 = IF
    DROP GD-PEND-LP @ GD-LO16 GD-PEND-LP @ GD-HI16 GD-MOVE EXIT
  THEN
  DUP 0x0202 = IF
    DROP GD-PEND-LP @ GD-LO16 GD-PEND-LP @ GD-HI16 GD-UP ReleaseCapture DROP EXIT
  THEN
  DUP 0x0204 = IF
    DROP GD-PEND-LP @ GD-LO16 GD-PEND-LP @ GD-HI16 GD-PLACE-AT EXIT
  THEN
  DUP WM_KEYDOWN = IF DROP GD-PEND-WP @ GD-KEY EXIT THEN
  DROP ;
: GD-CANVAS-PROC { lp wp msg hw }
  msg 0x0014 = IF 1 EXIT THEN
  msg WM_PAINT = msg 0x0201 = OR msg 0x0200 = OR msg 0x0202 = OR msg 0x0204 = OR msg WM_KEYDOWN = OR
  IF
    hw GD-PEND-HW ! wp GD-PEND-WP ! lp GD-PEND-LP ! msg GD-PEND-MSG !
    900 EVREC evId !
    0 EXIT
  THEN
  lp wp msg hw DefWindowProcW ;
' GD-CANVAS-PROC WNDPROC: GD-CANVAS-WND
S" GD-PUMP" 900 DEF-HANDLER

: GD-REGCLASS ( -- )
  S" GdCanvas" GD-CLSNAME GD-WIDE-ASCII
  /WNDCLASSEXW GD-WCLS wcCbSize !
  3 GD-WCLS wcStyle !
  ['] GD-CANVAS-WND GD-WCLS wcLpfnWndProc !
  0 GD-WCLS wcCbClsExtra !
  0 GD-WCLS wcCbWndExtra !
  0 GetModuleHandleA GD-WCLS wcHInstance !
  0 GD-WCLS wcHIcon !
  32512 0 LoadCursorW GD-WCLS wcHCursor !
  0 GD-WCLS wcHbrBackground !
  0 GD-WCLS wcLpszMenuName !
  GD-CLSNAME GD-WCLS wcLpszClassName !
  0 GD-WCLS wcHIconSm !
  GD-WCLS RegisterClassExW 0= ABORT" GD: RegisterClassExW failed" ;

: GD-ACCEL-F5 { \ p }
  gdprev @ 0= IF EXIT THEN
  NACC @ 64 < 0= IF EXIT THEN
  ACCBUF NACC @ /ACCEL * + TO p
  GD-ACC-FVIRTKEY p acFVirt C!
  0x74 p acKey W-STORE
  gdprev @ GetDlgCtrlID p acCmd W-STORE
  NACC 1+!
  HACCEL @ IF HACCEL @ DestroyAcceleratorTable DROP THEN
  NACC @ ACCBUF CreateAcceleratorTableW HACCEL ! ;

: GD-INIT ( -- )
  GD-INITED @ IF EXIT THEN
  TRUE GD-INITED !
  0x00F2F2F2 CreateSolidBrush GD-BR-BG !
  0x00FFFFFF CreateSolidBrush GD-BR-WHITE !
  0x00000000 CreateSolidBrush GD-BR-BLACK !
  0x00D8D8D8 CreateSolidBrush GD-BR-GRID !
  0x000000DD CreateSolidBrush GD-BR-RED !
GD-REGCLASS
  S" GdCanvas" 0 WS_CHILD WS_VISIBLE OR 10 10 CW CH 200 MKCTRL
  DUP 0= IF DROP ABORT" GD: cannot create canvas" THEN
  GD-CANVAS !
  GD-FONT-INIT
  GD-ACCEL-F5
  S" TEXT" gdtypes @ ITEM+ S" EDIT" gdtypes @ ITEM+ S" BUTTON" gdtypes @ ITEM+
  S" CHECK" gdtypes @ ITEM+ S" RADIO" gdtypes @ ITEM+ S" SLIDER" gdtypes @ ITEM+
  S" GROUPBOX" gdtypes @ ITEM+ S" LISTBOX" gdtypes @ ITEM+ S" COMBO" gdtypes @ ITEM+
  S" MENU" gdtypes @ ITEM+ S" SUBMENU" gdtypes @ ITEM+ S" ITEM" gdtypes @ ITEM+
  0 gdtypes @ SEL!
  1 gdcg-head @ STATE!
  1 gdcg-stubs @ STATE!
  1 gdcg-tail @ STATE!
  S" Пустая форма" gdtmpl @ ITEM+
  S" Диалог OK/Отмена" gdtmpl @ ITEM+
  S" Форма ввода" gdtmpl @ ITEM+
  0 gdtmpl @ SEL!
  0 GD-PPATH C!
  0 GD-FPATH C!
  0 GD-CUR !
  1 GD-FCOUNT !
  GD-CLEAR
  GD-MODEL->UI
  GD-UNDO-RESET
  GD-FORMS-UI
  S" Готово. Выберите тип и рисуйте на холсте." GD-STATUS ;

: GD-RUN ( -- )
  GD-INIT
  HIDE-CONSOLE
  gdesign @ FORM !
  SW_SHOW gdesign @ ShowWindow DROP
  gdesign @ UpdateWindow DROP
  BEGIN PUMP 0= UNTIL
  BYE ;

: GD-SELFTEST { \ i ok }
  GD-INIT
  TRUE TO ok
  S" Тестовая форма" GD-TITLE!
  420 320 GD-SIZE!
  2 30 40 120 32 GD-ADD TO i
  i S" Кнопка ОК" GD-TEXT! i S" on-ok" GD-HANDLER! DROP
  0 20 12 150 20 GD-ADD TO i
  i S" Привет!" GD-TEXT!
  1 20 50 180 24 GD-ADD TO i
  3 20 90 140 24 GD-ADD TO i
  i S" Флажок" GD-TEXT!
  GD-COUNT @ 4 <> IF FALSE TO ok THEN
  S" c1" GD-FIND 0 < IF FALSE TO ok THEN
  0 S" c2" GD-NAME! IF FALSE TO ok THEN
  0 S" 1bad" GD-NAME! IF FALSE TO ok THEN
  0 5 5 5 5 GD-RECT! 0= IF FALSE TO ok THEN
  0 GD-W 8 <> IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-form.f" GD-EXPORT-TO
  S" G:\spf430-min\designer-selftest-form.gd" GD-SAVE-GD 0= IF FALSE TO ok THEN
  GD-CLEAR
  S" G:\spf430-min\designer-selftest-form.gd" GD-LOAD-GD 0= IF FALSE TO ok THEN
  GD-COUNT @ 4 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Тестовая форма" GD-EQ? 0= IF FALSE TO ok THEN
  GD-WW @ 420 <> GD-WH @ 320 <> OR IF FALSE TO ok THEN
  S" c1" GD-FIND 0 < IF FALSE TO ok THEN
  0 GD-TEXT@ S" Кнопка ОК" GD-EQ? 0= IF FALSE TO ok THEN
  0 GD-HANDLER@ S" on-ok" GD-EQ? 0= IF FALSE TO ok THEN
  0 GD-X 5 <> 0 GD-W 8 <> OR IF FALSE TO ok THEN
  GD-SEL-CLEAR 0 GD-SEL-ADD 2 GD-SEL-ADD
  GD-SELN @ 2 <> IF FALSE TO ok THEN
  GD-SEL @ 2 <> IF FALSE TO ok THEN
  0 GD-SEL? 0= IF FALSE TO ok THEN
  1 GD-SEL? IF FALSE TO ok THEN
  0 GD-SEL-TOGGLE
  GD-SELN @ 1 <> IF FALSE TO ok THEN
  GD-SEL @ 2 <> IF FALSE TO ok THEN
  2 GD-SEL-TOGGLE
  GD-SELN @ 0<> GD-SEL @ -1 <> OR IF FALSE TO ok THEN
  0 GD-RAISE 0= IF FALSE TO ok THEN
  1 GD-NAME@ S" c1" GD-EQ? 0= IF FALSE TO ok THEN
  1 GD-LOWER 0= IF FALSE TO ok THEN
  0 GD-NAME@ S" c1" GD-EQ? 0= IF FALSE TO ok THEN
  0 40 41 100 24 GD-RECT! 0= IF FALSE TO ok THEN
  GD-UNDO-COMMIT
  GD-UNDO
  0 GD-X 5 <> IF FALSE TO ok THEN
  GD-REDO
  0 GD-X 40 <> IF FALSE TO ok THEN
  GD-UNDO
  0 GD-X 5 <> IF FALSE TO ok THEN
  GD-UNDO-COMMIT
  GD-UNDO
  0 GD-X 5 <> IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-from-gd.f" GD-EXPORT-TO
  3 GD-DELETE 0= IF FALSE TO ok THEN
  GD-COUNT @ 3 <> IF FALSE TO ok THEN
  GD-SEL-CLEAR 0 GD-SEL-ADD 2 GD-SEL-ADD
  GD-DELETE-SEL
  GD-COUNT @ 1 <> IF FALSE TO ok THEN
  0 GD-NAME@ S" c2" GD-EQ? 0= IF FALSE TO ok THEN
  GD-CLEAR
  4 10 10 120 24 GD-ADD TO i
  i S" Вариант" GD-TEXT! i S" on-r" GD-HANDLER! DROP
  i S" -" GD-GROUP! 0= IF FALSE TO ok THEN
  i 1 GD-CHECKED!
  5 10 40 180 24 GD-ADD TO i
  i S" on-s" GD-HANDLER! DROP
  i 10 50 30 1 GD-SLIDER! 0= IF FALSE TO ok THEN
  7 10 80 180 80 GD-ADD TO i
  i S" on-l" GD-HANDLER! DROP
  i S" Один;Два" GD-ITEMS!
  S" G:\spf430-min\designer-selftest-props.gd" GD-SAVE-GD 0= IF FALSE TO ok THEN
  GD-CLEAR
  S" G:\spf430-min\designer-selftest-props.gd" GD-LOAD-GD 0= IF FALSE TO ok THEN
  GD-COUNT @ 3 <> IF FALSE TO ok THEN
  0 GD-GROUP@ S" -" GD-EQ? 0= IF FALSE TO ok THEN
  0 GD-CHECKED@ 1 <> IF FALSE TO ok THEN
  1 GD-MIN@ 10 <> 1 GD-MAX@ 50 <> OR 1 GD-ORIENT@ 1 <> OR 1 GD-VALUE@ 30 <> OR IF FALSE TO ok THEN
  2 GD-ITEMS@ S" Один;Два" GD-EQ? 0= IF FALSE TO ok THEN
  1 GD-SEL-SET
  GD-FILL-PROPS
  S" 25" gd-min @ TEXT! S" 80" gd-val @ TEXT!
  GD-APPLY
  1 GD-MIN@ 25 <> 1 GD-VALUE@ 50 <> OR IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-props.f" GD-EXPORT-TO
  0 GD-CG-HEADER ! 0 GD-CG-STUBS ! 0 GD-CG-TAIL !
  S" G:\spf430-min\designer-selftest-frag.f" GD-EXPORT-TO
  1 GD-CG-HEADER ! 1 GD-CG-STUBS ! 1 GD-CG-TAIL !
  S" G:\spf430-min\designer-selftest-props-full.f" GD-EXPORT-TO
  1 GD-TEMPLATE-BUILD
  GD-COUNT @ 4 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Диалог" GD-EQ? 0= IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-tpl.f" GD-EXPORT-TO
  2 GD-TEMPLATE-BUILD
  GD-COUNT @ 8 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Форма ввода" GD-EQ? 0= IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-tpl2.f" GD-EXPORT-TO
  GD-FORMS-SYNC
  GD-FORM-ADD 0= IF FALSE TO ok THEN
  GD-FCOUNT @ 2 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Форма 2" GD-EQ? 0= IF FALSE TO ok THEN
  GD-COUNT @ 0 <> IF FALSE TO ok THEN
  2 20 20 120 30 GD-ADD TO i
  i S" OK" GD-TEXT! i S" on-quit" GD-HANDLER! DROP
  S" G:\spf430-min\designer-selftest-multi.gd" GD-SAVE-GD 0= IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-multi.gd" GD-LOAD-GD 0= IF FALSE TO ok THEN
  GD-FCOUNT @ 2 <> IF FALSE TO ok THEN
  GD-CUR @ 0 <> IF FALSE TO ok THEN
  GD-COUNT @ 8 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Форма ввода" GD-EQ? 0= IF FALSE TO ok THEN
  1 GD-FORM-SWITCH 0= IF FALSE TO ok THEN
  GD-CUR @ 1 <> IF FALSE TO ok THEN
  GD-COUNT @ 1 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Форма 2" GD-EQ? 0= IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-multi2.gd" GD-SAVE-GD 0= IF FALSE TO ok THEN
  GD-FORM-DELETE 0= IF FALSE TO ok THEN
  GD-FCOUNT @ 1 <> IF FALSE TO ok THEN
  GD-TITLE@ S" Форма ввода" GD-EQ? 0= IF FALSE TO ok THEN
  GD-COUNT @ 8 <> IF FALSE TO ok THEN
  GD-MODEL->UI
  S" 500" gd-ww @ TEXT!
  S" 400" gd-wh @ TEXT!
  GD-UI->MODEL
  GD-WW @ 500 <> GD-WH @ 400 <> OR IF FALSE TO ok THEN
  GD-CLEAR
  9 10 10 180 24 GD-ADD TO i
  i S" &Файл" GD-TEXT!
  i S" &Новый ^N =on-new; @:sub1; @:i1; &Выход ^Q =on-quit" GD-ITEMS!
  10 10 40 180 24 GD-ADD TO i
  i S" sub1" GD-NAME! 0= IF FALSE TO ok THEN
  i S" Не&давние" GD-TEXT!
  i S" Документ 1; Документ 2 =on-doc2" GD-ITEMS!
  11 10 70 180 24 GD-ADD TO i
  i S" i1" GD-NAME! 0= IF FALSE TO ok THEN
  i S" &Открыть ^O" GD-TEXT!
  i S" on-open" GD-HANDLER! DROP
  S" G:\spf430-min\designer-selftest-menu.gd" GD-SAVE-GD 0= IF FALSE TO ok THEN
  GD-CLEAR
  S" G:\spf430-min\designer-selftest-menu.gd" GD-LOAD-GD 0= IF FALSE TO ok THEN
  GD-COUNT @ 3 <> IF FALSE TO ok THEN
  0 GD-TYPE 9 <> IF FALSE TO ok THEN
  1 GD-TYPE 10 <> IF FALSE TO ok THEN
  2 GD-TYPE 11 <> IF FALSE TO ok THEN
  0 GD-TEXT@ S" &Файл" GD-EQ? 0= IF FALSE TO ok THEN
  0 GD-ITEMS@ S" &Новый ^N =on-new; @:sub1; @:i1; &Выход ^Q =on-quit" GD-EQ? 0= IF FALSE TO ok THEN
  1 GD-NAME@ S" sub1" GD-EQ? 0= IF FALSE TO ok THEN
  1 GD-ITEMS@ S" Документ 1; Документ 2 =on-doc2" GD-EQ? 0= IF FALSE TO ok THEN
  2 GD-NAME@ S" i1" GD-EQ? 0= IF FALSE TO ok THEN
  2 GD-TEXT@ S" &Открыть ^O" GD-EQ? 0= IF FALSE TO ok THEN
  2 GD-HANDLER@ S" on-open" GD-EQ? 0= IF FALSE TO ok THEN
  2 GD-SEL-SET GD-FILL-PROPS gdtypes @ SEL@ 11 <> IF FALSE TO ok THEN
  1 GD-SEL-SET GD-FILL-PROPS gdtypes @ SEL@ 10 <> IF FALSE TO ok THEN
  0 GD-SEL-SET GD-FILL-PROPS gdtypes @ SEL@ 9 <> IF FALSE TO ok THEN
  S" G:\spf430-min\designer-selftest-menu.f" GD-EXPORT-TO
  GD-CLEAR
  0 20 100 100 20 GD-ADD TO i
  0 300 100 100 20 GD-ADD TO i
  50 110 GD-HIT-TEST 0 <> IF FALSE TO ok THEN
  350 110 GD-HIT-TEST 1 <> IF FALSE TO ok THEN
  200 110 GD-HIT-TEST -1 <> IF FALSE TO ok THEN
  ok IF ." SELFTEST_GD_OK" CR ." SELFTEST_DONE" CR
  ELSE ." SELFTEST_GD_FAIL" CR ." SELFTEST_DONE" CR THEN ;

: on-gd-pick ( -- )
  gdtypes @ SEL@ 0< IF EXIT THEN GD-TYPENAME gdstatus @ TEXT! ;
: on-gd-apply ( -- ) GD-APPLY ;
: on-gd-del   ( -- ) GD-DELETE-SEL ;
: on-gd-save  ( -- ) GD-SAVE ;
: on-gd-save-gd ( -- ) GD-SAVE-GD-UI ;
: on-gd-open-gd ( -- ) GD-OPEN-GD-UI ;
: on-gd-undo  ( -- ) GD-UNDO ;
: on-gd-redo  ( -- ) GD-REDO ;
: on-gd-raise ( -- ) GD-RAISE-SEL ;
: on-gd-lower ( -- ) GD-LOWER-SEL ;
: on-gd-opt ( -- )
  gdcg-head @ STATE@ GD-CG-HEADER !
  gdcg-stubs @ STATE@ GD-CG-STUBS !
  gdcg-tail @ STATE@ GD-CG-TAIL !
  S" Настройки генерации обновлены" GD-STATUS ;
: on-gd-copy ( -- ) GD-COPY-CODE ;
: on-gd-preview ( -- ) GD-PREVIEW ;
: on-gd-tmpl ( -- )
  gdtmpl @ SEL@ 0< IF EXIT THEN
  gdtmpl @ SELTEXT@ gdstatus @ TEXT! ;
: on-gd-new ( -- ) GD-TEMPLATE-APPLY ;
: on-gd-form ( -- )
  gdform @ SEL@ DUP 0< IF DROP EXIT THEN
  DUP GD-CUR @ = IF DROP EXIT THEN
  GD-FORM-SWITCH DROP ;
: on-gd-form-add ( -- ) GD-FORM-ADD DROP ;
: on-gd-form-del ( -- ) GD-FORM-DELETE-UI ;
: on-gd-help ( -- ) GD-HELP ;
: on-gd-quit  ( -- ) QUIT-APP ;

[DEFINED] GD-NO-RUN [IF] [ELSE]
GD-RUN
[THEN]
