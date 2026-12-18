\ генератор перестановок символов в строке без повторов
: cswapa ( a1 a2 -- )
  B=@P bD=@bB bC=@bA @bB=bC @bA=bD 2DROP
;
: cnotfinda \ char a2 a1 -- t/f
   L4: 0h A=@P?
      L1  J=  bB=@bA 4h bB=@bP?
      L2  J=  A++
      L4  JMP
   L1: 1h A=#
      L3  JMP
   L2: A^A
   L3: 8h Pa
;
\ 0 a2 a1 a u -- count a2 a1' a u
1 value notype
: variants
  2>r 2dup - 1 <
  if 2>r 1+ 2r> 2r>
     notype 0= if 2dup type cr then
     exit
  then
  dup >r
  begin 2dup >
  while
     dup c@ over r@ cnotfinda
     if dup r@ cswapa r> 1+ swap 2r> rot >r
        recurse
        r> -rot 2>r swap 1- >r dup r@ cswapa
     then
     1+
  repeat
  drop r> 2r>
;
: VARIANTS \ a u -- n
    dup 0 = if 2drop 0 exit then
    2dup 2>r over + swap 0 -rot 2r> variants 2drop 2drop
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
