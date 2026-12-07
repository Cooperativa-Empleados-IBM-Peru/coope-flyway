-- Migration V17: COOPESOCIOS.PROFESION VARCHAR(20) -> VARCHAR(40)
--
-- COOPESOCIOSTEMPPERSONAL (staging table filled by the external loader) is widened too, so a
-- longer value is not truncated or rejected before UPDATESOCIOSPERSONAL copies it to COOPESOCIOS.
-- Increasing a VARCHAR length is done in place (no data conversion). Views that read the column
-- are revalidated by Db2 on their next use. REORG is required after the ALTER.

ALTER TABLE COOPESOCIOS ALTER COLUMN PROFESION SET DATA TYPE VARCHAR(40);
CALL SYSPROC.ADMIN_CMD('REORG TABLE COOPESOCIOS');

ALTER TABLE COOPESOCIOSTEMPPERSONAL ALTER COLUMN PROFESION SET DATA TYPE VARCHAR(40);
CALL SYSPROC.ADMIN_CMD('REORG TABLE COOPESOCIOSTEMPPERSONAL');

