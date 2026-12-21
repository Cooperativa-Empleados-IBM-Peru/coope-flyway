-- Migration V22: vwCoopeAdmins -> only ACTIVE members can be Admin
--
-- Until now (V21) the view returned the e-mails of every COOPESOCIOS row with ISADMIN = TRUE, even when
-- the member was inactive (ACTIVO = FALSE). An inactive member that still had ISADMIN = TRUE kept the
-- Admin role in the applications (coope-web / coope-v2-backend query this view to grant it).
-- Now ACTIVO = TRUE is also required. ACTIVO is a nullable BOOLEAN (V1), so a NULL is treated as
-- not active: only an explicit TRUE grants the role.
--
-- Nothing else changes from V21: same single column (EMAILEMPLEADO), plain columns with no function
-- (so a lookup by e-mail can use the unique indexes idxEmails / idxEmails2) and one row per Admin
-- e-mail (EMAILEMPLEADO and EMAILEMPLEADO2, UNION removes duplicates). Callers must still lower-case
-- the e-mail they look up.
--
-- The column list is unchanged, so CREATE OR REPLACE VIEW is enough (no dependent objects to drop).
-- To list the Admins that lose the role with this migration, run BEFORE migrating:
--   SELECT CODEMPLEADO, EMAILEMPLEADO, EMAILEMPLEADO2, ACTIVO FROM COOPESOCIOS
--   WHERE ISADMIN = TRUE AND (ACTIVO IS NULL OR ACTIVO = FALSE);

CREATE OR REPLACE VIEW vwCoopeAdmins (EMAILEMPLEADO) AS
SELECT EMAILEMPLEADO
FROM COOPESOCIOS
WHERE ISADMIN = TRUE AND ACTIVO = TRUE AND EMAILEMPLEADO <> ''
UNION
SELECT EMAILEMPLEADO2
FROM COOPESOCIOS
WHERE ISADMIN = TRUE AND ACTIVO = TRUE AND EMAILEMPLEADO2 IS NOT NULL;
