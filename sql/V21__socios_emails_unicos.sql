-- Migration V21: COOPESOCIOS - clean EMAILEMPLEADO2, unique e-mail indexes
--
-- 0. EMAILEMPLEADO CHAR(70) (V1) -> VARCHAR(70), the same type as EMAILEMPLEADO2 (V7). Same length, so
--    no data is lost: only the CHAR padding blanks go away (removed by the TRIM in step 1). The change
--    is done in place (CHAR is castable to VARCHAR): position, NOT NULL (V15) and dependent views are
--    kept, Db2 regenerates the views. idxEmails is dropped first and recreated as UNIQUE in step 4.
--    COOPESOCIOSTEMP is recreated LIKE COOPESOCIOS so it gets the new type (same approach as V17).
-- 1. Both e-mails are trimmed and lower-cased (TRUNCTEMPS already did it for EMAILEMPLEADO only).
-- 2. EMAILEMPLEADO2 is set to NULL when it is blank or equal to EMAILEMPLEADO (many rows had the same
--    address in both columns): only EMAILEMPLEADO is kept.
-- 3. The migration stops with an error if, after the cleanup, an e-mail is still repeated in
--    EMAILEMPLEADO or in EMAILEMPLEADO2. Nothing is deleted automatically. To list them:
--      SELECT EMAILEMPLEADO, COUNT(*) FROM COOPESOCIOS GROUP BY EMAILEMPLEADO HAVING COUNT(*) > 1;
--      SELECT EMAILEMPLEADO2, COUNT(*) FROM COOPESOCIOS WHERE EMAILEMPLEADO2 IS NOT NULL
--        GROUP BY EMAILEMPLEADO2 HAVING COUNT(*) > 1;
-- 4. idxEmails / idxEmails2 (V1 / V8) are recreated as UNIQUE. EMAILEMPLEADO2 is optional, so its
--    index excludes NULL keys (any number of members without a second e-mail).
-- 5. BEFORE INSERT / UPDATE triggers apply the same rules to every new or changed row, so the
--    cleanup is not undone by the loader (MOVEDATASOCIOS) or by the admin screen, which sends '' for
--    an empty "Email 2".
-- 6. MOVEDATASOCIOS checks the staging table for repeated e-mails BEFORE truncating COOPESOCIOS.
--    Otherwise the unique indexes would make the INSERT fail after the TRUNCATE was committed,
--    leaving COOPESOCIOS empty.
--
-- 7. vwCoopeAdmins (V20) is recreated without LOWER(TRIM(...)): the data is already normalized by
--    steps 1-2 and the triggers, so the lookup by e-mail can use idxEmails / idxEmails2.
--
-- Not covered: an e-mail used as EMAILEMPLEADO by one member and as EMAILEMPLEADO2 by another.

-- 0. EMAILEMPLEADO CHAR(70) -> VARCHAR(70)
--#SET TERMINATOR @
BEGIN
  IF EXISTS (SELECT 1 FROM SYSCAT.INDEXES
             WHERE INDNAME = 'IDXEMAILS'
               AND INDSCHEMA = CURRENT SCHEMA) THEN
    EXECUTE IMMEDIATE 'DROP INDEX idxEmails';
  END IF;
END@
--#SET TERMINATOR ;

--#SET TERMINATOR @
BEGIN
  IF EXISTS (SELECT 1 FROM SYSCAT.INDEXES
             WHERE INDNAME = 'IDXEMAILS2'
               AND INDSCHEMA = CURRENT SCHEMA) THEN
    EXECUTE IMMEDIATE 'DROP INDEX idxEmails2';
  END IF;
END@
--#SET TERMINATOR ;

ALTER TABLE COOPESOCIOS ALTER COLUMN EMAILEMPLEADO SET DATA TYPE VARCHAR(70);
CALL SYSPROC.ADMIN_CMD('REORG TABLE COOPESOCIOS');

-- Validation: the type change was applied
--#SET TERMINATOR @
BEGIN
  IF (SELECT COUNT(*) FROM SYSCAT.COLUMNS
      WHERE TABNAME = 'COOPESOCIOS'
        AND TABSCHEMA = CURRENT SCHEMA
        AND COLNAME IN ('EMAILEMPLEADO', 'EMAILEMPLEADO2')
        AND TYPENAME = 'VARCHAR' AND LENGTH = 70) <> 2 THEN
    SIGNAL SQLSTATE '75007'
      SET MESSAGE_TEXT = 'COOPESOCIOS: EMAILEMPLEADO and EMAILEMPLEADO2 must be VARCHAR(70)';
  END IF;
END@
--#SET TERMINATOR ;

-- Staging table: empty between loads, recreated with the new type
DROP TABLE COOPESOCIOSTEMP;
CREATE TABLE COOPESOCIOSTEMP LIKE COOPESOCIOS;

-- 1. Normalize (with VARCHAR, TRIM now removes the old CHAR padding for good)
UPDATE COOPESOCIOS
SET EMAILEMPLEADO = LOWER(TRIM(EMAILEMPLEADO)),
    EMAILEMPLEADO2 = LOWER(TRIM(EMAILEMPLEADO2));

-- 2. EMAILEMPLEADO2 blank or equal to EMAILEMPLEADO -> NULL
UPDATE COOPESOCIOS
SET EMAILEMPLEADO2 = NULL
WHERE EMAILEMPLEADO2 IS NOT NULL
  AND (EMAILEMPLEADO2 = '' OR EMAILEMPLEADO2 = EMAILEMPLEADO);

-- 3. Validation: no repeated e-mails per column
--#SET TERMINATOR @
BEGIN
  IF EXISTS (SELECT 1 FROM COOPESOCIOS
             GROUP BY EMAILEMPLEADO HAVING COUNT(*) > 1) THEN
    SIGNAL SQLSTATE '75003'
      SET MESSAGE_TEXT = 'COOPESOCIOS has repeated EMAILEMPLEADO values';
  END IF;
  IF EXISTS (SELECT 1 FROM COOPESOCIOS WHERE EMAILEMPLEADO2 IS NOT NULL
             GROUP BY EMAILEMPLEADO2 HAVING COUNT(*) > 1) THEN
    SIGNAL SQLSTATE '75004'
      SET MESSAGE_TEXT = 'COOPESOCIOS has repeated EMAILEMPLEADO2 values';
  END IF;
END@
--#SET TERMINATOR ;

-- 4. Unique indexes (idxEmails was dropped in step 0)
CREATE UNIQUE INDEX idxEmails
ON COOPESOCIOS(EMAILEMPLEADO)
COMPRESS YES;

CREATE UNIQUE INDEX idxEmails2
ON COOPESOCIOS(EMAILEMPLEADO2)
EXCLUDE NULL KEYS
COMPRESS YES;

-- 5. Triggers: same rules for new / changed rows
--#SET TERMINATOR @
CREATE TRIGGER TRGSOCIOSEMAILSINS
NO CASCADE BEFORE INSERT ON COOPESOCIOS
REFERENCING NEW AS N
FOR EACH ROW
BEGIN ATOMIC
  SET N.EMAILEMPLEADO = LOWER(TRIM(N.EMAILEMPLEADO));
  SET N.EMAILEMPLEADO2 = CASE
    WHEN N.EMAILEMPLEADO2 IS NULL OR TRIM(N.EMAILEMPLEADO2) = '' THEN NULL
    WHEN LOWER(TRIM(N.EMAILEMPLEADO2)) = N.EMAILEMPLEADO THEN NULL
    ELSE LOWER(TRIM(N.EMAILEMPLEADO2))
  END;
END@

CREATE TRIGGER TRGSOCIOSEMAILSUPD
NO CASCADE BEFORE UPDATE OF EMAILEMPLEADO, EMAILEMPLEADO2 ON COOPESOCIOS
REFERENCING NEW AS N
FOR EACH ROW
BEGIN ATOMIC
  SET N.EMAILEMPLEADO = LOWER(TRIM(N.EMAILEMPLEADO));
  SET N.EMAILEMPLEADO2 = CASE
    WHEN N.EMAILEMPLEADO2 IS NULL OR TRIM(N.EMAILEMPLEADO2) = '' THEN NULL
    WHEN LOWER(TRIM(N.EMAILEMPLEADO2)) = N.EMAILEMPLEADO THEN NULL
    ELSE LOWER(TRIM(N.EMAILEMPLEADO2))
  END;
END@
--#SET TERMINATOR ;

-- 6. MOVEDATASOCIOS: validate the staging e-mails (with the trigger rules) before the TRUNCATE
--#SET TERMINATOR @
DROP PROCEDURE MOVEDATASOCIOS@

CREATE PROCEDURE MOVEDATASOCIOS()
LANGUAGE SQL
P1:
  BEGIN
    IF EXISTS (SELECT 1 FROM COOPESOCIOSTEMP
               GROUP BY LOWER(TRIM(EMAILEMPLEADO)) HAVING COUNT(*) > 1) THEN
      SIGNAL SQLSTATE '75005'
        SET MESSAGE_TEXT = 'COOPESOCIOSTEMP has repeated EMAILEMPLEADO values';
    END IF;
    IF EXISTS (SELECT 1 FROM COOPESOCIOSTEMP
               WHERE EMAILEMPLEADO2 IS NOT NULL
                 AND TRIM(EMAILEMPLEADO2) <> ''
                 AND LOWER(TRIM(EMAILEMPLEADO2)) <> LOWER(TRIM(EMAILEMPLEADO))
               GROUP BY LOWER(TRIM(EMAILEMPLEADO2)) HAVING COUNT(*) > 1) THEN
      SIGNAL SQLSTATE '75006'
        SET MESSAGE_TEXT = 'COOPESOCIOSTEMP has repeated EMAILEMPLEADO2 values';
    END IF;

    COMMIT;
    TRUNCATE TABLE COOPESOCIOS IMMEDIATE;
    COMMIT;
    INSERT INTO COOPESOCIOS (SELECT * FROM COOPESOCIOSTEMP);
    COMMIT;
  END P1@
--#SET TERMINATOR ;

-- 7. vwCoopeAdmins: plain columns (no function), so a lookup by e-mail can use the unique indexes.
--    Needs the normalization above: callers must still lower-case the e-mail they look up.
--    EMAILEMPLEADO2 is NULL when empty (steps 2 and 5), so IS NOT NULL is enough.
CREATE OR REPLACE VIEW vwCoopeAdmins (EMAILEMPLEADO) AS
SELECT EMAILEMPLEADO
FROM COOPESOCIOS
WHERE ISADMIN = TRUE AND EMAILEMPLEADO <> ''
UNION
SELECT EMAILEMPLEADO2
FROM COOPESOCIOS
WHERE ISADMIN = TRUE AND EMAILEMPLEADO2 IS NOT NULL;
