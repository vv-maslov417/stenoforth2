\ stenoforth32

0 VALUE NRUNS
: SEET
' xt\ 0. tics!d 0. ns!d 0. mcs\ ms\ 0. t1!d 0. t2!d 0. ovh!d 0. pr1\ pr2\
DAC=TSCP DUP A=D  -> t1 A=C DUP  -> pr1
DAC=TSCP DUP A=D  -> t2 A=C DUP  -> pr2
t2 t1 D-  -> ovh
xt WordByAddr CR TYPE ."            (10**" NRUNS . ." runs)" CR
DAC=TSCP DUP A=D 2DUP  -> t1 A=C DUP  -> pr1
xt ^A
DAC=TSCP DUP A=D  -> t2 A=C DUP  -> pr2
t2 t1 D- ovh D-  -> tics
\ ." pr: " pr1 . pr2 . CR
tics 10. D* 44. D/  -> ns
ns      1000. D/ DROP  -> mcs
mcs     1000 /  -> ms
\ ." T1 = "
\ tics            D. ." tics "
\ ms               . ." ms "
\ mcs ms  1000 * - . ." us "
\ ns DROP mcs  1000 * - . ." ns " CR
xt ^A xt ^A xt ^A xt ^A
DAC=TSCP DUP A=D  -> t1 A=C DUP  -> pr1
xt ^A
DAC=TSCP DUP A=D  -> t2 A=C DUP  -> pr2
t2 t1 D- ovh 4. D/ D-  -> tics
." pr: " pr1 . pr2 . CR
tics 10. D* 44. D/  -> ns
ns      1000. D/ DROP  -> mcs
mcs     1000 /  -> ms
." T = "
tics            D. ." tics "
ms               . ." ms "
mcs ms  1000 * - . ." us "
ns DROP mcs  1000 * - . ." ns " CR
S0 @ SP! 0 TO NRUNS
;

: sseet ;
