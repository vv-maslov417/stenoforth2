
\ =====================================================================
\ vcompiler-spf.f - виртуальный компилятор VCOMPILER для SP-Forth 4.30
\ Перенос из ntf.exe (см. vcompiler-ntf-see.txt, vcompiler-ntf-notes.txt).
\
\ Соответствие соглашений:
\   NTF:      TOS в EBX, остаток стека на [EBP], [EBP+4], ...
\   SP-Forth: TOS в EAX, остаток стека на [EBP], [EBP+4], ...
\ Весь эмиттер переведён с EBX на EAX. Стек возвратов SP-Forth - это
\ CPU-стек (PUSH/POP/ESP), а не отдельная область, как в NTF; поэтому
\ кадры циклов и >R/R> работают через ESP.
\
\ Синтаксис:
\   v: имя  <тело>  v;
\ Тело - обратная польская запись из слов словаря VCOMP (dup, drop, +,
\ if, else, then, do, loop, ...), чисел и вызовов обычных форт-слов.
\ Имена внутри v: берутся ТОЛЬКО из VCOMP (плюс локальные, числа и ранее
\ определённые v:-слова) - фортовские +, dup и т.п. не подставляются.
\
\ Локальные:  v: имя {: a b :} ... v;
\   Две модели, как в NTF.
\
\   1) Без кадра (регистровая). Если тело состоит только из локальных и + - *,
\      и промежуточных значений не больше двух, кадр не строится: локальная -
\      это позиция стека, а не ячейка памяти. На входе последний аргумент лежит
\      в EAX (вершина), предыдущий - в [EBP]. Пролог паркует вершину в EBX,
\      поэтому a = [EBP], b = EBX. Промежуточные значения: EAX (вершина),
\      EDX (вторая ячейка). Эпилог снимает NARG-D ячеек.
\
\   2) С кадром. Как только в теле встречается if/else/then/do/loop/вызов/to
\      или окно переполняется, слово целиком компилируется с кадром на ESP:
\      пролог пишет аргументы в [esp-4n ... esp-4], эпилог снимает кадр.
\      Выбор делает V-BODY при разборе тела (V-NF-TOK? + V-FRAME).
\
\   Свёртка x x * / x x + сохранена в обеих моделях (V-DN): вторая такая же
\   локальная подряд не толкает копию, а сразу даёт IMUL/ADD с операндом-домом.
\   Синтаксис { a b -- c } намеренно НЕ перехватывается (родной locals).
\
\   Временные локальные:  {: a b | t u :}  - после | имена тоже попадают
\   в кадр, но со стека не берутся (пролог снимает только V-NARG аргументов).
\   Запись в локальную:  to a  ->  MOV [ESP+off],EAX + снять вершину
\   (to есть только в кадровой модели).
\
\ Ветвления:
\   if/else/then допускают ветви, дающие значение: результат каждой ветви
\   приводится к EAX (V-RESULT-TO-EAX), лишние ячейки снимаются, а глубина
\   на слиянии восстанавливается к глубине входа if. Поэтому работают
\   if a else b then, вложенные ветвления и чтения локальных внутри ветвей.
\
\ Циклы: кадр цикла - на ESP ([esp]=индекс, [esp+4]=предел), поэтому i и j
\   читаются как [esp] и [esp+8]; смещение локальной учитывает открытые
\   циклы (V-LOFF) и >r. exit снимает кадр локальных вместе с кадрами
\   открытых циклов и возвращает только вершину стека.
\   unloop в слове с локальными не поддержан (пишите leave или exit).
\
\ Замеры (SP-Forth 4.29, этот файл; инструкций / байт на слово):
\   v: lsq  {: x :} x x * v;                  4 / 8    (с кадром было 9 / 29)
\   v: ssq2 {: a b :} a a * b b * + v;        9 / 22   (с кадром было 17 / 55)
\   v: use1 3 4 plus 10 * v;                  9 / 34   (кадр: есть вызов)
\   Эталон NTF для a a * b b * +: 9 инструкций / 20 байт. Разница в 2 байта -
\   MOV EBX,EAX: в NTF вершина стека уже лежит в EBX, в SP-Forth - в EAX.
\ =====================================================================

VARIABLE V-PH      \ физическая глубина: сколько ячеек реально протолкнуто
VARIABLE V-LASTI
VARIABLE V-QUIET
0 V-PH !
: V-ERR ( a u -- ) V-QUIET @ IF 2DROP -1 THROW THEN TYPE CR ABORT ;

\ ---------------------------------------------------------------------
\ 1. Эмиттер
\ ---------------------------------------------------------------------
: SAVE,   ( -- ) 0x89 C, 0x45 C, 0xFC C, 0x8D C, 0x6D C, 0xFC C, 1 V-PH +! ;
\ mov [ebp-4],eax ; lea ebp,[ebp-4]  - <протолкнуть> TOS
: POP,    ( -- ) 0x8B C, 0x45 C, 0x00 C, 0x8D C, 0x6D C, 0x04 C, -1 V-PH +! ;
: POP2,   ( -- ) 0x8B C, 0x45 C, 0x04 C, 0x8D C, 0x6D C, 0x08 C, -2 V-PH +! ;
\ mov eax,[ebp] ; lea ebp,[ebp+4]
: PUSH#,  ( n -- ) SAVE, 0xB8 C, , ;
\ Ячейка со САМИМ значением: lea ebp,[ebp-4]; mov eax,imm; mov [ebp],eax
: PUSH#VAL, ( n -- ) 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x45 C, 0x00 C, 0xB8 C, , 1 V-PH +! ;
: ,RET    ( -- ) 0xC3 C, ;
: XCHG0,  ( -- ) 0x87 C, 0x45 C, 0x00 C, ;
: XCHG1,  ( -- ) 0x87 C, 0x45 C, 0x04 C, ;
: EAX->ECX, ( -- ) 0x89 C, 0xC1 C, ;
: ECX->EAX, ( -- ) 0x89 C, 0xC8 C, ;
: ECX<-[EBP], ( -- ) 0x8B C, 0x4D C, 0x00 C, ;
: EAX<-[EBP], ( -- ) 0x8B C, 0x45 C, 0x00 C, ;
: EAX<-[EBP+4], ( -- ) 0x8B C, 0x45 C, 0x04 C, ;
: EBP+4,  ( -- ) 0x8D C, 0x6D C, 0x04 C, -1 V-PH +! ;
: EBP+8,  ( -- ) 0x8D C, 0x6D C, 0x08 C, -2 V-PH +! ;
: DROP2,  ( -- ) EAX<-[EBP+4], EBP+8, ;

\ --- произвольное смещение от EBP (disp8, иначе disp32) ---
: EAX<-[EBP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8B C, 0x45 C, C,
  ELSE 0x8B C, 0x85 C, , THEN ;
: [EBP+off]<-EAX ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x89 C, 0x45 C, C,
  ELSE 0x89 C, 0x85 C, , THEN ;
: PUSH-[EBP+off], ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0xFF C, 0x75 C, C,
  ELSE 0xFF C, 0xB5 C, , THEN ;
: ECX<-[EBP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8B C, 0x4D C, C,
  ELSE 0x8B C, 0x8D C, , THEN ;
: ADD-ECX-EAX, ( -- ) 0x03 C, 0xC8 C, ;
: MOV-EAX-ECX, ( -- ) 0x89 C, 0xC8 C, ;
: EBP+off, ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8D C, 0x6D C, C,
  ELSE 0x8D C, 0xAD C, , THEN ;
\
\ --- кадр локальных: обращение по смещению от ESP ---
: EAX<-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8B C, 0x44 C, 0x24 C, C,
  ELSE 0x8B C, 0x84 C, 0x24 C, , THEN ;
: ADD-EAX-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x03 C, 0x44 C, 0x24 C, C,
  ELSE 0x03 C, 0x84 C, 0x24 C, , THEN ;
: [ESP+off]<-EAX ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x89 C, 0x44 C, 0x24 C, C,
  ELSE 0x89 C, 0x84 C, 0x24 C, , THEN ;
\ Сдвиг ESP на off байт. В диапазоне disp8 команда sub/add esp,imm8 короче lea.
\ mov ecx,[esp+off] / mov [esp+off],ecx
: ECX<-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8B C, 0x4C C, 0x24 C, C,
  ELSE 0x8B C, 0x8C C, 0x24 C, , THEN ;
: [ESP+off]<-ECX ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x89 C, 0x4C C, 0x24 C, C,
  ELSE 0x89 C, 0x8C C, 0x24 C, , THEN ;
\ mov dword [esp+off],imm32
: [ESP+off]<-# ( off n -- )
  SWAP DUP -128 < 0= OVER 127 > 0= AND IF
    0xC7 C, 0x44 C, 0x24 C, C, ,
  ELSE 0xC7 C, 0x84 C, 0x24 C, , , THEN ;
\ mov word [esp+off],0
: [ESP+off]<-#W ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF
    0x66 C, 0xC7 C, 0x44 C, 0x24 C, C, 0 C, 0 C,
  ELSE 0x66 C, 0xC7 C, 0x84 C, 0x24 C, , 0 C, 0 C, THEN ;
: ESP+off, ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF
    DUP 0 < IF NEGATE 0x83 C, 0xEC C, C,
    ELSE 0x83 C, 0xC4 C, C, THEN
  ELSE
    0x8D C, 0xA4 C, 0x24 C, ,
  THEN ;
\ Кадр NTF: доступ к ячейкам кадра по статичному смещению от ESP.
: [ESP+off]<-ECX ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x89 C, 0x4C C, 0x24 C, C,
  ELSE 0x89 C, 0x8C C, 0x24 C, , THEN ;
: ECX<-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8B C, 0x4C C, 0x24 C, C,
  ELSE 0x8B C, 0x8C C, 0x24 C, , THEN ;
: EDX<-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8B C, 0x54 C, 0x24 C, C,
  ELSE 0x8B C, 0x94 C, 0x24 C, , THEN ;
: CMP-ECX-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x3B C, 0x4C C, 0x24 C, C,
  ELSE 0x3B C, 0x8C C, 0x24 C, , THEN ;
: CMP-EDX-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x3B C, 0x54 C, 0x24 C, C,
  ELSE 0x3B C, 0x94 C, 0x24 C, , THEN ;
: ADD-[ESP+off]-ECX, ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x01 C, 0x4C C, 0x24 C, C,
  ELSE 0x01 C, 0x8C C, 0x24 C, , THEN ;
: INC-[ESP+off], ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0xFF C, 0x44 C, 0x24 C, C,
  ELSE 0xFF C, 0x84 C, 0x24 C, , THEN ;
: EBP+raw, ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8D C, 0x6D C, C,
  ELSE 0x8D C, 0xAD C, , THEN ;
\ снять n ячеек с вершины стека данных (n=0 - ничего)
: V-DROP-CELLS ( n -- ) ?DUP IF 4 * EBP+off, THEN ;

: ADD-[EBP], ( -- ) 0x03 C, 0x45 C, 0x00 C, ;
: SUB-[EBP], ( -- ) 0x2B C, 0x45 C, 0x00 C, ;
: IMUL-[EBP], ( -- ) 0x0F C, 0xAF C, 0x45 C, 0x00 C, ;
: AND-[EBP], ( -- ) 0x23 C, 0x45 C, 0x00 C, ;
: OR-[EBP],  ( -- ) 0x0B C, 0x45 C, 0x00 C, ;
: XOR-[EBP], ( -- ) 0x33 C, 0x45 C, 0x00 C, ;
: CMP-EAX-[EBP], ( -- ) 0x39 C, 0x45 C, 0x00 C, ;   \ cmp [ebp],eax: a-b

: ADD#, ( n -- ) 0x05 C, , ;
: SUB#, ( n -- ) 0x2D C, , ;
: AND#, ( n -- ) 0x25 C, , ;
: OR#,  ( n -- ) 0x0D C, , ;
: XOR#, ( n -- ) 0x35 C, , ;
: CMP#, ( n -- ) 0x3D C, , ;
: CMP-EAX-[ESP+off] ( off -- )   \ cmp eax,[esp+off]: кадровый локал - вершина
  DUP -128 < 0= OVER 127 > 0= AND IF 0x3B C, 0x44 C, 0x24 C, C,
  ELSE 0x3B C, 0x84 C, 0x24 C, , THEN ;
: IMUL#, ( n -- ) 0x69 C, 0xC0 C, , ;
: TEST-EAX, ( -- ) 0x85 C, 0xC0 C, ;
: NEG-EAX, ( -- ) 0xF7 C, 0xD8 C, ;
: NOT-EAX, ( -- ) 0xF7 C, 0xD0 C, ;
: INC-EAX, ( -- ) 0x40 C, ;
: DEC-EAX, ( -- ) 0x48 C, ;
: IMUL-EAX-EAX, ( -- ) 0x0F C, 0xAF C, 0xC0 C, ;
: ADD-EAX-EAX,  ( -- ) 0x03 C, 0xC0 C, ;

: SHL#, ( n -- ) 0xC1 C, 0xE0 C, C, ;
: SHR#, ( n -- ) 0xC1 C, 0xE8 C, C, ;
: SAR#, ( n -- ) 0xC1 C, 0xF8 C, C, ;
: ROL#, ( n -- ) 0xC1 C, 0xC0 C, C, ;
: ROR#, ( n -- ) 0xC1 C, 0xC8 C, C, ;
: RCL#, ( n -- ) 0xC1 C, 0xD0 C, C, ;
: RCR#, ( n -- ) 0xC1 C, 0xD8 C, C, ;
: SHL-CL, ( -- ) 0xD3 C, 0xE0 C, ;
: SHR-CL, ( -- ) 0xD3 C, 0xE8 C, ;
: SAR-CL, ( -- ) 0xD3 C, 0xF8 C, ;
: ROL-CL, ( -- ) 0xD3 C, 0xC0 C, ;
: ROR-CL, ( -- ) 0xD3 C, 0xC8 C, ;
: RCL-CL, ( -- ) 0xD3 C, 0xD0 C, ;
: RCR-CL, ( -- ) 0xD3 C, 0xD8 C, ;

: SETcc-AL, ( cc -- ) 0x0F C, 0x90 + C, 0xC0 C, ;
: MOVZX-EAX-AL, ( -- ) 0x0F C, 0xB6 C, 0xC0 C, ;

: MOV-EAX-[EAX],    ( -- ) 0x8B C, 0x00 C, ;
: MOVZX-EAX-B[EAX], ( -- ) 0x0F C, 0xB6 C, 0x00 C, ;
: MOVZX-EAX-W[EAX], ( -- ) 0x0F C, 0xB7 C, 0x00 C, ;
: MOVSX-EAX-B[EAX], ( -- ) 0x0F C, 0xBE C, 0x00 C, ;
: MOV-EAX->[EAX],   ( -- ) 0x89 C, 0x08 C, ;
: MOV-CL->[EAX],    ( -- ) 0x88 C, 0x08 C, ;
: MOV-CX->[EAX],    ( -- ) 0x66 C, 0x89 C, 0x08 C, ;
: MOV-CL<-[EBP],    ( -- ) 0x8A C, 0x4D C, 0x00 C, ;
: MOV-CX<-[EBP],    ( -- ) 0x66 C, 0x8B C, 0x4D C, 0x00 C, ;
: ADD-[EAX],ECX,    ( -- ) 0x01 C, 0x08 C, ;

: Jcc-FWD, ( cc -- a ) 0x0F C, 0x80 + C, 0 , HERE 4 - ;
: JMP-FWD, ( -- a ) 0xE9 C, 0 , HERE 4 - ;
: ,RESOLVE ( a -- ) DUP 4 + HERE SWAP - SWAP ! ;
: CALL-XT, ( xt -- ) 0xE8 C, HERE 4 + - , ;

\ ---------------------------------------------------------------------
\ 2. Модель виртуального стека
\ ---------------------------------------------------------------------
VARIABLE V-MODE
VARIABLE V-HOOK
CREATE V-NAME 64 ALLOT
VARIABLE V-NAMELEN
VARIABLE V-SELFXT
VARIABLE V-FRAME
VARIABLE V-E2
VARIABLE V-E3
VARIABLE V-EAXA
VARIABLE V-DNH
VARIABLE V-ACC
 VARIABLE V-LJ
 VARIABLE V-LI
 VARIABLE V-ACCX
 VARIABLE V-ACFL
 VARIABLE V-ACS      \ body contains the pair i + : seed the accumulator
 VARIABLE V-ACL      \ previous significant token was i
VARIABLE V-FLAGPEND
VARIABLE V-FLAGCC
VARIABLE V-LASTMUL
\ 1 = безкадровая (регистровая) модель для простых тел: локальные читаются
\ из [EBP]/EBX, промежуточные значения - EAX (вершина) и EDX (вторая ячейка).
VARIABLE V-NF-ON
VARIABLE V-NARG      \ сколько локальных - аргументы (их пролог снимает со стека)
VARIABLE V-CAPOK
VARIABLE V-PROSKIP
VARIABLE V-BFROM
VARIABLE V-BP
VARIABLE V-BK
VARIABLE V-CK
CREATE V-SEED 64 ALLOT
VARIABLE V-SEEDL

WORDLIST CONSTANT V-OPS
CREATE V-ORDER 16 CELLS ALLOT
VARIABLE V-ORDN
VARIABLE V-ORDOPEN

CREATE V-CONSTS 32 CELLS ALLOT
: V-CONST@ ( k -- n ) CELLS V-CONSTS + @ ;
: V-BI32@ ( a -- n ) DUP 3 + C@ 24 LSHIFT OVER 2 + C@ 16 LSHIFT OR OVER 1+ C@ 8 LSHIFT OR SWAP C@ OR ;
1 V-NF-ON !
VARIABLE V-NFD
VARIABLE V-NFL
VARIABLE V-NFP
VARIABLE V-NF-SKIP
VARIABLE V-D        \ глубина модели (может быть < 0)
VARIABLE V-VIRT     \ 1 = вершина ещё не материализована (константа)
VARIABLE V-TOPV
VARIABLE V-N        \ число локальных (аргументов) текущего v:
VARIABLE V-LWSH     \ сдвиг кадровых слотов в локальном слове: +4 на RET
VARIABLE V-LWFR     \ внешнее слово скомпилировано в кадровом режиме
VARIABLE V-LWSAVN   \ число локалей внешнего слова
VARIABLE V-LWIN     \ 1 - компилируется тело локального слова name( ... )
VARIABLE V-LWCUR    \ флаг текущего фрагмента: читает локали внешнего слова
256 CONSTANT V-VXMAX
16 CONSTANT V-IOMAX
CREATE V-IOTAB V-IOMAX CELLS ALLOT
VARIABLE V-ION
: V-IO:XT? ( xt -- f ) V-ION @ 0 ?DO DUP I CELLS V-IOTAB + @ = IF DROP -1 UNLOOP EXIT THEN LOOP DROP 0 ;
CREATE V-VXTAB V-VXMAX CELLS ALLOT   \ xt слов, определённых vcompiler'ом (v: слова)
VARIABLE V-VXN
: V-V:XT? ( xt -- f ) V-VXN @ 0 ?DO DUP I CELLS V-VXTAB + @ = IF DROP -1 UNLOOP EXIT THEN LOOP DROP 0 ;
VARIABLE V-DN       \ 1 = вершина - отложенная копия локальной V-LK
VARIABLE V-DNO   \ слот отложенной копии (-1 = нет)
VARIABLE V-DNE   \ 1 = верхнее значение лежит в ECX
VARIABLE V-CD    \ 1 = цикл закрывается dec-счётчиком
VARIABLE V-DYN      \ 1 = глубина модели динамическая (тело цикла оставляет значения)
\ Vertex stack: V-TREG bit i = slot i busy. Slots: 0=EBX 1=ECX 2=EDX 3=ESI
VARIABLE V-TREG
VARIABLE V-CURSLOT
VARIABLE V-OFF
CREATE V-VSL 16 CELLS ALLOT
VARIABLE V-VSN
VARIABLE V-VSTK
VARIABLE V-TS
VARIABLE V-LK       \ локальная, прочитанная текущим словом (-1 = нет)
VARIABLE V-LK2      \ то же для предыдущего слова
VARIABLE V-LASTLOC
VARIABLE V-RN       \ сколько ячеек на ESP занято >r (для смещений кадра)
VARIABLE V-VIRTD    \ глубина стека перед отложенной константой
VARIABLE V-LN       \ число открытых do..loop (нужно V-LOFF)
VARIABLE V-LNC      \ кадр NTF: макс. вложенность do..loop в теле
VARIABLE V-LDEPTH   \ кадр NTF: текущая вложенность при скане тела
VARIABLE V-LOF      \ кадр NTF: временное смещение слота цикла
16 CONSTANT V-LOCMAX
CREATE V-LSZ V-LOCMAX CELLS ALLOT   \ размер локального массива в ячейках (0 = скаляр)
CREATE V-LAR V-LOCMAX CELLS ALLOT   \ смещение начала массива от ESP без >r/V-LWSH
VARIABLE V-AA                       \ число дополнительных ячеек кадра под массивы
-1 V-LK ! -1 V-LK2 ! 0 V-DN ! 0 V-RN ! 0 V-VIRTD ! 0 V-LN !

: V+ ( n -- ) V-D +! ;

\ У слова с локальными стек тела начинается пустым (аргументы уже в кадре),
\ поэтому первое значение ложится прямо в EAX; у слова без локальных в EAX
\ лежит входной аргумент, и перед push его надо сохранить.
\ Нужно ли протолкнуть текущую вершину перед чтением локальной. В кадровой
\ модели (единственной, где локальные читаются этой веткой) свободен только
\ верхний слот стека, поэтому вершину толкаем, как только в модели уже есть
\ значение: иначе вторая локальная подряд затрёт первую в EAX.
\ У слова без входных локальных (V-NARG=0) вершина EAX может быть живой даже
\ при V-D=0: вызывающий положил значения на стек, а пролог их не снимал.
\ Поэтому для таких слов вершину сохраняем всегда, а не только при V-D>0.
: V-PUSH-NEEDED? ( -- f ) V-N @ 0= IF -1 ELSE V-D @ 0 > V-NARG @ 0= OR THEN ;

\ --- ESI как scratch: парковка вершины и снятие сдвига ---
: MOV-ESI-EAX,  ( -- ) 0x89 C, 0xC2 C, ;
: MOV-EAX-ESI,  ( -- ) 0x89 C, 0xF0 C, ;
: XCHG-EAX-ESI, ( -- ) 0x87 C, 0xF0 C, ;
: IMUL-EAX-ESI, ( -- ) 0x0F C, 0xAF C, 0xC6 C, ;
: ADD-EAX-ESI,  ( -- ) 0x03 C, 0xC2 C, ;
: ADD-EAX-ECX,  ( -- ) 0x03 C, 0xC1 C, ;
: IMUL-EAX-ECX, ( -- ) 0x0F C, 0xAF C, 0xC1 C, ;
: MOV-ECX-EAX,  ( -- ) 0x89 C, 0xC1 C, ;
: MOV-REG1-EAX, ( -- ) 0x89 C, 0xC1 C, ;
: MOV-EAX-REG1, ( -- ) 0x89 C, 0xD0 C, ;
: MOV-REG2-EAX, ( -- ) 0x89 C, 0xC3 C, ;
: MOV-EAX-REG2, ( -- ) 0x89 C, 0xD8 C, ;
: ADD-EAX-REG2, ( -- ) 0x03 C, 0xC3 C, ;
: ADD-EAX-EDX,  ( -- ) 0x03 C, 0xC2 C, ;
: ADD-EAX-[EBP], ( -- ) 0x03 C, 0x45 C, 0x00 C, ;
: SUB-EDX-EAX,  ( -- ) 0x2B C, 0xD0 C, ;
: MOV-EAX-EDX,  ( -- ) 0x89 C, 0xD0 C, ;
: IMUL-EAX-EDX, ( -- ) 0x0F C, 0xAF C, 0xC2 C, ;
: IMUL-EAX-[EBP], ( -- ) 0x0F C, 0xAF C, 0x45 C, 0x00 C, ;
: IMUL-EAX-REG2, ( -- ) 0x0F C, 0xAF C, 0xC3 C, ;
: IMUL-EAX-[EBP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x0F C, 0xAF C, 0x45 C, C,
  ELSE 0x0F C, 0xAF C, 0x85 C, , THEN ;
: ADD-EAX-[EBP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x03 C, 0x45 C, C,
  ELSE 0x03 C, 0x85 C, , THEN ;

\ Кадр NTF: смещение локали статично за всё тело. Локали лежат ВЫШЕ
\ параметров всех циклов, поэтому сдвиг = 8 * (макс. вложенность циклов).
\ >r по-прежнему толкает на ESP и сдвигает кадр - это добавляет 4*V-RN.
\ Раскладка "локали вниз, циклы наверх": [0..4N-1] локали, выше слоты
\ циклов 4N+8L. Локаль k стоит на 4k, слоты циклов - над ними.
: V-LOFF ( k -- off ) 4 * V-RN @ 4 * + V-LWSH @ + ;

\ Материализовать отложенную копию вершины (свёртки x x op не случилось).
: V-DN-RESOLVE ( -- ) V-DN @ IF V-DNO @ 0 < IF V-D @ V-PH @ > IF SAVE, THEN THEN 0 V-DN ! THEN ;

\ Материализовать отложенную константу: если она единственное значение,
\ её место - EAX, иначе она лежит под вершиной (push).
\ В этой модели ячейки стека соответствуют V-D, а EAX дублирует вершину.
\ Поэтому константа всегда добавляет ячейку со своим значением.
: V-VIRT-RESOLVE ( -- )
  V-VIRT @ IF
    V-D @ V-PH @ > IF
      V-NARG @ 0= IF V-TOPV @ PUSH#VAL,
      ELSE V-VIRTD @ 0 > IF V-TOPV @ PUSH#VAL,
           ELSE 0xB8 C, V-TOPV @ , THEN
      THEN
    THEN
    0 V-VIRT ! THEN ;

: V-FLAG-RESOLVE ( -- )
  V-FLAGPEND @ IF 0 V-FLAGPEND ! V-FLAGCC @ 1 XOR SETcc-AL, MOVZX-EAX-AL, NEG-EAX, THEN ;

: V-RESOLVE ( -- ) V-VIRT-RESOLVE V-DN-RESOLVE V-E2 @ 1 = IF ECX->EAX, 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x45 C, 0xFC C, 1 V-PH +! 0 V-E2 ! 0 V-ACC ! THEN V-FLAG-RESOLVE ;

: V-FLUSH ( -- ) V-RESOLVE ;

\ Перед закрытием слова всё отложенное материализуется.
: V-SETTLE ( -- ) V-FLUSH ;

: V-PUSH-CONST ( n -- )
  V-FLUSH V-TOPV ! V-D @ V-VIRTD ! 1 V-VIRT ! 1 V+ ;

\ ---------------------------------------------------------------------
\ 2.5. Таблица стек-эффектов вызываемых слов
\      В NTF V-CALL считался стек-нейтральным. Здесь эффект учитывается:
\      для слов v: он пишется автоматически (по глубине модели) либо
\      берётся из аннотации ( a b -- c ), для прочих слов - из таблицы.
\ ---------------------------------------------------------------------
256 CONSTANT V-EMAX2
CREATE V-EXT  V-EMAX2 CELLS ALLOT
CREATE V-EIN  V-EMAX2 CELLS ALLOT
CREATE V-EOUT V-EMAX2 CELLS ALLOT
VARIABLE V-EN2

: VE! ( xt in out -- )
  V-EN2 @ V-EMAX2 < 0= IF 2DROP DROP EXIT THEN
  >R
  V-EN2 @ CELLS V-EIN  + !
  V-EN2 @ CELLS V-EXT  + !
  R> V-EN2 @ CELLS V-EOUT + !
  1 V-EN2 +! ;

: VE-IO! ( xt in out -- ) 2 PICK V-ION @ CELLS V-IOTAB + ! 1 V-ION +! VE! ;

: VE-DELTA ( xt -- delta found )
  V-EN2 @ 0 ?DO
    DUP I CELLS V-EXT + @ = IF
      DROP
      I CELLS V-EOUT + @  I CELLS V-EIN + @  -
      -1 UNLOOP EXIT
    THEN
  LOOP
  DROP 0 0 ;

: VE-INOUT ( xt -- in out found )
  V-EN2 @ 0 ?DO
    DUP I CELLS V-EXT + @ = IF
      DROP I CELLS V-EIN + @ I CELLS V-EOUT + @ -1 UNLOOP EXIT
    THEN
  LOOP DROP 0 0 0 ;

\ ---------------------------------------------------------------------
\ 3. Стековые операции
\ ---------------------------------------------------------------------
\ Снять вершину. Ячейка на стеке есть, если тело уже что-то толкало (V-PH>0)
\ либо если вершина - входной аргумент слова без локальных (V-D после
\ уменьшения < 0). Если значение пришло только в EAX (чтение локальной,
\ уже свёрнутая арифметика), снимать нечего.
: V-DROP-TOP ( -- )
  -1 V+
  V-FLAGPEND @ IF 0 V-FLAGPEND ! 0 V-FLAGCC ! THEN
  \ Ячейка есть, если тело уже толкало (V-PH>0). Слово без локальных всегда
  \ владеет входным слотом (вершина вызывающего), поэтому там mov/lea нужен
  \ даже при V-PH=0. У слова с локальными пролог уже снял аргументы, и
  \ значение только в EAX (чтение локальной, to, свёрнутая арифметика)
  \ снимается одним V-D. lea пишем байтами: EBP+4, сам правит V-PH.
  V-PH @ 0 > V-N @ 0= V-D @ 0 < AND OR IF
    0x8B C, 0x45 C, 0x00 C, 0x8D C, 0x6D C, 0x04 C, -1 V-PH +!
  THEN ;

\ На выходе в стеке должно быть ровно V-D ячеек (по ячейке на результат,
\ копия вершины - в EAX): так же, как после обычного + в SP-Forth.
\ Если тело оставило меньше ячеек (первое значение легло прямо в EAX),
\ недостающие слоты досоздаются; лишние - снимаются.
\ Выравнивание физической глубины по модельной в конце слова: слова вроде
\ addr X ! снимают входной аргумент, но физически оставляют его ячейку
\ (V-D=-1 при V-PH=0). Лишние ячейки снимаем, недостающую вершину толкаем.
: V-CLEAN ( -- )
  BEGIN V-PH @ V-D @ > WHILE
    0x8B C, 0x45 C, 0x00 C, 0x8D C, 0x6D C, 0x04 C, -1 V-PH +!
  REPEAT
  V-D @ 0 > V-PH @ V-D @ < AND IF SAVE, THEN
  V-PH @ V-D ! ;

\ Отложенная копия вершины: пока не встретится операция, копию не толкаем.
\ Дом = 0 (значение в EAX), поэтому dup * / dup + сворачиваются в
\ IMUL/ADD EAX,EAX так же, как для пары одинаковых локальных.
: V-DUP ( -- )
  V-VIRT @ 0= V-DN @ 0= AND IF 0 V-DNH ! 1 V-DN ! 1 V+ EXIT THEN
  V-FLUSH 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x45 C, 0x00 C, 1 V+ 1 V-PH +! ;

: V-DROP ( -- )
  V-VIRT @ IF 0 V-VIRT ! -1 V+ EXIT THEN
  V-DN @ IF 0 V-DN ! -1 V+ EXIT THEN
  V-DROP-TOP ;

\ Конвенция: EAX - вершина, [EBP] - та же ячейка, [EBP+4] - предыдущая.
\ xchg с памятью неявно блокирующий (lock), поэтому обмен - только через mov.
: V-SWAP ( -- )
  V-FLUSH 0x8B C, 0x4D C, 0x00 C, 0x89 C, 0x45 C, 0x00 C, 0x89 C, 0xC8 C, ;
\ over: копия ВТОРОГО элемента. При V-D>1 он в [EBP+4], иначе в [EBP].
: V-OVER ( -- ) V-FLUSH 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x45 C, 0x00 C, 0x8B C, 0x45 C, 0x04 C, 1 V+ 1 V-PH +! ;
\ rot ( a b c -- b c a ): ячейки [c,b,a] -> [a,c,b], EAX = a.
: V-ROT ( -- )
  V-FLUSH
  0x8B C, 0x55 C, 0x04 C, 0x8B C, 0x4D C, 0x00 C, 0x89 C, 0x45 C, 0x00 C, 0x89 C, 0x4D C, 0x04 C, 0x89 C, 0xD0 C, ;
: V-NIP  ( -- ) V-FLUSH XCHG0, POP, -1 V+ ;
: V-TUCK ( -- ) V-SWAP V-OVER ;
: V-2DUP ( -- ) V-OVER V-OVER ;
: V-2DROP ( -- ) V-DROP V-DROP ;

VARIABLE V-QD
: V-?DUP ( -- )
  V-FLUSH TEST-EAX, 0x74 C, 0 , HERE 4 - V-QD !
  V-DUP V-QD @ ,RESOLVE ;

\ ---------------------------------------------------------------------
\ 4. Арифметика и логика
\ ---------------------------------------------------------------------
\ Свёртка x x * / x x + делается в V-DISPATCH (V-DN-FOLD): вторая такая же
\ локальная подряд не толкает копию, а сразу даёт IMUL/ADD EAX,EAX.

: V-SLOT-GET ( -- slot|-1 )
  0 BEGIN DUP 4 < WHILE
    DUP 1 SWAP LSHIFT V-TREG @ AND 0= IF EXIT THEN
    1+
  REPEAT DROP -1 ;

: V-SLOT-TAKE ( slot -- )
  DUP 1 SWAP LSHIFT V-TREG @ OR V-TREG !
  DROP 1 V-TS +! ;

: V-SLOT-FREE ( slot -- )
  DUP 1 SWAP LSHIFT INVERT V-TREG @ AND V-TREG !
  DROP V-TS @ 0= IF ELSE -1 V-TS +! THEN ;

: V-SLOT-LD, ( off slot -- )
  >R
  R@ 3 = IF 0x30 ELSE R@ 2 = IF 0x10 ELSE R@ 1 = IF 0x08 ELSE 0x18 THEN THEN THEN
  >R
  DUP -128 < 0= OVER 127 > 0= AND IF
    0x8B C, 0x40 R@ + 0x05 + C, C,
  ELSE
    0x8B C, 0x80 R@ + 0x05 + C, ,
  THEN
  R> DROP R> DROP ;

: V-SLOT-IMULM, ( off slot -- )
  >R
  R@ 3 = IF 0x30 ELSE R@ 2 = IF 0x10 ELSE R@ 1 = IF 0x08 ELSE 0x18 THEN THEN THEN
  >R
  DUP -128 < 0= OVER 127 > 0= AND IF
    0x0F C, 0xAF C, 0x40 R@ + 0x05 + C, C,
  ELSE
    0x0F C, 0xAF C, 0x80 R@ + 0x05 + C, ,
  THEN
  R> DROP R> DROP ;

\ slot -> x86 register code: EBX=3 ECX=1 EDX=2 ESI=6
: V-SLOT-REG ( slot -- reg )
  DUP 3 = IF DROP 6 ELSE DUP 2 = IF DROP 2 ELSE DUP 1 = IF DROP 1 ELSE DROP 3 THEN THEN THEN ;

\ add <l>,<r>  : 01 /r, ModRM = C0 | reg(r)<<3 | rm(l)
: V-SLOT-ADD, ( l r -- )
  V-SLOT-REG >R V-SLOT-REG R> 3 LSHIFT OR 0xC0 OR 0x01 C, C, ;

: V-VS-PUSH ( slot -- )
  V-VSN @ CELLS V-VSL + !
  1 V-VSN +! ;
: V-VS-POP2 ( -- l r )
  -1 V-VSN +! V-VSN @ CELLS V-VSL + @
  -1 V-VSN +! V-VSN @ CELLS V-VSL + @ SWAP ;


: V-SLOT-ADDM, ( off slot -- )
  >R
  R@ 3 = IF 0x30 ELSE R@ 2 = IF 0x10 ELSE R@ 1 = IF 0x08 ELSE 0x18 THEN THEN THEN
  >R
  DUP -128 < 0= OVER 127 > 0= AND IF
    0x03 C, 0x40 R@ + 0x05 + C, C,
  ELSE
    0x03 C, 0x80 R@ + 0x05 + C, ,
  THEN
  R> DROP R> DROP ;
: V-SLOT-SUBM, ( off slot -- )
  >R
  R@ 3 = IF 0x30 ELSE R@ 2 = IF 0x10 ELSE R@ 1 = IF 0x08 ELSE 0x18 THEN THEN THEN
  >R
  DUP -128 < 0= OVER 127 > 0= AND IF
    0x2B C, 0x40 R@ + 0x05 + C, C,
  ELSE
    0x2B C, 0x80 R@ + 0x05 + C, ,
  THEN
  R> DROP R> DROP ;
: V-SLOT-IMULM2, ( off slot -- )
  >R
  R@ 3 = IF 0x30 ELSE R@ 2 = IF 0x10 ELSE R@ 1 = IF 0x08 ELSE 0x18 THEN THEN THEN
  >R
  DUP -128 < 0= OVER 127 > 0= AND IF
    0x0F C, 0xAF C, 0x40 R@ + 0x05 + C, C,
  ELSE
    0x0F C, 0xAF C, 0x80 R@ + 0x05 + C, ,
  THEN
  R> DROP R> DROP ;
: V-ADD-SLOTS ( -- f )
  V-FRAME @ 0= V-VSTK @ AND V-VSN @ 2 < 0= AND IF
    V-VS-POP2
    2DUP V-SLOT-ADD,
    V-SLOT-FREE
    V-VS-PUSH
    -1 V+ 1 EXIT
  THEN 0 ;


\ imul <l>,<r> : l = l*r
: V-SLOT-IMUL, ( l r -- )
  V-SLOT-REG >R V-SLOT-REG R> SWAP 3 LSHIFT OR 0xC0 OR
  0x0F C, 0xAF C, C, ;

: V-MUL-SLOTS ( -- f )
  V-FRAME @ 0= V-VSTK @ AND V-VSN @ 2 < 0= AND IF
    V-VS-POP2
    2DUP V-SLOT-IMUL,
    V-SLOT-FREE
    V-VS-PUSH
    -1 V+ 1 EXIT
  THEN 0 ;

: V-ADD ( -- )
  V-ADD-SLOTS IF EXIT THEN
  \ Вершина - ещё не материализованная константа: складываем immediate,
  \ не толкая её на стек. op eax,imm - одна инструкция вместо пяти.
  V-VIRT @ IF V-TOPV @ ADD#, 0 V-VIRT ! -1 V+ EXIT THEN
  
  V-NARG @ 0= V-ACC @ AND V-E2 @ 1 = AND IF ADD-ECX-EAX, 0x89 C, 0x45 C, 0x00 C, 0 V-E2 ! 0 V-ACC ! -1 V+ EXIT THEN V-NARG @ 0= V-E2 @ 2 = AND IF 0x03 C, 0xD1 C, 0x89 C, 0xD0 C, 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x45 C, 0xFC C, 1 V-PH +! 0 V-E2 ! 0 V-ACC ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-E2 @ 2 = AND IF ADD-EAX-EDX, 1 V-E2 ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-E2 @ 1 = AND V-LASTMUL @ AND IF ADD-ECX-EAX, 0 V-E2 ! 1 V-ACC ! 0 V-LASTMUL ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-E2 @ 1 = AND IF ADD-EAX-ECX, 0 V-E2 ! -1 V+ EXIT THEN
  0 V-LASTMUL ! -1 V-LASTLOC !
  V-FLUSH ADD-[EBP], EBP+4, 0x89 C, 0x45 C, 0xFC C, -1 V+ 0 V-LJ ! ;

\ sub <l>,<r> : l = l - r  (2B /r, ModRM = C0 | reg(r)<<3 | rm(l))
: V-SLOT-SUB, ( l r -- )
  V-SLOT-REG >R V-SLOT-REG R> SWAP 3 LSHIFT OR 0xC0 OR 0x2B C, C, ;

: V-SUB-SLOTS ( -- f )
  V-FRAME @ 0= V-VSTK @ AND V-VSN @ 2 < 0= AND IF
    V-VS-POP2
    2DUP V-SLOT-SUB,
    V-SLOT-FREE
    V-VS-PUSH
    -1 V+ 1 EXIT
  THEN 0 ;

: V-SUB ( -- )
  V-SUB-SLOTS IF EXIT THEN
  \ Константа - вершина: EAX уже держит уменьшаемое, вычитаем immediate.
  V-VIRT @ IF V-TOPV @ SUB#, 0 V-VIRT ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-E2 @ 2 = AND IF 0x2B C, 0xD0 C, 0x89 C, 0xD0 C, 1 V-E2 ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-E2 @ 1 = AND IF 0x2B C, 0xC8 C, 0x89 C, 0xC8 C, 0 V-E2 ! -1 V+ EXIT THEN
  V-FLUSH 0x8B C, 0x4D C, 0x00 C, 0x2B C, 0xC8 C, EBP+4, 0x89 C, 0xC8 C, -1 V+ ;

: V-MUL ( -- )
  V-MUL-SLOTS IF EXIT THEN
  \ Константа - вершина: умножаем immediate, не толкая её на стек.
  V-VIRT @ IF V-TOPV @ IMUL#, 0 V-VIRT ! 1 V-LASTMUL ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-DN @ 0= AND V-E2 @ 2 = AND IF IMUL-EAX-EDX, 1 V-E2 ! 1 V-LASTMUL ! -1 V+ EXIT THEN
  V-FRAME @ 0= V-DN @ 0= AND V-E2 @ 1 = AND IF IMUL-EAX-ECX, 0 V-E2 ! 1 V-LASTMUL ! -1 V+ EXIT THEN
  V-DN @ IF 0 V-DN ! IMUL-EAX-EAX, 1 V-LASTMUL ! -1 V+ EXIT THEN
  V-FLUSH IMUL-[EBP], EBP+4, 1 V-LASTMUL ! -1 V+ ;

: V-DIV ( -- )
  V-FLUSH EAX->ECX, EAX<-[EBP], 0x99 C, 0xF7 C, 0xF9 C, EBP+4, -1 V+ ;
: V-MOD ( -- )
  V-FLUSH EAX->ECX, EAX<-[EBP], 0x99 C, 0xF7 C, 0xF9 C, 0x89 C, 0xD0 C, EBP+4, -1 V+ ;

\ ---------------------------------------------------------------------
\ Плавающая точка: значение - обычная ячейка стека (32 бита), x87 только
\ как временный: загрузить, посчитать, положить обратно. Модель стека та же,
\ что у целочисленных операций: без кадров и без вызовов ядра.
\ ---------------------------------------------------------------------
\ Материализовать верхние n значений (модель обещает больше, чем на стеке).
\ Оконные значения (V-E2: второй операнд в ECX/EDX) вернуть в память,
\ чтобы FP-операция могла читать оба операнда из стека.
VARIABLE V-FPU-OPS
: V-FP-SPILL ( -- )
  V-VIRT-RESOLVE V-DN-RESOLVE
  \ V-E2: вершина в EAX, второй операнд в регистре (ECX/EDX) - материализуем
  \ вершину; второй уже лежит в памяти под ней.
  V-E2 @ IF SAVE, 0 V-E2 ! 0 V-ACC ! THEN
  V-FLAG-RESOLVE ;

: V-FP-SYNC ( n -- ) V-FP-SPILL 1 V-FPU-OPS ! BEGIN V-PH @ OVER < V-PH @ V-D @ < OR WHILE SAVE, REPEAT DROP ;

VARIABLE V-LFP        \ -1 = в теле объявлены локальные с плавающей точкой
CREATE V-LFT 32 ALLOT   \ тип каждой локали: 0=int, 1=float (смешанный кадр)
VARIABLE V-MIX  0 V-MIX !   \ -1 = кадр смешанный (int+float), слоты по 10 байт
VARIABLE V-MNI  0 V-MNI !   \ число int-аргументов в смешанном кадре
VARIABLE V-MJ   0 V-MJ !
VARIABLE V-FPRES      \ -1 = вершина стека - float (для возврата {f-слов на FPU)
VARIABLE V-LTOPV   -1 V-LTOPV !   \ последняя прочитанная FP-локаль
VARIABLE V-DUPTOP  0 V-DUPTOP !   \ -1 = вершина ST(0) уже содержит копию
: V-FADD, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF 0xDE C, 0xC1 C, 0 V-DUPTOP ! -1 V-LTOPV ! EXIT THEN  2 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x04 C, 0xD8 C, 0x45 C, 0x00 C, EBP+4, 0xD9 C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, -1 V+ -1 V-FPRES ! ;
: V-FSUB, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xDE C, 0xE9 C, EXIT THEN  2 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x04 C, 0xD8 C, 0x65 C, 0x00 C, EBP+4, 0xD9 C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, -1 V+ -1 V-FPRES ! ;
: V-FMUL, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF 0xDE C, 0xC9 C, 0 V-DUPTOP ! -1 V-LTOPV ! EXIT THEN  2 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x04 C, 0xD8 C, 0x4D C, 0x00 C, EBP+4, 0xD9 C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, -1 V+ -1 V-FPRES ! ;
: V-FDIV, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xDE C, 0xF9 C, EXIT THEN  2 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x04 C, 0xD8 C, 0x75 C, 0x00 C, EBP+4, 0xD9 C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, -1 V+ -1 V-FPRES ! ;
: V-FDUP, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xD9 C, 0xC0 C, EXIT THEN  1 V-FP-SYNC V-FLUSH 0x8D C, 0x6D C, 0xFC C, 0x8B C, 0x45 C, 0x04 C, 0x89 C, 0x45 C, 0x00 C, 1 V+ 1 V-PH +! -1 V-FPRES ! ;
: V-FDROP, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xDD C, 0xD8 C, EXIT THEN  1 V-FP-SYNC V-FLUSH 0x8B C, 0x45 C, 0x00 C, EBP+4, -1 V+ -1 V-PH +! ;
: V-FSWAP, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xD9 C, 0xC9 C, EXIT THEN  2 V-FP-SYNC V-FLUSH 0x8B C, 0x4D C, 0x00 C, 0x8B C, 0x55 C, 0x04 C, 0x89 C, 0x55 C, 0x00 C, 0x89 C, 0x4D C, 0x04 C, 0x8B C, 0x45 C, 0x00 C, ;
: V-FOVER, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xD9 C, 0xC1 C, EXIT THEN  2 V-FP-SYNC V-FLUSH 0x8D C, 0x6D C, 0xFC C, 0x8B C, 0x45 C, 0x08 C, 0x89 C, 0x45 C, 0x00 C, 1 V+ 1 V-PH +! -1 V-FPRES ! ;
: V-S>F, V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xDB C, 0x45 C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, 0x8D C, 0x6D C, 0x04 C, -1 V+ -1 V-PH +! -1 V-FPRES ! EXIT THEN ( -- ) 1 V-FP-SYNC V-FLUSH 0xDB C, 0x45 C, 0x00 C, 0xD9 C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, -1 V-FPRES ! ;
: V-F>S, V-LFP @ IF -1 V-LTOPV ! 0 V-DUPTOP ! 0xDB C, 0x5D C, 0xFC C, 0x8D C, 0x6D C, 0xFC C, 0x8B C, 0x45 C, 0x00 C, 1 V+ 1 V-PH +! 0 V-FPRES ! EXIT THEN ( -- ) 1 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x00 C, 0xDB C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, 0 V-FPRES ! ;
: V-C>F, ( -- ) 1 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x00 C, EBP+4, -1 V+ -1 V-FPRES ! ;   \ ( r -- ) ( F: -- r )
: V-F@, ( -- ) 1 V-FP-SYNC V-FLUSH 0x8B C, 0x00 C, 0xD9 C, 0x5D C, 0x00 C, 0x8B C, 0x45 C, 0x00 C, -1 V-FPRES ! ;
: V-F!, ( -- ) 2 V-FP-SYNC V-FLUSH 0x8B C, 0x45 C, 0x00 C, 0x8B C, 0x55 C, 0x04 C, 0x89 C, 0x10 C, 0x8B C, 0x45 C, 0x04 C, EBP+4, EBP+4, -2 V+ 0 V-FPRES ! ;
: V-FDOT, ( -- ) V-LFP @ 0= IF V-NARG @ 0= V-D @ 0= AND IF -1 V-LFP ! THEN THEN
  S" F." FORTH-WORDLIST SEARCH-WORDLIST
  IF   V-LFP @ IF CALL-XT, ELSE 1 V-FP-SYNC V-FLUSH 0xD9 C, 0x45 C, 0x00 C, EBP+4, -1 V+ CALL-XT, 0 V-FPRES ! THEN
  ELSE S" v: F. is not available - load float2.f" TYPE CR ABORT THEN ;

\ Мост: значение на FPU <-> 32-битная ячейка стека (для вызова {f-слов
\ из интерпретатора:  3e F>C f2   и печать:  C>F F.)
[UNDEFINED] SF! [IF]
: F>C ( -- ) S" F>C: float2.f required" TYPE CR ABORT ;
: C>F ( -- ) S" C>F: float2.f required" TYPE CR ABORT ;
[ELSE]
CREATE V-FTMP 4 ALLOT
: F>C ( F: r -- ) ( -- r ) V-FTMP SF! V-FTMP @ ;
: C>F ( r -- ) ( F: -- r ) V-FTMP ! V-FTMP SF@ ;
[THEN]

: V-DIVMOD ( -- )
  V-FLUSH EAX->ECX, EAX<-[EBP], 0x99 C, 0xF7 C, 0xF9 C, 0x89 C, 0x55 C, 0x00 C, ;
: V-AND ( -- )
  V-FLAG-RESOLVE
  V-VIRT @ IF V-TOPV @ AND#, 0 V-VIRT ! -1 V+ EXIT THEN
  AND-[EBP], EBP+4, -1 V+ ;

: V-OR ( -- )
  V-FLAG-RESOLVE
  V-VIRT @ IF V-TOPV @ OR#, 0 V-VIRT ! -1 V+ EXIT THEN
  OR-[EBP], EBP+4, -1 V+ ;

: V-XOR ( -- )
  V-FLAG-RESOLVE
  V-VIRT @ IF V-TOPV @ XOR#, 0 V-VIRT ! -1 V+ EXIT THEN
  XOR-[EBP], EBP+4, -1 V+ ;

: V-INC ( -- )
  V-VIRT @ IF V-TOPV @ 1+ 0 V-VIRT ! V-TOPV ! EXIT THEN INC-EAX, ;

: V-DEC ( -- )
  V-VIRT @ IF V-TOPV @ 1- 0 V-VIRT ! V-TOPV ! EXIT THEN DEC-EAX, ;
: V-DEC2 ( -- ) V-DEC V-DEC ;
: V-ADD2 ( -- )
  V-VIRT @ IF V-TOPV @ 2 + 0 V-VIRT ! V-TOPV ! EXIT THEN 2 ADD#, ;

: V-2STAR ( -- )
  V-VIRT @ IF V-TOPV @ 2* V-TOPV ! EXIT THEN ADD-EAX-EAX, ;

: V-2SLASH ( -- )
  V-VIRT @ IF V-TOPV @ 2/ V-TOPV ! EXIT THEN 0xD1 C, 0xF8 C, ;

: V-NEG ( -- )
  V-VIRT @ IF V-TOPV @ NEGATE 0 V-VIRT ! V-TOPV ! EXIT THEN NEG-EAX, ;

: V-INV ( -- )
  V-VIRT @ IF V-TOPV @ INVERT 0 V-VIRT ! V-TOPV ! EXIT THEN NOT-EAX, ;

: V-ABS ( -- )
  V-VIRT @ IF V-TOPV @ ABS 0 V-VIRT ! V-TOPV ! EXIT THEN
  0x99 C, 0x31 C, 0xD0 C, 0x29 C, 0xD0 C, ;

: V-MIN ( -- ) V-FLUSH CMP-EAX-[EBP], 0x0F C, 0x4C C, 0x45 C, 0x00 C, EBP+4, -1 V+ ;
: V-MAX ( -- ) V-FLUSH CMP-EAX-[EBP], 0x0F C, 0x4F C, 0x45 C, 0x00 C, EBP+4, -1 V+ ;
: V-UMIN ( -- ) V-FLUSH CMP-EAX-[EBP], 0x0F C, 0x42 C, 0x45 C, 0x00 C, EBP+4, -1 V+ ;
: V-UMAX ( -- ) V-FLUSH CMP-EAX-[EBP], 0x0F C, 0x47 C, 0x45 C, 0x00 C, EBP+4, -1 V+ ;
\ imul в NTF - знаковое умножение с двойным результатом (m*): EDX:EAX.
: V-MSTAR ( -- ) V-FLUSH 0xF7 C, 0x6D C, 0x00 C, 0x89 C, 0x55 C, 0x00 C, ;
\ u/ - беззнаковое деление: XOR EDX,EDX + DIV.
: V-UDIV ( -- ) V-FLUSH EAX->ECX, EAX<-[EBP], 0x31 C, 0xD2 C, 0xF7 C, 0xF1 C, EBP+4, -1 V+ ;

: V-SHL ( -- ) V-VIRT @ IF V-TOPV @ 31 AND SHL#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, SHL-CL, -1 V+ ;
: V-SHR ( -- ) V-VIRT @ IF V-TOPV @ 31 AND SHR#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, SHR-CL, -1 V+ ;
: V-SAR ( -- ) V-VIRT @ IF V-TOPV @ 31 AND SAR#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, SAR-CL, -1 V+ ;
: V-ROL ( -- ) V-VIRT @ IF V-TOPV @ 31 AND ROL#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, ROL-CL, -1 V+ ;
: V-ROR ( -- ) V-VIRT @ IF V-TOPV @ 31 AND ROR#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, ROR-CL, -1 V+ ;
: V-RCL ( -- ) V-VIRT @ IF V-TOPV @ 31 AND RCL#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, RCL-CL, -1 V+ ;
: V-RCR ( -- ) V-VIRT @ IF V-TOPV @ 31 AND RCR#, 0 V-VIRT ! -1 V+ EXIT THEN
  EAX->ECX, POP, RCR-CL, -1 V+ ;

\ ---------------------------------------------------------------------
\ 5. Сравнения ( a b -- флаг ), флаг -1/0
\ ---------------------------------------------------------------------
: V-CC ( cc -- )
  >R
  V-VIRT @ IF V-TOPV @ CMP#, 0 V-VIRT !
  ELSE CMP-EAX-[EBP], POP, THEN
  R> DUP 1 XOR V-FLAGCC ! DROP 1 V-FLAGPEND ! -1 V+ ;

: V-EQ   ( -- ) 4 V-CC ;
: V-NE   ( -- ) 5 V-CC ;
: V-LT   ( -- ) 12 V-CC ;
: V-GE   ( -- ) 13 V-CC ;
: V-LE   ( -- ) 14 V-CC ;
: V-GT   ( -- ) 15 V-CC ;
: V-ULT  ( -- ) 2 V-CC ;
: V-UGE  ( -- ) 3 V-CC ;
: V-ULE  ( -- ) 6 V-CC ;
: V-UGT  ( -- ) 7 V-CC ;

: V-0=  ( -- ) V-VIRT @ IF V-TOPV @ 0= 0 V-VIRT ! V-TOPV ! EXIT THEN
  TEST-EAX, 5 V-FLAGCC ! 1 V-FLAGPEND ! ;
: V-0<> ( -- ) V-VIRT @ IF V-TOPV @ 0<> 0 V-VIRT ! V-TOPV ! EXIT THEN
  TEST-EAX, 4 V-FLAGCC ! 1 V-FLAGPEND ! ;
: V-0<  ( -- ) V-VIRT @ IF V-TOPV @ 0< 0 V-VIRT ! V-TOPV ! EXIT THEN
  TEST-EAX, 13 V-FLAGCC ! 1 V-FLAGPEND ! ;
: V-0>  ( -- ) V-VIRT @ IF V-TOPV @ 0 > 0 V-VIRT ! V-TOPV ! EXIT THEN
  TEST-EAX, 14 V-FLAGCC ! 1 V-FLAGPEND ! ;
: V-TRUE ( -- ) -1 V-PUSH-CONST ;
: V-FALSE ( -- ) 0 V-PUSH-CONST ;

\ ---------------------------------------------------------------------
\ 6. Память
\ ---------------------------------------------------------------------
\ flip - bswap вершины; bflip - bswap 32-битной ячейки по адресу.
: V-FLIP ( -- ) V-FLUSH 0x0F C, 0xC8 C, ;
: V-BFLIP ( -- ) V-FLUSH
  0x89 C, 0xC2 C, 0x8B C, 0x02 C, 0x0F C, 0xC8 C, 0x89 C, 0x02 C,
  V-DROP-TOP ;
: V-@   ( -- ) V-FLUSH MOV-EAX-[EAX], ;
: V-C@  ( -- ) V-FLUSH MOVZX-EAX-B[EAX], ;
: V-W@  ( -- ) V-FLUSH MOVZX-EAX-W[EAX], ;
: V-SW@ ( -- ) V-FLUSH MOVSX-EAX-B[EAX], ;
: V-!   ( -- ) V-FLUSH ECX<-[EBP], MOV-EAX->[EAX], POP2, -2 V+ ;
: V-C!  ( -- ) V-FLUSH MOV-CL<-[EBP], MOV-CL->[EAX], POP2, -2 V+ ;
: V-W!  ( -- ) V-FLUSH MOV-CX<-[EBP], MOV-CX->[EAX], POP2, -2 V+ ;
: V-+!  ( -- ) V-FLUSH ECX<-[EBP], ADD-[EAX],ECX, POP2, -2 V+ ;

\ ---------------------------------------------------------------------
\ 7. Стек возвратов (CPU-стек)
\ ---------------------------------------------------------------------
: V->R    ( -- ) V-FLUSH 0x50 C, 1 V-RN +! V-DROP-TOP ;
: V-R>    ( -- )
  V-RN @ 0= IF S" v: r> without >r" TYPE CR ABORT THEN
  V-FLUSH SAVE, 0x58 C, -1 V-RN +! 1 V+ ;
: V-R@    ( -- ) V-FLUSH SAVE, 0x8B C, 0x04 C, 0x24 C, 1 V+ ;
: V-RDROP ( -- )
  V-RN @ 0= IF S" v: rdrop without >r" TYPE CR ABORT THEN
  V-FLUSH 0x83 C, 0xC4 C, 0x04 C, -1 V-RN +! ;

\ ---------------------------------------------------------------------
\ 8. if / else / then
\ ---------------------------------------------------------------------
32 CONSTANT V-JMAX
CREATE V-JS  V-JMAX CELLS ALLOT   \ адрес перехода
CREATE V-JA  V-JMAX CELLS ALLOT   \ физическая глубина на входе if
CREATE V-JD  V-JMAX CELLS ALLOT   \ модельная глубина на входе if (после снятия флага)
CREATE V-JB  V-JMAX CELLS ALLOT   \ глубина на выходе ветви (для else)
CREATE V-JF  V-JMAX CELLS ALLOT   \ 1 = у этого if был else
CREATE V-JT  V-JMAX CELLS ALLOT   \ 1 = ветвь then завершилась переходом (exit/leave/again)
VARIABLE V-JN
VARIABLE V-DEAD                   \ -1 = текущая точка кода недостижима

\ Ветви: if/else/then. Глубина на входе запоминается (V-JA), обе ветви
\ обязаны прийти к одной глубине (V-JB); результат каждой ветви - в EAX,
\ поэтому if a else b then работает и внутри циклов.
\ Вариант A: опорная величина - физическая глубина V-PH; V-D подтягивается к ней.
: V-IF ( -- )
  V-FLAGPEND @ IF 0 V-FLAGPEND ! V-FLAGCC @ >R V-RESOLVE V-DROP-TOP R> Jcc-FWD,
  ELSE V-FLUSH TEST-EAX, V-DROP-TOP 4 Jcc-FWD, THEN
  V-JN @ CELLS V-JS + !
  V-PH @ V-JN @ CELLS V-JA + !
  V-D @ V-JN @ CELLS V-JD + !
  0 V-JN @ CELLS V-JB + !
  0 V-JN @ CELLS V-JF + !
  0 V-JN @ CELLS V-JT + !
  1 V-JN +! ;

\ Конец ветви: модель обещает V-D ячеек, физически есть V-PH. Если вершина
\ живёт только в EAX, протолкнуть её, чтобы обе ветви пришли к одной
\ физической глубине (иначе на слиянии разъедется EBP).
: V-BRANCH-SETTLE ( -- )
  V-D @ 0 > V-PH @ V-D @ < AND IF SAVE, THEN
  V-PH @ V-D ! ;

: V-ELSE ( -- )
  V-JN @ 0= IF S" v: else without if" V-ERR THEN
  V-DEAD @ V-JN @ 1- CELLS V-JT + !
  0 V-DEAD !
  V-RESOLVE
  V-BRANCH-SETTLE
  V-PH @ V-JN @ 1- CELLS V-JB + !
  JMP-FWD,                                  \ переход через ветвь else
  V-JN @ 1- CELLS V-JS + @ ,RESOLVE          \ if -> сюда (после JMP = начало else)
  V-JN @ 1- CELLS V-JS + !
  1 V-JN @ 1- CELLS V-JF + !
  V-JN @ 1- CELLS V-JA + @ V-PH !
  V-JN @ 1- CELLS V-JD + @ V-D ! ;

: V-THEN ( -- )
  V-JN @ 0= IF S" v: then without if" V-ERR THEN
  V-RESOLVE
  V-JN @ 1- CELLS V-JT + @ IF
    \ ветвь then закончилась переходом (exit/leave/again): сравнивать её
    \ глубину не с чем, код после then достижим только через else
    V-RESOLVE
  ELSE
    V-JN @ 1- CELLS V-JF + @ IF
      V-RESOLVE
      V-BRANCH-SETTLE
      V-PH @ V-JN @ 1- CELLS V-JB + @ <> IF S" v: if/else branches have different depths" V-ERR THEN
    ELSE
      V-DEAD @ IF
        \ достижим только путь "ложь": глубина равна входной
        V-JN @ 1- CELLS V-JA + @ V-PH !
        V-JN @ 1- CELLS V-JD + @ V-D !
        0 V-DEAD !
      ELSE
        V-PH @ V-JN @ 1- CELLS V-JA + @ V-FLAGPEND @ IF 1+ THEN <> IF S" v: branch changes stack depth" V-ERR THEN
      THEN
    THEN
  THEN
  V-JN @ 1- CELLS V-JF + @ IF V-BRANCH-SETTLE THEN
  V-JN @ 1- CELLS V-JS + @ ,RESOLVE
  -1 V-JN +! ;

\ ---------------------------------------------------------------------
\ 9. begin / until / again / while / repeat
\ ---------------------------------------------------------------------
32 CONSTANT V-BMAX
CREATE V-BS V-BMAX CELLS ALLOT
VARIABLE V-BN

: V-BEGIN ( -- )
  V-FLUSH
  0 V-DEAD !
  V-BN @ V-BMAX < 0= IF S" v: begin overflow" TYPE CR ABORT THEN
  HERE V-BN @ CELLS V-BS + ! 1 V-BN +! ;

: V-UNTIL ( -- )
  V-FLUSH TEST-EAX, V-DROP-TOP
  V-BN @ 0= IF S" v: until without begin" TYPE CR ABORT THEN
  0x0F C, 0x84 C, V-BN @ 1- CELLS V-BS + @ HERE 4 + - ,
  0 V-DEAD !
  -1 V-BN +! ;

: V-AGAIN ( -- )
  V-FLUSH
  V-BN @ 0= IF S" v: again without begin" TYPE CR ABORT THEN
  V-BN @ 1- CELLS V-BS + @ 0xE9 C, HERE 4 + - ,
  -1 V-DEAD !
  -1 V-BN +! ;

\ while ... repeat: свой стек меток, чтобы вложенные if внутри не мешали.
32 CONSTANT V-WMAX
CREATE V-WS V-WMAX CELLS ALLOT
CREATE V-WD V-WMAX CELLS ALLOT
VARIABLE V-WN

: V-WHILE ( -- )
  V-FLAGPEND @ IF 0 V-FLAGPEND ! V-FLAGCC @ >R V-RESOLVE V-DROP-TOP R> Jcc-FWD,
  ELSE V-FLUSH TEST-EAX, V-DROP-TOP 4 Jcc-FWD, THEN
  V-WN @ CELLS V-WS + !
  V-D @ V-WN @ CELLS V-WD + !
  1 V-WN +! ;

: V-REPEAT ( -- )
  V-WN @ 0= IF S" v: repeat without while" TYPE CR ABORT THEN
  V-BN @ 0= IF S" v: repeat without begin" TYPE CR ABORT THEN
  -1 V-WN +!
  V-BN @ 1- CELLS V-BS + @ 0xE9 C, HERE 4 + - ,
  -1 V-BN +!
  V-WN @ CELLS V-WS + @ ,RESOLVE
  V-D @ V-WN @ CELLS V-WD + @ <> IF S" v: while/repeat branch changes depth" TYPE CR ABORT THEN
  0 V-DEAD ! ;

\ ---------------------------------------------------------------------
\ 10. Циклы do / ?do / loop / +loop, i, j, leave, unloop
\     Кадр: [esp] = индекс, [esp+4] = предел (как в SP-Forth).
\ ---------------------------------------------------------------------
16 CONSTANT V-LMAX
CREATE V-LS V-LMAX CELLS ALLOT
CREATE V-LD V-LMAX CELLS ALLOT
CREATE V-LP V-LMAX CELLS ALLOT
CREATE V-LB V-LMAX CELLS ALLOT
CREATE V-LA V-LMAX CELLS ALLOT
CREATE V-LR V-LMAX CELLS ALLOT   \ V-RN на входе цикла: сколько >r-ячеек под кадром
CREATE V-LEAVES 256 CELLS ALLOT
VARIABLE V-LVN

: V-LOOP-ENTER ( -- )
  V-D @   V-LN @ CELLS V-LD + !
  V-PH @  V-LN @ CELLS V-LP + !
  V-LVN @ V-LN @ CELLS V-LB + !
  HERE    V-LN @ CELLS V-LS + !
  V-RN @  V-LN @ CELLS V-LR + !
  1 V-LN +! ;

\ Кадр NTF: слот параметров цикла уже зарезервирован прологом.
\ Цикл глубины L занимает [8L, 8L+8): индекс на 8L, предел на 8L+4.
\ ESP за всё тело стоит на месте, поэтому смещения статичны.
: V-LSLOT ( L -- off ) 12 * V-N @ 4 * + V-AA @ 4 * + ;
: V-LSOFF ( L -- off ) V-LSLOT V-RN @ 4 * + ;
: V-DO ( -- )
  V-FLUSH
  EAX->ECX,
  EAX<-[EBP],
  0x35 C, 0x00 C, 0x00 C, 0x00 C, 0x80 C,
  0x29 C, 0xC1 C,
  V-LN @ V-LSOFF >R
  R@ [ESP+off]<-ECX
  R@ 4 + [ESP+off]<-EAX
  R> DROP
  V-D @ 0= V-PH @ 0= AND IF 4 EAX<-[EBP+off] 8 EBP+off, ELSE
    V-PH @ 1 > IF 4 EAX<-[EBP+off] 8 EBP+off, -2 V-PH +! ELSE
      V-PH @ 1 = IF 4 EBP+off, -1 V-PH +! THEN
    THEN
    V-D @ 1 > IF -2 V-D +! ELSE 0 V-D ! THEN
  THEN
  0 V-VIRT ! 0 V-DN !
  0 V-ACFL !
  0 V-LN @ CELLS V-LA + ! V-LOOP-ENTER ;

VARIABLE V-QDO
: V-?DO ( -- )
  V-FLUSH
  EAX->ECX,
  EAX<-[EBP],
  V-LN @ V-LSOFF >R
  R@ 4 + [ESP+off]<-EAX
  R> [ESP+off]<-ECX
  V-D @ 0= V-PH @ 0= AND IF 4 EAX<-[EBP+off] 8 EBP+off, ELSE
    V-PH @ 1 > IF 4 EAX<-[EBP+off] 8 EBP+off, -2 V-PH +! ELSE
      V-PH @ 1 = IF 4 EBP+off, -1 V-PH +! THEN
    THEN
    V-D @ 1 > IF -2 V-D +! ELSE 0 V-D ! THEN
  THEN
  0 V-VIRT ! 0 V-DN !
  V-LN @ V-LSOFF ECX<-[ESP+off]
  V-LN @ V-LSOFF 4 + CMP-ECX-[ESP+off]
  4 Jcc-FWD, V-QDO !
  V-LN @ V-LSOFF ECX<-[ESP+off]
  V-LN @ V-LSOFF 4 + EAX<-[ESP+off]
  0x35 C, 0x00 C, 0x00 C, 0x00 C, 0x80 C,
  0x29 C, 0xC1 C,
  V-LN @ V-LSOFF >R
  R@ [ESP+off]<-ECX
  R@ 4 + [ESP+off]<-EAX
  R> DROP
  V-LOOP-ENTER
  V-QDO @ V-LN @ 1- CELLS V-LA + ! ;

\ leave: кадр цикла лежит в статичном слоте, снимать с ESP нечего.
\ Убираем только >r-ячейки, накопленные внутри тела.
: V-LEAVE ( -- )
  V-LN @ 0= IF S" v: leave outside loop" TYPE CR ABORT THEN
  V-RN @ V-LN @ 1- CELLS V-LR + @ - 4 * ?DUP IF ESP+off, THEN
  JMP-FWD, V-LVN @ CELLS V-LEAVES + ! 1 V-LVN +!
  -1 V-DEAD ! ;

\ unloop перед exit в этой модели не нужен: V-EXIT сам снимает кадры
\ циклов и >r. Оставляем проверку, чтобы unloop вне цикла не проходил молча.
: V-UNLOOP ( -- )
  V-LN @ 0= IF S" v: unloop outside loop" TYPE CR ABORT THEN ;

\ Кадр NTF: индекс цикла глубины L стоит на 8L, ESP за тело не двигается.
: V-I ( -- ) V-LN @ 0= IF S" v: i outside loop" TYPE CR ABORT THEN
  \ Сохранить текущую вершину EAX как ячейку стека до загрузки индекса.
  \ V-FLUSH материализует отложенные константы/копии, SAVE, кладёт EAX
  \ в стек и увеличивает V-PH; затем индекс грузится в EAX как новая вершина.
  V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
  V-LN @ 1- V-LSOFF EAX<-[ESP+off]
  V-LN @ 1- V-LSOFF 4 + ADD-EAX-[ESP+off]
  1 V+ 1 V-LASTI ! 1 V-LI ! ;
: V-J ( -- ) V-LN @ 2 < IF S" v: j without nested loop" TYPE CR ABORT THEN
  V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
  V-LN @ 2 - V-LSOFF EAX<-[ESP+off]
  V-LN @ 2 - V-LSOFF 4 + ADD-EAX-[ESP+off]
  1 V+ 1 V-LJ ! ;

VARIABLE V-LLX
: V-LOOP-LEAVES ( -- )
  V-LN @ CELLS V-LB + @ V-LLX !
  BEGIN V-LLX @ V-LVN @ < WHILE
    V-LLX @ CELLS V-LEAVES + @ ,RESOLVE
    1 V-LLX +!
  REPEAT
  V-LN @ CELLS V-LB + @ V-LVN ! ;

\ Кадр NTF: параметры цикла лежат в зарезервированном слоте, ESP за тело
\ не двигается, поэтому закрытие цикла ничего не снимает с ESP.
: V-LOOP-CLOSE ( -- )
  V-LN @ 0= IF S" v: loop without do" TYPE CR ABORT THEN
  -1 V-LN +!
  V-ACFL @ IF 0xA1 C, V-ACCX , 0x89 C, 0x45 C, 0xFC C, 0x8D C, 0x6D C, 0xFC C, 1 V-PH +! 0xC7 C, 0x05 C, V-ACCX , 0 , 0 V-ACFL ! THEN
  V-RN @ V-LN @ CELLS V-LR + @ <> IF S" v: >r not balanced in loop body" TYPE CR ABORT THEN
  \ Стандарт FORTH не требует нейтральности тела цикла: тело может оставлять
  \ значения (глубина после цикла зависит от числа итераций). Компилятор просто
  \ не пытается её предсказать - возвращаем модельную глубину к входной.
  V-D @ V-LN @ CELLS V-LD + @ <> IF
    1 V-DYN !
    \ Глубина после цикла непредсказуема: модель считает её равной входной,
    \ иначе TO/ветвления после цикла собьют физический счёт PH/D.
    V-LN @ CELLS V-LD + @ V-D !
    V-LN @ CELLS V-LP + @ V-PH !
  THEN
  V-LN @ CELLS V-LA + @ ?DUP IF ,RESOLVE THEN
  V-LOOP-LEAVES
  0 V-DEAD ! ;

VARIABLE V-JBT
VARIABLE V-JBC
\ Переход НАЗАД по условию: короткая форма rel8, если смещение влезает в байт,
\ иначе длинная rel32. Смещение петли известно заранее, поэтому форма
\ выбирается без дополнительного прохода по коду.
: Jcc-BACK, ( target cc -- )
  V-JBC ! V-JBT !
  V-JBT @ HERE 2 + - DUP -128 < OVER 127 > OR 0=
  IF 0x70 V-JBC @ 0x0F AND + C, C,
  ELSE DROP 0x0F C, 0x80 V-JBC @ OR C, V-JBT @ HERE 4 + - ,
  THEN ;

: V-LOOP ( -- )
  V-FLUSH
  V-LN @ 1- V-LSOFF INC-[ESP+off],
  V-LN @ 1- CELLS V-LS + @ 1 Jcc-BACK,
  V-LOOP-CLOSE ;

VARIABLE V-PL1 VARIABLE V-PL2
\ Шаг +loop: >0 - цикл пока index < limit, <0 - пока index > limit,
\ 0 - заведомо бесконечный цикл (отвергаем на компиляции).
\ После POP, в EAX оказывается шаг, а не вершина: её надо перечитать,
\ иначе тело следующей итерации получит не тот аккумулятор.
: V-+LOOP ( -- )
  V-VIRT @ IF V-TOPV @ 0= IF S" v: +loop with zero step" TYPE CR ABORT THEN THEN
  V-FLUSH 0 V-CD !
  EAX->ECX, -1 V+
  EBP+4, 0x8B C, 0x45 C, 0x00 C,
  \ шаг прибавляется к счётчику; JNO ловит переход через границу знака
  V-LN @ 1- V-LSOFF ADD-[ESP+off]-ECX,
  V-LN @ 1- CELLS V-LS + @ 0x81 Jcc-BACK,
  V-LOOP-CLOSE ;

\ ---------------------------------------------------------------------
\ 11. Выход
\ ---------------------------------------------------------------------
16 CONSTANT V-EMAX
CREATE V-ES V-EMAX CELLS ALLOT
VARIABLE V-EN
VARIABLE V-END

\ На выходе: оставить результаты, снять кадр локальных и кадры циклов.
: V-EXIT ( -- )
  V-LFP @ IF
    V-NARG @ 10 * ?DUP IF ESP+off, THEN
    JMP-FWD,
    V-EN @ V-EMAX < 0= IF S" v: exit overflow" TYPE CR ABORT THEN
    V-EN @ CELLS V-ES + ! 1 V-EN +! -1 V-DEAD ! EXIT
  THEN
  V-FLUSH
  V-PH @ >R
  \ exit возвращает только вершину: всё, что тело натолкало под неё,
  \ снимается сдвигом EBP (вершина остаётся ячейкой на стеке).
  V-PH @ 0 > IF V-PH @ 1- 4 * EBP+off,
  ELSE V-D @ 0 > IF SAVE, THEN THEN
  V-NARG @ 0 > V-D @ 0 > AND V-CAPOK @ 0= AND IF EBP+4, THEN
  V-FRAME @ IF V-N @ V-AA @ + V-LNC @ 3 * + ELSE 0 THEN V-RN @ + 4 * ?DUP IF ESP+off, THEN
  JMP-FWD,
  V-EN @ V-EMAX < 0= IF S" v: exit overflow" TYPE CR ABORT THEN
  V-EN @ CELLS V-ES + ! 1 V-EN +!
  R> V-PH !
  V-JN @ IF V-JN @ 1- CELLS V-JD + @ V-D ! ELSE
    V-LN @ IF V-LN @ 1- CELLS V-LD + @ V-D ! ELSE 0 V-D ! THEN
  THEN
  -1 V-DEAD ! ;

: V-EXITS-RESOLVE ( -- )
  V-EN @ 0 ?DO V-ES I CELLS + @ ,RESOLVE LOOP 0 V-EN ! ;

\ ---------------------------------------------------------------------
\ 11.5. Локальные:  v: имя {: a b :} ... v;
\       Отдельного кадра нет: локальные - имена позиций стека данных.
\       При n объявленных и d протолкнутых значениях локальная a_k
\       лежит на уровне L = d + n - k (L = 0 - значение в EAX), при L > 0
\       её адрес EBP + 4*(L-1). Эпилог снимает n + d - 1 ячеек.
\       Пролога нет, поэтому do..loop и >r на ESP локальным не мешают,
\       а вложенные вызовы с локальными ничего не разрушают.
\       Свёртка x x * / x x + : второй экземпляр не толкается в стек
\       (V-PAIR), при необходимости досоздаётся V-PAIR-RESOLVE.
\ ---------------------------------------------------------------------
32 CONSTANT V-LNLEN
CREATE V-LNM V-LOCMAX V-LNLEN * ALLOT
CREATE V-LNU V-LOCMAX CELLS ALLOT
VARIABLE V-LOCN
VARIABLE V-BSTART
VARIABLE V-LDONE
CREATE V-TERM 8 ALLOT
VARIABLE V-TERML
VARIABLE V-LAFT
VARIABLE V-LAT       \ 1 = после | пошли временные локальные (тоже в кадре)
VARIABLE V-LA2 VARIABLE V-LU2
VARIABLE V-MDEC      \ 1 = есть дополнительные {: :} в теле (нужен кадр)
VARIABLE V-BTOK      \ 1 = в теле уже был исполняемый токен
VARIABLE V-MB        \ 1 = текущее V-{ - дополнительное объявление в теле
VARIABLE V-NBINDN
CREATE V-NBIND 32 CELLS ALLOT
VARIABLE V-ASZ   \ временно: размер локального массива в ячейках при разборе
VARIABLE V-ATMP
: V-ARRANGE ( -- )
  V-N @ 4 * V-ATMP !
  0 V-AA !
  V-N @ 0 ?DO
    I CELLS V-LSZ + @ ?DUP IF
      V-ATMP @ I CELLS V-LAR + !
      DUP V-AA +!
      4 * V-ATMP +!
    THEN
  LOOP ;
: V-ARRAY? ( k -- f )
  DUP 0 < OVER V-N @ < 0= OR IF DROP 0 EXIT THEN
  CELLS V-LSZ + @ 0 > ;
: V-LAO ( k -- off )
  CELLS V-LAR + @ V-RN @ 4 * + V-LWSH @ + ;
VARIABLE V-BINDHOOK
VARIABLE V-INFIX-HOOK
VARIABLE V-TDONE
VARIABLE V-INBODY  0 V-INBODY !

\ Локальные - кадр на ESP (стек возвратов CPU), как в NTF: пролог
\ переписывает аргументы в [esp-4n ... esp-4] и сдвигает ESP, эпилог
\ возвращает ESP. Чтение и запись локальной - одна инструкция по смещению
\ от ESP, стек данных при этом не трогается.

\ Пролог: аргументы со стека данных -> кадр.
\ Кадр NTF: ESP -= 4*(локали + 2 на каждый цикл). Раскладка от ESP вверх:
\ [0 .. 8*LNC-1] - параметры циклов по глубине, выше - локали 4k.
\ Аргументы пишутся прямо в слоты локалей, EBP сдвигается на их число.
: V-CFRAME ( -- cells ) V-N @ V-AA @ + V-LNC @ 3 * + ;
: V-CLOFF ( k -- off ) 4 * ;
: V-ZERO-TEMPS ( -- )
  V-N @ V-NARG @ ?DO
    I CELLS V-LSZ + @ 0= IF I 4 * 0 [ESP+off]<-# THEN
  LOOP ;
: V-ZERO-TEMPS-MIX ( -- )
  V-N @ V-NARG @ ?DO
    I V-LFT + C@ IF
      I 10 * DUP 0 [ESP+off]<-# DUP 4 + 0 [ESP+off]<-# 8 + [ESP+off]<-#W
    ELSE
      I 10 * 0 [ESP+off]<-#
    THEN
  LOOP ;
: V-TRYCONST ( -- )
  V-BFROM @ 0= IF EXIT THEN
  DP @ V-BFROM @ > 0= IF EXIT THEN
  V-BFROM @ V-BP ! 0 V-BK !
  V-BP @ C@ 0x89 <> IF EXIT THEN
  V-BP @ 1+ C@ 0x45 <> IF EXIT THEN
  V-BP @ 2 + C@ 0xFC <> IF EXIT THEN
  3 V-BP +!
  BEGIN V-BP @ C@ 0xC7 = WHILE
    V-BP @ 1+ C@ 0x45 <> IF EXIT THEN
    V-BP @ 2 + C@ 0xF8 V-BK @ 4 * - <> IF EXIT THEN
    V-BP @ 3 + V-BI32@ V-BK @ CELLS V-CONSTS + !
    1 V-BK +!
    7 V-BP +!
  REPEAT
  V-BP @ C@ 0x33 = V-BP @ 1+ C@ 0xC0 = AND IF
    0 V-BK @ CELLS V-CONSTS + !
    1 V-BK +!
    2 V-BP +!
  ELSE
    V-BP @ C@ 0xB8 <> IF EXIT THEN
    V-BP @ 1+ V-BI32@ V-BK @ CELLS V-CONSTS + !
    1 V-BK +!
    5 V-BP +!
  THEN
  V-BP @ C@ 0x8D <> IF EXIT THEN
  V-BP @ 1+ C@ 0x6D <> IF EXIT THEN
  V-BP @ 2 + C@ 0x100 V-BK @ 4 * - 0xFF AND <> IF EXIT THEN
  3 V-BP +!
  V-BP @ DP @ <> IF EXIT THEN
  V-BK @ V-NARG @ > IF V-BK @ V-D +! V-BK @ V-PH +! EXIT THEN
  V-BFROM @ DP !
  V-NARG @ V-BK @ - V-CK !
  V-CFRAME 4 * NEGATE ESP+off,
  V-BK @ 0 ?DO
    V-CK @ I + 4 * I V-CONST@ [ESP+off]<-#
  LOOP
  V-CK @ 0 > IF
    V-CK @ 1- 4 * [ESP+off]<-EAX
    V-CK @ 1 ?DO
      I 1- 4 * EAX<-[EBP+off]
      V-CK @ 1- I - 4 * [ESP+off]<-EAX
    LOOP
    V-CK @ 1- 4 * ?DUP IF EBP+off, THEN
  THEN
  V-ZERO-TEMPS
  1 V-PROSKIP !  V-CK @ 0= IF 1 V-CAPOK ! THEN ;
: V-PROLOG ( -- )
  V-MIX @ IF
    V-CFRAME 10 * NEGATE ESP+off,
    V-LOCN @ 0 ?DO
      V-LOCN @ 1- I - DUP V-LFT + C@ IF
        10 * 0xDB C, 0x7C C, 0x24 C, C,
      ELSE DROP THEN
    LOOP
    0 V-MJ !
    V-LOCN @ 0 ?DO
      I V-LFT + C@ 0= IF
        V-MJ @ V-MNI @ 1- = IF
          I 10 * [ESP+off]<-EAX
        ELSE
          V-MNI @ 2 - V-MJ @ - 4 * ECX<-[EBP+off]
          I 10 * [ESP+off]<-ECX
        THEN
        1 V-MJ +!
      THEN
    LOOP
    V-MNI @ 1 > IF V-MNI @ 1- 4 * EBP+raw, THEN
    V-ZERO-TEMPS-MIX
    EXIT
  THEN
  V-PROSKIP @ IF EXIT THEN
  V-CFRAME 0= IF EXIT THEN
  V-LFP @ IF
    \ {f-слово: слоты по 10 байт (extended, как FVALUE в NTF);
    \ ST(0) - последний аргумент, пишем в слоты с конца.
    V-NARG @ 0= IF EXIT THEN
    V-NARG @ 10 * NEGATE ESP+off,
    V-NARG @ 0 ?DO V-NARG @ 1- I - 10 * 0xDB C, 0x7C C, 0x24 C, C, LOOP
    EXIT
  THEN
  V-NARG @ 0= IF V-CFRAME 4 * NEGATE ESP+off, V-ZERO-TEMPS EXIT THEN
  V-CFRAME V-NARG @ - 4 * NEGATE ?DUP IF ESP+off, THEN
  0x50 C,
  V-NARG @ 1 ?DO I 1- 4 * PUSH-[EBP+off], LOOP
  V-NARG @ 1- 4 * ?DUP IF EBP+raw, THEN
  V-ZERO-TEMPS ;

\ Эпилог. V-CLEAN нужен и слову без локальных: тело могло толкнуть ячейку
\ больше, чем осталось значений (например addr X ! - адрес ушёл в EAX,
\ а значение осталось в стеке). Кадр снимается только при наличии локальных.
\ В кадровой модели тело оставляет результат в EAX; перед снятием кадра его
\ надо протолкнуть, если модель обещает ячейку на стеке (V-D>0), а физически
\ её нет (V-PH<D).
\ Кадровая модель: выровнять глубину и снять кадр с ESP.
\ Безкадровая (простые тела без ветвлений/циклов): результатов не толкаем,
\ лишние аргументные ячейки снимаем с EBP.
: V-SLOT-MOV-EAX, ( slot -- )
  V-SLOT-REG 0xC0 OR 0x8B C, C, ;

\ Чистый регистровый бэкенд: значения в регистрах, без EBP-толчков.
VARIABLE V-PURE
VARIABLE V-RSN
 VARIABLE V-RSN2
VARIABLE V-ROP
CREATE V-RS 16 CELLS ALLOT
VARIABLE V-RUSE
VARIABLE V-AEL
VARIABLE V-AER
VARIABLE V-ASK
VARIABLE V-FIXK
VARIABLE V-FIXE
\ Отложенные константы (как в NTF): литерал не занимает регистр, пока не
\ понадобится как операнд. Маркер в V-RS = -(1000+j), значение в V-KT[j].
\ Значения локалей: -(k+1), k < V-LOCMAX (16), поэтому маркеры не пересекаются.
CREATE V-KT 32 CELLS ALLOT
VARIABLE V-KN

: V-R-FREE ( r -- ) DUP 1 SWAP LSHIFT INVERT V-RUSE @ AND V-RUSE ! DROP ;
: V-RS-PUSH ( r -- ) V-RSN @ CELLS V-RS + ! 1 V-RSN +! ;
: V-RS-POP ( -- r ) -1 V-RSN +! V-RSN @ CELLS V-RS + @ ;
: V-R-MOVM, ( off r -- ) >R 0x80 R@ 3 LSHIFT OR 5 OR 0x8B C, C, R> DROP , ;
: V-R-STOREM, ( off r -- ) >R 0x80 R@ 3 LSHIFT OR 5 OR 0x89 C, C, R> DROP , ;
: V-R-MOVI, ( n r -- ) >R 0xB8 R@ + C, R> DROP , ;
: V-R-MOVRR, ( dst src -- ) >R 3 LSHIFT 0xC0 OR R> OR 0x8B C, C, ;
: V-R-STORER, ( src dst -- ) SWAP 3 LSHIFT OR 0xC0 OR 0x89 C, C, ;
: V-R-ADD, ( l r -- l ) >R DUP 3 LSHIFT 0xC0 OR R> OR 0x03 C, C, ;
: V-R-SUB, ( l r -- l ) >R DUP 3 LSHIFT 0xC0 OR R> OR 0x2B C, C, ;
: V-R-IMUL, ( l r -- l ) >R DUP 3 LSHIFT 0xC0 OR R> OR 0x0F C, 0xAF C, C, ;

\ Сброс живых регистров в отрицательные ячейки стека при нехватке регистров.
VARIABLE V-SPN
VARIABLE V-SPREG
VARIABLE V-SPJ
VARIABLE V-SPMARK

: V-PURE-SPOFF ( j -- off )
  V-N @ V-NARG @ - + 1+ -4 * ;
: V-PURE-SPMARK ( j -- e ) 200 + NEGATE ;
: V-PURE-SPILL? ( e -- f )
  DUP -999 > SWAP -199 < AND ;
: V-PURE-NEEDMAT? ( e -- f )
  DUP -999 < SWAP V-PURE-SPILL? OR ;
: V-SPILL-FIND ( -- idx|-1 )
  -1
  V-RSN @ 0 ?DO
    DUP 0 < IF
      DROP
      I CELLS V-RS + @ 0 < 0= IF I ELSE -1 THEN
    THEN
  LOOP ;
: V-SPILL-ONE ( -- r )
  V-SPILL-FIND DUP 0 < IF DROP S" v: no free registers" TYPE CR ABORT THEN
  CELLS V-RS + @ V-SPREG !
  V-SPN @ DUP V-SPJ ! 798 > IF S" v: spill overflow" TYPE CR ABORT THEN
  V-SPJ @ V-PURE-SPOFF V-SPREG @ V-R-STOREM,
  V-SPJ @ V-PURE-SPMARK V-SPMARK !
  V-RSN @ 0 ?DO
    I CELLS V-RS + @ V-SPREG @ = IF
      V-SPMARK @ I CELLS V-RS + !
    THEN
  LOOP
  1 V-SPN +!
  V-SPREG @ V-R-FREE
  V-SPREG @ ;

: V-R-ALLOC ( -- r )
  \ EDI (7) занят форт-системой; свободны только EAX/ECX/EDX/ESI.
  0 BEGIN DUP 8 < WHILE
    DUP 3 < OVER 6 = OR IF
      DUP 1 SWAP LSHIFT V-RUSE @ AND 0= IF
        DUP 1 SWAP LSHIFT V-RUSE @ OR V-RUSE ! EXIT
      THEN
    THEN
    1+
  REPEAT DROP
  V-SPILL-ONE
  DUP 1 SWAP LSHIFT V-RUSE @ OR V-RUSE ! ;

: V-PURE-HOME ( k -- home|off )
  DUP V-NARG @ 1- = IF DROP 3 EXIT THEN
  DUP V-NARG @ < IF V-NARG @ 2 - SWAP - 4 * EXIT THEN
  V-NARG @ - 1+ -4 * ;

VARIABLE V-FOP
VARIABLE V-FOFF

\ Чтение локали откладывается: в V-RS кладётся запись -(k+1) без регистра,
\ а регистр ей выделяется только при первой операции. Поэтому цепочка
\ одинаковых локалей c c c c * * * читает домашнюю ячейку c один раз и
\ считает в одном регистре (как NTF: mov r,c; imul r,c; imul r,c; imul r,c),
\ а не занимает по регистру на каждое чтение.

\ Загрузка домашней ячейки локали (home=3 - EBX, иначе [EBP+off]) в r.
: V-PURE-LOAD, ( home r -- )
  OVER 3 = IF NIP 3 V-R-MOVRR, ELSE V-R-MOVM, THEN ;

\ OP r, home: 0=+ 1=- 2=*; операнд - EBX (home=3) или память [EBP+off].
: V-PURE-OPMEM, ( op r home -- )
  >R
  SWAP DUP 2 = IF DROP 0x0F C, 0xAF C, ELSE 0 = IF 0x03 C, ELSE 0x2B C, THEN THEN
  R> DUP 3 = IF DROP
    3 LSHIFT 0xC0 OR 3 OR C,
  ELSE
    SWAP 3 LSHIFT 0x80 OR 5 OR C, ,
  THEN ;

\ Отложенная запись локали -(k+1) или константы -(1000+j) -> регистр;
\ запись-регистр возвращается как есть.
: V-PURE-MAT ( e -- r )
  DUP 0< 0= IF EXIT THEN
  DUP -999 < IF
    NEGATE 1000 - CELLS V-KT + @
    V-R-ALLOC DUP >R V-R-MOVI, R> EXIT
  THEN
  DUP V-PURE-SPILL? IF
    NEGATE 200 - V-PURE-SPOFF
    V-R-ALLOC DUP >R V-R-MOVM, R> EXIT
  THEN
  NEGATE 1- V-PURE-HOME V-R-ALLOC DUP >R V-PURE-LOAD, R> ;

\ Верх V-RS как регистр (отложенную локаль/константу материализовать).
: V-PURE-TOPR ( -- r )
  V-RSN @ 1- CELLS V-RS + DUP @
  DUP 0< 0= IF NIP EXIT THEN
  V-PURE-MAT DUP >R SWAP ! R> ;

: V-PURE-LOCAL ( k -- )
  NEGATE 1- V-RS-PUSH 1 V+ ;
: V-PURE-CONST ( n -- )
  V-KN @ 32 < 0= IF S" v: too many pending constants" TYPE CR ABORT THEN
  V-KN @ CELLS V-KT + !
  V-KN @ 1000 + NEGATE V-RS-PUSH
  1 V-KN +!
  1 V+ ;
: V-PURE-2STAR ( -- )
  V-RSN @ 0= IF EXIT THEN
  V-PURE-TOPR
  DUP 3 LSHIFT OVER OR 0xC0 OR 0x03 C, C, DROP ;

: V-PURE-2SLASH ( -- )
  V-RSN @ 0= IF EXIT THEN
  V-PURE-TOPR 0xD1 C, 0xF8 OR C, ;

: V-PURE-ALU ( op -- )
  V-ROP !
  V-RS-POP V-AER !
  V-RS-POP V-AEL !
  V-AEL @ V-PURE-NEEDMAT? IF V-AEL @ V-PURE-MAT V-AEL ! THEN
  V-AER @ V-PURE-NEEDMAT? IF V-AER @ V-PURE-MAT V-AER ! THEN
  V-ROP @ 2 > IF
    \ Деление (NTF-образно): делимое - в EAX, делитель - сразу операнд IDIV:
    \ домашняя ячейка отложенной локали (EBX или [EBP+off]) либо регистр.
    \ CDQ/IDIV затирают EAX и EDX; прочие живые значения в них сохраняются
    \ на стеке возвратов (PUSH/POP) - это нужно только при конфликте.
    V-AEL @ V-PURE-MAT V-AEL !
    V-AER @ 0 < IF
      \ правая отложенная локаль: делитель не занимает регистр
      V-AER @ NEGATE 1- V-PURE-HOME V-ASK !
      V-RUSE @ V-AEL @ 1 SWAP LSHIFT INVERT AND V-FIXE !
      V-FIXE @ 5 AND 0= 0= IF
        0 BEGIN DUP 8 < WHILE
          DUP 3 < OVER 6 = OR IF
            DUP 1 SWAP LSHIFT V-FIXE @ 5 AND AND IF DUP 0x50 + C, THEN
          THEN
          1+
        REPEAT DROP
      THEN
      V-AEL @ ?DUP IF 0x8B C, 0xC0 OR C, THEN
      0x99 C,
      V-ASK @ 3 = IF 0xF7 C, 0xFB C, ELSE 0xF7 C, 0xBD C, V-ASK @ , THEN
      V-ROP @ 4 = IF 0x8B C, 0xC2 C, THEN
      V-AEL @ ?DUP IF 0x8B C, 3 LSHIFT 0xC0 OR C, THEN
      V-FIXE @ 5 AND 0= 0= IF
        6 BEGIN DUP 0< 0= WHILE
          DUP 3 < OVER 6 = OR IF
            DUP 1 SWAP LSHIFT V-FIXE @ 5 AND AND IF DUP 0x58 + C, THEN
          THEN
          1-
        REPEAT DROP
      THEN
      V-AEL @ V-RS-PUSH
      -1 V+ EXIT
    THEN
    V-AER @ V-PURE-MAT V-AER !
    V-RUSE @ V-AEL @ 1 SWAP LSHIFT INVERT AND
            V-AER @ 1 SWAP LSHIFT INVERT AND V-ASK !
    V-ASK @ 0= 0= IF
      0 BEGIN DUP 8 < WHILE
        DUP 3 < OVER 6 = OR IF
          DUP 1 SWAP LSHIFT V-ASK @ AND IF DUP 0x50 + C, THEN
        THEN
        1+
      REPEAT DROP
    THEN
    V-AEL @ 0= IF
      V-AER @ 1 <> IF 0x8B C, 0xC8 V-AER @ OR C, THEN
    ELSE
      V-AER @ 0= IF
        V-AEL @ 1 = IF 0x87 C, 0xC8 C,
        ELSE 0x8B C, 0xC8 C, 0x8B C, 0xC0 V-AEL @ OR C, THEN
      ELSE
        0x8B C, 0xC0 V-AEL @ OR C,
        V-AER @ 1 <> IF 0x8B C, 0xC8 V-AER @ OR C, THEN
      THEN
    THEN
    0x99 C, 0xF7 C, 0xF9 C,
    V-ROP @ 4 = IF 0x8B C, 0xC2 C, THEN
    V-AEL @ ?DUP IF 0x8B C, 3 LSHIFT 0xC0 OR C, THEN
    V-ASK @ 0= 0= IF
      6 BEGIN DUP 0< 0= WHILE
        DUP 3 < OVER 6 = OR IF
          DUP 1 SWAP LSHIFT V-ASK @ AND IF DUP 0x58 + C, THEN
        THEN
        1-
      REPEAT DROP
    THEN
    V-AER @ V-R-FREE
    V-AEL @ V-RS-PUSH
    -1 V+ EXIT
  THEN
  V-AEL @ 0 < IF
    V-AER @ 0 < IF
      \ обе - отложенные локали: r = home(left) OP home(right)
      V-AEL @ NEGATE 1- V-PURE-HOME V-ASK !
      V-AER @ NEGATE 1- V-PURE-HOME V-FIXE !
      V-R-ALLOC V-ATMP !
      V-ASK @ V-ATMP @ V-PURE-LOAD,
      V-ROP @ V-ATMP @ V-FIXE @ V-PURE-OPMEM,
      V-ATMP @ V-RS-PUSH
    ELSE
      V-ROP @ 0 = V-ROP @ 2 = OR IF
        \ + и * коммутативны: результат в правом регистре
        V-ROP @ V-AER @ V-AEL @ NEGATE 1- V-PURE-HOME V-PURE-OPMEM,
        V-AER @ V-RS-PUSH
      ELSE
        \ left - right: левая локаль в новый регистр
        V-R-ALLOC V-AEL @ NEGATE 1- V-PURE-HOME OVER V-PURE-LOAD,
        DUP V-AER @ V-R-SUB,
        V-AER @ V-R-FREE
        V-RS-PUSH
      THEN
    THEN
  ELSE
    V-AER @ 0 < IF
      \ регистр OP локаль: операнд - домашняя ячейка локали
      V-ROP @ V-AEL @ V-AER @ NEGATE 1- V-PURE-HOME V-PURE-OPMEM,
      V-AEL @ V-RS-PUSH
    ELSE
      V-AEL @ V-AER @
      V-ROP @ 0 = IF V-R-ADD, ELSE V-ROP @ 1 = IF V-R-SUB, ELSE V-R-IMUL, THEN THEN
      V-AER @ V-R-FREE
      V-RS-PUSH
    THEN
  THEN
  -1 V+ ;

\ Материализовать отложенные чтения локали k (чтобы они хранили старое
\ значение до записи to k).
: V-PURE-FIX-K ( k -- )
  DUP NEGATE 1- V-FIXE ! V-FIXK !
  V-RSN @ 0 ?DO
    I CELLS V-RS + @ V-FIXE @ = IF
      V-FIXK @ V-PURE-HOME V-R-ALLOC DUP >R V-PURE-LOAD,
      R> I CELLS V-RS + !
    THEN
  LOOP ;

: V-PURE-ASSIGN ( k -- )
  DUP V-PURE-FIX-K
  DUP V-ASK !
  V-PURE-HOME V-FIXK !
  V-RS-POP
  DUP V-PURE-NEEDMAT? IF V-PURE-MAT THEN
  DUP 0< 0= IF
    DUP V-FIXK @ 3 = IF
      3 V-R-STORER,
    ELSE
      V-FIXK @ SWAP V-R-STOREM,
    THEN
    V-R-FREE
  ELSE
    NEGATE 1- DUP V-ASK @ = IF
      DROP
    ELSE
      V-PURE-HOME
      V-R-ALLOC V-ATMP !
      V-ATMP @ V-PURE-LOAD,
      V-FIXK @ 3 = IF
        V-ATMP @ 3 V-R-STORER,
      ELSE
        V-FIXK @ V-ATMP @ V-R-STOREM,
      THEN
      V-ATMP @ V-R-FREE
    THEN
  THEN
  -1 V+ ;
VARIABLE V-PRS2
: V-PURE-SETTLE ( -- )
  V-RSN @ 1 = IF
    V-RS 0 CELLS + @ V-PURE-MAT
    DUP 0 <> IF 0 SWAP V-R-MOVRR, ELSE DROP THEN
    V-NARG @ 1- 4 * ?DUP IF EBP+off, THEN
  THEN
  V-RSN @ 2 = IF
    V-RS 0 CELLS + @ V-PURE-MAT V-ATMP !
    V-RS 1 CELLS + @ V-PURE-MAT V-ASK !
    V-NARG @ 2 - 4 * ?DUP IF EBP+off, THEN
    0 V-ATMP @ V-R-STOREM,
    V-ASK @ DUP 0 <> IF 0 SWAP V-R-MOVRR, ELSE DROP THEN
  THEN
  V-RSN @ 0= IF V-NARG @ 1- 4 * ?DUP IF EBP+off, THEN THEN
  0 V-RSN ! 0 V-RSN2 ! 0 V-RUSE ! 0 V-KN ! 0 V-SPN ! ;

: V-EPILOG ( -- )
  V-MIX @ V-D @ 0= AND IF V-MNI @ IF 4 EBP+off, THEN V-CFRAME 10 * ?DUP IF ESP+off, THEN 0 V-D ! 0 V-PH ! EXIT THEN
  V-LFP @ IF V-NARG @ 10 * ?DUP IF ESP+off, THEN 0 V-D ! 0 V-PH ! EXIT THEN   \ {f: снять кадр 10*N, результат уже в ST(0)
  V-PURE @ IF
    V-PURE-SETTLE
    EXIT
  THEN
  V-FRAME @ IF
    V-VSTK @ V-VSN @ 0 > AND IF V-VSN @ 1- CELLS V-VSL + @ V-SLOT-MOV-EAX, THEN
    V-NARG @ 0 > V-D @ 0 > AND V-CAPOK @ 0= AND V-PH @ V-D @ < AND IF V-D @ V-PH ! V-CLEAN ELSE V-CLEAN V-NARG @ 0 > V-D @ 0 > AND V-CAPOK @ 0= AND IF V-LFP @ 0= IF EBP+4, THEN ELSE V-NARG @ 0 > V-D @ 0 = AND IF V-LFP @ 0= V-CAPOK @ 0= AND IF EAX<-[EBP], 4 EBP+off, THEN THEN THEN THEN
    V-MIX @ IF V-CFRAME 10 * ELSE V-N @ V-AA @ + V-LNC @ 3 * + 4 * THEN ESP+off,
  ELSE
    V-ACC @ IF 0 V-ACC ! MOV-EAX-ECX, THEN
    V-NARG @ 0= IF V-CLEAN EXIT THEN
    V-D @ 1 = V-PH @ 0= AND V-ACC @ 0= AND V-VSN @ 0= AND V-NARG @ 2 > 0= AND IF V-NARG @ 1- 4 * DUP IF EBP+off, ELSE DROP THEN EXIT THEN
    V-EAXA @ IF
      0 V-EAXA ! 0 V-VSN ! 0 V-TREG ! 0 V-TS ! 0 V-D ! 0 V-PH !
      V-NARG @ 1- 4 * DUP IF EBP+off, ELSE DROP THEN EXIT
    THEN
    V-VSTK @ V-VSN @ 0 > AND IF
      V-VSN @ 1- CELLS V-VSL + @ V-SLOT-MOV-EAX,
      0 V-VSN ! 0 V-TREG ! 0 V-TS ! 0 V-D ! 0 V-PH !
      V-NARG @ 1- 4 * EBP+off, EXIT
    THEN
    BEGIN V-D @ V-PH @ > WHILE V-FLUSH SAVE, 1 V-PH +! REPEAT
    BEGIN V-PH @ V-D @ > WHILE 0x8B C, 0x45 C, 0x00 C, 0x8D C, 0x6D C, 0x04 C, -1 V-PH +! REPEAT
    V-NARG @ V-D @ - DUP 0 > IF
      V-D @ 0= IF V-NARG @ 1- 4 * EAX<-[EBP+off] THEN
      4 * EBP+off,
    ELSE DROP THEN
  THEN ;

\ Чтение локальной: MOV EAX,[ESP+off]. Кадр не двигается, поэтому читать
\ можно сколько угодно раз и в любом порядке.
\ Две одинаковые локальные подряд не толкают копию: V-DN=1, и следующее
\ слово либо сворачивает (V-DN-FOLD), либо материализует копию.

\ Дом локальной в безкадровой модели: 2 = EBX (вершина аргументов), 1 = [EBP].
: V-NF-HOME ( k -- home ) V-NARG @ 1- = IF 2 ELSE 1 THEN ;

\ Следующий токен - бинарный оп? 0=+, 1=-, 2=* ; иначе -1 (позиция >IN восстанавливается).
: V-NEXT-OP? ( -- op|-1 )
  >IN @ >R
  BL WORD COUNT DUP 0= IF 2DROP R> >IN ! -1 EXIT THEN
  2DUP S" +" COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 0 EXIT THEN
  2DUP S" -" COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 1 EXIT THEN
  2DUP S" *" COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 2 EXIT THEN
  2DROP R> >IN ! -1 ;

\ Следующий токен - сравнение? cc (прямой код SETcc) или -1 (>IN восстанавливается).
: V-NEXT-CMP? ( -- cc|-1 )
  >IN @ >R
  BL WORD COUNT DUP 0= IF 2DROP R> >IN ! -1 EXIT THEN
  2DUP S" ="  COMPARE 0= IF 2DROP R> DROP -1 V-LK !  4 EXIT THEN
  2DUP S" <>" COMPARE 0= IF 2DROP R> DROP -1 V-LK !  5 EXIT THEN
  2DUP S" <"  COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 12 EXIT THEN
  2DUP S" >"  COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 15 EXIT THEN
  2DUP S" >=" COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 13 EXIT THEN
  2DUP S" <=" COMPARE 0= IF 2DROP R> DROP -1 V-LK ! 14 EXIT THEN
  2DROP R> >IN ! -1 ;

\ OP EAX,[EBP+off]: off op --
: V-OPMEM, ( off op -- )
  >R R@ 2 = IF 1 V-LASTMUL ! THEN
  R@ 2 = IF 0x0F C, 0xAF C,
  ELSE R@ 0 = IF 0x03 C, ELSE 0x2B C, THEN THEN
  DUP -128 < 0= OVER 127 > 0= AND IF 0x45 C, C,
  ELSE 0x85 C, , THEN
  R> DROP ;

\ OP EAX,[ESP+off]: off op -- (кадровый локал как правый операнд)
: V-OPSMEM, ( off op -- )
  >R R@ 2 = IF 1 V-LASTMUL ! THEN
  R@ 2 = IF 0x0F C, 0xAF C, ELSE R@ 0 = IF 0x03 C, ELSE 0x2B C, THEN THEN
  DUP -128 < 0= OVER 127 > 0= AND IF 0x44 C, 0x24 C, C,
  ELSE 0x84 C, 0x24 C, , THEN
  R> DROP ;

\ Парковка вершины в регистровое окно: ECX (старый), EDX (новый), EAX (вершина).
\ Если оба заняты - ECX вытесняется в память, окно сдвигается.
\ OP EAX,EBX: 0=+, 1=-, 2=* (последний локал в EBX).
: V-OPREG, ( op -- )
  DUP 0= IF DROP V-E3 @ IF V-E3 @ 4 - 0x03 C, 0x45 C, C, 0 V-E3 ! ELSE 0x03 C, 0xC3 C, THEN EXIT THEN
  DUP 1 = IF DROP V-E3 @ IF V-E3 @ 4 - 0x8B C, 0x55 C, C, 0x2B C, 0xD0 C, 0x89 C, 0xD0 C, 0 V-E3 ! ELSE 0x2B C, 0xC3 C, THEN EXIT THEN
  DROP V-E3 @ IF V-E3 @ 4 - 0x0F C, 0xAF C, 0x45 C, C, 0 V-E3 ! ELSE 0x0F C, 0xAF C, 0xC3 C, THEN ;
\ ======= Vertex stack: ordered slot allocation =======
: V-TS-CLR ( -- ) 0 V-TS ! 0 V-TREG ! ;

\ Emit: mov <slot>, [ebp+off].  slot 0=EBX 1=ECX 2=EDX 3=ESI
\ Emit: mov <slot>,[ebp+off]. Word order: opcode 8B, ModRM, displacement.

\ Emit: imul <slot>, [ebp+off].
\ Emit: imul <slot>,[ebp+off]. ModRM = mod | reg<<3 | 101 (ebp).

\ Emit: add <left>,<right>.  Both are slots.

\ Local read through vertex stack: k -> slot (slot left open for the fold).

\ Push a live slot onto the vertex stack.

\ Pop the two top slots: ( -- l r )

: V-PARK-EAX ( -- )
  V-E2 @ 0= IF 0x89 C, 0xC1 C, 1 V-E2 ! EXIT THEN
  V-E2 @ 1 = IF 0x89 C, 0xC2 C, 2 V-E2 ! EXIT THEN
  0x89 C, 0x4D C, 0xFC C,
  0x8D C, 0x6D C, 0xFC C,
  1 V-PH +!
  0x89 C, 0xD1 C,
  0x89 C, 0xC2 C,
  2 V-E2 ! ;

\ Фрагмент локального слова: база кадра передана на стеке под адресом возврата.
: V-FRAG-BASE,    ( -- ) 0x8B C, 0x44 C, 0x24 C, 0x04 C, ;
: V-FRAG-BASE-DX, ( -- ) 0x8B C, 0x54 C, 0x24 C, 0x04 C, ;
: EAX<-[EAX+off], ( off -- ) 0x8B C, 0x80 C, , ;
: [EDX+off]<-EAX, ( off -- ) 0x89 C, 0x82 C, , ;
: LEA-EAX-[EAX+off], ( off -- ) 0x8D C, 0x80 C, , ;
: LEA-EAX-[ESP+off] ( off -- )
  DUP -128 < 0= OVER 127 > 0= AND IF 0x8D C, 0x44 C, 0x24 C, C,
  ELSE 0x8D C, 0x84 C, 0x24 C, , THEN ;

: V-LOCAL@ ( k -- )
  DUP V-ARRAY? IF
    DUP V-LK !
    V-LWIN @ IF
      V-LWFR @ 0= IF S" v: local in local word requires frame mode" TYPE CR ABORT THEN
      1 V-LWCUR !
      V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
      V-FRAG-BASE,
      V-LAO LEA-EAX-[EAX+off],
      1 V+
      EXIT
    THEN
    V-FRAME @ 0= IF S" v: local array requires frame mode" TYPE CR ABORT THEN
    V-DN @ IF V-DN-RESOLVE THEN
    V-VIRT-RESOLVE
    V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
    V-LAO LEA-EAX-[ESP+off]
    1 V+
    EXIT
  THEN
  V-LWIN @ IF
    V-LWFR @ 0= IF S" v: local in local word requires frame mode" TYPE CR ABORT THEN
    1 V-LWCUR !
    DUP V-LK !
    V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
    V-FRAG-BASE,
    V-LOFF EAX<-[EAX+off],
    1 V+
    EXIT
  THEN
  DUP V-LK !
  V-DN @ IF V-DN-RESOLVE THEN
  V-VIRT-RESOLVE
  V-LK2 @ OVER = V-LFP @ 0= AND IF
    V-FRAME @ IF DUP V-LOFF V-DNO ! 1 V-DN ! DROP 1 V+ EXIT THEN
    V-VSTK @ V-NARG @ 2 > AND IF
      V-NEXT-OP? DUP 2 = IF
        DROP
        DUP V-PH @ V-NARG @ + 2 - SWAP - 4 *
        V-CURSLOT @ V-SLOT-IMULM, 1 V+
        EXIT
      ELSE DROP THEN
    THEN
    DUP V-LK2 ! 1 V-DN ! V-NARG @ 2 > IF 3 ELSE V-NF-HOME THEN V-DNH ! EXIT
  THEN
  V-FRAME @ IF
    V-MIX @ IF
      DUP V-LFT + C@ IF
        10 * 0xDB C, 0x6C C, 0x24 C, C,   \ FLD tbyte [ESP+10k]
        EXIT
      ELSE
        V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
        10 * EAX<-[ESP+off] 1 V+ EXIT
      THEN
    THEN
    V-LFP @ IF
      10 * 0xDB C, 0x6C C, 0x24 C, C,   \ FLD tbyte [ESP+10k]
      EXIT
    THEN
    \ Кадровый режим: локаль лежит в слоте кадра и читается без сдвига EBP.
    \ Повторное чтение той же локальной сворачивается в OP EAX,[ESP+off].
    V-D @ 0 > V-LK2 @ V-LK @ = AND V-LFP @ 0= AND IF
      V-NEXT-OP? DUP 0 < IF DROP
      ELSE DROP V-LOFF ADD-[ESP+off]-ECX, 1 V+ EXIT THEN
    THEN
    \ Слияние: EAX держит левый операнд, правый - локаль в кадре.
    V-D @ 0 > V-LFP @ 0= AND IF
      V-NEXT-OP? DUP 0 < IF DROP
      ELSE >R V-LOFF R> V-OPSMEM, 0 V-LASTMUL ! EXIT THEN
    THEN
    V-PUSH-NEEDED? IF V-FLUSH SAVE, THEN
    V-D @ 0 > IF
      V-NEXT-CMP? DUP 0 < IF DROP
      ELSE DUP 1 XOR V-FLAGCC ! DROP V-LOFF CMP-EAX-[ESP+off] 1 V-FLAGPEND ! EXIT THEN
    THEN
    V-LOFF EAX<-[ESP+off] 1 V+
  ELSE
    DUP V-LK2 !
    V-EAXA @ IF
      V-NEXT-OP? DUP 0 < IF DROP
      ELSE >R DUP V-PH @ V-NARG @ + 2 - SWAP - 4 * R> V-OPMEM, DROP EXIT
      THEN
    THEN
    V-VSTK @ V-NARG @ 2 > AND V-VSN @ 0 > AND IF
      V-NEXT-OP? DUP 0 < IF DROP
      ELSE >R
        DUP V-PH @ V-NARG @ + 2 - SWAP - 4 * V-VSN @ 1- CELLS V-VSL + @
        R> DUP 0= IF DROP V-SLOT-ADDM, ELSE DUP 1 = IF DROP V-SLOT-SUBM, ELSE DROP V-SLOT-IMULM2, THEN THEN
        DROP EXIT
      THEN
    THEN
    V-NARG @ 2 > IF
        V-VSTK @ IF
          V-VSN @ 0= V-D @ 0= AND IF
            DUP V-PH @ V-NARG @ + 2 - SWAP - 4 * EAX<-[EBP+off] 1 V-EAXA ! 1 V+ DROP EXIT
          THEN
          DUP V-PH @ V-NARG @ + 2 - SWAP - 4 * V-OFF !
          V-SLOT-GET DUP -1 <> IF
            DUP V-SLOT-TAKE DUP V-CURSLOT ! DUP V-VS-PUSH
            V-OFF @ SWAP V-SLOT-LD,
             1 V+ DROP EXIT
          THEN DROP
        THEN
      DUP V-NARG @ 1- <> IF
        V-D @ 0 > IF
          V-NEXT-OP? DUP 0 < IF DROP
          ELSE
            >R V-PH @ V-NARG @ + 2 - SWAP - 4 * R> V-OPMEM, EXIT
          THEN
        THEN
        V-D @ 0 > V-ACC @ 0= AND IF V-PARK-EAX THEN
        DUP V-LASTLOC ! V-PH @ V-NARG @ + 2 - SWAP - 4 * EAX<-[EBP+off] 1 V+ EXIT
      THEN
    THEN
    V-D @ V-NARG @ 2 > IF 32 ELSE 1 THEN > IF S" v: window overflow" V-ERR THEN
    V-NF-HOME 2 = IF
      V-D @ 0= IF MOV-EAX-REG2, 1 V+ EXIT THEN
      V-NEXT-OP? DUP 0 < IF DROP V-PARK-EAX MOV-EAX-REG2, 1 V+ EXIT THEN
      V-OPREG, EXIT
    ELSE
      V-D @ 0= IF V-VSTK @ V-NARG @ 2 = AND IF 0 4 + V-E3 ! ELSE EAX<-[EBP], THEN ELSE V-PARK-EAX EAX<-[EBP], THEN
    THEN
    1 V+
  THEN ;

\ Запись в локальную:  to a  ->  MOV [ESP+off],EAX + снять вершину.
\ Для N>2 без кадра - запись по динамическому смещению от EBP.
: V-LOCAL! ( k -- )
  DUP V-ARRAY? IF DROP S" v: local array cannot be modified with to" TYPE CR ABORT THEN
  V-LWIN @ IF
    V-LWFR @ 0= IF S" v: local in local word requires frame mode" TYPE CR ABORT THEN
    1 V-LWCUR !
    V-FLUSH
    V-FRAG-BASE-DX,
    V-LOFF [EDX+off]<-EAX,
    V-PH @ 0 > IF V-DROP-TOP ELSE -1 V+ THEN
    EXIT
  THEN
  V-FRAME @ 0= IF
    V-FLUSH
    DUP V-NARG @ 1- = IF
      DROP MOV-REG2-EAX, V-DROP-TOP EXIT THEN
    V-PH @ V-NARG @ + 2 - SWAP - 4 * [EBP+off]<-EAX V-DROP-TOP EXIT
  THEN
  V-FLUSH
  \ Если верхнее значение уже сохранено в ECX - пишем его в слот.
  V-DNE @ IF V-LOFF [ESP+off]<-ECX 0 V-DNE !
    V-PH @ 0 > IF V-DROP-TOP ELSE -1 V+ THEN EXIT THEN
  \ Перезапись слота, на который ссылается отложенная копия:
  \ старый дубль спасаем в ECX, дальше он станет верхним значением.
  V-DNO @ 0 < 0= IF DUP V-LOFF V-DNO @ = IF V-DNO @ ECX<-[ESP+off] 1 V-DNE ! -1 V-DNO ! THEN THEN
  V-LOFF [ESP+off]<-EAX
  V-PH @ 0 > IF V-DROP-TOP ELSE -1 V+ THEN ;

VARIABLE V-LI2
: V-LOCAL-INDEX ( a u -- k | -1 )
  V-LU2 ! V-LA2 !
  0 V-LI2 !
  BEGIN V-LI2 @ V-LOCN @ < WHILE

    V-LI2 @ CELLS V-LNU + @ V-LU2 @ = IF
      V-LA2 @ V-LU2 @ V-LI2 @ V-LNLEN * V-LNM + V-LI2 @ CELLS V-LNU + @ COMPARE 0= IF
        V-LI2 @ EXIT
      THEN
    THEN
    1 V-LI2 +!
  REPEAT -1 ;
\
\ to имя: запись вершины стека в локальную.
: V-TO ( -- )
  BL WORD COUNT 2DUP V-LOCAL-INDEX DUP 0< IF
    S" to: local variable not found: " TYPE TYPE CR ABORT
  THEN
  NIP NIP V-LOCAL! ;

\ Взять аргумент ещё из входного стека вызывающего (для доп. {: :},
\ объявленных до первого токена тела): [EBP] - следующий аргумент.
: V-ARG-CALLER ( "name" -- )
  BL WORD COUNT 2DUP V-LOCAL-INDEX DUP 0< IF
    S" varg: local variable not found: " TYPE TYPE CR ABORT
  THEN
  NIP NIP V-LOFF
  EAX<-[EBP],
  4 EBP+off,
  [ESP+off]<-EAX ;
\ Остались ли в текущей строке непробельные символы.
: V-LINE-END? ( -- f )
  SOURCE >IN @ /STRING
  BEGIN DUP 0 > WHILE
    OVER C@ DUP BL = SWAP 9 = OR 0= IF 2DROP 0 EXIT THEN
    1 /STRING
  REPEAT 2DROP -1 ;

\ Следующий токен тела с переходом на следующую строку ввода.
\ ( 0 0 ) - конец ввода; иначе ( a u ).
: V-WORD ( -- a u )
  BEGIN
    V-LINE-END? IF
      REFILL 0= IF 0 0 EXIT THEN
    ELSE
      BL WORD COUNT EXIT
    THEN
  AGAIN ;

VARIABLE V-NA
VARIABLE V-NU
VARIABLE V-NS

: V>NUMBER ( a u -- n f )
  V-NU ! V-NA !
  0 V-NS !
  V-NU @ 0= IF 0 0 EXIT THEN
  V-NA @ C@ [CHAR] - = IF 1 V-NS ! 1 V-NA +! -1 V-NU +! THEN
  V-NU @ 0= IF 0 0 EXIT THEN
  0 0 V-NA @ V-NU @ >NUMBER
  DUP 0<> IF 2DROP 2DROP 0 0 EXIT THEN
  2DROP
  V-NS @ IF DNEGATE THEN
  DROP TRUE ;

: V-NEXT-WORD ( -- a u )
  V-SEEDL @ IF V-SEED V-SEEDL @ 0 V-SEEDL ! ELSE V-WORD THEN ;

\ Выбросить остаток строки (после \ комментария).
: V-SKIP-REST ( -- )
  BEGIN V-LINE-END? 0= WHILE V-WORD 2DROP REPEAT ;

WORDLIST CONSTANT VCOMP
CREATE V-NDBUF 64 ALLOT
\ Имя локала/локального макроса/локального слова не должно совпадать со словами словарей.
: V-NAME-DICT? { a u -- f }
  u 0= IF FALSE EXIT THEN
  a u VCOMP SEARCH-WORDLIST IF DROP TRUE EXIT THEN
  a u FORTH-WORDLIST SEARCH-WORDLIST IF DROP TRUE EXIT THEN
  a u GET-CURRENT SEARCH-WORDLIST IF DROP TRUE EXIT THEN
  u 64 > IF FALSE EXIT THEN
  u 0 ?DO a I + C@ DUP [CHAR] a [CHAR] z 1+ WITHIN IF 32 - THEN V-NDBUF I + C! LOOP
  V-NDBUF u VCOMP SEARCH-WORDLIST IF DROP TRUE EXIT THEN
  V-NDBUF u FORTH-WORDLIST SEARCH-WORDLIST IF DROP TRUE EXIT THEN
  V-NDBUF u GET-CURRENT SEARCH-WORDLIST IF DROP TRUE EXIT THEN
  FALSE ;

\ Объявление локальных в стиле NTF:  {: a b | t :}
\   a b - аргументы (берутся со стека данных прологом),
\   |   - разделитель, t - временные локальные (тоже в кадре).
\ После -- имена не считаются локальными (это выходы, только для глаз).
\ Синтаксис { a b -- c } намеренно НЕ поддерживается: это родной
\ locals SP-Forth, и перехватывать его v:-компилятор не должен.
: V-{ ( a u -- )
  HERE V-BSTART @ <> IF S" v: locals must be declared at the start of the body" TYPE CR ABORT THEN
  DUP V-TERML ! V-TERM SWAP MOVE
  V-INBODY @ 0<> V-TDONE @ 0= AND V-MB !
  0 V-LDONE ! 0 V-LAFT ! 0 V-LAT ! 0 V-NBINDN !
  BEGIN V-LDONE @ 0= WHILE
    V-WORD DUP 0= IF 2DROP S" v: missing :} in local declaration" TYPE CR ABORT THEN
    2DUP V-TERM V-TERML @ COMPARE 0= IF 2DROP 1 V-LDONE ! ELSE
      2DUP S" --" COMPARE 0= IF 2DROP 1 V-LAFT ! ELSE
        2DUP S" |" COMPARE 0= IF 2DROP 1 V-LAT ! ELSE
          V-LAFT @ 0= IF
            2DUP S" [" COMPARE 0= IF
              2DROP
              V-LAT @ 0= IF S" v: local array only after |" TYPE CR ABORT THEN
              V-WORD DUP 0= IF 2DROP S" v: local array size required" TYPE CR ABORT THEN
              V>NUMBER 0= IF S" v: local array size must be a number" TYPE CR ABORT THEN
              DUP 0 > 0= IF DROP S" v: local array size must be > 0" TYPE CR ABORT THEN
              3 + 4 / V-ASZ !
              V-WORD 2DUP S" ]" COMPARE 0= IF 2DROP ELSE
                2DROP S" v: ] expected after local array size" TYPE CR ABORT
              THEN
              V-WORD DUP 0= IF 2DROP S" v: local array name required" TYPE CR ABORT THEN
              2DUP V-NAME-DICT? IF S" v: local variable name conflicts with dictionary word" V-ERR THEN
              2DUP V-LOCAL-INDEX DUP 0< 0= IF
                DROP S" v: local variable already declared: " TYPE TYPE CR ABORT
              THEN DROP
              V-LOCN @ V-LOCMAX < 0= IF S" v: too many locals" TYPE CR ABORT THEN
              DUP 31 MIN V-LOCN @ CELLS V-LNU + !
              V-LOCN @ V-LNLEN * V-LNM + SWAP 31 MIN MOVE
              V-ASZ @ V-LOCN @ CELLS V-LSZ + !
              1 V-LOCN +!
            ELSE
              \ {: имя :} всегда объявляет новую локаль; повтор имени - ошибка,
              \ чтобы нельзя было спутать объявление с модификацией (для изменения есть to).
              2DUP V-NAME-DICT? IF S" v: local variable name conflicts with dictionary word" V-ERR THEN
              2DUP V-LOCAL-INDEX DUP 0< 0= IF
                DROP S" v: local variable already declared: " TYPE TYPE CR ABORT
              THEN DROP
              V-LOCN @ V-LOCMAX < 0= IF S" v: too many locals" TYPE CR ABORT THEN
              DUP 31 MIN V-LOCN @ CELLS V-LNU + !
              V-LOCN @ V-LNLEN * V-LNM + SWAP 31 MIN MOVE
              0 V-LOCN @ CELLS V-LSZ + !
              V-LAT @ 0= IF
                V-MB @ V-BTOK @ AND IF
                  V-LOCN @ V-NBINDN @ CELLS V-NBIND + !
                  1 V-NBINDN +!
                ELSE
                  1 V-NARG +!
                THEN
              THEN
              1 V-LOCN +!
            THEN
          ELSE 2DROP THEN
        THEN
      THEN
    THEN
  REPEAT
  V-LOCN @ V-N !
  V-ARRANGE
  V-AA @ 0 > IF 1 V-FRAME ! THEN
  V-MB @ IF
    1 V-MDEC !
    V-NBINDN @ IF V-BINDHOOK @ ?DUP IF EXECUTE THEN THEN
  THEN ;

\ ---------------------------------------------------------------------
\ 12. Разбор тела v:
\ ---------------------------------------------------------------------

: V-ORD-PUSH ( -- )
  V-ORDOPEN @ IF EXIT THEN
  GET-ORDER
  DUP V-ORDN !
  >R
  R@ 0 ?DO V-ORDN @ 1- I - CELLS V-ORDER + ! LOOP
  V-ORDN @ 0 ?DO V-ORDN @ 1- I - CELLS V-ORDER + @ LOOP
  VCOMP
  V-ORDN @ 1+
  SET-ORDER
  R> DROP
  1 V-ORDOPEN ! ;

: V-ORD-POP ( -- )
  V-ORDOPEN @ 0= IF EXIT THEN
  V-ORDN @ 0 ?DO V-ORDN @ 1- I - CELLS V-ORDER + @ LOOP
  V-ORDN @
  SET-ORDER
  0 V-ORDOPEN ! ;

VARIABLE V-CIN VARIABLE V-COUT VARIABLE V-CSEEN

\ Комментарий ( ... ) заодно разбирается как аннотация стек-эффекта:
\   ( a b -- c )   ->  V-CIN=2, V-COUT=1, V-CSEEN=1
\   ( пояснение )  ->  V-CSEEN=0, аннотации нет
: V-SKIP-COMMENT ( -- )
  0 V-CIN ! 0 V-COUT ! 0 V-CSEEN !
  BEGIN BL WORD COUNT DUP 0= IF 2DROP EXIT THEN
    2DUP S" )" COMPARE 0= IF 2DROP EXIT THEN
    2DUP S" --" COMPARE 0= IF 2DROP 1 V-CSEEN ! ELSE
      V-CSEEN @ IF 1 V-COUT +! ELSE 1 V-CIN +! THEN
    THEN
  AGAIN ;

\ Вызов. Известный стек-эффект двигает и модель (V-D), и физический счёт
\ ячеек (V-PH): вызываемое слово реально снимает/толкает ячейки.
: V-CALL-XT ( xt -- )
  V-FLUSH
  DUP V-IO:XT? IF
    DUP VE-INOUT IF            ( xt in out )
      >R V-PH @ SWAP < IF SAVE, THEN R> DROP
    ELSE 2DROP THEN
  THEN
  >R
  R@ VE-INOUT IF
    >R V-D @ SWAP - DUP 0 < IF DROP 0 THEN R> + V-D !
  ELSE 2DROP THEN
  R@ VE-DELTA IF V-PH +! ELSE DROP THEN
  R@ CALL-XT,
  \ Если слово не вернуло значение, EAX держит устаревшую вершину - перечитать её.
  \ Для слов с известным out=0 вершину уже подставило само вызываемое слово.
  R@ VE-INOUT IF NIP 0= ELSE 2DROP 0 THEN
  IF 0 ELSE R@ V-V:XT? 0= THEN
  R> DROP
  IF V-D @ 0 > V-D @ V-PH @ = AND IF EAX<-[EBP], THEN THEN ;


VARIABLE V-SNAPN
CREATE V-SNAPB 492 ALLOT
: V-SNAP-SAVE ( -- )
  V-PH @ V-SNAPB 0 + !
  V-LASTI @ V-SNAPB 4 + !
  V-MODE @ V-SNAPB 8 + !
  V-HOOK @ V-SNAPB 12 + !
  V-NAMELEN @ V-SNAPB 16 + !
  V-SELFXT @ V-SNAPB 20 + !
  V-FRAME @ V-SNAPB 24 + !
  V-E2 @ V-SNAPB 28 + !
  V-E3 @ V-SNAPB 32 + !
  V-EAXA @ V-SNAPB 36 + !
  V-DNH @ V-SNAPB 40 + !
  V-ACC @ V-SNAPB 44 + !
  V-LJ @ V-SNAPB 48 + !
  V-LI @ V-SNAPB 52 + !
  V-ACCX @ V-SNAPB 56 + !
  V-ACFL @ V-SNAPB 60 + !
  V-ACS @ V-SNAPB 64 + !
  V-ACL @ V-SNAPB 68 + !
  V-FLAGPEND @ V-SNAPB 72 + !
  V-FLAGCC @ V-SNAPB 76 + !
  V-LASTMUL @ V-SNAPB 80 + !
  V-NF-ON @ V-SNAPB 84 + !
  V-NARG @ V-SNAPB 88 + !
  V-CAPOK @ V-SNAPB 92 + !
  V-PROSKIP @ V-SNAPB 96 + !
  V-BFROM @ V-SNAPB 100 + !
  V-BP @ V-SNAPB 104 + !
  V-BK @ V-SNAPB 108 + !
  V-CK @ V-SNAPB 112 + !
  V-SEEDL @ V-SNAPB 116 + !
  V-ORDN @ V-SNAPB 120 + !
  V-ORDOPEN @ V-SNAPB 124 + !
  V-NFD @ V-SNAPB 128 + !
  V-NFL @ V-SNAPB 132 + !
  V-NFP @ V-SNAPB 136 + !
  V-NF-SKIP @ V-SNAPB 140 + !
  V-D @ V-SNAPB 144 + !
  V-VIRT @ V-SNAPB 148 + !
  V-TOPV @ V-SNAPB 152 + !
  V-N @ V-SNAPB 156 + !
  V-LWSH @ V-SNAPB 160 + !
  V-LWFR @ V-SNAPB 164 + !
  V-LWSAVN @ V-SNAPB 168 + !
  V-LWIN @ V-SNAPB 172 + !
  V-LWCUR @ V-SNAPB 176 + !
  V-ION @ V-SNAPB 180 + !
  V-VXN @ V-SNAPB 184 + !
  V-DN @ V-SNAPB 188 + !
  V-LK @ V-SNAPB 192 + !
  V-DNO @ V-SNAPB 196 + !
  V-DNE @ V-SNAPB 200 + !
  V-CD @ V-SNAPB 204 + !
  V-DYN @ V-SNAPB 208 + !
  V-TREG @ V-SNAPB 212 + !
  V-CURSLOT @ V-SNAPB 216 + !
  V-OFF @ V-SNAPB 220 + !
  V-VSN @ V-SNAPB 224 + !
  V-VSTK @ V-SNAPB 228 + !
  V-TS @ V-SNAPB 232 + !
  V-LK2 @ V-SNAPB 236 + !
  V-LASTLOC @ V-SNAPB 240 + !
  V-RN @ V-SNAPB 244 + !
  V-VIRTD @ V-SNAPB 248 + !
  V-LN @ V-SNAPB 252 + !
  V-LNC @ V-SNAPB 256 + !
  V-LDEPTH @ V-SNAPB 260 + !
  V-LOF @ V-SNAPB 264 + !
  V-EN2 @ V-SNAPB 268 + !
  V-QD @ V-SNAPB 272 + !
  V-FPU-OPS @ V-SNAPB 276 + !
  V-LFP @ V-SNAPB 280 + !
  V-MIX @ V-SNAPB 284 + !
  V-MNI @ V-SNAPB 288 + !
  V-MJ @ V-SNAPB 292 + !
  V-FPRES @ V-SNAPB 296 + !
  V-LTOPV @ V-SNAPB 300 + !
  V-DUPTOP @ V-SNAPB 304 + !
  V-JN @ V-SNAPB 308 + !
  V-DEAD @ V-SNAPB 312 + !
  V-BN @ V-SNAPB 316 + !
  V-WN @ V-SNAPB 320 + !
  V-LVN @ V-SNAPB 324 + !
  V-QDO @ V-SNAPB 328 + !
  V-LLX @ V-SNAPB 332 + !
  V-JBT @ V-SNAPB 336 + !
  V-JBC @ V-SNAPB 340 + !
  V-PL1 @ V-SNAPB 344 + !
  V-PL2 @ V-SNAPB 348 + !
  V-EN @ V-SNAPB 352 + !
  V-END @ V-SNAPB 356 + !
  V-LOCN @ V-SNAPB 360 + !
  V-BSTART @ V-SNAPB 364 + !
  V-LDONE @ V-SNAPB 368 + !
  V-TERML @ V-SNAPB 372 + !
  V-LAFT @ V-SNAPB 376 + !
  V-LAT @ V-SNAPB 380 + !
  V-LA2 @ V-SNAPB 384 + !
  V-LU2 @ V-SNAPB 388 + !
  V-MDEC @ V-SNAPB 392 + !
  V-BTOK @ V-SNAPB 396 + !
  V-MB @ V-SNAPB 400 + !
  V-NBINDN @ V-SNAPB 404 + !
  V-BINDHOOK @ V-SNAPB 408 + !
  V-INFIX-HOOK @ V-SNAPB 412 + !
  V-TDONE @ V-SNAPB 416 + !
  V-INBODY @ V-SNAPB 420 + !
  V-PURE @ V-SNAPB 424 + !
  V-RSN @ V-SNAPB 428 + !
  V-RSN2 @ V-SNAPB 432 + !
  V-ROP @ V-SNAPB 436 + !
  V-RUSE @ V-SNAPB 440 + !
  V-FOP @ V-SNAPB 444 + !
  V-FOFF @ V-SNAPB 448 + !
  V-PRS2 @ V-SNAPB 452 + !
  V-LI2 @ V-SNAPB 456 + !
  V-NA @ V-SNAPB 460 + !
  V-NU @ V-SNAPB 464 + !
  V-NS @ V-SNAPB 468 + !
  V-CIN @ V-SNAPB 472 + !
  V-COUT @ V-SNAPB 476 + !
  V-CSEEN @ V-SNAPB 480 + !
  V-KN @ V-SNAPB 484 + !
  V-SPN @ V-SNAPB 488 + !
;
: V-SNAP-LOAD ( -- )
  V-SNAPB 0 + @ V-PH !
  V-SNAPB 4 + @ V-LASTI !
  V-SNAPB 8 + @ V-MODE !
  V-SNAPB 12 + @ V-HOOK !
  V-SNAPB 16 + @ V-NAMELEN !
  V-SNAPB 20 + @ V-SELFXT !
  V-SNAPB 24 + @ V-FRAME !
  V-SNAPB 28 + @ V-E2 !
  V-SNAPB 32 + @ V-E3 !
  V-SNAPB 36 + @ V-EAXA !
  V-SNAPB 40 + @ V-DNH !
  V-SNAPB 44 + @ V-ACC !
  V-SNAPB 48 + @ V-LJ !
  V-SNAPB 52 + @ V-LI !
  V-SNAPB 56 + @ V-ACCX !
  V-SNAPB 60 + @ V-ACFL !
  V-SNAPB 64 + @ V-ACS !
  V-SNAPB 68 + @ V-ACL !
  V-SNAPB 72 + @ V-FLAGPEND !
  V-SNAPB 76 + @ V-FLAGCC !
  V-SNAPB 80 + @ V-LASTMUL !
  V-SNAPB 84 + @ V-NF-ON !
  V-SNAPB 88 + @ V-NARG !
  V-SNAPB 92 + @ V-CAPOK !
  V-SNAPB 96 + @ V-PROSKIP !
  V-SNAPB 100 + @ V-BFROM !
  V-SNAPB 104 + @ V-BP !
  V-SNAPB 108 + @ V-BK !
  V-SNAPB 112 + @ V-CK !
  V-SNAPB 116 + @ V-SEEDL !
  V-SNAPB 120 + @ V-ORDN !
  V-SNAPB 124 + @ V-ORDOPEN !
  V-SNAPB 128 + @ V-NFD !
  V-SNAPB 132 + @ V-NFL !
  V-SNAPB 136 + @ V-NFP !
  V-SNAPB 140 + @ V-NF-SKIP !
  V-SNAPB 144 + @ V-D !
  V-SNAPB 148 + @ V-VIRT !
  V-SNAPB 152 + @ V-TOPV !
  V-SNAPB 156 + @ V-N !
  V-SNAPB 160 + @ V-LWSH !
  V-SNAPB 164 + @ V-LWFR !
  V-SNAPB 168 + @ V-LWSAVN !
  V-SNAPB 172 + @ V-LWIN !
  V-SNAPB 176 + @ V-LWCUR !
  V-SNAPB 180 + @ V-ION !
  V-SNAPB 184 + @ V-VXN !
  V-SNAPB 188 + @ V-DN !
  V-SNAPB 192 + @ V-LK !
  V-SNAPB 196 + @ V-DNO !
  V-SNAPB 200 + @ V-DNE !
  V-SNAPB 204 + @ V-CD !
  V-SNAPB 208 + @ V-DYN !
  V-SNAPB 212 + @ V-TREG !
  V-SNAPB 216 + @ V-CURSLOT !
  V-SNAPB 220 + @ V-OFF !
  V-SNAPB 224 + @ V-VSN !
  V-SNAPB 228 + @ V-VSTK !
  V-SNAPB 232 + @ V-TS !
  V-SNAPB 236 + @ V-LK2 !
  V-SNAPB 240 + @ V-LASTLOC !
  V-SNAPB 244 + @ V-RN !
  V-SNAPB 248 + @ V-VIRTD !
  V-SNAPB 252 + @ V-LN !
  V-SNAPB 256 + @ V-LNC !
  V-SNAPB 260 + @ V-LDEPTH !
  V-SNAPB 264 + @ V-LOF !
  V-SNAPB 268 + @ V-EN2 !
  V-SNAPB 272 + @ V-QD !
  V-SNAPB 276 + @ V-FPU-OPS !
  V-SNAPB 280 + @ V-LFP !
  V-SNAPB 284 + @ V-MIX !
  V-SNAPB 288 + @ V-MNI !
  V-SNAPB 292 + @ V-MJ !
  V-SNAPB 296 + @ V-FPRES !
  V-SNAPB 300 + @ V-LTOPV !
  V-SNAPB 304 + @ V-DUPTOP !
  V-SNAPB 308 + @ V-JN !
  V-SNAPB 312 + @ V-DEAD !
  V-SNAPB 316 + @ V-BN !
  V-SNAPB 320 + @ V-WN !
  V-SNAPB 324 + @ V-LVN !
  V-SNAPB 328 + @ V-QDO !
  V-SNAPB 332 + @ V-LLX !
  V-SNAPB 336 + @ V-JBT !
  V-SNAPB 340 + @ V-JBC !
  V-SNAPB 344 + @ V-PL1 !
  V-SNAPB 348 + @ V-PL2 !
  V-SNAPB 352 + @ V-EN !
  V-SNAPB 356 + @ V-END !
  V-SNAPB 360 + @ V-LOCN !
  V-SNAPB 364 + @ V-BSTART !
  V-SNAPB 368 + @ V-LDONE !
  V-SNAPB 372 + @ V-TERML !
  V-SNAPB 376 + @ V-LAFT !
  V-SNAPB 380 + @ V-LAT !
  V-SNAPB 384 + @ V-LA2 !
  V-SNAPB 388 + @ V-LU2 !
  V-SNAPB 392 + @ V-MDEC !
  V-SNAPB 396 + @ V-BTOK !
  V-SNAPB 400 + @ V-MB !
  V-SNAPB 404 + @ V-NBINDN !
  V-SNAPB 408 + @ V-BINDHOOK !
  V-SNAPB 412 + @ V-INFIX-HOOK !
  V-SNAPB 416 + @ V-TDONE !
  V-SNAPB 420 + @ V-INBODY !
  V-SNAPB 424 + @ V-PURE !
  V-SNAPB 428 + @ V-RSN !
  V-SNAPB 432 + @ V-RSN2 !
  V-SNAPB 436 + @ V-ROP !
  V-SNAPB 440 + @ V-RUSE !
  V-SNAPB 444 + @ V-FOP !
  V-SNAPB 448 + @ V-FOFF !
  V-SNAPB 452 + @ V-PRS2 !
  V-SNAPB 456 + @ V-LI2 !
  V-SNAPB 460 + @ V-NA !
  V-SNAPB 464 + @ V-NU !
  V-SNAPB 468 + @ V-NS !
  V-SNAPB 472 + @ V-CIN !
  V-SNAPB 476 + @ V-COUT !
  V-SNAPB 480 + @ V-CSEEN !
  V-SNAPB 484 + @ V-KN !
  V-SNAPB 488 + @ V-SPN !
;

\ Рекурсивный вызов самого слова (recurse / само-имя). Таблица VE ещё не
\ содержит это слово. Если есть разметка ( ... -- ... ), берём эффект из неё.
\ Иначе эффект выводится из состояния модели в точке вызова:
\   in = V-D (сколько ячеек модель даёт рекурсии),
\   out = V-RECOUT (подбирается пробным проходом тела в V-BODY-COMPILE).
VARIABLE V-RSIN
VARIABLE V-RSOUT
VARIABLE V-RECOUT
VARIABLE V-RECF
VARIABLE V-CANDI
VARIABLE V-DONE
CREATE V-CANDS 6 CELLS ALLOT
1 V-CANDS !  0 V-CANDS CELL+ !  2 V-CANDS 2 CELLS + !  3 V-CANDS 3 CELLS + !  4 V-CANDS 4 CELLS + !  5 V-CANDS 5 CELLS + !

: V-CALL-SELF ( -- )
  V-FLUSH
  V-CSEEN @ IF
    V-CIN @ V-RSIN !
    V-COUT @ V-RSOUT !
  ELSE
    V-D @ V-RSIN !
    V-RECOUT @ V-RSOUT !
    1 V-RECF !
  THEN
  V-D @ V-RSIN @ - DUP 0 < IF DROP 0 THEN V-RSOUT @ + V-D !
  V-RSOUT @ V-RSIN @ - V-PH +!
  V-PH @ 0 < IF 0 V-PH ! THEN
  V-SELFXT @ CALL-XT,
  V-RSOUT @ 0= IF
    V-D @ 0 > V-D @ V-PH @ = AND IF EAX<-[EBP], THEN
  THEN ;

\ Поиск по имени в верхнем регистре (f+ -> F+, fdup -> FDUP).
CREATE V-UPCASE 64 ALLOT
: V-UP-XT? ( a u -- xt|0 )
  DUP 64 > IF 2DROP 0 EXIT THEN
  DUP >R V-UPCASE SWAP MOVE
  R@ 0 ?DO
    V-UPCASE I + C@ DUP [CHAR] a [CHAR] z 1+ WITHIN IF 32 - THEN V-UPCASE I + C!
  LOOP
  V-UPCASE R> FORTH-WORDLIST SEARCH-WORDLIST
  ?DUP IF DROP EXIT THEN 0 ;

: V-XT-OF ( a u -- xt|0 )
  V-HOOK @ IF
    2DUP V-NAME V-NAMELEN @ COMPARE 0= IF 2DROP V-SELFXT @ EXIT THEN
  THEN
  2DUP FORTH-WORDLIST SEARCH-WORDLIST ?DUP IF DROP NIP NIP EXIT THEN
  2DUP GET-CURRENT SEARCH-WORDLIST ?DUP IF DROP NIP NIP EXIT THEN
  V-UP-XT? ?DUP IF EXIT THEN
  0 ;

: V-ADDR ( "имя" -- ) BL WORD COUNT V-XT-OF ?DUP 0= IF S" addr: word not found" TYPE CR ABORT THEN >BODY V-PUSH-CONST ;
: V-VAL  ( "имя" -- ) BL WORD COUNT V-XT-OF ?DUP 0= IF S" val: word not found" TYPE CR ABORT THEN >BODY @ V-PUSH-CONST ;

VARIABLE V-TA VARIABLE V-TN

\ Внутри v: имена берутся ТОЛЬКО из словаря VCOMP (плюс локальные и
\ ранее определённые v:-слова). Фортовские слова не подставляются:
\ + в v: - это V-ADD, а не фортовское +.
\ f: 1 = *, 0 = +, -1 = не свёртка
: V-FUSED? ( a u -- f )
  2DUP S" *" COMPARE 0= IF 2DROP 1 EXIT THEN
  2DUP S" +" COMPARE 0= IF 2DROP 0 EXIT THEN 2DROP -1 ;

\ Свернуть отложенную копию вершины: два одинаковых значения -> одно.
\ Без кадра: пара x x op сворачивается в op EAX,<дом локальной>.
: V-DN-FOLD ( f -- )
  V-FRAME @ 0= IF
    1 = IF
      V-DNH @ 2 = IF IMUL-EAX-REG2,
      ELSE V-DNH @ 1 = IF IMUL-EAX-[EBP], ELSE IMUL-EAX-EAX, THEN THEN
    ELSE
      V-DNH @ 2 = IF ADD-EAX-REG2,
      ELSE V-DNH @ 1 = IF ADD-EAX-[EBP], ELSE ADD-EAX-EAX, THEN THEN
    THEN
    0 V-DN !
    V-DNH @ 0= IF -1 V+ THEN
    EXIT
  THEN
  1 = IF IMUL-EAX-EAX, ELSE ADD-EAX-EAX, THEN 0 V-DN ! V-DNH @ 0= IF -1 V+ THEN ;


\ Скан-время: решение о кадре. Глубина окна EAX/EDX считается по
\ стек-эффекту токенов; неизвестные слова (вызовы) требуют кадра.
: V-NF-INC? ( -- f )
  V-NFD @ V-NARG @ 2 > IF 4 ELSE 2 THEN < IF 1 V-NFD +! -1 ELSE 0 THEN ;
: V-NF-DEC ( -- ) V-NFD @ 0 > IF -1 V-NFD +! THEN ;

\ Операции, для которых безкадровый вариант не перенесён.
: V-NF-BAD? ( a u -- f )
  DUP 0= IF 2DROP 0 EXIT THEN
  2DUP S" swap"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" rot"   COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" tuck"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 2dup"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" drop"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" ?dup"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" exit"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DROP 0 ;

\ Слово с известным VE-эффектом: для скана кадра считаем его известным
\ и сдвигаем окно EAX/EDX по in/out. Иначе FP-вызовы заставляют кадр,
\ хотя безкадровый путь для них годится так же, как для обычных вызовов.

: V-NF-TOK? ( a u -- f )
  DUP 0= IF 2DROP -1 EXIT THEN
  V-NF-SKIP @ IF 0 V-NF-SKIP ! 2DROP -1 EXIT THEN
  2DUP V-NF-BAD? IF 2DROP 0 EXIT THEN
  2DUP S" +" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" -" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" *" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" /" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" mod" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" min" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" max" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" umin" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" umax" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" and" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" or" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" xor" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" =" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" <>" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" <" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" >" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" <=" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" >=" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" u<" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" u>" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" u<=" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" u>=" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" negate" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" abs" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" invert" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 1+" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 1-" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 2*" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 2/" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" dup" COMPARE 0= IF 2DROP V-NF-INC? EXIT THEN
  2DUP S" over" COMPARE 0= IF 2DROP V-NF-INC? EXIT THEN
  2DUP S" nip" COMPARE 0= IF 2DROP V-NF-DEC -1 EXIT THEN
  2DUP S" 2drop" COMPARE 0= IF 2DROP V-NF-DEC V-NF-DEC -1 EXIT THEN
  2DUP S" to" COMPARE 0= IF 2DROP V-NF-DEC -1 V-NF-SKIP ! -1 EXIT THEN
  2DUP V>NUMBER IF 2DROP DROP V-NF-INC? EXIT ELSE DROP THEN
  2DUP V-LOCAL-INDEX DUP 0< IF DROP 2DROP 0 EXIT THEN
  DUP V-ARRAY? IF DROP 2DROP 0 EXIT THEN
  NIP NIP DROP V-NF-INC? EXIT
  2DROP 0 ;

: V-SIMPLE? ( a u -- f )
  DUP 0= IF 2DROP 0 EXIT THEN
  2DUP S" +" COMPARE 0= IF 2DROP 1 EXIT THEN
  2DUP S" *" COMPARE 0= IF 2DROP 1 EXIT THEN
  2DUP V-LOCAL-INDEX 0< 0= IF 2DROP 1 EXIT THEN
  2DROP 0 ;

: V-PURE-SCAN? ( a u -- f )
  DUP 0= IF 2DROP 0 EXIT THEN
  2DUP S" +" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" -" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" *" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" /" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" mod" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 2*" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" 2/" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" to" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP V>NUMBER IF >R 2DROP R> DROP -1 EXIT ELSE DROP THEN
  2DUP V-LOCAL-INDEX DUP 0< IF DROP 2DROP 0 EXIT THEN
  DUP V-ARRAY? IF DROP 2DROP 0 EXIT THEN
  NIP NIP DROP -1 EXIT
  2DROP 0 ;

: V-PURE-TOK? ( a u -- f )
  DUP 0= IF 2DROP 0 EXIT THEN
  2DUP S" to" COMPARE 0= IF 2DROP
    BL WORD COUNT V-LOCAL-INDEX DUP 0< IF DROP S" v: to: local variable not found" TYPE CR ABORT THEN
    V-PURE-ASSIGN -1 EXIT THEN
  2DUP S" +" COMPARE 0= IF 2DROP 0 V-PURE-ALU -1 EXIT THEN
  2DUP S" -" COMPARE 0= IF 2DROP 1 V-PURE-ALU -1 EXIT THEN
  2DUP S" *" COMPARE 0= IF 2DROP 2 V-PURE-ALU -1 EXIT THEN
  2DUP S" /" COMPARE 0= IF 2DROP 3 V-PURE-ALU -1 EXIT THEN
  2DUP S" mod" COMPARE 0= IF 2DROP 4 V-PURE-ALU -1 EXIT THEN
  2DUP S" 2*" COMPARE 0= IF 2DROP V-PURE-2STAR -1 EXIT THEN
  2DUP S" 2/" COMPARE 0= IF 2DROP V-PURE-2SLASH -1 EXIT THEN
  2DUP V>NUMBER IF >R 2DROP R> V-PURE-CONST -1 EXIT ELSE DROP THEN
  2DUP V-LOCAL-INDEX DUP 0< IF DROP 2DROP 0 EXIT THEN
  DUP V-ARRAY? IF DROP 2DROP 0 EXIT THEN
  NIP NIP V-PURE-LOCAL -1 EXIT
  2DROP 0 ;

\ ---------------------------------------------------------------------
\ 11.4. Локальные слова: name( ... ) внутри определения.
\ Временный словарь слова: имя -> xt, dD, dPH (стек-эффект).
\ Код локального слова лежит за JMP в теле слова, вызов - CALL xt.
\ ---------------------------------------------------------------------
16 CONSTANT V-LWMAX
VARIABLE V-LWN
VARIABLE V-LWJMP
VARIABLE V-LWXT
VARIABLE V-LWNAMELEN
CREATE V-LWNAMES V-LWMAX 64 * ALLOT
CREATE V-LWLENS  V-LWMAX CELLS ALLOT
CREATE V-LWXTS   V-LWMAX CELLS ALLOT
CREATE V-LWDDS   V-LWMAX CELLS ALLOT
CREATE V-LWDPS   V-LWMAX CELLS ALLOT
CREATE V-LWLOC   V-LWMAX CELLS ALLOT   \ 1 = фрагмент читает локали внешнего слова
VARIABLE V-LWFI                        \ индекс найденного локального слова

\ Поиск в словаре локальных слов текущего определения.
\ Промах оставляет ( a u ) на стеке - для V-DISPATCH.
: V-LW-FIND ( a u -- dD dPH xt f | a u f )
  V-LWN @ 0 ?DO
    2DUP I CELLS V-LWLENS + @ I 64 * V-LWNAMES + SWAP COMPARE 0= IF
      2DROP
      I V-LWFI !
      I CELLS V-LWDDS + @
      I CELLS V-LWDPS + @
      I CELLS V-LWXTS + @
      TRUE UNLOOP EXIT
    THEN
  LOOP
  FALSE ;

\ Токен вида name( (имя плюс открывающая скобка).
: V-LW-OPEN? ( a u -- f )
  DUP 2 < IF 2DROP 0 EXIT THEN
  2DUP + 1- C@ [CHAR] ( = >R 2DROP R> ;

\ Материализация отложенных значений перед CALL локального слова.
\ V-E2=1: ECX хранит предыдущую вершину, EAX - новую (локальную).
\ Поэтому ECX толкаем как ячейку, EAX остаётся вершиной.
: V-LW-PUSH-ECX, ( -- ) 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x4D C, 0x00 C, 1 V-PH +! ;
: V-LW-PUSH-EDX, ( -- ) 0x8D C, 0x6D C, 0xFC C, 0x89 C, 0x55 C, 0x00 C, 1 V-PH +! ;

: V-LW-FLUSH ( -- )
  V-VIRT-RESOLVE
  V-DN-RESOLVE
  V-E2 @ 1 = IF V-LW-PUSH-ECX, 0 V-E2 ! 0 V-ACC ! THEN
  V-E2 @ 2 = IF V-LW-PUSH-ECX, V-LW-PUSH-EDX, 0 V-E2 ! 0 V-ACC ! THEN
  V-FLAG-RESOLVE ;
\ Вызов локального слова: база кадра передаётся стеком (PUSH ESP из тела / PUSH [ESP+4] из фрагмента).
: V-LW-CALL, ( xt -- )
  V-LWIN @ IF 0xFF C, 0x74 C, 0x24 C, 0x04 C, ELSE 0x54 C, THEN
  CALL-XT,
  0x83 C, 0xC4 C, 0x04 C, ;

\ Плавающая точка: литерал компилируется как FLD TBYTE из пула (x87).
[UNDEFINED] >FLOAT [IF]
: V-FLIT? ( a u -- a u f ) FALSE ;
[ELSE]
CREATE V-FLITBUF 4096 ALLOT
VARIABLE V-FLITP
0 V-FLITP !
: V-FLOAT-TOK? ( a u -- f )
  DUP 0= IF 2DROP 0 EXIT THEN
  0 ?DO
    DUP I + C@
    DUP [CHAR] . = IF DROP UNLOOP DROP -1 EXIT THEN
    DUP [CHAR] e = IF DROP UNLOOP DROP -1 EXIT THEN
    [CHAR] E = IF UNLOOP DROP -1 EXIT THEN
  LOOP DROP 0 ;
: V-FLIT? ( a u -- a u f )
  2DUP V-FLOAT-TOK? IF
    2DUP >FLOAT IF
      V-FLITP @ V-FLITBUF + DUP >R
      SF!                       \ время компиляции: 4-байтное значение в пул
      R@ V-FLITBUF - 4 + V-FLITP !
      V-LFP @ IF
        R> 0xD9 C, 0x05 C, ,    \ {f: литерал прямо на FPU (FLD dword [пул])
        TRUE
      ELSE
        R> @                    \ биты как целое
        V-PH @ V-D @ < IF SAVE, THEN \ материализовать отложенную вершину
        0x8D C, 0x6D C, 0xFC C, \ LEA EBP,[EBP-4]
        0xB8 C, ,               \ MOV EAX,<биты>
        0x89 C, 0x45 C, 0x00 C, \ MOV [EBP],EAX
        1 V+ 1 V-PH +!
        TRUE
      THEN
    ELSE FALSE THEN
  ELSE FALSE THEN ;
[THEN]
CREATE V-FPTAB 32 3 * CELLS ALLOT
VARIABLE V-FPTN
0 V-FPTN !
\ Сравнение имени с таблицей без учёта регистра: COMPARE регистрозависим,
\ а в теле v: пишут и "f<", и "F<". Регистронезависимость - как у FIND.
VARIABLE V-FMA
VARIABLE V-FMB
: V-FP-MATCH ( a1 u1 a2 u2 -- f )
  V-FMB ! V-FMA !
  DUP V-FMB @ <> IF 2DROP FALSE EXIT THEN
  V-FMB !
  TRUE
  V-FMB @ 0 ?DO
    OVER I + C@ DUP [CHAR] a [CHAR] z 1+ WITHIN IF 32 - THEN
    V-FMA @ I + C@ DUP [CHAR] a [CHAR] z 1+ WITHIN IF 32 - THEN
    = AND
  LOOP
  NIP ;

: V-ICASE= { a1 u1 a2 u2 }
  u1 u2 <> IF FALSE EXIT THEN
  TRUE
  u1 0 ?DO
    a1 I + C@ DUP [CHAR] a [CHAR] z 1+ WITHIN IF 32 - THEN
    a2 I + C@ DUP [CHAR] a [CHAR] z 1+ WITHIN IF 32 - THEN
    = AND
  LOOP ;

: V-DISPATCH ( a u -- )
  V-PURE @ IF 2DUP V-PURE-TOK? IF 2DROP EXIT THEN THEN
  V-LK @ V-LK2 !  -1 V-LK !
  \ FP-сравнения: поиск по таблице (без EXECUTE в цикле разбора)
  V-FPTN @ 0 ?DO
    2DUP V-FPTAB I 3 * CELLS + 2 CELLS + @
    V-FPTAB I 3 * CELLS + CELL+ @
    V-FP-MATCH IF 2DROP V-FPTAB I 3 * CELLS + @ UNLOOP EXECUTE EXIT THEN
  LOOP
  V-FLIT? IF 2DROP EXIT THEN
  2DUP S" RECURSE" COMPARE 0= V-HOOK @ AND IF 2DROP V-CALL-SELF EXIT THEN
  2DUP S" recurse" COMPARE 0= V-HOOK @ AND IF 2DROP V-CALL-SELF EXIT THEN
  2DUP S" recloc" COMPARE 0= IF
    V-LWIN @ V-LWN @ 0 > AND IF
      2DROP V-LWN @ 1- CELLS V-LWXTS + @ V-LW-CALL, EXIT
    ELSE
      S" v: recloc only inside local word" TYPE CR ABORT
    THEN
  THEN
  2DUP S" RECLOC" COMPARE 0= IF
    V-LWIN @ V-LWN @ 0 > AND IF
      2DROP V-LWN @ 1- CELLS V-LWXTS + @ V-LW-CALL, EXIT
    ELSE
      S" v: recloc only inside local word" TYPE CR ABORT
    THEN
  THEN
  V-DN @ IF
    2DUP V-FUSED? DUP 0 < IF DROP V-DN-RESOLVE
    ELSE V-DN-FOLD 2DROP EXIT THEN
  THEN
  2DUP V-LOCAL-INDEX DUP -1 <> IF V-LOCAL@ 2DROP EXIT THEN DROP
  2DUP V>NUMBER IF V-PUSH-CONST 2DROP EXIT THEN DROP
  2DUP S" i" COMPARE 0= 0= IF 0 V-LASTI ! THEN 2DUP S" j" COMPARE 0= 0= IF 2DUP S" +" COMPARE 0= 0= IF 0 V-LJ ! THEN THEN 2DUP S" i" COMPARE 0= 0= IF 2DUP S" +" COMPARE 0= 0= IF 0 V-LI ! THEN THEN
  2DUP VCOMP SEARCH-WORDLIST ?DUP IF DROP EXECUTE 2DROP EXIT THEN
  2DUP V-XT-OF ?DUP IF
    DUP V-SELFXT @ = V-HOOK @ AND IF DROP V-CALL-SELF 2DROP EXIT THEN
    DUP VE-DELTA IF DROP V-CALL-XT 2DROP EXIT THEN
    DROP DROP
    V-QUIET @ IF 2DROP -1 THROW THEN
    S" v: not a vcompiler dictionary word: " TYPE TYPE CR ABORT
  THEN
  2DUP V-LW-FIND IF
    V-LWFI @ CELLS V-LWLOC + @ IF V-FLUSH V-D @ V-PH @ > IF SAVE, THEN THEN
    V-LW-FLUSH
    V-LW-CALL,
    SWAP V-D +! V-PH +! 2DROP EXIT THEN
  2DROP
  S" v: word not found: " TYPE TYPE CR ABORT ;

\ --- состояние компиляции, сохраняемое на время локального слова ---
VARIABLE V-LWS-D VARIABLE V-LWS-PH VARIABLE V-LWS-FR VARIABLE V-LWS-NA
VARIABLE V-LWS-PU VARIABLE V-LWS-VI VARIABLE V-LWS-DN VARIABLE V-LWS-E2
VARIABLE V-LWS-AC VARIABLE V-LWS-LJ VARIABLE V-LWS-LI VARIABLE V-LWS-AF
VARIABLE V-LWS-AS VARIABLE V-LWS-AL VARIABLE V-LWS-LM VARIABLE V-LWS-LL
VARIABLE V-LWS-E3 VARIABLE V-LWS-DO VARIABLE V-LWS-DH VARIABLE V-LWS-LK
VARIABLE V-LWS-LK2 VARIABLE V-LWS-RN VARIABLE V-LWS-RU VARIABLE V-LWS-CI
VARIABLE V-LWS-CO VARIABLE V-LWS-CS VARIABLE V-LWS-VK VARIABLE V-LWS-VS
VARIABLE V-LWS-TR VARIABLE V-LWS-TS VARIABLE V-LWS-R2 VARIABLE V-LWS-EA
VARIABLE V-LWS-CU
VARIABLE V-LWS-KN
VARIABLE V-LWS-SPN

: V-LW-SAVE ( -- )
  V-D @ V-LWS-D !  V-PH @ V-LWS-PH !  V-FRAME @ V-LWS-FR !
  V-NARG @ V-LWS-NA !  V-PURE @ V-LWS-PU !  V-VIRT @ V-LWS-VI !
  V-DN @ V-LWS-DN !  V-E2 @ V-LWS-E2 !  V-ACC @ V-LWS-AC !
  V-LJ @ V-LWS-LJ !  V-LI @ V-LWS-LI !  V-ACFL @ V-LWS-AF !
  V-ACS @ V-LWS-AS !  V-ACL @ V-LWS-AL !  V-LASTMUL @ V-LWS-LM !
  V-LASTLOC @ V-LWS-LL !  V-E3 @ V-LWS-E3 !  V-DNO @ V-LWS-DO !
  V-DNH @ V-LWS-DH !  V-LK @ V-LWS-LK !  V-LK2 @ V-LWS-LK2 !
  V-RSN @ V-LWS-RN !  V-RUSE @ V-LWS-RU !  V-CIN @ V-LWS-CI !
  V-COUT @ V-LWS-CO !  V-CSEEN @ V-LWS-CS !  V-VSTK @ V-LWS-VK !
  V-VSN @ V-LWS-VS !  V-TREG @ V-LWS-TR !  V-TS @ V-LWS-TS !
  V-RSN2 @ V-LWS-R2 !  V-EAXA @ V-LWS-EA !  V-CURSLOT @ V-LWS-CU !  V-KN @ V-LWS-KN !  V-SPN @ V-LWS-SPN ! ;

: V-LW-RESTORE ( -- )
  V-LWS-D @ V-D !  V-LWS-PH @ V-PH !  V-LWS-FR @ V-FRAME !
  V-LWS-NA @ V-NARG !  V-LWS-PU @ V-PURE !  V-LWS-VI @ V-VIRT !
  V-LWS-DN @ V-DN !  V-LWS-E2 @ V-E2 !  V-LWS-AC @ V-ACC !
  V-LWS-LJ @ V-LJ !  V-LWS-LI @ V-LI !  V-LWS-AF @ V-ACFL !
  V-LWS-AS @ V-ACS !  V-LWS-AL @ V-ACL !  V-LWS-LM @ V-LASTMUL !
  V-LWS-LL @ V-LASTLOC !  V-LWS-E3 @ V-E3 !  V-LWS-DO @ V-DNO !
  V-LWS-DH @ V-DNH !  V-LWS-LK @ V-LK !  V-LWS-LK2 @ V-LK2 !
  V-LWS-RN @ V-RSN !  V-LWS-RU @ V-RUSE !  V-LWS-CI @ V-CIN !
  V-LWS-CO @ V-COUT !  V-LWS-CS @ V-CSEEN !  V-LWS-VK @ V-VSTK !
  V-LWS-VS @ V-VSN !  V-LWS-TR @ V-TREG !  V-LWS-TS @ V-TS !
  V-LWS-R2 @ V-RSN2 !  V-LWS-EA @ V-EAXA !  V-LWS-CU @ V-CURSLOT !  V-LWS-KN @ V-KN !  V-LWS-SPN @ V-SPN ! ;

\ Свежее состояние для тела локального слова: фрагмент стека, без кадра.
: V-LW-RESET ( -- )
  0 V-D ! 0 V-PH ! 0 V-FRAME ! 0 V-NARG ! 0 V-PURE !
  0 V-VIRT ! 0 V-DN ! 0 V-E2 ! 0 V-ACC ! 0 V-LJ ! 0 V-LI !
  0 V-ACFL ! 0 V-ACS ! 0 V-ACL ! 0 V-LASTMUL ! 0 V-LASTLOC !
  0 V-E3 ! 0 V-DNH ! -1 V-DNO ! -1 V-LK ! -1 V-LK2 !
  0 V-RSN ! 0 V-RUSE ! 0 V-CIN ! 0 V-COUT ! 0 V-CSEEN !
  0 V-VSTK ! 0 V-VSN ! 0 V-TREG ! 0 V-TS ! 0 V-RSN2 ! 0 V-EAXA ! -1 V-CURSLOT ! 0 V-KN ! 0 V-SPN ! ;

\ Тело локального слова: токены до ) компилируются как фрагмент стека.
: V-LW-BODY ( -- )
  BEGIN
    BL WORD COUNT DUP 0= IF 2DROP S" v: missing ) in local word" TYPE CR ABORT THEN
    2DUP S" )" COMPARE 0= IF 2DROP EXIT THEN
    2DUP S" (" COMPARE 0= IF 2DROP V-SKIP-COMMENT ELSE
       2DUP V-LW-OPEN? IF 2DROP S" v: nested local word" TYPE CR ABORT THEN
       V-DISPATCH
     THEN
  AGAIN ;

: V-LW-START ( a u -- )
  2DUP 1- V-NAME-DICT? IF S" v: local word name conflicts with dictionary word" V-ERR THEN
  DUP 1- DUP 0= IF 2DROP 2DROP S" v: empty local word name" TYPE CR ABORT THEN
  DUP 63 > IF 2DROP 2DROP S" v: local word name too long" TYPE CR ABORT THEN
  V-LWN @ V-LWMAX < 0= IF 2DROP 2DROP S" v: too many local words" TYPE CR ABORT THEN
  DUP V-LWNAMELEN !
  >R DROP
  V-LWN @ 64 * V-LWNAMES +
  R@ MOVE
  R> DROP
  0 V-LWSH !
  V-FRAME @ V-LWFR !
  V-N @ V-LWSAVN !
  V-FLUSH
  V-LW-SAVE
  JMP-FWD, V-LWJMP !
  HERE V-LWXT !
  \ слот регистрируется до тела: локальное слово может вызвать себя
  V-LWXT @ V-LWN @ CELLS V-LWXTS + !
  V-LWNAMELEN @ V-LWN @ CELLS V-LWLENS + !
  0 V-LWN @ CELLS V-LWDDS + !
  0 V-LWN @ CELLS V-LWDPS + !
  0 V-LWN @ CELLS V-LWLOC + !
  1 V-LWN +!
  V-LW-RESET
  V-LWFR @ V-FRAME !
  V-LWSAVN @ V-N !
  1 V-LWIN ! 0 V-LWCUR !
  V-LW-BODY
  V-FLUSH
  V-D @ V-LWN @ 1- CELLS V-LWDDS + !
  V-PH @ V-LWN @ 1- CELLS V-LWDPS + !
  V-LWCUR @ V-LWN @ 1- CELLS V-LWLOC + !
  0xC3 C,
  V-LWJMP @ ,RESOLVE
  V-LW-RESTORE
  V-LWSAVN @ V-N !
  0 V-LWIN !
  0 V-LWSH !
  V-LWNAMELEN @ V-LWN @ 1- CELLS V-LWLENS + ! ;

CREATE V-TBUF 8192 ALLOT
VARIABLE V-TLEN
VARIABLE V-BRC
VARIABLE V-RSTK
VARIABLE V-CALLK
CREATE V-UPBUF 64 ALLOT
VARIABLE V-KSLEN

: V-TSAVE ( a u -- )
  DUP V-TLEN @ + 8000 > IF 2DROP S" v: body too long" TYPE CR ABORT THEN
  DUP >R  V-TBUF V-TLEN @ +  SWAP MOVE
  R> V-TLEN +!
  32 V-TBUF V-TLEN @ + C!  1 V-TLEN +! ;

\ Синтетические токены привязки аргументов доп. {: :} в теле:
\   varg <имя> - взять ещё аргумент из входного стека (до первого токена тела)
\   to <имя>   - взять значение из стека тела в точке объявления
: V-BIND-EMIT ( -- )
  V-NBINDN @ 0 ?DO
    V-BTOK @ 0= IF S" varg" V-TSAVE ELSE S" to" V-TSAVE THEN
    V-NBINDN @ 1- I - CELLS V-NBIND + @
    DUP V-LNLEN * V-LNM +
    SWAP CELLS V-LNU + @
    V-TSAVE
  LOOP ;
' V-BIND-EMIT V-BINDHOOK !

\ -> имя: одиночный локал по месту в теле (объявление + инициализация)
: V-ARROW ( -- )
  V-WORD DUP 0= IF 2DROP S" v: -> local name required" TYPE CR ABORT THEN
  0 V-LAFT ! 0 V-LAT ! 0 V-NBINDN !
  -1 V-MB !
  2DUP V-NAME-DICT? IF S" v: local variable name conflicts with dictionary word" V-ERR THEN
  2DUP V-LOCAL-INDEX DUP 0< 0= IF
    DROP S" v: local variable already declared: " TYPE TYPE CR ABORT
  THEN DROP
  V-LOCN @ V-LOCMAX < 0= IF S" v: too many locals" TYPE CR ABORT THEN
  DUP 31 MIN V-LOCN @ CELLS V-LNU + !
  V-LOCN @ V-LNLEN * V-LNM + SWAP 31 MIN MOVE
  0 V-LOCN @ CELLS V-LSZ + !
  V-MB @ V-BTOK @ AND IF
    V-LOCN @ V-NBINDN @ CELLS V-NBIND + !
    1 V-NBINDN +!
  ELSE
    1 V-NARG +!
  THEN
  1 V-LOCN +!
  V-LOCN @ V-N !
  V-ARRANGE
  1 V-FRAME !
  1 V-MDEC !
  V-NBINDN @ IF V-BINDHOOK @ ?DUP IF EXECUTE THEN THEN ;

\ Проигрыватель: читает слова из строки, подставленной EVALUATE.
: V-END? ( a u -- f )   \ терминатор тела: v; (старый) или ; (новый)
  2DUP S" v;" COMPARE 0= IF 2DROP -1 EXIT THEN
  2DUP S" ;"  COMPARE 0= IF 2DROP -1 EXIT THEN
  2DROP 0 ;

: V-RUN ( -- )
  BEGIN
    BL WORD COUNT DUP 0= IF 2DROP EXIT THEN
    2DUP V-END? IF 2DROP EXIT THEN
    2DUP V-LW-OPEN? IF V-LW-START ELSE
    2DUP S" (" COMPARE 0= IF 2DROP V-SKIP-COMMENT ELSE
    2DUP S" {:" COMPARE 0= IF 2DROP S" :}" V-{ ELSE
      V-DISPATCH
    THEN THEN THEN
  AGAIN ;

\ Скан кадра (только чтение токена, на стеке ничего не меняет):
\ считает максимальную вложенность do..loop, чтобы пролог знал размер кадра.
: V-LSCAN ( a u -- )
  DUP 0= IF 2DROP EXIT THEN
  2DUP S" do"    V-ICASE= IF 2DROP 1 V-LDEPTH +!
    V-LDEPTH @ V-LNC @ > IF V-LDEPTH @ V-LNC ! THEN EXIT THEN
  2DUP S" ?do"   V-ICASE= IF 2DROP 1 V-LDEPTH +!
    V-LDEPTH @ V-LNC @ > IF V-LDEPTH @ V-LNC ! THEN EXIT THEN
  2DUP S" for"   V-ICASE= IF 2DROP 1 V-LDEPTH +!
    V-LDEPTH @ V-LNC @ > IF V-LDEPTH @ V-LNC ! THEN EXIT THEN
  2DUP S" loop"  V-ICASE= IF 2DROP V-LDEPTH @ 0 > IF -1 V-LDEPTH +! THEN EXIT THEN
  2DUP S" +loop" V-ICASE= IF 2DROP V-LDEPTH @ 0 > IF -1 V-LDEPTH +! THEN EXIT THEN
  2DROP ;

: V-ASCAN ( a u -- )
  DUP 0= IF 2DROP EXIT THEN
  2DUP S" i" V-ICASE= IF 2DROP -1 V-ACL ! EXIT THEN
  2DUP S" +" V-ICASE= IF V-ACL @ IF 1 V-ACS ! THEN 2DROP 0 V-ACL ! EXIT THEN
  2DUP V>NUMBER IF DROP 2DROP EXIT THEN DROP
  2DUP V-LOCAL-INDEX DUP 0< 0= IF DROP 2DROP EXIT THEN DROP
  2DROP 0 V-ACL ! ;

: V-BRANCH? ( a u -- )
  DUP 0= IF 2DROP EXIT THEN
  2DUP S" if"     V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" ?if"    V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" do"     V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" ?do"    V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" for"    V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" loop"   V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" +loop"  V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" next"   V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" until"  V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" again"  V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" while"  V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" repeat" V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DUP S" leave"  V-ICASE= IF 2DROP 1 V-FRAME ! EXIT THEN
  2DROP ;

: V-RSTK? ( a u -- )
  DUP 0= IF 2DROP EXIT THEN
  2DUP S" >r" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DUP S" r>" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DUP S" 2>r" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DUP S" r@" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DUP S" exit" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DUP S" leave" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DUP S" unloop" V-ICASE= IF 2DROP 1 V-RSTK ! EXIT THEN
  2DROP ;
: V-UP ( a u -- ) 0 ?DO DUP I + C@ DUP 0x60 > OVER 0x7B < AND IF 32 - THEN OVER I + C! LOOP DROP ;
: V-KSCAN? ( a u -- f )
  DUP 0= IF 2DROP 0 EXIT THEN
  DUP 64 > IF 2DROP 0 EXIT THEN
  DUP V-KSLEN ! >R V-UPBUF R> MOVE
  V-UPBUF V-KSLEN @ V-UP
  V-UPBUF V-KSLEN @ VCOMP SEARCH-WORDLIST IF DROP 0 EXIT THEN
  V-UPBUF V-KSLEN @ FORTH-WORDLIST SEARCH-WORDLIST IF DROP 1 EXIT THEN
  V-UPBUF V-KSLEN @ GET-CURRENT SEARCH-WORDLIST IF DROP 1 EXIT THEN
  0 ;
\ --- Глобальные макросы: M:name <текст> ; ---
CREATE V-MTAB 16 288 * ALLOT
VARIABLE V-MTN  0 V-MTN !
VARIABLE V-MACL 0 V-MACL !
CREATE V-MTXT 4096 ALLOT
: V-MAC-SLOT ( -- a ) V-MTN @ 288 * V-MTAB + ;
: V-MAC-DEFINE { a u }
  V-MTN @ 15 > IF S" v: too many macros" TYPE CR ABORT THEN
  V-MAC-SLOT >R
  u R@ 256 + C!
  a R@ 256 + 1+ u MOVE
  0 V-MACL !
  BEGIN
    BL WORD COUNT DUP 0= IF 2DROP TRUE
    ELSE 2DUP S" ;" COMPARE 0= IF 2DROP TRUE ELSE
      DUP >R V-MTXT V-MACL @ + SWAP MOVE
      32 V-MTXT V-MACL @ + R@ + C!
      R> V-MACL +! 1 V-MACL +! FALSE
    THEN THEN
  UNTIL
  V-MTXT R@ V-MACL @ MOVE
  V-MACL @ R@ 287 + C!
  R> DROP 1 V-MTN +! ;
: V-MAC? ( a u -- a2 u2 | 0 0 )
  V-MTN @ 0 ?DO
    2DUP V-MTAB I 288 * + 256 + COUNT COMPARE 0= IF
      2DROP V-MTAB I 288 * + DUP 287 + C@ UNLOOP EXIT
    THEN
  LOOP 2DROP 0 0 ;
: V-MAC-TRY ( a u -- f )
  V-MAC? OVER OVER OR IF V-TSAVE 1 V-BTOK ! TRUE ELSE 2DROP FALSE THEN ;

\ --- External macros as real immediate words: M: name text ; / m: name text ; ---
CREATE V-MBUF 4096 ALLOT
VARIABLE V-MLEN  0 V-MLEN !
CREATE V-MNAME 128 ALLOT
VARIABLE V-MNL  0 V-MNL !
CREATE V-MSRC 512 ALLOT
VARIABLE V-MSL  0 V-MSL !
VARIABLE V-MCUR  0 V-MCUR !
: V-MAPPCH ( c -- ) V-MSRC V-MSL @ + C! 1 V-MSL +! ;
: V-MAPPEND ( a u -- ) DUP >R V-MSRC V-MSL @ + SWAP MOVE R> V-MSL +! ;
: V-MNUM ( n -- ) 0 <# #S #> V-MAPPEND ;
: V-MCOL ( -- )
  0 V-MLEN !
  BEGIN
    BL WORD COUNT DUP 0= IF 2DROP EXIT THEN
    2DUP S" ;" COMPARE 0= IF 2DROP EXIT THEN
    DUP >R V-MBUF V-MLEN @ + SWAP MOVE
    32 V-MBUF V-MLEN @ + R@ + C!
    1 V-MLEN +! R> V-MLEN +!
  AGAIN ;
: V-MDEF-EXT { a u }
  u V-MNL ! a V-MNAME u MOVE
  V-HOOK @ IF S" M: only at top level" TYPE CR ABORT THEN
  V-MCOL
  HERE V-MCUR !
  V-MBUF HERE V-MLEN @ MOVE
  V-MLEN @ ALLOT
  0 V-MSL !
  S" : " V-MAPPEND V-MNAME V-MNL @ V-MAPPEND 32 V-MAPPCH
  V-MCUR @ V-MNUM 32 V-MAPPCH V-MLEN @ V-MNUM
  S"  V-MAC-RUN ; IMMEDIATE" V-MAPPEND
  V-MTN @ 15 > IF S" v: too many macros" TYPE CR ABORT THEN
  V-MAC-SLOT >R
  V-MNL @ R@ 256 + C!
  V-MNAME R@ 256 + 1+ V-MNL @ MOVE
  V-MBUF R@ V-MLEN @ MOVE
  V-MLEN @ R@ 287 + C!
  R> DROP 1 V-MTN +!
  FORTH-WORDLIST SET-CURRENT V-MSRC V-MSL @ EVALUATE
  \ (VCOMP copy not needed: V-BODY substitutes the text via V-MTAB)
  FORTH-WORDLIST SET-CURRENT ;

\ --- Локальные макросы: name{ текст } ; вызов - name ---
CREATE V-LMTAB 8 288 * ALLOT
VARIABLE V-LMTN  0 V-LMTN !
VARIABLE V-LMC   0 V-LMC !
CREATE V-LTXT 2048 ALLOT
: V-LM-SLOT ( -- a ) V-LMTN @ 288 * V-LMTAB + ;
: V-LM? ( a u -- a2 u2 | 0 0 )
  V-LMTN @ 0 ?DO
    2DUP V-LMTAB I 288 * + 256 + COUNT COMPARE 0= IF
      2DROP V-LMTAB I 288 * + DUP 287 + C@ UNLOOP EXIT
    THEN
  LOOP 2DROP 0 0 ;
: V-LMCAT ( a u -- )
  DUP >R V-LTXT V-LMC @ + SWAP MOVE 32 V-LTXT V-LMC @ + R@ + C! R> V-LMC +! 1 V-LMC +! ;
: V-LMCAT-X ( a u -- )
  2DUP V-LM? 2DUP OR IF V-LMCAT 2DROP EXIT THEN 2DROP
  2DUP V-MAC? 2DUP OR IF V-LMCAT 2DROP EXIT THEN 2DROP
  V-LMCAT ;
: V-LM-DEFINE { a u }
  V-LMTN @ 7 > IF S" v: too many local macros" TYPE CR ABORT THEN
  a u V-NAME-DICT? IF S" v: local macro name conflicts with dictionary word" V-ERR THEN
  V-LM-SLOT >R
  u R@ 256 + C!
  a R@ 256 + 1+ u MOVE
  0 V-LMC !
  BEGIN
    BL WORD COUNT DUP 0= IF 2DROP TRUE
    ELSE 2DUP S" }" COMPARE 0= IF 2DROP TRUE ELSE
      2DUP V-LSCAN
      2DUP V-BRANCH?
      2DUP V-RSTK?
      V-LMCAT-X FALSE
    THEN THEN
  UNTIL
  V-LTXT R@ V-LMC @ MOVE
  V-LMC @ R@ 287 + C!
  R> DROP 1 V-LMTN +! ;
: V-LM-TOK ( a u -- f )
  2DUP + 1- C@ [CHAR] { = IF 1- V-LM-DEFINE TRUE EXIT THEN
  V-LM? OVER OVER OR IF V-TSAVE 1 V-BTOK ! TRUE ELSE 2DROP FALSE THEN ;

\ --- /string-часть (поднята выше V-BODY: используется при разборе инфикса) ---

: V-1/STRING ( a u -- a+1 u-1 ) 1- SWAP 1+ SWAP ;
: V-BLANK? ( c -- f ) DUP BL = SWAP 9 = OR ;

: V-/STRING ( a u n -- a' u' )
  DUP >R - SWAP R> + SWAP ;

: V-SKIPWS ( a u -- a' u' )
  BEGIN DUP 0 > IF OVER C@ V-BLANK? ELSE 0 THEN
  WHILE V-1/STRING REPEAT ;

: V-SCAN ( a u ch -- a' u' )
  >R BEGIN DUP 0 > IF OVER C@ R@ <> ELSE 0 THEN
  WHILE V-1/STRING REPEAT R> DROP ;

: V-SKIPWS> ( a u -- a' u' f ) V-SKIPWS DUP 0 > ;

: V-SKIPWS-INPUT ( -- )
  SOURCE >IN @ V-/STRING V-SKIPWS
  SWAP DROP SOURCE NIP SWAP - >IN ! ;

: V-SINK ( a u -- )
  2DUP V-LSCAN
  2DUP V-ASCAN
  2DUP V-BRANCH?
  2DUP V-RSTK?
  2DUP V-KSCAN? IF 1 V-CALLK ! THEN
  2DUP V-LW-OPEN? IF 1 V-CALLK ! THEN
  2DUP V-PURE-SCAN? 0= IF 0 V-PURE ! V-MDEC @ IF 1 V-FRAME ! THEN THEN
  V-NARG @ 0 > V-LNC @ 0 > V-RSTK @ 0 > OR V-CALLK @ 0 > OR AND IF
    V-NF-ON @ 0= IF 1 V-FRAME !
    ELSE V-FRAME @ 0= IF
      2DUP V-NF-TOK? 0= IF 1 V-FRAME ! THEN
    THEN THEN
  THEN
  1 V-BTOK ! V-TSAVE ;

VARIABLE V-IF1A   VARIABLE V-IF1U   VARIABLE V-IF2A   VARIABLE V-IF2U
: V-INFIX-EXPAND ( float? -- )
  V-INFIX-HOOK @ ?DUP 0= IF DROP S" v: infix.f is not loaded ((i)" TYPE CR ABORT THEN
  EXECUTE
  BEGIN
    V-SKIPWS
    DUP 0 >
  WHILE
    V-IF1U ! V-IF1A !
    V-IF1A @ V-IF1U @ BL V-SCAN
    V-IF2U ! V-IF2A !
    V-IF1A @ V-IF1U @ V-IF2U @ -
    V-SINK
    V-IF2A @ V-IF2U @
  REPEAT
  2DROP ;

VARIABLE V-P2HERE

: V-EVAL-BODY ( -- ) V-TBUF V-TLEN @ EVALUATE ;

: V-P2-RUN ( -- err )
  V-FRAME @ IF V-TRYCONST V-PROLOG
  ELSE V-NARG @ 0 > IF V-VSTK @ 0= V-NARG @ 2 < OR IF MOV-REG2-EAX, THEN THEN THEN
  STATE @ >R 0 STATE !
  ['] V-EVAL-BODY CATCH
  R> STATE !
  ;

: V-BODY-COMPILE ( -- )
  0 V-DONE !
  0 V-CANDI !
  BEGIN
    V-SNAP-LOAD
    V-P2HERE @ DP !
    0 V-RECF !
    1 V-QUIET !
    V-CANDS V-CANDI @ CELLS + @ V-RECOUT !
    V-P2-RUN
    IF
      \ ошибка пробного прохода - следующий кандидат
    ELSE
      V-RECF @ 0= IF 1 V-DONE ! ELSE
        V-D @ V-RECOUT @ = IF 1 V-DONE ! THEN
      THEN
    THEN
    V-DONE @ IF 0 V-QUIET ! EXIT THEN
    1 V-CANDI +!
    V-CANDI @ 5 > IF
      \ все кандидаты не подошли: повторяем без CATCH, чтобы показать ошибку
      V-SNAP-LOAD
      V-P2HERE @ DP !
      0 V-QUIET !
      V-FRAME @ IF V-TRYCONST V-PROLOG
      ELSE V-NARG @ 0 > IF V-VSTK @ 0= V-NARG @ 2 < OR IF MOV-REG2-EAX, THEN THEN THEN
      STATE @ >R 0 STATE !
      V-EVAL-BODY
      R> STATE !
      S" v: cannot determine recursion stack effect"
      0 V-QUIET ! ABORT
      EXIT
    THEN
  AGAIN ;

: V-BODY ( -- )
  1 V-INBODY !
  0 V-FRAME ! 0 V-BTOK ! 0 V-LMTN ! 0 V-TLEN ! 0 V-TDONE ! 0 V-E2 ! 0 V-E3 ! 0 V-ACC ! 0 V-LJ ! 0 V-LI ! 0 V-ACFL ! 0 V-ACS ! 0 V-ACL ! 0 V-LASTMUL ! 0 V-TREG ! 0 V-TS ! -1 V-CURSLOT ! 0 V-VSN ! 0 V-EAXA !
  V-MIX @ IF 1 V-FRAME ! THEN
  0 V-LNC ! 0 V-LDEPTH ! 0 V-BRC ! 0 V-RSTK ! 0 V-CALLK ! 0 V-RSN ! 0 V-RSN2 ! 0 V-RUSE ! 0 V-KN ! 0 V-SPN ! V-NARG @ 0 > IF 1 V-PURE ! ELSE 0 V-PURE ! THEN
  V-AA @ 0 > IF 1 V-FRAME ! 0 V-PURE ! THEN
  ['] V-RUN DUP ABS 0 <# #S ROT SIGN #> V-TSAVE
  S" EXECUTE" V-TSAVE
  BEGIN V-TDONE @ 0= WHILE
    V-NEXT-WORD DUP 0= IF 2DROP S" v: missing ; in definition" TYPE CR ABORT THEN
    2DUP V-LM-TOK IF 2DROP ELSE
    2DUP V-MAC-TRY IF 2DROP ELSE
    V-BRC @ IF
      \ внутри комментария ( ... ) - буферизуем как есть, ; не терминирует.
      2DUP S" )" COMPARE 0= IF 0 V-BRC ! THEN
      V-TSAVE
    ELSE
      2DUP V-END? IF 2DROP 1 V-TDONE ! ELSE
        2DUP S" {:" COMPARE 0= IF 2DROP S" :}" V-{
        ELSE
          2DUP S" (" COMPARE 0= IF 1 V-BRC ! V-TSAVE
          ELSE
            2DUP S" (i" COMPARE 0= IF 2DROP 0 V-INFIX-EXPAND
            ELSE
              2DUP S" (fi" COMPARE 0= IF 2DROP 1 V-INFIX-EXPAND
              ELSE
                2DUP S" \" COMPARE 0= IF 2DROP V-SKIP-REST
                ELSE
                    2DUP S" ->" COMPARE 0= IF 2DROP V-ARROW
                    ELSE
                      V-SINK
                    THEN
                THEN
              THEN
            THEN
          THEN
        THEN
      THEN
    THEN
    THEN
    THEN
  REPEAT
  V-LFP @ IF 1 V-FRAME ! THEN
  V-AA @ 0 > V-LFP @ 0<> V-MIX @ 0<> OR AND IF S" v: local arrays not supported in FP words" TYPE CR ABORT THEN
  0 V-LDEPTH !
  V-FRAME @ IF 0 V-PURE ! THEN

  S" v;" V-TSAVE
  HERE V-P2HERE !
  V-SNAP-SAVE
  V-BODY-COMPILE
  0 V-QUIET !
  0 V-INBODY ! ;

\ ---------------------------------------------------------------------
\ 13. Словарь VCOMP - операции языка внутри v:
\ ---------------------------------------------------------------------

\ --- компактное определение VCOMP-слов: V-DEF имя обработчик ---
CREATE V-DEFBUF 256 ALLOT
VARIABLE V-DEFLEN
VARIABLE V-DEFXT
VARIABLE V-DEFNL
CREATE V-DEFNBUF 64 ALLOT
: V-DEF+ ( a u -- )
  DUP V-DEFLEN @ + 256 > IF S" v-def: buffer overflow" TYPE CR ABORT THEN
  DUP >R V-DEFBUF V-DEFLEN @ + SWAP MOVE R> V-DEFLEN +! ;
: V-DEF-C ( c -- ) V-DEFBUF V-DEFLEN @ + C! 1 V-DEFLEN +! ;
: V-DEF-NUM ( n -- ) BASE @ >R DECIMAL 0 <# #S #> V-DEF+ R> BASE ! ;
: V-DEF ( "name" "handler" -- )
  BL WORD COUNT DUP 0= IF 2DROP S" v-def: name expected" TYPE CR ABORT THEN
  DUP V-DEFNL ! V-DEFNBUF C! V-DEFNBUF 1+ V-DEFNL @ MOVE
  BL WORD COUNT DUP 0= IF 2DROP S" v-def: handler expected" TYPE CR ABORT THEN
  FORTH-WORDLIST SEARCH-WORDLIST 0= IF S" v-def: handler not found" TYPE CR ABORT THEN
  V-DEFXT !  0 V-DEFLEN !
  S" : " V-DEF+
  V-DEFNBUF 1+ V-DEFNBUF C@ V-DEF+
  BL V-DEF-C  V-DEFXT @ V-DEF-NUM  BL V-DEF-C
  [CHAR] S V-DEF-C  34 V-DEF-C  BL V-DEF-C
  V-DEFNBUF 1+ V-DEFNBUF C@ V-DEF+
  34 V-DEF-C  S"  V-OP ; IMMEDIATE" V-DEF+
  V-DEFBUF V-DEFLEN @ EVALUATE ;

VCOMP SET-CURRENT

FORTH-WORDLIST SET-CURRENT

\ ---------------------------------------------------------------------
\ 14. v: ... v;
\ ---------------------------------------------------------------------
: V-CLOSE ( -- ) [COMPILE] ; ;

: V-START ( -- )
  0 V-D ! 0 V-VIRT ! 0 V-JN ! 0 V-BN ! 0 V-WN ! 0 V-LN ! 0 V-EN ! 0 V-LVN !
  0 V-N ! 0 V-NARG ! 0 V-LAT ! 0 V-LOCN ! 0 V-AA ! 0 V-MDEC ! 0 V-NBINDN ! 0 V-BTOK ! 0 V-CSEEN ! 0 V-PH ! 0 V-DN ! 0 V-RN ! 0 V-VIRTD !
  -1 V-LK ! -1 V-LK2 ! 0 V-DYN ! 0 V-DEAD ! -1 V-DNO ! 0 V-DNE ! 0 V-CD !
  HERE V-BSTART !
  0 V-FRAME ! 0 V-E2 ! 0 V-E3 ! 0 V-DNH ! 0 V-ACC ! 0 V-LJ ! 0 V-LI ! 0 V-ACFL ! 0 V-LASTMUL !
  0 V-LASTI ! 0 V-NFD ! -1 V-NFL ! 0 V-NFP ! 0 V-NF-SKIP ! 0 V-CAPOK ! 0 V-PROSKIP !
  1 V-MODE ! 0 V-LWN ! 0 V-LFP ! 0 V-FPRES ! -1 V-LTOPV ! 0 V-DUPTOP ! 0 V-MIX ! 0 V-MNI ! 0 V-MJ ! ;

VARIABLE V-SAVEIN

: V-FINISH ( -- )
  V-SETTLE
  V-FPU-OPS @ IF 0 V-FPU-OPS ! V-LFP @ 0= V-D @ 0 > AND V-NARG @ 0 > AND IF 1 V-PH +! THEN THEN
  V-LN @ 0<> IF S" v: unclosed do ... loop" TYPE CR ABORT THEN
  V-BN @ 0<> IF S" v: unclosed begin ... until/again" TYPE CR ABORT THEN
  V-JN @ 0<> IF S" v: unclosed if ... then" TYPE CR ABORT THEN
  V-RN @ 0<> IF S" v: unclosed >r" TYPE CR ABORT THEN
  V-EPILOG
  V-EXITS-RESOLVE
  V-LFP @ V-FPRES @ AND V-D @ 0 > AND IF
    \ {f-слово возвращает результат на стек сопроцессора: FLD [EBP] + снять ячейку.
    0xD9 C, 0x45 C, 0x00 C, EBP+4, -1 V-D +! 0 V-FPRES !
  THEN

  V-CLOSE
  0 V-HOOK !
  V-NAME V-NAMELEN @ V-XT-OF ?DUP IF
    DUP V-VXN @ V-VXMAX < IF V-VXN @ CELLS V-VXTAB + ! 1 V-VXN +! THEN
    V-CSEEN @ IF V-CIN @ V-COUT @ ELSE V-LFP @ IF 0 V-D @ ELSE V-N @ V-D @ THEN THEN
    VE!
  THEN
  0 V-MODE ! V-ORD-POP ;

\ Закрыть временный порядок поиска при штатном ; (без vcompiler-тела).
' ; CONSTANT V-OLD-SEMI
: ; ( -- ) V-ORD-POP V-OLD-SEMI EXECUTE ; IMMEDIATE

\ --- Макрос-объявление локалей: M:loc {: a b :} ; ---
\ Текст макроса "{: a b | t :}" разбирается из буфера (a u), а не из
\ входного потока: V-DECL объявляет имена так же, как V-{, после чего
\ тело собирает обычный V-BODY из внешнего входа (до ;). EVALUATE здесь
\ не годится: он изолирует вход, и V-BODY внутри него тела не видит.
VARIABLE V-DCA  VARIABLE V-DCL  VARIABLE V-DCN
VARIABLE V-DCTA VARIABLE V-DCF  VARIABLE V-DCD
: V-DCSKIP ( -- )   \ пропустить пробелы/табы впереди
  0 V-DCF !
  BEGIN V-DCL @ 0 > V-DCF @ 0= AND WHILE
    V-DCA @ C@ DUP BL = SWAP 9 = OR
    IF 1 V-DCA +! -1 V-DCL +!
    ELSE 1 V-DCF !
    THEN
  REPEAT ;
: V-DCTOK ( -- a u )   \ следующее слово из буфера (0 0 - конец)
  V-DCSKIP
  V-DCL @ 0= IF 0 0 EXIT THEN
  V-DCA @ V-DCTA !
  0 V-DCN ! 0 V-DCF !
  BEGIN V-DCL @ 0 > V-DCF @ 0= AND WHILE
    V-DCA @ C@ DUP BL = SWAP 9 = OR
    IF 1 V-DCF !
    ELSE 1 V-DCA +! -1 V-DCL +! 1 V-DCN +!
    THEN
  REPEAT
  V-DCTA @ V-DCN @ ;
VARIABLE V-DCTY   VARIABLE V-DCNI 0 V-DCNI !  VARIABLE V-DCNF 0 V-DCNF !
: V-DECL-ADD ( a u -- )   \ записать имя локали (как в V-{)
  2DUP V-NAME-DICT? IF S" v: local variable name conflicts with dictionary word" V-ERR THEN
  V-LOCN @ V-LOCMAX < 0= IF S" v: too many locals" TYPE CR ABORT THEN
  DUP 31 MIN V-LOCN @ CELLS V-LNU + !
  V-LOCN @ V-LNLEN * V-LNM + SWAP 31 MIN MOVE
  V-DCTY @ V-LOCN @ V-LFT + C!
  0 V-LOCN @ CELLS V-LSZ + !
  1 V-LOCN +!
  V-DCTY @ IF 1 V-DCNF +! ELSE 1 V-DCNI +! THEN
  V-LAT @ 0= IF 1 V-NARG +! THEN ;
: V-DECL-ADD-ARR ( a u -- )
  2DUP V-NAME-DICT? IF S" v: local variable name conflicts with dictionary word" V-ERR THEN
  V-LOCN @ V-LOCMAX < 0= IF S" v: too many locals" TYPE CR ABORT THEN
  DUP 31 MIN V-LOCN @ CELLS V-LNU + !
  V-LOCN @ V-LNLEN * V-LNM + SWAP 31 MIN MOVE
  V-DCTY @ V-LOCN @ V-LFT + C!
  V-ASZ @ V-LOCN @ CELLS V-LSZ + !
  1 V-LOCN +!
  V-DCTY @ IF 1 V-DCNF +! ELSE 1 V-DCNI +! THEN ;
: V-MAC-DECL? ( a u -- f )
  DUP 3 < IF 2DROP 0 EXIT THEN
  2DUP DROP 3 S" f{:" COMPARE 0= IF 2DROP -1 EXIT THEN
  OVER C@ [CHAR] { = ROT 1+ C@ [CHAR] : = AND NIP ;
: V-DECL ( a u -- )   \ "{: a b :}" / "f{: c d :}" (несколько групп подряд)
  V-DCL ! V-DCA !
  0 V-LOCN ! 0 V-NARG ! 0 V-DCNI ! 0 V-DCNF ! 0 V-AA !
  BEGIN
    V-DCSKIP V-DCL @ 0= IF 0 V-MIX ! V-DCNI @ 0<> V-DCNF @ 0<> AND IF -1 V-MIX ! -1 V-LFP ! V-DCNI @ V-MNI ! THEN V-LOCN @ V-N ! V-ARRANGE EXIT THEN
    V-DCTOK 2DUP S" {:" COMPARE 0= IF 2DROP 0 V-DCTY !
    ELSE 2DUP S" f{:" COMPARE 0= IF 2DROP 1 V-DCTY !
    ELSE 2DROP S" v: macro-decl must start with {: or f{:" TYPE CR ABORT THEN THEN
    0 V-DCD ! 0 V-LAFT ! 0 V-LAT !
    BEGIN V-DCD @ 0= WHILE
      V-DCTOK DUP 0= IF 2DROP S" v: macro declaration without :}" TYPE CR ABORT THEN
      2DUP S" :}" COMPARE 0= IF 2DROP 1 V-DCD ! ELSE
        2DUP S" --" COMPARE 0= IF 2DROP 1 V-LAFT ! ELSE
          2DUP S" |" COMPARE 0= IF 2DROP 1 V-LAT ! ELSE
            V-LAFT @ 0= IF
              2DUP S" [" COMPARE 0= IF
                2DROP
                V-LAT @ 0= IF S" v: local array only after |" TYPE CR ABORT THEN
                V-DCTY @ IF S" v: local array in f{...} not supported" TYPE CR ABORT THEN
                V-DCTOK DUP 0= IF 2DROP S" v: local array size required" TYPE CR ABORT THEN
                V>NUMBER 0= IF S" v: local array size must be a number" TYPE CR ABORT THEN
                DUP 0 > 0= IF DROP S" v: local array size must be > 0" TYPE CR ABORT THEN
                3 + 4 / V-ASZ !
                V-DCTOK 2DUP S" ]" COMPARE 0= IF 2DROP ELSE
                  2DROP S" v: ] expected after local array size" TYPE CR ABORT
                THEN
                V-DCTOK DUP 0= IF 2DROP S" v: local array name required" TYPE CR ABORT THEN
                2DUP V-LOCAL-INDEX DUP 0< 0= IF
                  DROP S" v: local variable already declared: " TYPE TYPE CR ABORT
                THEN DROP
                V-DECL-ADD-ARR
              ELSE V-DECL-ADD THEN
            ELSE 2DROP THEN
          THEN
        THEN
      THEN
    REPEAT
  AGAIN
  V-LOCN @ V-N ! ;
: V-FP-DECL? ( a u -- f )   \ текст начинается с f
  DUP 0<> IF DROP C@ [CHAR] f = ELSE 2DROP 0 THEN ;
: V-MAC-EXPAND ( a2 u2 -- )
  DUP 0= IF 2DROP EXIT THEN
  2DUP V-MAC-DECL? IF
    V-HOOK @ 0= IF S" v: macro-decl only inside :name" TYPE CR ABORT THEN
    2DUP V-FP-DECL? >R
    V-START
    R> IF -1 V-LFP ! THEN
    V-DECL V-BODY V-FINISH
  ELSE EVALUATE THEN ;
: V-MAC-EVAL ( a u -- f )   \ раскрыть макрос (путь NOTFOUND)
  2DUP V-MAC? OVER OVER OR IF V-MAC-EXPAND 2DROP TRUE EXIT THEN 2DROP
  2DUP V-LM? OVER OVER OR IF V-MAC-EXPAND 2DROP TRUE EXIT THEN 2DROP
  2DROP FALSE ;

: V-MAC-RUN ( a u -- )
  V-INBODY @ IF V-TSAVE EXIT THEN
  2DUP V-MAC-DECL? IF V-MAC-EXPAND EXIT THEN
  EVALUATE ;
: M: ( "name" -- ) BL WORD COUNT DUP 0= IF 2DROP S" M: needs a name" TYPE CR ABORT THEN V-MDEF-EXT ;
: m: ( "name" -- ) BL WORD COUNT DUP 0= IF 2DROP S" m: needs a name" TYPE CR ABORT THEN V-MDEF-EXT ;

: V-CALL-NAMED ( a u -- )
  V-XT-OF ?DUP IF V-CALL-XT ELSE S" v: word not found" TYPE CR ABORT THEN ;

\ ---------------------------------------------------------------------
\ 15. /string-часть: V-SKIPWS, V-SCAN
\     В NTF они ходили по входному потоку ([esi+0Ch]) через REPSCAS.
\     Здесь - над парой (адрес, длина), плюс варианты над SOURCE/>IN.
\ ---------------------------------------------------------------------

: V-SCAN-INPUT ( ch -- )
  SOURCE >IN @ V-/STRING V-SCAN
  SWAP DROP SOURCE NIP SWAP - >IN ! ;

\ ---------------------------------------------------------------------
\ 16. Регистрация стек-эффектов обычных слов
\     VE: молча пропускает отсутствующие в этой сборке имена.
\ ---------------------------------------------------------------------
VARIABLE V-EIN2 VARIABLE V-EOUT2

\ Явная регистрация (имена ядра в этой сборке - в ВЕРХНЕМ регистре):
\   S" имя" V-XT-OF <входов> <выходов> VE!
\ Отсутствующее имя даёт xt=0; такая запись ни с чем не совпадёт.
\ Явная регистрация (имена ядра в этой сборке - в ВЕРХНЕМ регистре):
\   S" имя" V-XT-OF <входов> <выходов> VE!
\ 17. Алиасы в VCOMP (нижний регистр), чтобы /string-часть была
\     доступна внутри v: наравне с остальными операциями.
\ ---------------------------------------------------------------------

\ ---- Тело vcompiler без {: :}: стартовые слова запускают тело ----
: V-START-BODY ( a u -- )
  V-HOOK @ 0= IF 2DROP S" vcompiler word only inside :name" TYPE CR ABORT THEN
  DUP V-SEEDL !
  2DUP V-SEED SWAP MOVE
  2DROP
  V-START V-BODY V-FINISH ;

: V-OP ( xt a u -- )
  V-MODE @ IF 2DROP EXECUTE
  ELSE ROT DROP V-HOOK @ IF V-START-BODY ELSE S" vcompiler word only inside :name" TYPE CR ABORT THEN
  THEN ;

VCOMP SET-CURRENT
V-DEF dup V-DUP
V-DEF DUP V-DUP
V-DEF drop V-DROP
V-DEF DROP V-DROP
V-DEF swap V-SWAP
V-DEF SWAP V-SWAP
V-DEF over V-OVER
V-DEF OVER V-OVER
V-DEF rot V-ROT
V-DEF ROT V-ROT
V-DEF nip V-NIP
V-DEF NIP V-NIP
V-DEF tuck V-TUCK
V-DEF TUCK V-TUCK
V-DEF 2dup V-2DUP
V-DEF 2DUP V-2DUP
V-DEF 2drop V-2DROP
V-DEF 2DROP V-2DROP
V-DEF ?dup V-?DUP
V-DEF ?DUP V-?DUP
V-DEF + V-ADD
V-DEF - V-SUB
V-DEF * V-MUL
V-DEF / V-DIV
V-DEF mod V-MOD
V-DEF MOD V-MOD
V-DEF /mod V-DIVMOD
V-DEF /MOD V-DIVMOD
V-DEF and V-AND
V-DEF AND V-AND
V-DEF or V-OR
V-DEF OR V-OR
V-DEF xor V-XOR
V-DEF XOR V-XOR
V-DEF invert V-INV
V-DEF INVERT V-INV
V-DEF negate V-NEG
V-DEF NEGATE V-NEG
V-DEF abs V-ABS
V-DEF ABS V-ABS
V-DEF 1+ V-INC
V-DEF 1- V-DEC
V-DEF 2- V-DEC2
V-DEF 2+ V-ADD2
V-DEF min V-MIN
V-DEF MIN V-MIN
V-DEF 2* V-2STAR
V-DEF 2/ V-2SLASH
V-DEF max V-MAX
V-DEF MAX V-MAX
V-DEF umin V-UMIN
V-DEF UMIN V-UMIN
V-DEF umax V-UMAX
V-DEF UMAX V-UMAX
V-DEF imul V-MSTAR
V-DEF IMUL V-MSTAR
V-DEF u/ V-UDIV
V-DEF U/ V-UDIV
V-DEF shl V-SHL
V-DEF SHL V-SHL
V-DEF shr V-SHR
V-DEF SHR V-SHR
V-DEF sar V-SAR
V-DEF SAR V-SAR
V-DEF rol V-ROL
V-DEF ROL V-ROL
V-DEF ror V-ROR
V-DEF ROR V-ROR
V-DEF rcl V-RCL
V-DEF RCL V-RCL
V-DEF rcr V-RCR
V-DEF RCR V-RCR
V-DEF = V-EQ
V-DEF <> V-NE
V-DEF < V-LT
V-DEF > V-GT
V-DEF <= V-LE
V-DEF >= V-GE
V-DEF u< V-ULT
V-DEF U< V-ULT
V-DEF u> V-UGT
V-DEF U> V-UGT
V-DEF u<= V-ULE
V-DEF U<= V-ULE
V-DEF u>= V-UGE
V-DEF U>= V-UGE
V-DEF 0= V-0=
V-DEF 0<> V-0<>
V-DEF 0< V-0<
V-DEF 0> V-0>
V-DEF true V-TRUE
V-DEF TRUE V-TRUE
V-DEF false V-FALSE
V-DEF FALSE V-FALSE
V-DEF @ V-@
V-DEF c@ V-C@
V-DEF C@ V-C@
V-DEF w@ V-W@
V-DEF W@ V-W@
V-DEF addr V-ADDR
V-DEF ADDR V-ADDR
V-DEF val V-VAL
V-DEF VAL V-VAL
V-DEF sw@ V-SW@
V-DEF SW@ V-SW@
V-DEF ! V-!
V-DEF c! V-C!
V-DEF C! V-C!
V-DEF w! V-W!
V-DEF W! V-W!
V-DEF +! V-+!
V-DEF flip V-FLIP
V-DEF FLIP V-FLIP
V-DEF bflip V-BFLIP
V-DEF BFLIP V-BFLIP
V-DEF >r V->R
V-DEF >R V->R
V-DEF r> V-R>
V-DEF R> V-R>
V-DEF r@ V-R@
V-DEF R@ V-R@
V-DEF rdrop V-RDROP
V-DEF RDROP V-RDROP
V-DEF to V-TO
V-DEF varg V-ARG-CALLER
V-DEF TO V-TO
V-DEF -> V-ARROW
V-DEF if V-IF
V-DEF IF V-IF
V-DEF else V-ELSE
V-DEF ELSE V-ELSE
V-DEF then V-THEN
V-DEF THEN V-THEN
V-DEF begin V-BEGIN
V-DEF BEGIN V-BEGIN
V-DEF until V-UNTIL
V-DEF UNTIL V-UNTIL
V-DEF again V-AGAIN
V-DEF AGAIN V-AGAIN
V-DEF while V-WHILE
V-DEF WHILE V-WHILE
V-DEF repeat V-REPEAT
V-DEF REPEAT V-REPEAT
V-DEF do V-DO
V-DEF DO V-DO
V-DEF ?do V-?DO
V-DEF ?DO V-?DO
V-DEF loop V-LOOP
V-DEF LOOP V-LOOP
V-DEF +loop V-+LOOP
V-DEF +LOOP V-+LOOP
V-DEF i V-I
V-DEF I V-I
V-DEF j V-J
V-DEF J V-J
V-DEF leave V-LEAVE
V-DEF LEAVE V-LEAVE
V-DEF unloop V-UNLOOP
V-DEF UNLOOP V-UNLOOP
V-DEF exit V-EXIT

\ Плавающая точка в v:-теле (значение - ячейка стека, 32 бита).
V-DEF f+ V-FADD,
V-DEF F+ V-FADD,
V-DEF f- V-FSUB,
V-DEF F- V-FSUB,
V-DEF f* V-FMUL,
V-DEF F* V-FMUL,
V-DEF f/ V-FDIV,
V-DEF F/ V-FDIV,
V-DEF fdup V-FDUP,
V-DEF FDUP V-FDUP,
V-DEF fswap V-FSWAP,
V-DEF FSWAP V-FSWAP,
V-DEF fdrop V-FDROP,
V-DEF FDROP V-FDROP,
V-DEF fover V-FOVER,
V-DEF FOVER V-FOVER,
V-DEF s>f V-S>F,
V-DEF S>F V-S>F,
V-DEF f>s V-F>S,
V-DEF >f V-C>F,
V-DEF >F V-C>F,
V-DEF F>S V-F>S,
V-DEF f. V-FDOT,
V-DEF F. V-FDOT,
V-DEF f@ V-F@,
V-DEF F@ V-F@,
V-DEF f! V-F!,
V-DEF F! V-F!,

V-DEF EXIT V-EXIT
FORTH-WORDLIST SET-CURRENT

VCOMP SET-CURRENT
: skipws   S" V-SKIPWS"   V-CALL-NAMED ;
: skipws>  S" V-SKIPWS>"  V-CALL-NAMED ;
: scan     S" V-SCAN"     V-CALL-NAMED ;
: /string  S" V-/STRING"  V-CALL-NAMED ;
\ Системные слова образа (верхний регистр), с явной арностью.
: erase    S" ERASE"    V-CALL-NAMED ;
: fill     S" FILL"     V-CALL-NAMED ;
: move     S" MOVE"     V-CALL-NAMED ;
: compare  S" COMPARE"  V-CALL-NAMED ;
: search   S" SEARCH"   V-CALL-NAMED ;
: allot    S" ALLOT"    V-CALL-NAMED ;
: allocate S" ALLOCATE" V-CALL-NAMED ;
: free     S" FREE"     V-CALL-NAMED ;
: resize   S" RESIZE"   V-CALL-NAMED ;
: throw    S" THROW"    V-CALL-NAMED ;
FORTH-WORDLIST SET-CURRENT

\ ---------------------------------------------------------------------
\ ---------------------------------------------------------------------
\ 18. Стек-эффекты /string-слов (они наши, не фортовские)
\ ---------------------------------------------------------------------
S" V-/STRING" V-XT-OF 3 2 VE!
S" V-SKIPWS"  V-XT-OF 2 2 VE!
S" V-SCAN"    V-XT-OF 3 2 VE!
S" V-SKIPWS>" V-XT-OF 2 3 VE!

\ Системные слова: имя в этой сборке - в ВЕРХНЕМ регистре.
S" ERASE"    V-XT-OF 2 0 VE!
S" FILL"     V-XT-OF 3 0 VE!
S" MOVE"     V-XT-OF 3 0 VE!
S" COMPARE"  V-XT-OF 4 1 VE!
S" SEARCH"   V-XT-OF 4 3 VE!
S" ALLOT"    V-XT-OF 1 0 VE!
S" ALLOCATE" V-XT-OF 1 2 VE!
S" FREE"     V-XT-OF 1 1 VE!
S" RESIZE"   V-XT-OF 2 2 VE!
S" THROW"    V-XT-OF 1 0 VE!

\ Вывод внутри v:-тела: значение сначала материализуется на стек.
S" ."        V-XT-OF 1 0 VE-IO!
S" EMIT"     V-XT-OF 1 0 VE-IO!
S" TYPE"     V-XT-OF 2 0 VE-IO!
S" CR"       V-XT-OF 0 0 VE-IO!
S" SPACE"    V-XT-OF 0 0 VE-IO!

\ Плавающая точка (x87): значения на FPU-стеке, стек данных не меняется.
S" F+"     V-XT-OF 0 0 VE!
S" F-"     V-XT-OF 0 0 VE!
S" F*"     V-XT-OF 0 0 VE!
S" F/"     V-XT-OF 0 0 VE!
S" FMIN"   V-XT-OF 0 0 VE!
S" FMAX"   V-XT-OF 0 0 VE!
S" F**"    V-XT-OF 0 0 VE!
S" FDUP"   V-XT-OF 0 0 VE!
S" FSWAP"  V-XT-OF 0 0 VE!
S" FDROP"  V-XT-OF 0 0 VE!
S" FOVER"  V-XT-OF 0 0 VE!
S" FROT"   V-XT-OF 0 0 VE!
S" FABS"   V-XT-OF 0 0 VE!
S" FSQRT"  V-XT-OF 0 0 VE!
S" FNEGATE" V-XT-OF 0 0 VE!
S" FPI"    V-XT-OF 0 0 VE!
S" F."     V-XT-OF 0 0 VE!
S" FS."    V-XT-OF 0 0 VE!
S" F10*"   V-XT-OF 0 0 VE!
S" F10/"   V-XT-OF 0 0 VE!
S" F1+"    V-XT-OF 0 0 VE!
S" F1-"    V-XT-OF 0 0 VE!
S" F2*"    V-XT-OF 0 0 VE!
S" F2/"    V-XT-OF 0 0 VE!
S" FSIN"   V-XT-OF 0 0 VE!
S" FCOS"   V-XT-OF 0 0 VE!
S" FTAN"   V-XT-OF 0 0 VE!
S" FATAN"  V-XT-OF 0 0 VE!
S" FASIN"  V-XT-OF 0 0 VE!
S" FACOS"  V-XT-OF 0 0 VE!
S" FLN"    V-XT-OF 0 0 VE!
S" FLOG"   V-XT-OF 0 0 VE!
S" FEXP"   V-XT-OF 0 0 VE!
S" F@"     V-XT-OF 1 0 VE-IO!
S" F!"     V-XT-OF 1 0 VE-IO!
S" S>F"    V-XT-OF 1 0 VE-IO!
S" D>F"    V-XT-OF 2 0 VE-IO!
S" F>S"    V-XT-OF 0 1 VE!
S" F>D"    V-XT-OF 0 2 VE!
S" F="     V-XT-OF 0 1 VE!
S" F<"     V-XT-OF 0 1 VE!
S" F>"     V-XT-OF 0 1 VE!
S" F0="    V-XT-OF 0 1 VE!
S" F0<"    V-XT-OF 0 1 VE!
S" F~"     V-XT-OF 0 1 VE!

\ ---------------------------------------------------------------------
\ 19. Стиль NTF:  : name {: a b :} ... ;
\ Признак VCOMPILER - лексема {: в теле определения.
\ Штатное : не переопределяется; {: immediate и само берёт тело.
\ ---------------------------------------------------------------------
S" :" V-XT-OF CONSTANT V-OLD-COLON

\ Штатное : вызывается вложенно, чтобы ; из V-CLOSE закрывал его сбалансированно.
: : ( "name" -- )
  V-MODE @ IF 0 V-MODE ! STATE @ IF 0 STATE ! THEN THEN
  0 V-HOOK !
  V-OLD-COLON EXECUTE ;

: {:
  STATE @ 0= IF S" {:: only inside a definition" TYPE CR ABORT THEN
  V-HOOK @ 0= IF S" {:: only in a :name definition" TYPE CR ABORT THEN
  V-START
  S" :}" V-{
  V-BODY
  V-FINISH ;
IMMEDIATE

: {f
  STATE @ 0= IF S" {f: only inside a definition" TYPE CR ABORT THEN
  V-HOOK @ 0= IF S" {f: only in a :name definition" TYPE CR ABORT THEN
  V-START
  -1 V-LFP !
  S" f}" V-{
  V-BODY
  V-FINISH ;
IMMEDIATE
\ f{: ... :} - новый синтаксис FP-локалей (терминатор :}; {f ... f} оставлен для совместимости)
: f{:
  STATE @ 0= IF S" f{: only inside a definition" TYPE CR ABORT THEN
  V-HOOK @ 0= IF S" f{: only in a :name definition" TYPE CR ABORT THEN
  V-START
  -1 V-LFP !
  S" :}" V-{
  V-BODY
  V-FINISH ;
IMMEDIATE

\ ---- Unified entry: :name ... ; is the only vcompiler trigger ----
\ The hook creates the header only; locals go through {: inside it.
: V-HEADER ( a u -- )
  V-ORD-PUSH
  2DUP DUP V-NAMELEN ! V-NAME SWAP MOVE
  1 V-HOOK !
  SHEADER
  V-NAME V-NAMELEN @ GET-CURRENT SEARCH-WORDLIST DUP IF DROP V-SELFXT ! ELSE DROP THEN
  HIDE ENTER-COMPILATION HERE V-BFROM ! ;

' NOTFOUND CONSTANT OLD-NOTFOUND
: NOTFOUND { a u }
  a C@ [CHAR] : = IF a 1+ u 1- V-HEADER
  ELSE
    u 0 > a u + 1- C@ DUP [CHAR] { = SWAP 40 = OR AND
    V-HOOK @ 0 <> AND V-MODE @ 0= AND
    IF a u V-START-BODY
    ELSE a u V-MAC-EVAL 0= IF a u OLD-NOTFOUND EXECUTE THEN
    THEN
  THEN ;
S" lib\ext\vcfp.f" INCLUDED

\ SEE для макросов: имя макроса -> печать его текста, иначе обычный SEE
[UNDEFINED] SEE [IF]
: SEE ( "name" -- ) S" SEE: disasm.f missing" TYPE CR ABORT ;
[ELSE]
' SEE CONSTANT V-OLD-SEE
: SEE ( "name" -- )
  >IN @ >R
  BL WORD COUNT 2DUP V-MAC? 2DUP OR IF
    TYPE S"   (macro)" TYPE CR 2DROP R> DROP
  ELSE
    2DROP 2DROP R> >IN ! V-OLD-SEE EXECUTE
  THEN ;
[THEN]
