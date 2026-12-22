REQUIRE WINDOW gui-kit.f
S" Тестовая форма" WINDOW mainform 420 320
S" Кнопка ОК" BUTTON c1 5 5 8 8 on-ok 
S" Привет!" TEXT c2 20 12 150 20
EDIT c3 20 50 180 24
S" Флажок" CHECK c4 20 90 140 24 on-c4 
FORM-END
: on-ok ;
: on-c4 ;

HIDE-CONSOLE
SHOW mainform
BYE
