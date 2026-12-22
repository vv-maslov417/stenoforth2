REQUIRE WINDOW gui-kit.f
S" Моя форма" WINDOW mainform 660 620
S" Вариант" RADIO c1 10 10 120 24 - on-r 
SLIDER c2 10 40 180 24 25 50 V on-s 
LISTBOX c3 10 80 180 80 on-l 
FORM-END
1 c1 @ STATE!
50 c2 @ POS!
S" Один" c3 @ ITEM+
S" Два" c3 @ ITEM+
: on-r ;
: on-s ;
: on-l ;

HIDE-CONSOLE
SHOW mainform
BYE
