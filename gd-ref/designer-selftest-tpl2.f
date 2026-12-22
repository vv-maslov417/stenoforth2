REQUIRE WINDOW gui-kit.f
S" Форма ввода" WINDOW mainform 480 300
S" Имя:" TEXT c1 24 20 200 18
EDIT c2 24 44 240 24
S" Комментарий:" TEXT c3 24 84 200 18
EDIT c4 24 108 420 24
S" Список:" TEXT c5 24 144 200 18
LISTBOX c6 24 166 240 90 on-pick 
S" OK" BUTTON c7 24 264 120 28 on-ok 
S" Отмена" BUTTON c8 324 264 120 28 on-quit 
FORM-END
: on-pick ;
: on-ok ;
: on-quit QUIT-APP ;

HIDE-CONSOLE
SHOW mainform
BYE
