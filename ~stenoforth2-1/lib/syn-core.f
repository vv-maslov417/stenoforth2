\ stenoforth32
\ нижний регистр: вспомогательное слово для блоков синонимов
: ?syn ( a1 u1 a2 u2 -- )
  2>R 2DUP SFIND
  IF   DROP 2R> ENROLL-SYNONYM
  ELSE DROP DROP DROP 2R> 2DROP
  THEN ;