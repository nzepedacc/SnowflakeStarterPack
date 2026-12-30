# =============================================================================
# ENVIRONMENT: DEV
# =============================================================================
# Orquesta todos los módulos para el ambiente de desarrollo. Cada ambiente
# (dev, uat, prod) tiene su propio directorio y state; ejecuta desde aquí:
#   terraform init && terraform plan -var-file=terraform.tfvars
#
# APRENDE MÁS: https://developer.hashicorp.com/terraform/tutorials
# =============================================================================

terraform {
  required_version = ">= 1.0"
  required_providers {
    snowflake = {
      source  = "Snowflake-Labs/snowflake"
      version = "~> 0.87"
    }
  }
}

provider "snowflake" {
  # Formato org + account: con organization_name y account_name la URL es org-account.snowflakecomputing.com (sin región en la URL)
  organization_name = var.snowflake_organization_name != "" ? var.snowflake_organization_name : null
  account_name      = var.snowflake_account_name != "" ? var.snowflake_account_name : null
  account           = var.snowflake_account != "" ? var.snowflake_account : null
  # Solo pasar region cuando usas account legacy; con org+account suele dar 404 si se añade región a la URL
  region        = (var.snowflake_organization_name == "" && var.snowflake_region != "") ? var.snowflake_region : null
  host          = var.snowflake_host != "" ? var.snowflake_host : null
  insecure_mode = var.snowflake_insecure_mode
  user          = var.snowflake_user
  password      = var.snowflake_password != "" ? var.snowflake_password : null
  authenticator = var.snowflake_authenticator != "" ? var.snowflake_authenticator : null
  private_key   = var.snowflake_private_key != "" ? var.snowflake_private_key : null
  role          = var.snowflake_role
}

# -----------------------------------------------------------------------------
# LOCALS: Definición de tablas por dominio (evita repetición)
# -----------------------------------------------------------------------------
locals {
  ambiente = "DEV"

  erp_tables = {
    INVOICES = {
      columns = [
        { name = "ID", type = "NUMBER(38,0)" },
        { name = "INVOICE_NUMBER", type = "VARCHAR(50)" },
        { name = "AMOUNT", type = "NUMBER(18,2)" },
        { name = "CURRENCY", type = "VARCHAR(3)" },
        { name = "STATUS", type = "VARCHAR(20)" },
        { name = "CREATED_AT", type = "TIMESTAMP_NTZ" }
      ]
    }
    COST_CENTERS = {
      columns = [
        { name = "ID", type = "NUMBER(38,0)" },
        { name = "CODE", type = "VARCHAR(20)" },
        { name = "NAME", type = "VARCHAR(100)" },
        { name = "DEPARTMENT", type = "VARCHAR(50)" },
        { name = "BUDGET", type = "NUMBER(18,2)" },
        { name = "ACTIVE", type = "BOOLEAN" }
      ]
    }
  }

  crm_tables = {
    CONTACTS = {
      columns = [
        { name = "ID", type = "NUMBER(38,0)" },
        { name = "FIRST_NAME", type = "VARCHAR(50)" },
        { name = "LAST_NAME", type = "VARCHAR(50)" },
        { name = "EMAIL", type = "VARCHAR(100)" },
        { name = "PHONE", type = "VARCHAR(20)" },
        { name = "COUNTRY", type = "VARCHAR(50)" },
        { name = "CREATED_AT", type = "TIMESTAMP_NTZ" }
      ]
    }
    OPPORTUNITIES = {
      columns = [
        { name = "ID", type = "NUMBER(38,0)" },
        { name = "NAME", type = "VARCHAR(200)" },
        { name = "AMOUNT", type = "NUMBER(18,2)" },
        { name = "STAGE", type = "VARCHAR(50)" },
        { name = "CLOSE_DATE", type = "DATE" },
        { name = "CONTACT_ID", type = "NUMBER(38,0)" }
      ]
    }
  }

  scm_tables = {
    SHIPMENTS = {
      columns = [
        { name = "ID", type = "NUMBER(38,0)" },
        { name = "TRACKING_NUMBER", type = "VARCHAR(50)" },
        { name = "ORIGIN", type = "VARCHAR(100)" },
        { name = "DESTINATION", type = "VARCHAR(100)" },
        { name = "STATUS", type = "VARCHAR(30)" },
        { name = "SHIPPED_AT", type = "TIMESTAMP_NTZ" }
      ]
    }
    SUPPLIERS = {
      columns = [
        { name = "ID", type = "NUMBER(38,0)" },
        { name = "NAME", type = "VARCHAR(100)" },
        { name = "COUNTRY", type = "VARCHAR(50)" },
        { name = "CONTACT_EMAIL", type = "VARCHAR(100)" },
        { name = "RATING", type = "NUMBER(2,1)" },
        { name = "ACTIVE", type = "BOOLEAN" }
      ]
    }
  }

  # Functional roles en DEV: ANALYST y ENGINEER tienen write/admin en DEV; READONLY no tiene PROD aquí
  functional_roles_dev = {
    FR_DATA_ANALYST  = ["OR_WRITE_ERP_FINANCE_DEV", "OR_WRITE_CRM_CUSTOMERS_DEV", "OR_WRITE_SCM_LOGISTICS_DEV"]
    FR_DATA_ENGINEER = ["OR_ADMIN_ERP_FINANCE_DEV", "OR_ADMIN_CRM_CUSTOMERS_DEV", "OR_ADMIN_SCM_LOGISTICS_DEV"]
    FR_DATA_ADMIN    = ["OR_ADMIN_ERP_FINANCE_DEV", "OR_ADMIN_CRM_CUSTOMERS_DEV", "OR_ADMIN_SCM_LOGISTICS_DEV"]
    # Finanzas modifica lo suyo y consulta los clientes
    FR_FINANZAS = ["OR_WRITE_ERP_FINANCE_DEV", "OR_READ_CRM_CUSTOMERS_DEV"]
    FR_READONLY = [] # En DEV no hay datos "solo PROD"; opcional dar OR_READ_*_DEV para pruebas
  }

  # Warehouses por perfil. READONLY usa ANALYTICS_DEV porque es su warehouse por defecto.
  functional_role_warehouses = {
    FR_DATA_ANALYST  = ["ANALYTICS"]
    FR_DATA_ENGINEER = ["INGESTION", "ANALYTICS"]
    FR_DATA_ADMIN    = ["INGESTION", "ANALYTICS", "ADMIN"]
    FR_FINANZAS      = ["ANALYTICS"]
    FR_READONLY      = ["ANALYTICS"]
  }

  warehouse_config = {
    INGESTION = { size = "X-SMALL", auto_suspend = 60, comment = "Cargas ETL - Onboarding" }
    ANALYTICS = { size = "X-SMALL", auto_suspend = 120, comment = "Consultas y dashboards - Onboarding" }
    ADMIN     = { size = "X-SMALL", auto_suspend = 30, comment = "Tareas administrativas - Onboarding" }
  }
}

# -----------------------------------------------------------------------------
# MÓDULO: DATABASE (uno por dominio)
# -----------------------------------------------------------------------------
module "database_erp" {
  source = "../../modules/database"

  dominio       = "ERP"
  ambiente      = local.ambiente
  schema_name   = "FINANCE"
  comment       = "ERP - Finanzas - Onboarding"
  tables_config = local.erp_tables
}

module "database_crm" {
  source = "../../modules/database"

  dominio       = "CRM"
  ambiente      = local.ambiente
  schema_name   = "CUSTOMERS"
  comment       = "CRM - Clientes - Onboarding"
  tables_config = local.crm_tables
}

module "database_scm" {
  source = "../../modules/database"

  dominio       = "SCM"
  ambiente      = local.ambiente
  schema_name   = "LOGISTICS"
  comment       = "SCM - Logística - Onboarding"
  tables_config = local.scm_tables
}

# -----------------------------------------------------------------------------
# MÓDULO: WAREHOUSE
# -----------------------------------------------------------------------------
module "warehouse" {
  source = "../../modules/warehouse"

  ambiente   = local.ambiente
  warehouses = local.warehouse_config
}

# -----------------------------------------------------------------------------
# MÓDULO: SECURITY (password policy + nota MFA)
# -----------------------------------------------------------------------------
module "security" {
  source = "../../modules/security"

  ambiente         = local.ambiente
  password_history = 5
  max_retries      = 5
  min_length       = 12
}

# -----------------------------------------------------------------------------
# MÓDULO: RBAC (roles + usuarios)
# -----------------------------------------------------------------------------
module "rbac" {
  source = "../../modules/rbac"

  ambiente = local.ambiente
  schemas = [
    {
      database_name = module.database_erp.database_name
      schema_name   = module.database_erp.schema_name
      dominio       = "ERP"
      table_names   = module.database_erp.table_names
    },
    {
      database_name = module.database_crm.database_name
      schema_name   = module.database_crm.schema_name
      dominio       = "CRM"
      table_names   = module.database_crm.table_names
    },
    {
      database_name = module.database_scm.database_name
      schema_name   = module.database_scm.schema_name
      dominio       = "SCM"
      table_names   = module.database_scm.table_names
    }
  ]
  warehouse_names            = module.warehouse.warehouse_names
  functional_roles           = local.functional_roles_dev
  functional_role_warehouses = local.functional_role_warehouses
  users = [
    { login_name = "U_ANA_GARCIA", default_role = "FR_DATA_ANALYST", default_warehouse = module.warehouse.warehouse_names["ANALYTICS"], comment = "Onboarding: Analista de datos - ejemplo" },
    { login_name = "U_CARLOS_LOPEZ", default_role = "FR_DATA_ENGINEER", default_warehouse = module.warehouse.warehouse_names["INGESTION"], comment = "Onboarding: Ingeniero de datos - ejemplo" },
    { login_name = "U_MARIA_TORRES", default_role = "FR_DATA_ADMIN", default_warehouse = module.warehouse.warehouse_names["ADMIN"], comment = "Onboarding: Admin datos - ejemplo" },
    { login_name = "U_PEDRO_RAMIREZ", default_role = "FR_READONLY", default_warehouse = module.warehouse.warehouse_names["ANALYTICS"], comment = "Onboarding: Solo lectura - ejemplo" }
  ]
}
