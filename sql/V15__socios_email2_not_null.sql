-- Migration V15: COOPESOCIOS - keep NOMBC2 as EMAILEMPLEADO2, required key/e-mail columns
--
-- 1. EMAILEMPLEADO2 empty (NULL or blanks) -> takes the NOMBC2 value, so the e-mail is kept when
--    V16 drops NOMBC2. Rows where NOMBC2 is also empty are left as they are.
-- 2. CODEMPLEADO, CODPAIS and EMAILEMPLEADO must be NOT NULL.
--    CODEMPLEADO and CODPAIS are NOT NULL since V1 (CODEMPLEADO is the primary key); the check below
--    confirms it. EMAILEMPLEADO was nullable and is changed to NOT NULL here.
--    The migration stops with an error if any row has a NULL in these columns, so the data can be
--    fixed first. Nothing is filled in automatically.

-- 1. EMAILEMPLEADO2 <- NOMBC2
UPDATE COOPESOCIOS
SET EMAILEMPLEADO2 = TRIM(NOMBC2)
WHERE (EMAILEMPLEADO2 IS NULL OR TRIM(EMAILEMPLEADO2) = '')
  AND NOMBC2 IS NOT NULL
  AND TRIM(NOMBC2) <> '';

-- 2. Validation: no NULLs in the required columns
--#SET TERMINATOR @
BEGIN
  IF EXISTS (SELECT 1 FROM COOPESOCIOS
             WHERE CODEMPLEADO IS NULL OR CODPAIS IS NULL OR EMAILEMPLEADO IS NULL) THEN
    SIGNAL SQLSTATE '75001'
      SET MESSAGE_TEXT = 'COOPESOCIOS has rows with NULL CODEMPLEADO, CODPAIS or EMAILEMPLEADO';
  END IF;
END@
--#SET TERMINATOR ;

ALTER TABLE COOPESOCIOS ALTER COLUMN EMAILEMPLEADO SET NOT NULL;
CALL SYSPROC.ADMIN_CMD('REORG TABLE COOPESOCIOS');

-- 3. Validation: the three columns are declared NOT NULL in the catalog
--#SET TERMINATOR @
BEGIN
  IF (SELECT COUNT(*) FROM SYSCAT.COLUMNS
      WHERE TABNAME = 'COOPESOCIOS'
        AND TABSCHEMA = CURRENT SCHEMA
        AND COLNAME IN ('CODEMPLEADO', 'CODPAIS', 'EMAILEMPLEADO')
        AND NULLS = 'N') <> 3 THEN
    SIGNAL SQLSTATE '75002'
      SET MESSAGE_TEXT = 'COOPESOCIOS: CODEMPLEADO, CODPAIS and EMAILEMPLEADO must be NOT NULL';
  END IF;
END@
--#SET TERMINATOR ;
