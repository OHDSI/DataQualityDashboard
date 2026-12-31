
#' Load, render, and translate a SQL file from package or folder.
#'
#' @param sqlFilename               The source SQL file
#' @param sqlFolder                 The folder containing the SQL file
#' @param packageName               The name of the package that contains the SQL file
#' @param dbms                      The target dialect. Currently 'sql server', 'oracle', 'postgres',
#'                                  and 'redshift' are supported
#' @param ...                       Parameter values used for \code{render}
#' @param tempEmulationSchema       Some database platforms like Oracle and Impala do not truly support
#'                                  temp tables. To emulate temp tables, provide a schema with write
#'                                  privileges where temp tables can be created.
#' @param warnOnMissingParameters   Should a warning be raised when parameters provided to this
#'                                  function do not appear in the parameterized SQL that is being
#'                                  rendered? By default, this is TRUE.
#'
#' @return
#' Returns a string containing the rendered SQL.
.loadRenderTranslateSql <- function(
  sqlFilename,
  sqlFolder = NULL,
  dbms = "sql server",
  ...,
  tempEmulationSchema = getOption("sqlRenderTempEmulationSchema"),
  warnOnMissingParameters = TRUE
) {
  # If no sqlFolder is provided, use the SqlRender package to load the SQL file from the package's sql folder
  # This was beheaviour before introducing sqlFolder
  if (is.null(sqlFolder)) {
    renderedSql <- SqlRender::loadRenderTranslateSql(
      sqlFilename = sqlFilename,
      packageName = "DataQualityDashboard",
      dbms = dbms,
      ...,
      tempEmulationSchema = tempEmulationSchema,
      warnOnMissingParameters = warnOnMissingParameters
    )
    return(renderedSql)
  }

  pathToSql <- file.path(sqlFolder, sqlFilename)
  if (!file.exists(pathToSql)) {
    stop(sprintf(
      "Cannot find '%s' in the '%s' folder",
      sqlFilename,
      sqlFolder
    ))
  }
  parameterizedSql <- readChar(pathToSql, file.info(pathToSql)$size)

  renderedSql <- SqlRender::render(
    sql = parameterizedSql[1],
    warnOnMissingParameters = warnOnMissingParameters,
    ...
  )

  translatedSql <- SqlRender::translate(
    sql = renderedSql,
    targetDialect = dbms,
    tempEmulationSchema = tempEmulationSchema
  )

  return(translatedSql)
}