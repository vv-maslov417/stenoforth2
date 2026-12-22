REQUIRE WINDOW gui-kit.f
S" Моя форма" WINDOW mainform 660 620
S" &Файл" MENU
S" &Новый" ITEM ^N on-new 
S" Не&давние" SUBMENU
S" Документ 1" ITEM - NOOP 
S" Документ 2" ITEM - on-doc2 
MENU-END
S" &Открыть" ITEM ^O on-open 
S" &Выход" ITEM ^Q on-quit 
FORM-END
: on-open ;

HIDE-CONSOLE
SHOW mainform
BYE
