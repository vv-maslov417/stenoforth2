\ генератор перестановок символов в строке без повторов
\ переработка gps.f: { .. } локалы вместо жонглирования стеком возвратов
\ проверка:
\   s" 1111444466666666" 2DUP VARIANTS .( variants: ) . type cr cr

: cswapa { a1 a2 -- }
  a1 c@  a2 c@  a1 c!  a2 c! ;

\ char a2 a1 -- t/f
\ оставлено как есть: низкоуровневый поиск, поведение сохранено 1:1
: cnotfinda
  a| L4: 0 a=[p?
     L1  J=  bl=[a 4 bl=[p?
     L2  J=  ai
     L4  JMP
     L1: a=1
     L3  JMP
     L2: a^a
     L3: 8 pa
  |a
;

1 value notype

\ cnt s a u -- cnt' rs'
\ a2 убран из соглашения: он инвариант и равен a u +
\ rs: значение, которое прежняя версия держала на стеке возвратов
: variants { cnt s a u | i0 rs -- cnt' rs' }
  a u + s - 1 <
  if    notype 0= if a u type cr then
        cnt 1+  s
  else  s to i0   s to rs
        begin i0  a u +  <
        while
           i0 c@  i0  s  cnotfinda
           if   i0 s cswapa
                cnt s 1+ a u recurse
                to rs  to cnt
                rs 1- to rs
                i0 rs cswapa
           then
           i0 1+ to i0
        repeat
        cnt rs
  then
;

: VARIANTS { a u -- n }
  u 0= if 0 else 0 a a u variants drop then
;

\ strings "ccccc" " cc cc "
rec: '"' 0 spos?
gen: '"' u 1- spos? u 2 > and
     if   a 1+ u 2-
     else a 1+ u '"' parse nip +
     then state @ if slit, then
;


\EOF
\ 0 to notype
\ s" 1111444466666666" 2DUP VARIANTS .( variants: ) . type cr cr

\ : t1 s" 11114444666666" VARIANTS drop ; seet t1

" 123 456 789 '0' "
