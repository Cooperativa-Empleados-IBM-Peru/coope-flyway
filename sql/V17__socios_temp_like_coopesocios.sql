-- Migration V18: COOPESOCIOSTEMP is recreated with the same columns as COOPESOCIOS
--
-- MOVEDATASOCIOS (V6) runs "INSERT INTO COOPESOCIOS (SELECT * FROM COOPESOCIOSTEMP)", which
-- matches by position. COOPESOCIOSTEMP was last created in V7 and has only 11 of the ~30 columns
-- COOPESOCIOS has now (V11, V15, V16), so that INSERT cannot work. Same approach as V7: drop and
-- recreate with LIKE, so the column list and order follow COOPESOCIOS.
--
-- The table is staging only (TRUNCSOCIOSTEMP / MOVEDATASOCIOS), so it is empty between loads and
-- nothing is lost by recreating it. The loader must send every COOPESOCIOS column in the same order
-- (or map by name) when it fills it.

DROP TABLE COOPESOCIOSTEMP;

CREATE TABLE COOPESOCIOSTEMP LIKE COOPESOCIOS;

