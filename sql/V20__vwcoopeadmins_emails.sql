-- Migration V20: vwCoopeAdmins -> one column view with the e-mails of the Admins
--
-- Until now the view was SELECT * FROM CoopeSocios WHERE isAdmin = TRUE, created in V1. Db2 expands the
-- * when the view is created, so it never picked up EMAILEMPLEADO2 (V7) and the V16 renames, and it was
-- not lower-cased like the other views.
-- Now it has a single column, EMAILEMPLEADO, with one row per Admin e-mail: EMAILEMPLEADO and
-- EMAILEMPLEADO2 of each Admin, trimmed and lower-cased. NULL / blank e-mails are skipped and UNION
-- removes duplicates (e.g. both columns holding the same address).
-- Callers must lower-case the e-mail they look up.

DROP VIEW vwCoopeAdmins;

CREATE VIEW vwCoopeAdmins (EMAILEMPLEADO) AS
SELECT LOWER(TRIM(EMAILEMPLEADO))
FROM COOPESOCIOS
WHERE ISADMIN = TRUE AND TRIM(EMAILEMPLEADO) <> ''
UNION
SELECT LOWER(TRIM(EMAILEMPLEADO2))
FROM COOPESOCIOS
WHERE ISADMIN = TRUE AND TRIM(EMAILEMPLEADO2) <> '';
