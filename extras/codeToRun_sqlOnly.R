#' This is an example of how to run DQD in sqlOnlyIncrementalInsert mode
#' There are two main advantages of running DQD in  sqlOnlyIncrementalInsert mode:
#' - Create queries locally, before sending to server. This allows for inspection of code before execution.
#' - Faster. With sqlOnlyUnionCount > 1 multiple checks can be executed in parallel in one query.
#' - Since these are fully functional queries, this can help with debugging.
#' - In the results output by the sqlOnlyIncrementalInsert queries, placeholders are populated for execution_time, query_text, and warnings/errors; and the NOT_APPLICABLE rules are not applied.
#' - In order to use the generated SQL to insert metadata and check results into output table, you must set sqlOnlyIncrementalInsert = TRUE.  Otherwise sqlOnly is backwards compatable with <= v2.2.0, generating queries which run the checks but don't store the results.

library(DataQualityDashboard)

# ConnectionDetails object needed for sql dialect
# This does not need to be a live database connection, just a valid reference.
dbmsConnectionDetails <- DatabaseConnector::createConnectionDetails(
  dbms = "spark", # any valid options - such as 'redshift', 'sql server', etc.
  pathToDriver = "/"
)

# Database parameters that are pre-filled in the written queries
# Use @-syntax if creating a template-sql at execution-time (e.g. "@cdmDatabaseSchema")
cdmDatabaseSchema <- "yourCdmSchema" # the fully qualified database schema name of the CDM
resultsDatabaseSchema <- "yourResultsSchema" # the fully qualified database schema name of the results schema (that you can write to)
writeTableName <- "dqdashboard_results"

sqlFolder <- "./results"
cdmSourceName <- "Your CDM Source" # a human readable name for your CDM source

sqlOnly <- TRUE
sqlOnlyUnionCount <- 100  # Number of check sqls to union in a single query. A smaller number gives more control and progress information, a higher number typically gives a higher performance.  
sqlOnlyIncrementalInsert <- TRUE # If FALSE, then pre v2.3.0 format.  If TRUE, then wraps check query in cte with all metadata and inserts into result table

verboseMode <- TRUE

checkConfig <- DataQualityDashboard::createDqCheckConfig(
  checkLevels = c("TABLE", "FIELD", "CONCEPT"),
  checkNames = c(),
  tablesToExclude = c(),
  cdmVersion = "5.3"
)

DataQualityDashboard::executeDqChecks(
  connectionDetails = dbmsConnectionDetails,
  cdmDatabaseSchema = cdmDatabaseSchema,
  resultsDatabaseSchema = resultsDatabaseSchema,
  writeTableName = writeTableName,
  cdmSourceName = cdmSourceName,
  sqlOnly = sqlOnly,
  sqlOnlyUnionCount = sqlOnlyUnionCount,
  sqlOnlyIncrementalInsert = sqlOnlyIncrementalInsert,
  outputFolder = sqlFolder,
  verboseMode = verboseMode,
  checkConfig = checkConfig
)
