\ stenoforth32
\ Единый файл синонимов: имена слов в нижнем регистре.
\ Объединены w-fix.f, w-fix2.f, w-fix3.f, w-fix4.f, w-fix5.f.
\ Подключать после synonym.f (~stenoforth2-1\lib\synonym.f).

\ ?syn - тихий синоним: если исходного слова нет, синоним не создаётся,
\ ошибки -321 THROW не будет.
: ?syn ( a1 u1 a2 u2 -- )
  2>R 2DUP SFIND
  IF   DROP 2R> ENROLL-SYNONYM
  ELSE DROP DROP DROP 2R> 2DROP
  THEN ;

\ ================================================================
\ часть 0: синонимы через SYNONYM (бывший w-fix.f)

\ перевод часто используемых имен слов в нижний регистр
: 2LIT, SWAP LIT, LIT, ;
SYNONYM c@                    C@
SYNONYM w@                    W@
SYNONYM c!                    C!
SYNONYM w!                    W!
SYNONYM c,                    C,
SYNONYM w,                    W,
SYNONYM d+                    D+
SYNONYM d-                    D-
\ SYNONYM d*                    D*
\ SYNONYM d/                    D/
SYNONYM .bl                   .BL
SYNONYM dup                   DUP
SYNONYM 2dup                  2DUP
SYNONYM drop                  DROP
SYNONYM 2drop                 2DROP
SYNONYM swap                  SWAP
SYNONYM 2swap                 2SWAP
SYNONYM over                  OVER
SYNONYM 2over                 2OVER
SYNONYM nip                   NIP
SYNONYM tuck                  TUCK
SYNONYM rot                   ROT
SYNONYM -rot                  -ROT
SYNONYM pick                  PICK
SYNONYM roll                  ROLL

SYNONYM sp@                   SP@
SYNONYM sp!                   SP!
SYNONYM depth                 DEPTH
SYNONYM .sn                   .SN
: >r    S" >R"    EVALUATE ; IMMEDIATE
: 2>r   S" 2>R"   EVALUATE ; IMMEDIATE
: r>    S" R>"    EVALUATE ; IMMEDIATE
: 2r>   S" 2R>"   EVALUATE ; IMMEDIATE
SYNONYM r@                    R@
SYNONYM 2r@                   2R@
SYNONYM rp@                   RP@
SYNONYM rp!                   RP!
: rdrop S" RDROP" EVALUATE ; IMMEDIATE
SYNONYM rallot                RALLOT
SYNONYM s0                    S0
SYNONYM r0                    R0

SYNONYM char                  CHAR
SYNONYM [char]                [CHAR]
SYNONYM bl                    BL
SYNONYM space                 SPACE
SYNONYM spaces                SPACES
SYNONYM d.                    D.
SYNONYM cr                    CR
SYNONYM hex                   HEX
SYNONYM decimal               DECIMAL
SYNONYM type                  TYPE
SYNONYM or                    OR
SYNONYM xor                   XOR
SYNONYM and                   AND
SYNONYM invert                INVERT
SYNONYM lshift                LSHIFT
SYNONYM rshift                RSHIFT
SYNONYM dump                  DUMP
SYNONYM \eof                  \EOF
SYNONYM s>d                   S>D
SYNONYM (d.)                  (D.)

SYNONYM true                  TRUE
SYNONYM false                 FALSE
SYNONYM if                    IF
SYNONYM else                  ELSE
SYNONYM then                  THEN
SYNONYM case                  CASE
SYNONYM of                    OF
SYNONYM endof                 ENDOF
SYNONYM endcase               ENDCASE

SYNONYM begin                 BEGIN
SYNONYM again                 AGAIN
SYNONYM until                 UNTIL
SYNONYM while                 WHILE
SYNONYM repeat                REPEAT

: do    S" DO"    EVALUATE ; IMMEDIATE
: ?do   S" ?DO"   EVALUATE ; IMMEDIATE
SYNONYM ado                   aDO
SYNONYM i+                    I+
SYNONYM i                     I
SYNONYM j                     J
SYNONYM leave                 LEAVE
SYNONYM unloop                UNLOOP
: loop  S" LOOP"  EVALUATE ; IMMEDIATE
: +loop S" +LOOP" EVALUATE ; IMMEDIATE

SYNONYM create                CREATE
SYNONYM created               CREATED
SYNONYM does>                 DOES>
SYNONYM aligned               ALIGNED
SYNONYM align                 ALIGN
SYNONYM align-nop             ALIGN-NOP
SYNONYM align-bytes           ALIGN-BYTES

SYNONYM dp                    DP
SYNONYM here                  HERE
SYNONYM allot                 ALLOT
SYNONYM cell                  CELL
SYNONYM cells                 CELLS

SYNONYM constant              CONSTANT
SYNONYM variable              VARIABLE
SYNONYM value                 VALUE
SYNONYM 2variable             2VARIABLE
SYNONYM 2value                2VALUE
SYNONYM vect                  VECT
SYNONYM ->vect                ->VECT
SYNONYM ->variable            ->VARIABLE
SYNONYM user                  USER
SYNONYM user-value            USER-VALUE
SYNONYM user-create           USER-CREATE
SYNONYM user-allot            USER-ALLOT
: to POSTPONE TO ; IMMEDIATE \ присваивание: VALUE в обычном режиме, локал внутри { ... }
SYNONYM allocate              ALLOCATE
SYNONYM resize                RESIZE
SYNONYM free                  FREE
SYNONYM throw                 THROW
SYNONYM recurse               RECURSE
SYNONYM latest                LATEST
SYNONYM last                  LAST
SYNONYM last-cfa              LAST-CFA
SYNONYM last-non              LAST-NON
SYNONYM literal               LITERAL
SYNONYM 2literal              2LITERAL
SYNONYM fliteral              FLITERAL
SYNONYM lit,                  LIT,
SYNONYM slit,                 SLIT,
SYNONYM rlit,                 RLIT,
SYNONYM 2lit,                 2LIT,
SYNONYM dlit,                 DLIT,
SYNONYM compile,              COMPILE,
SYNONYM [compile]             [COMPILE]
SYNONYM number?               NUMBER?
SYNONYM :noname               :NONAME
SYNONYM erase                 ERASE
SYNONYM fill                  FILL
SYNONYM compare               COMPARE
SYNONYM search                SEARCH
SYNONYM cmove>                CMOVE>
SYNONYM cmove                 CMOVE
SYNONYM move                  MOVE
SYNONYM emit                  EMIT
SYNONYM spmove                SPMOVE
SYNONYM spdrop                SPDROP
SYNONYM sp>mem                SP>MEM
SYNONYM key                   KEY
SYNONYM within                WITHIN
SYNONYM min                   MIN
SYNONYM max                   MAX
SYNONYM abs                   ABS
SYNONYM negate                NEGATE
SYNONYM mod                   MOD
SYNONYM /mod                  /MOD
SYNONYM umod                  UMOD
SYNONYM evaluate              EVALUATE
SYNONYM postpone              POSTPONE
SYNONYM execute               EXECUTE
SYNONYM immediate             IMMEDIATE
SYNONYM base                  BASE
SYNONYM state                 STATE
SYNONYM warning               WARNING

SYNONYM s,                    S,
SYNONYM s"                    S"
SYNONYM abort"                ABORT"
SYNONYM nextword              NextWord
SYNONYM wordbyaddr            WordByAddr
SYNONYM parse-name            PARSE-NAME
SYNONYM parse                PARSE

SYNONYM forth                 FORTH
SYNONYM vocabulary            VOCABULARY
SYNONYM order                 ORDER
SYNONYM only                  ONLY
SYNONYM also                  ALSO
SYNONYM definitions           DEFINITIONS
SYNONYM previous              PREVIOUS
SYNONYM context               CONTEXT
SYNONYM current               CURRENT
SYNONYM module:               MODULE:
SYNONYM ;module               ;MODULE
SYNONYM notfound              NOTFOUND
SYNONYM sfind                 SFIND

SYNONYM words                 WORDS
SYNONYM id.                   ID.
SYNONYM name>                 NAME>
SYNONYM name>f                NAME>F
SYNONYM name>c                NAME>C

SYNONYM seet                  SEET
SYNONYM set-opt               SET-OPT
SYNONYM dis-opt               DIS-OPT

SYNONYM exit                  EXIT
SYNONYM task:                 TASK:
SYNONYM start                 START
SYNONYM stop                  STOP
SYNONYM suspend               SUSPEND
SYNONYM resume                RESUME
SYNONYM pause                 PAUSE

SYNONYM >in                   >IN
SYNONYM refill                REFILL
SYNONYM /string               /STRING
\ SYNONYM x>in                  X>IN
\ SYNONYM xdp                   XDP
SYNONYM source                SOURCE
\ SYNONYM xsource               XSOURCE
SYNONYM source-id             SOURCE-ID
SYNONYM curstr                CURSTR
\ SYNONYM xcurstr               XCURSTR
SYNONYM count                 COUNT
\ SYNONYM xfp                   XFP
SYNONYM tib                   TIB
SYNONYM #tib                  #TIB
SYNONYM file-position         FILE-POSITION
SYNONYM reposition-file       REPOSITION-FILE
\ SYNONYM xn                    XN
\ SYNONYM $label                $LABEL
SYNONYM randomize             RANDOMIZE
SYNONYM choose                CHOOSE
SYNONYM i:                    I:
SYNONYM export                EXPORT
SYNONYM _compile,             _COMPILE,
SYNONYM ?comp                 ?COMP
\ SYNONYM //                    \
\ SYNONYM ///                   \EOF


\ ================================================================
\ бывший w-fix2.f
\ фикс. точка: слова ядра SPF429 в нижнем регистре, часть 1

S" !CSP" S" !csp" ?syn                   \ ```
S" #(SIGNED)" S" #(signed)" ?syn         \ ```

S" $C+!" S" $c+!" ?syn                         \ ```
S" $LABEL" S" $label" ?syn
S" &INTERPRET" S" &interpret" ?syn             \ ```
S" (ADDR.)" S" (addr.)" ?syn                   \ ```
S" (DECODE-ERROR)" S" (decode-error)" ?syn     \ ```
S" (DOES1)" S" (does1)" ?syn                   \ ```
S" (DOES2)" S" (does2)" ?syn                   \ ```
S" (ENVIR?)" S" (envir?)" ?syn                 \ ```
S" (F.)" S" (f.)" ?syn                         \ ```
S" (FATAL-HANDLER1)" S" (fatal-handler1)" ?syn \ ```
S" (INCLUDED)" S" (included)" ?syn             \ ```
S" (INCLUDED1)" S" (included1)" ?syn           \ ```
S" (INIT)" S" (init)" ?syn                     \ ```
S" (OPTIONS)" S" (options)" ?syn               \ ```
S" (T0)" S" (t0)" ?syn                         \ ```
S" (TITLE)" S" (title)" ?syn                   \ ```


S" /CHAR" S" /char" ?syn                       \ ```
S" /SYSTEMTIME" S" /systemtime" ?syn           \ ```
S" ?CS" S" ?cs" ?syn
S" ?CSP" S" ?csp" ?syn

S" ?DUP" S" ?dup" ?syn
S" ?ERROR" S" ?error" ?syn
S" ?FSTRICT" S" ?fstrict" ?syn

S" ?IS-COMMA" S" ?is-comma" ?syn
S" ?LITERAL" S" ?literal" ?syn
S" ?LITERAL1" S" ?literal1" ?syn
S" ?LITERAL2" S" ?literal2" ?syn
S" ?MINUS" S" ?minus" ?syn

S" ?PRINT-EXP" S" ?print-exp" ?syn

S" ?SLITERAL" S" ?sliteral" ?syn
S" ?SLITERAL1" S" ?sliteral1" ?syn
S" ?SLITERAL2" S" ?sliteral2" ?syn
S" ?SLITERAL2_H" S" ?sliteral2_h" ?syn
S" ?STACK" S" ?stack" ?syn


\ ================================================================
\ бывший w-fix3.f
\ фикс. точка: слова ядра SPF429 в нижнем регистре, часть 2

S" [DEFINED]" S" [defined]" ?syn
S" [ELSE]" S" [else]" ?syn
S" [IF]" S" [if]" ?syn
S" [IFDEF]" S" [ifdef]" ?syn
S" [IFNDEF]" S" [ifndef]" ?syn
S" [THEN]" S" [then]" ?syn
S" [UNDEFINED]" S" [undefined]" ?syn
S" __WIN:" S" __win:" ?syn

S" +CSP" S" +csp" ?syn
S" +HomeDirName" S" +homedirname" ?syn
S" +PLACE" S" +place" ?syn
S" <MAIN>" S" <main>" ?syn

S" >OUT" S" >out" ?syn


S" ALIGN-BYTES-CONSTANT" S" align-bytes-constant" ?syn
S" ALSO!" S" also!" ?syn
S" ANSI>OEM" S" ansi>oem" ?syn
S" AT-EXC-DUMP" S" at-exc-dump" ?syn
S" AT-PROCESS-STARTING" S" at-process-starting" ?syn
S" AT-THREAD-STARTING" S" at-thread-starting" ?syn
S" B!" S" b!" ?syn
S" B," S" b," ?syn
S" B@" S" b@" ?syn

S" BEHAVIOR" S" behavior" ?syn
S" BEHAVIOR!" S" behavior!" ?syn
S" BIN-SLITERAL" S" bin-sliteral" ?syn
S" BLANK" S" blank" ?syn
S" BLK" S" blk" ?syn


S" BYE" S" bye" ?syn

S" C+PLACE" S" c+place" ?syn


S" CALLBACK:" S" callback:" ?syn
S" CALLOC" S" calloc" ?syn

S" CDR-BY-NAME" S" cdr-by-name" ?syn

S" CGI?" S" cgi?" ?syn
S" CGI-OPTIONS" S" cgi-options" ?syn
S" CHAR-UPPERCASE" S" char-uppercase" ?syn
S" CLITERAL" S" cliteral" ?syn
S" COLS" S" cols" ?syn
S" COMMANDLINE-OPTIONS" S" commandline-options" ?syn


S" C-SMUDGE" S" c-smudge" ?syn
S" CSP" S" csp" ?syn
S" -CSP" S" -csp" ?syn
S" CSP@" S" csp@" ?syn

S" DECODE-ERROR" S" decode-error" ?syn
S" DEFAULT-16BIT" S" default-16bit" ?syn
S" DEFAULT-16BIT?" S" default-16bit?" ?syn
S" DEFAULT-32BIT" S" default-32bit" ?syn
S" DEFER" S" defer" ?syn

S" DISASSEMBLER" S" disassembler" ?syn
S" DONE" S" done" ?syn
S" DOUBLE?" S" double?" ?syn
S" DP-LOCATION" S" dp-location" ?syn

S" DUMP-EXCEPTION-HEADER" S" dump-exception-header" ?syn
S" DUMP-TRACE" S" dump-trace" ?syn
S" DUMP-TRACE-SHRUNKEN" S" dump-trace-shrunken" ?syn
S" DUMP-TRACE-USING-REGS" S" dump-trace-using-regs" ?syn
S" DUP>R" S" dup>r" ?syn

S" ENVIRONMENT?" S" environment?" ?syn
S" ENVIRONMENT-WORDLIST" S" environment-wordlist" ?syn
S" ER-A" S" er-a" ?syn
S" ERASE-IMPORTS" S" erase-imports" ?syn
S" ERR-DATA" S" err-data" ?syn
S" ERR-EXIT" S" err-exit" ?syn
S" ERR-FILE" S" err-file" ?syn
S" ERR-IN#" S" err-in#" ?syn
S" ERR-LINE" S" err-line" ?syn
S" ERR-LINE#" S" err-line#" ?syn
S" ERR-NUMBER" S" err-number" ?syn
S" ERROR" S" error" ?syn


\ ================================================================
\ бывший w-fix4.f
\ фикс. точка: слова ядра SPF429 в нижнем регистре, часть 3

S" ERROR2" S" error2" ?syn
S" ERR-STRING" S" err-string" ?syn
S" ER-U" S" er-u" ?syn

S" EVALUATE-WITH" S" evaluate-with" ?syn
S" EVAL-WORD" S" eval-word" ?syn
S" EXC-DUMP1" S" exc-dump1" ?syn
S" EXPORTS-RVA" S" exports-rva" ?syn
S" EXPORTS-SIZE" S" exports-size" ?syn
S" EXTERN" S" extern" ?syn
S" F=AH" S" f=ah" ?syn
S" FATAL-HANDLER1" S" fatal-handler1" ?syn
S" FCON-E" S" fcon-e" ?syn
S" FEMIT" S" femit" ?syn
S" FFORM" S" fform" ?syn
S" FFORM-EXP" S" fform-exp" ?syn
S" FIELD" S" field" ?syn
S" FIND1" S" find1" ?syn
S" FIND-FULLNAME" S" find-fullname" ?syn
S" FIND-FULLNAME1" S" find-fullname1" ?syn
S" FINF-ADDR" S" finf-addr" ?syn
S" FLOAT-PAD" S" float-pad" ?syn
S" FORTH_ERROR" S" forth_error" ?syn

S" F-SIZE" S" f-size" ?syn
S" FTYPE" S" ftype" ?syn

S" GetLocalTime" S" getlocaltime" ?syn
S" GET-ORDER" S" get-order" ?syn
S" GetTickCount" S" gettickcount" ?syn

S" H." S" h." ?syn
S" H.N" S" h.n" ?syn
S" H.R" S" h.r" ?syn
S" HEADER" S" header" ?syn
S" HEAP-COPY" S" heap-copy" ?syn
S" HEX-SLITERAL" S" hex-sliteral" ?syn
S" HHH-SLITERAL" S" hhh-sliteral" ?syn
S" HIDE" S" hide" ?syn
S" IMAGE-BASE" S" image-base" ?syn
S" IMAGE-BEGIN" S" image-begin" ?syn
S" IMAGE-SIZE" S" image-size" ?syn
S" INCLUDED" S" included" ?syn
S" INCLUDED_STD" S" included_std" ?syn
S" INCLUDE-DEPTH" S" include-depth" ?syn
S" INCLUDED-EXISTING" S" included-existing" ?syn
S" INCLUDE-FILE" S" include-file" ?syn
S" INCLUDE-PROBE" S" include-probe" ?syn
S" IN-EXCEPTION" S" in-exception" ?syn
S" INIT" S" init" ?syn
S" INST" S" inst" ?syn
S" INTERPRET" S" interpret" ?syn
S" INTERPRET_" S" interpret_" ?syn

S" LAST-WORD" S" last-word" ?syn
S" L-CAS#" S" l-cas#" ?syn
S" LE\R=@R" S" le\r=@r" ?syn
S" LE\R=@RR" S" le\r=@rr" ?syn
S" LE\R=R" S" le\r=r" ?syn
S" LE\wR=@R" S" le\wr=@r" ?syn
S" LE\wR=@RR" S" le\wr=@rr" ?syn
S" LE\wR=R" S" le\wr=r" ?syn
S" LIB-ERROR1" S" lib-error1" ?syn
S" LIKE" S" like" ?syn
S" L-MNEM" S" l-mnem" ?syn
S" LOAD-LEX" S" load-lex" ?syn
S" MAIN1" S" main1" ?syn
S" MAINX" S" mainx" ?syn
S" MATCH-SIMPLE" S" match-simple" ?syn
S" MAX$@" S" max$@" ?syn
S" MAXCOUNTED" S" maxcounted" ?syn
S" MAXSTRING" S" maxstring" ?syn
S" MAX-WORD-SIZE" S" max-word-size" ?syn
S" MPREC" S" mprec" ?syn

S" OEM>ANSI" S" oem>ansi" ?syn
S" OFF" S" off" ?syn
S" OK" S" ok" ?syn
S" OK1" S" ok1" ?syn
S" OPTIONS" S" options" ?syn
S" ORG-ADDR" S" org-addr" ?syn
S" OS-API" S" os-api" ?syn

S" PAD-COUNT" S" pad-count" ?syn
S" PARSE-AREA@" S" parse-area@" ?syn
S" PARSE-BEFORE" S" parse-before" ?syn
S" PARSE-FOR" S" parse-for" ?syn
S" PAST-COMMA" S" past-comma" ?syn

S" PLACE" S" place" ?syn
S" PLATFORM" S" platform" ?syn

S" POOL-INIT" S" pool-init" ?syn

S" POST?" S" post?" ?syn
S" PROC-ERROR1" S" proc-error1" ?syn
S" PROCESS-ERR" S" process-err" ?syn
S" PROCESS-ERR1" S" process-err1" ?syn
S" PROCESS-INIT" S" process-init" ?syn

S" QUIT" S" quit" ?syn


\ ================================================================
\ бывший w-fix5.f
\ фикс. точка: слова ядра SPF429 в нижнем регистре, часть 4


S" R>DROP" S" r>drop" ?syn

S" RANDOM" S" random" ?syn

S" RECEIVE-WITH" S" receive-with" ?syn
S" RECEIVE-WITH-XT" S" receive-with-xt" ?syn
S" REQUIRE" S" require" ?syn
S" REQUIRED" S" required" ?syn
S" RESOURCES-RVA" S" resources-rva" ?syn
S" RESOURCES-SIZE" S" resources-size" ?syn
S" RESTORE-SOURCE" S" restore-source" ?syn
S" RND" S" rnd" ?syn

S" SALLOC" S" salloc" ?syn
S" SAVE" S" save" ?syn
S" SAVE-ERR" S" save-err" ?syn
S" SAVE-SOURCE" S" save-source" ?syn
S" S-CSP" S" s-csp" ?syn
S" SEARCH&SKIP" S" search&skip" ?syn
S" SEARCH-WORDLIST1" S" search-wordlist1" ?syn
S" SEARCH-WORDLIST-NFA" S" search-wordlist-nfa" ?syn
S" SEED" S" seed" ?syn
S" SEEN-ERR" S" seen-err" ?syn
S" SEEN-ERR?" S" seen-err?" ?syn
S" SET-ORDER" S" set-order" ?syn
S" SHEADER" S" sheader" ?syn
S" SHEADER1" S" sheader1" ?syn
S" SHOW-NAME" S" show-name" ?syn
S" SHOW-NEXT?" S" show-next?" ?syn
S" SkipBomUtf8" S" skipbomutf8" ?syn
S" SLITERAL" S" sliteral" ?syn

S" SMUDGE" S" smudge" ?syn
S" SNUMBER" S" snumber" ?syn

S" SPCS" S" spcs" ?syn
S" SPCS-MAX" S" spcs-max" ?syn
S" SPF-INI" S" spf-ini" ?syn
S" SPF-INIT?" S" spf-init?" ?syn

S" STACK" S" stack" ?syn
S" STACK-ADDR." S" stack-addr." ?syn
S" ST-COMP" S" st-comp" ?syn
S" SUBSTRING-OPTIONS" S" substring-options" ?syn

S" SYSTEMTIME" S" systemtime" ?syn
S" TASK" S" task" ?syn
S" TERMINATE" S" terminate" ?syn
S" THREAD-ID" S" thread-id" ?syn
S" TIME&DATE" S" time&date" ?syn
S" TITLE" S" title" ?syn
S" TRACE-HEAD-SIZE" S" trace-head-size" ?syn
S" TRACE-TAIL-SIZE" S" trace-tail-size" ?syn
S" TranslateFlow" S" translateflow" ?syn
S" TYPE0" S" type0" ?syn
S" ULIKE" S" ulike" ?syn
S" UMAX" S" umax" ?syn
S" UPC" S" upc" ?syn
S" UPPERCASE" S" uppercase" ?syn
S" USER-ALIGNED" S" user-aligned" ?syn
S" USER-EXIT" S" user-exit" ?syn
S" USER-INIT" S" user-init" ?syn
S" USER-VECT" S" user-vect" ?syn
S" VocByNFA" S" vocbynfa" ?syn
S" vocLocalsSupport" S" voclocalssupport" ?syn
S" VOC-NAME." S" voc-name." ?syn
S" VOCS" S" vocs" ?syn
S" W-CNT" S" w-cnt" ?syn
S" wDA=wA" S" wda=wa" ?syn
S" wDay" S" wday" ?syn
S" wDayOfWeek" S" wdayofweek" ?syn
S" wHour" S" whour" ?syn
S" WildCardsSupport" S" wildcardssupport" ?syn
S" WINAPI:" S" winapi:" ?syn
S" WINAPLINK" S" winaplink" ?syn
S" wMilliseconds" S" wmilliseconds" ?syn
S" wMinute" S" wminute" ?syn
S" wMonth" S" wmonth" ?syn
S" WNDPROC:" S" wndproc:" ?syn
S" WORD" S" word" ?syn

S" wSecond" S" wsecond" ?syn
S" wYear" S" wyear" ?syn

S" XXX-SLITERAL" S" xxx-sliteral" ?syn

S" ZALLOC" S" zalloc" ?syn

