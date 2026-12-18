\ =====================================================================
\ mt-dsl.f - краткая запись реальной многопоточности для SP-Forth 4.30
\   + обобщённый запуск N компилирующих потоков (параллельная компиляция)
\
\ Входит в образ spf430.exe (словарь MT-DSL, в FORTH не экспортируется).
\ Использование:   ALSO MT-DSL ... PREVIOUS
\ Внешних библиотек нет - только KERNEL32.
\ Каждому потоку-компилятору даётся TEMP-WORDLIST: свой словарь и свой DP,
\ поэтому потоки компилируют параллельно, не затирая словарь FORTH.
\
\ Параллельная компиляция:
\   n MT-C-INIT              создать n потоков-компиляторов (в главном потоке)
\   ['] ACT MT-C-RUN         запустить n потоков; ACT ( i -- ) - тело потока i
\     в ACT текущий словарь свой и он первый в порядке поиска: компилируйте
\     : ... ; / EVALUATE, результат пишите i MT-C-RES!
\   i MT-C-XT  i MT-C-RES@  i MT-C-ERR  i MT-C-WID  a u i MT-C-FIND
\   MT-C-FREE                освободить области (xt и имена дальше недействительны)
\   n MT-C-DEMO              демонстрация: n потоков компилируют MTC-THWORD
\ =====================================================================

[DEFINED] MT-DSL [IF]
\ модуль уже загружен (образ или повторное подключение)
[ELSE]

MODULE: MT-DSL

WINAPI: WaitForSingleObject        KERNEL32.DLL
WINAPI: SetThreadAffinityMask      KERNEL32.DLL
WINAPI: CreateMutexA               KERNEL32.DLL
WINAPI: ReleaseMutex               KERNEL32.DLL
WINAPI: InitializeCriticalSection  KERNEL32.DLL
WINAPI: EnterCriticalSection       KERNEL32.DLL
WINAPI: LeaveCriticalSection       KERNEL32.DLL

-1 CONSTANT INFINITE

\ --- данные ---
: SHARED ( "name" init -- ) PARSE-NAME 2DUP CREATED PARSE-NAME EVALUATE , DOES> ;
: TLS    ( "name" -- ) USER-VALUE ;

\ --- защита ---
: MUTEX ( "name" -- ) CREATE 0 0 0 CreateMutexA DUP 0= ABORT" MT: mutex" , DOES> @ ;
: LOCK   ( h -- ) INFINITE SWAP WaitForSingleObject DROP ;
: UNLOCK ( h -- ) ReleaseMutex DROP ;
: WITH-LOCK { xt h -- } h LOCK xt CATCH h UNLOCK THROW ;

: CRIT  ( "name" -- ) CREATE HERE 6 CELLS ALLOT DUP InitializeCriticalSection DROP DOES> ;
: CRIT-ENTER ( cs -- ) EnterCriticalSection DROP ;
: CRIT-LEAVE ( cs -- ) LeaveCriticalSection DROP ;
: WITH-CRIT { xt c -- } c CRIT-ENTER xt CATCH c CRIT-LEAVE THROW ;

\ --- потоки ---
8 CONSTANT MT-MAX
CREATE MT-TID MT-MAX CELLS ALLOT
VARIABLE MT-N

: SPAWN ( x task -- tid )
  START DUP 0= ABORT" MT: thread not started"
  MT-N @ MT-MAX < IF DUP MT-TID MT-N @ CELLS + ! 1 MT-N +! THEN ;

: JOIN ( tid -- ) INFINITE SWAP WaitForSingleObject DROP ;
: JOIN-ALL ( -- ) MT-N @ 0 ?DO MT-TID I CELLS + @ JOIN LOOP 0 MT-N ! ;
: PIN ( tid mask -- ) SWAP SetThreadAffinityMask DROP ;
: WAIT-GO ( go -- ) BEGIN DUP @ 0= WHILE 1 PAUSE REPEAT DROP ;

\ --- параллельная компиляция: N потоков, у каждого свой словарь и область DP ---

8 CONSTANT MT-C-MAX
1048576 VALUE MT-C-SIZE            \ размер области кода на поток, байт

: MT-C-MK ( "name" -- ) CREATE MT-C-MAX CELLS ALLOT ;
MT-C-MK MT-C-WIDS
MT-C-MK MT-C-XTS
MT-C-MK MT-C-ERRS
MT-C-MK MT-C-DPS
MT-C-MK MT-C-RESS
MT-C-MK MT-C-DONE
VARIABLE MT-C-N     0 MT-C-N !
VARIABLE MT-C-GO    0 MT-C-GO !
VARIABLE MT-C-ACT
VARIABLE MT-C-OLDSZ

: MT-C-AT ( i arr -- addr ) SWAP CELLS + ;
: MT-C-0! ( i arr -- ) MT-C-AT 0 SWAP ! ;

: MT-C-FREE ( -- )                 \ освободить области; слова потоков дальше недействительны
  MT-C-N @ 0 ?DO
     I MT-C-WIDS MT-C-AT @ DUP IF FREE-WORDLIST THEN
     I MT-C-WIDS MT-C-0!
     I MT-C-XTS MT-C-0!
     I MT-C-ERRS MT-C-0!
     I MT-C-DPS MT-C-0!
     I MT-C-RESS MT-C-0!
     I MT-C-DONE MT-C-0!
  LOOP
  0 MT-C-N ! ;

: MT-C-INIT { n -- }               \ подготовить n потоков-компиляторов (в главном потоке)
  n 1 < n MT-C-MAX > OR IF ABORT" MT-C: bad n" THEN
  MT-C-FREE
  n MT-C-N !
  WL_SIZE MT-C-OLDSZ !
  MT-C-SIZE TO WL_SIZE
  MT-C-N @ 0 ?DO
     TEMP-WORDLIST I MT-C-WIDS MT-C-AT !
     I MT-C-XTS MT-C-0!
     I MT-C-ERRS MT-C-0!
     I MT-C-DPS MT-C-0!
     I MT-C-RESS MT-C-0!
     I MT-C-DONE MT-C-0!
  LOOP
  MT-C-OLDSZ @ TO WL_SIZE
  0 MT-C-GO ! ;

: MT-C-WORKER ( i -- )             \ тело компилирующего потока
  { i }
  i MT-C-WIDS MT-C-AT @ SET-CURRENT
  GET-ORDER i MT-C-WIDS MT-C-AT @ SWAP 1+ SET-ORDER
  MT-C-GO WAIT-GO
  i MT-C-ACT @ CATCH
  i MT-C-ERRS MT-C-AT !
  i MT-C-WIDS MT-C-AT @ LATEST-NAME-IN DUP IF NAME> ELSE DROP 0 THEN
  i MT-C-XTS MT-C-AT !
  HERE i MT-C-DPS MT-C-AT !
  1 i MT-C-DONE MT-C-AT !
  TERMINATE ;

' MT-C-WORKER TASK: MT-C-TASK

: MT-C-RUN ( xt -- )               \ запустить MT-C-N потоков; xt ( i -- ) - что компилировать
  MT-C-N @ 0= IF ABORT" MT-C: no init" THEN
  MT-C-ACT !
  0 MT-C-GO !
  MT-C-N @ 0 ?DO I MT-C-ERRS MT-C-0! I MT-C-XTS MT-C-0! I MT-C-DONE MT-C-0! LOOP
  MT-C-N @ 0 ?DO I MT-C-TASK SPAWN DROP LOOP
  1 MT-C-GO !
  JOIN-ALL ;

\ --- доступ к результатам потока i ---
: MT-C-WID   ( i -- wid )     MT-C-WIDS MT-C-AT @ ;
: MT-C-XT    ( i -- xt )      MT-C-XTS  MT-C-AT @ ;
: MT-C-ERR   ( i -- code )    MT-C-ERRS MT-C-AT @ ;
: MT-C-DP    ( i -- addr )    MT-C-DPS  MT-C-AT @ ;
: MT-C-DONE? ( i -- fl )      MT-C-DONE MT-C-AT @ ;
: MT-C-RES!  ( x i -- )       MT-C-RESS MT-C-AT ! ;
: MT-C-RES@  ( i -- x )       MT-C-RESS MT-C-AT @ ;
: MT-C-FIND  ( a u i -- xt|0 )
  MT-C-WID DUP IF SEARCH-WORDLIST IF EXIT THEN DROP 0 ELSE DROP 0 THEN ;

\ --- демонстрация: N потоков компилируют одноимённое слово в свои словари ---
: MT-C-DEMO-ACT ( i -- ) { i }
  i 10 * 7 +
  S" VARIABLE MTC-SEED : MTC-THWORD MTC-SEED @ 1+ ; MTC-SEED ! MTC-THWORD" EVALUATE
  i MT-C-RES! ;

: MT-C-DEMO ( n -- ) { n }
  n MT-C-INIT
  ['] MT-C-DEMO-ACT MT-C-RUN
  CR S" MT-C-DEMO: threads=" TYPE n .
  n 0 ?DO
    CR S"  i=" TYPE I .
    S"  res=" TYPE I MT-C-RES@ .
    S"  err=" TYPE I MT-C-ERR .
    S"  xt-call=" TYPE I MT-C-XT DUP IF EXECUTE ELSE DROP THEN .
  LOOP CR
  MT-C-FREE ;

;MODULE

[THEN]