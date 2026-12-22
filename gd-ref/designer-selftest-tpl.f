REQUIRE WINDOW gui-kit.f
S" Диалог" WINDOW mainform 360 180
S" Сообщение" TEXT c1 24 20 312 20
EDIT c2 24 48 312 24
S" OK" BUTTON c3 48 120 120 30 on-quit 
S" Отмена" BUTTON c4 192 120 120 30 on-quit 
FORM-END
: on-quit QUIT-APP ;

HIDE-CONSOLE
SHOW mainform
BYE
