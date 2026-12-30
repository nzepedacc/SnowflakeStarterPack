-- =============================================================================
-- VERIFICAR PERMISOS
-- =============================================================================
-- Ejecuta este script con ACCOUNTADMIN después de aplicar DEV, UAT y PROD.
-- Un apply sin errores no garantiza que el acceso sea el correcto.
-- Las pruebas de escritura usan WHERE 1 = 0: no modifican ninguna fila.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- -----------------------------------------------------------------------------
-- 1. HERENCIA
-- -----------------------------------------------------------------------------
-- La columna "name" muestra lo que el role recibe.

-- OR_READ no debe recibir ningún role. Si aquí aparece OR_WRITE, la herencia está invertida.
SHOW GRANTS TO ROLE OR_READ_CRM_CUSTOMERS_PROD;

-- OR_WRITE debe recibir OR_READ.
SHOW GRANTS TO ROLE OR_WRITE_CRM_CUSTOMERS_PROD;

-- OR_ADMIN debe recibir OR_WRITE.
SHOW GRANTS TO ROLE OR_ADMIN_CRM_CUSTOMERS_PROD;

-- FR_DATA_ANALYST debe recibir OR_READ_*_PROD y USAGE sobre WH_ANALYTICS_PROD.
SHOW GRANTS TO ROLE FR_DATA_ANALYST;

-- SYSADMIN debe recibir los cinco FR_*.
SHOW GRANTS TO ROLE SYSADMIN;

-- -----------------------------------------------------------------------------
-- 2. ACCESO REAL
-- -----------------------------------------------------------------------------
-- Para usar los FR_* tu usuario debe tenerlos. Otórgalos, prueba y quítalos al final.
SET mi_usuario = CURRENT_USER();
GRANT ROLE FR_DATA_ANALYST  TO USER IDENTIFIER($mi_usuario);
GRANT ROLE FR_DATA_ENGINEER TO USER IDENTIFIER($mi_usuario);
GRANT ROLE FR_FINANZAS      TO USER IDENTIFIER($mi_usuario);

-- Sin esto, la sesión sumaría los permisos de tus otros roles y las pruebas no servirían.
USE SECONDARY ROLES NONE;

-- ANALISTA en PROD: puede leer
USE ROLE FR_DATA_ANALYST;
USE WAREHOUSE WH_ANALYTICS_PROD;
SELECT COUNT(*) FROM CRM_PROD.CUSTOMERS.CONTACTS;              -- debe FUNCIONAR

-- Ejecuta estas líneas una por una: cada error es el resultado correcto.
DELETE FROM CRM_PROD.CUSTOMERS.CONTACTS WHERE 1 = 0;           -- debe FALLAR
CREATE TABLE CRM_PROD.CUSTOMERS.PRUEBA_PERMISOS (ID NUMBER);   -- debe FALLAR
USE WAREHOUSE WH_INGESTION_PROD;                               -- debe FALLAR

-- INGENIERO en PROD: modifica datos (salvo los de Finanzas), pero no crea tablas
USE ROLE FR_DATA_ENGINEER;
USE WAREHOUSE WH_INGESTION_PROD;                               -- debe FUNCIONAR
DELETE FROM CRM_PROD.CUSTOMERS.CONTACTS WHERE 1 = 0;           -- debe FUNCIONAR
CREATE TABLE CRM_PROD.CUSTOMERS.PRUEBA_PERMISOS (ID NUMBER);   -- debe FALLAR
DELETE FROM ERP_PROD.FINANCE.INVOICES WHERE 1 = 0;             -- debe FALLAR

-- FINANZAS en PROD: modifica lo suyo y solo consulta los clientes
USE ROLE FR_FINANZAS;
USE WAREHOUSE WH_ANALYTICS_PROD;
DELETE FROM ERP_PROD.FINANCE.INVOICES WHERE 1 = 0;             -- debe FUNCIONAR
SELECT COUNT(*) FROM CRM_PROD.CUSTOMERS.CONTACTS;              -- debe FUNCIONAR
DELETE FROM CRM_PROD.CUSTOMERS.CONTACTS WHERE 1 = 0;           -- debe FALLAR

-- -----------------------------------------------------------------------------
-- 3. LIMPIEZA
-- -----------------------------------------------------------------------------
USE ROLE ACCOUNTADMIN;
DROP TABLE IF EXISTS CRM_PROD.CUSTOMERS.PRUEBA_PERMISOS;
REVOKE ROLE FR_DATA_ANALYST  FROM USER IDENTIFIER($mi_usuario);
REVOKE ROLE FR_DATA_ENGINEER FROM USER IDENTIFIER($mi_usuario);
REVOKE ROLE FR_FINANZAS      FROM USER IDENTIFIER($mi_usuario);
USE SECONDARY ROLES ALL;
