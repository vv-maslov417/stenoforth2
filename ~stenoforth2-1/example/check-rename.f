1 2 3 4 5 6 7 8 : 8m16 8\7788 ; 8m16 see 8m16
 

\ Проверка после правок nloc25 / matr / staxy4
\ S" F:\spf429\devel\~stenoforth2-1\lib\nloc25.f" INCLUDED

\ CR S" 1. строковая локальная, суффикс !s: " TYPE
\ : t1  tx!s Hello "  tx TYPE ;
\ t1 CR

\ S" 2. значение, переменная, арифметика (ожидается 15): " TYPE
\ : t2  7 u\  5 a\  x)  3 x !  u a + x @ + . ;
\ t2 CR

\ S" 3. матричные имена в словаре: " TYPE
\ S" F:\spf429\devel\~stenoforth2-1\math\matr.f" INCLUDED
\ ' (m . ' ((m . ' [+]m . ' [t]m . ' [type]m . CR

\ S" 4. дубль локального имени (ожидается ABORT): " TYPE
\ : t3  a\ b\ a\ ;

\eof
: s2 if 0 else str!s 12345 " then str ; see s2
s2
5F1B53 0BC0             OR      EAX , EAX
5F1B55 8B4500           MOV     EAX , 0 [EBP]
5F1B58 8D6D04           LEA     EBP , 4 [EBP]
5F1B5B 0F840D000000     JE      5F1B6E  ( s2+1B  )
5F1B61 8945FC           MOV     FC [EBP] , EAX
5F1B64 33C0             XOR     EAX , EAX
5F1B66 8D6DFC           LEA     EBP , FC [EBP]
5F1B69 E924000000       JMP     5F1B92  ( s2+3F  )
5F1B6E E91F000000       JMP     5F1B92  ( s2+3F  )
5F1B73 E907000000       JMP     5F1B7F  ( s2+2C  )
5F1B78   31 32 33 34  35 00 00 89  45 FC C7 45  F8 78 1B 5F 12345..�E��E�x._
5F1B7F 8945FC           MOV     FC [EBP] , EAX
5F1B82 C745F8781B5F00   MOV     F8 [EBP] , # 5F1B78
5F1B89 B805000000       MOV     EAX , # 5
5F1B8E 8D6DF8           LEA     EBP , F8 [EBP]
5F1B91 C3               RET     NEAR
5F1B92 E8DCFFFFFF       CALL    5F1B73  ( s2+20  )
5F1B97 C3               RET     NEAR
69 bytes, 17 instructions
 Ok
