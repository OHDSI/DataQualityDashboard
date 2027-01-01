library(testthat)

# Helper: write a small module to a temporary directory --------------------------------------------------------------
createTestModule <- function(name = "testModule",
                             checkName = "testModuleCheck",
                             sqlFile = "table_test_module_check.sql",
                             writeSql = TRUE) {
  path <- file.path(tempfile("modules"), name)
  dir.create(file.path(path, "sql"), recursive = TRUE)
  checkDescriptions <- data.frame(
    checkLevel = "TABLE",
    checkName = checkName,
    checkDescription = "A test check on @cdmTableName",
    kahnContext = "Verification",
    kahnCategory = "Conformance",
    kahnSubcategory = "Relational",
    sqlFile = sqlFile,
    evaluationFilter = sprintf("%s=='Yes'", checkName),
    severity = "convention"
  )
  readr::write_csv(checkDescriptions, file.path(path, "check_descriptions.csv"))
  tableLevel <- data.frame(cdmTableName = "test_table", schema = "CDM", isRequired = "No")
  tableLevel[[checkName]] <- "Yes"
  tableLevel[[paste0(checkName, "Threshold")]] <- 0
  readr::write_csv(tableLevel, file.path(path, "table_level.csv"))
  if (writeSql) {
    writeLines("SELECT 0 AS num_violated_rows, 0 AS pct_violated_rows, 0 AS num_denominator_rows;", file.path(path, "sql", sqlFile))
  }
  path
}

createTestModuleWithTableFile <- function(tableLevelFile) {
  # a copy of the bundled GIS module with different table level thresholds
  path <- file.path(tempfile("modules"), "gis")
  dir.create(path, recursive = TRUE)
  file.copy(system.file("modules", "gis", package = "DataQualityDashboard"), dirname(path), recursive = TRUE)
  file.copy(tableLevelFile, file.path(path, "table_level.csv"), overwrite = TRUE)
  path
}

# Unit tests ----------------------------------------------------------------------------------------------------------
test_that("bundled modules can be listed by name and add their checks, thresholds and SQL folder", {
  baseline <- listDqChecks(cdmVersion = "5.4")
  expect_false("sqlDir" %in% names(baseline$checkDescriptions))

  withModules <- listDqChecks(cdmVersion = "5.4", modulePaths = c("waveform", "gis"))

  newChecks <- setdiff(withModules$checkDescriptions$checkName, baseline$checkDescriptions$checkName)
  expect_true(all(c("waveformFileWithinOccurrence", "gisExposureWithinLocationHistory") %in% newChecks))
  expect_true(all(is.na(withModules$checkDescriptions$sqlDir[withModules$checkDescriptions$checkName %in% baseline$checkDescriptions$checkName])))
  expect_true(all(file.exists(file.path(
    withModules$checkDescriptions$sqlDir[withModules$checkDescriptions$checkName %in% newChecks],
    withModules$checkDescriptions$sqlFile[withModules$checkDescriptions$checkName %in% newChecks]
  ))))

  expect_true(all(c("WAVEFORM_OCCURRENCE", "LOCATION_HISTORY", "EXTERNAL_EXPOSURE") %in% withModules$tableChecks$cdmTableName))
  expect_equal(nrow(withModules$tableChecks), nrow(baseline$tableChecks) + 6)
  # the packaged rows are untouched
  expect_equal(
    withModules$tableChecks[seq_len(nrow(baseline$tableChecks)), names(baseline$tableChecks)],
    baseline$tableChecks
  )
})

test_that("a module directory outside the package can be used", {
  path <- createTestModule()
  withModules <- listDqChecks(modulePaths = path)
  expect_true("testModuleCheck" %in% withModules$checkDescriptions$checkName)
  expect_true("TEST_TABLE" %in% withModules$tableChecks$cdmTableName)
})

test_that("an unknown module, a duplicate module and a module without SQL are rejected", {
  expect_error(listDqChecks(modulePaths = "doesNotExist"), "was not found")
  expect_error(listDqChecks(modulePaths = c("gis", "gis")), "more than once")
  expect_error(listDqChecks(modulePaths = createTestModule(writeSql = FALSE)), "SQL template.*not found")
})

test_that("a module check with the name of a packaged check is skipped with a warning", {
  path <- createTestModule(checkName = "isRequired")
  expect_warning(
    withModules <- listDqChecks(modulePaths = path),
    "already exist and will not be executed: isRequired"
  )
  baseline <- listDqChecks()
  expect_equal(nrow(withModules$checkDescriptions), nrow(baseline$checkDescriptions))
  expect_false(any(grepl("table_test_module_check", withModules$checkDescriptions$sqlFile)))
  # the module's tables are still added
  expect_true("TEST_TABLE" %in% withModules$tableChecks$cdmTableName)

  # a clash between two modules skips the check of the later one
  first <- createTestModule(name = "first")
  second <- createTestModule(name = "second")
  secondTables <- read.csv(file.path(second, "table_level.csv"), check.names = FALSE)
  secondTables$cdmTableName <- "other_table"
  write.csv(secondTables, file.path(second, "table_level.csv"), row.names = FALSE)
  expect_warning(
    both <- listDqChecks(modulePaths = c(first, second)),
    "Module 'second' defines check"
  )
  expect_equal(sum(both$checkDescriptions$checkName == "testModuleCheck"), 1)
})

test_that("a module cannot redefine a packaged table", {
  path <- createTestModule()
  readr::write_csv(
    data.frame(cdmTableName = "person", schema = "CDM", isRequired = "Yes"),
    file.path(path, "table_level.csv")
  )
  expect_error(listDqChecks(modulePaths = path), "already have table level thresholds")
})

test_that("module metadata is read, validated and checked against the installed version", {
  path <- createTestModule()
  writeMetadata <- function(content) writeLines(content, file.path(path, "module.json"))

  writeMetadata('{"name": "My module", "version": "1.2.0", "description": "x"}')
  expect_no_warning(listDqChecks(modulePaths = path))
  metadata <- DataQualityDashboard:::.readModuleMetadata(path)
  expect_equal(metadata$name, "My module")
  expect_equal(DataQualityDashboard:::.readModule(path, names(listDqChecks()$checkDescriptions))$name, "My module")
  expect_null(DataQualityDashboard:::.readModuleMetadata(tempdir()))

  writeMetadata('{"name": "My module"}')
  expect_error(listDqChecks(modulePaths = path), "missing: version")
  writeMetadata('{"name": "My module", "version": "one"}')
  expect_error(listDqChecks(modulePaths = path), "not a valid version")
  writeMetadata('{"name": "", "version": "1.0.0"}')
  expect_error(listDqChecks(modulePaths = path), "non-empty string")
  writeMetadata('{"name": "My module", "version": ')
  expect_error(listDqChecks(modulePaths = path), "not valid JSON")

  writeMetadata('{"name": "My module", "version": "1.0.0", "minDqdVersion": "99.0.0"}')
  expect_warning(listDqChecks(modulePaths = path), "requires DataQualityDashboard 99.0.0")
})

test_that("the bundled modules have valid metadata", {
  for (module in c("waveform", "gis")) {
    metadata <- DataQualityDashboard:::.readModuleMetadata(system.file("modules", module, package = "DataQualityDashboard"))
    expect_equal(metadata$name, module)
  }
})

test_that("modules in the layout of an R package (prefixed files in csv/ and sql/) are found", {
  source <- createTestModule()
  root <- file.path(tempfile("pkg"), "inst")
  dir.create(file.path(root, "csv"), recursive = TRUE)
  file.copy(file.path(source, "sql"), root, recursive = TRUE)
  file.copy(file.path(source, "check_descriptions.csv"), file.path(root, "csv", "tst_check_description.csv"))
  file.copy(file.path(source, "table_level.csv"), file.path(root, "csv", "tst_table_level.csv"))

  # the checkout of the repository, and the installed package, which has no inst folder
  for (path in c(dirname(root), root)) {
    withModules <- listDqChecks(modulePaths = path)
    expect_true("testModuleCheck" %in% withModules$checkDescriptions$checkName)
    expect_true("TEST_TABLE" %in% withModules$tableChecks$cdmTableName)
    expect_true(file.exists(file.path(
      withModules$checkDescriptions$sqlDir[withModules$checkDescriptions$checkName == "testModuleCheck"],
      "table_test_module_check.sql"
    )))
  }

  # two files of the same kind are ambiguous
  file.copy(file.path(source, "table_level.csv"), file.path(root, "csv", "other_table_level.csv"))
  expect_error(listDqChecks(modulePaths = root), "more than one file")
})

test_that("a module can be referred to by the name of an installed package", {
  # DataQualityDashboard itself has no module in csv/, so it is not a module
  expect_error(listDqChecks(modulePaths = "stats"), "was not found")
})

test_that("module columns whose type differs from the packaged file are combined as character", {
  packaged <- data.frame(cdmTableName = "A", plausibleValueLow = "'19500101'", stringsAsFactors = FALSE)
  fromModule <- data.frame(cdmTableName = "B", plausibleValueLow = 0)
  combined <- DataQualityDashboard:::.bindThresholds(packaged, fromModule)
  expect_equal(combined$plausibleValueLow, c("'19500101'", "0"))
})

# Execution against a small SQLite database ---------------------------------------------------------------------------
createModuleTestDatabase <- function() {
  skip_if_not_installed("RSQLite")
  # DatabaseConnector evaluates the arguments of createConnectionDetails lazily, so the file name must be fixed first
  databaseFile <- tempfile(fileext = ".sqlite")
  connectionDetails <- DatabaseConnector::createConnectionDetails(dbms = "sqlite", server = databaseFile)
  connection <- DatabaseConnector::connect(connectionDetails)
  on.exit(DatabaseConnector::disconnect(connection))
  # Create every table of both modules with all of its columns (so that measureValueCompleteness finds them),
  # then load a few rows with explicit column lists
  for (module in c("waveform", "gis")) {
    fieldLevel <- readr::read_csv(
      system.file("modules", module, "field_level.csv", package = "DataQualityDashboard"),
      show_col_types = FALSE
    )
    for (table in unique(fieldLevel$cdmTableName)) {
      DatabaseConnector::executeSql(
        connection,
        sprintf("CREATE TABLE %s (%s);", tolower(table), paste(fieldLevel$cdmFieldName[fieldLevel$cdmTableName == table], collapse = ", ")),
        progressBar = FALSE, reportOverallTime = FALSE
      )
    }
  }
  DatabaseConnector::executeSql(connection, "
    CREATE TABLE person (person_id INTEGER, birth_datetime TEXT, year_of_birth INTEGER, month_of_birth INTEGER, day_of_birth INTEGER);
    INSERT INTO person VALUES (1, '1970-01-01 00:00:00', 1970, 1, 1), (2, '1980-01-01 00:00:00', 1980, 1, 1), (3, '1990-01-01 00:00:00', 1990, 1, 1);
    CREATE TABLE cdm_source (cdm_source_name TEXT, cdm_source_abbreviation TEXT);
    INSERT INTO cdm_source VALUES ('test', 'test');

    INSERT INTO waveform_occurrence (waveform_occurrence_id, person_id, waveform_occurrence_start_datetime, waveform_occurrence_end_datetime, visit_occurrence_id, visit_detail_id, num_of_files) VALUES
      (1, 1, '2020-01-01 10:00:00', '2020-01-01 12:00:00', 10, NULL, 2),
      (2, 2, '2020-01-02 10:00:00', '2020-01-02 09:00:00', 11, NULL, 5);
    INSERT INTO waveform_registry (waveform_registry_id, waveform_occurrence_id, person_id, waveform_file_start_datetime, waveform_file_end_datetime, visit_occurrence_id, visit_detail_id, waveform_target_file_uri) VALUES
      (1, 1, 1, '2020-01-01 10:00:00', '2020-01-01 11:00:00', 10, NULL, 'u1'),
      (2, 1, 1, '2020-01-01 11:00:00', '2020-01-01 13:00:00', 10, NULL, 'u1'),
      (3, 2, 3, '2020-01-02 10:00:00', '2020-01-02 10:30:00', 11, NULL, 'u3');
    INSERT INTO waveform_channel_metadata (waveform_channel_metadata_id, value_as_number) VALUES (1, 500);
    INSERT INTO waveform_channel_metadata (waveform_channel_metadata_id) VALUES (2);
    INSERT INTO waveform_feature (waveform_feature_id, value_as_number) VALUES (1, 75);

    INSERT INTO location_history (location_id, relationship_type_concept_id, domain_id, entity_id, start_date, end_date) VALUES
      (500, 100, 1147314, 1, '2010-01-01', '2019-12-31'),
      (501, 100, 1147314, 1, '2019-06-01', NULL),
      (500, 100, 1147314, 2, '2000-01-01', NULL);
    INSERT INTO external_exposure (external_exposure_id, location_id, person_id, exposure_start_date, exposure_end_date, value_as_number, unit_concept_id) VALUES
      (1, 500, 1, '2015-01-01', '2015-12-31', 12.5, 100),
      (2, 501, 1, '2018-01-01', '2018-12-31', 9, NULL);
    INSERT INTO external_exposure (external_exposure_id, location_id, person_id, exposure_start_date, exposure_end_date) VALUES
      (3, 500, 2, '2021-01-01', '2021-12-31');
  ", progressBar = FALSE, reportOverallTime = FALSE)
  connectionDetails
}

runModuleChecks <- function(connectionDetails, modulePaths, checkNames, ...) {
  coreTables <- listDqChecks(cdmVersion = "5.4")$tableChecks$cdmTableName
  outputFolder <- file.path(tempdir(), paste0("modules-", paste(sample(letters, 8), collapse = "")))
  results <- executeDqChecks(
    connectionDetails = connectionDetails,
    cdmDatabaseSchema = "main",
    resultsDatabaseSchema = "main",
    cdmSourceName = "test",
    cdmVersion = "5.4",
    outputFolder = outputFolder,
    writeToTable = FALSE,
    checkNames = checkNames,
    tablesToExclude = coreTables,
    modulePaths = modulePaths,
    ...
  )
  results$CheckResults
}

countsFor <- function(checkResults, checkName, tableName) {
  row <- checkResults[checkResults$checkName == checkName & checkResults$cdmTableName == tableName, ]
  expect_equal(nrow(row), 1)
  c(violated = row$numViolatedRows, denominator = row$numDenominatorRows, failed = row$failed, isError = row$isError)
}

test_that("waveform module checks run and count violations", {
  connectionDetails <- createModuleTestDatabase()
  checkResults <- runModuleChecks(
    connectionDetails, "waveform",
    c(
      "cdmTable", "cdmField", "measureValueCompleteness",
      "waveformNumOfFilesMatch", "waveformFileWithinOccurrence", "waveformInheritedKeysMatch",
      "waveformTargetUriUnique", "waveformValuePopulated", "waveformStartBeforeEndDatetime"
    )
  )

  expect_false(any(checkResults$isError[grepl("^waveform", checkResults$checkName)] == 1))
  expect_equal(unname(countsFor(checkResults, "waveformNumOfFilesMatch", "WAVEFORM_OCCURRENCE")), c(1, 2, 1, 0))
  expect_equal(unname(countsFor(checkResults, "waveformFileWithinOccurrence", "WAVEFORM_REGISTRY")), c(2, 3, 1, 0))
  expect_equal(unname(countsFor(checkResults, "waveformInheritedKeysMatch", "WAVEFORM_REGISTRY")), c(1, 3, 1, 0))
  expect_equal(unname(countsFor(checkResults, "waveformTargetUriUnique", "WAVEFORM_REGISTRY")), c(2, 3, 1, 0))
  expect_equal(unname(countsFor(checkResults, "waveformValuePopulated", "WAVEFORM_CHANNEL_METADATA")), c(1, 2, 1, 0))
  expect_equal(unname(countsFor(checkResults, "waveformValuePopulated", "WAVEFORM_FEATURE")), c(0, 1, 0, 0))

  # datetime precision: the end is earlier on the same day, which plausibleStartBeforeEnd (dates only) cannot see
  startBeforeEnd <- checkResults[checkResults$checkName == "waveformStartBeforeEndDatetime" &
    checkResults$cdmFieldName == "WAVEFORM_OCCURRENCE_START_DATETIME", ]
  expect_equal(c(startBeforeEnd$numViolatedRows, startBeforeEnd$numDenominatorRows), c(1, 2))

  # packaged checks run on the module's tables too
  expect_true(any(checkResults$checkName == "cdmTable" & checkResults$cdmTableName == "WAVEFORM_FEATURE"))
})

test_that("GIS module checks run and count violations", {
  connectionDetails <- createModuleTestDatabase()
  checkResults <- runModuleChecks(
    connectionDetails, "gis",
    c(
      "cdmTable", "cdmField", "measureValueCompleteness",
      "gisLocationHistoryOverlap", "gisPersonLocationHistoryCompleteness", "gisExposureWithinLocationHistory",
      "gisExposureValuePopulated", "gisNumericValueHasUnit"
    )
  )

  expect_false(any(checkResults$isError[grepl("^gis", checkResults$checkName)] == 1))
  expect_equal(unname(countsFor(checkResults, "gisLocationHistoryOverlap", "LOCATION_HISTORY")), c(1, 2, 1, 0))
  expect_equal(unname(countsFor(checkResults, "gisPersonLocationHistoryCompleteness", "LOCATION_HISTORY")), c(1, 3, 1, 0))
  expect_equal(unname(countsFor(checkResults, "gisExposureWithinLocationHistory", "EXTERNAL_EXPOSURE")), c(1, 3, 1, 0))
  expect_equal(unname(countsFor(checkResults, "gisExposureValuePopulated", "EXTERNAL_EXPOSURE")), c(1, 3, 1, 0))
  expect_equal(unname(countsFor(checkResults, "gisNumericValueHasUnit", "EXTERNAL_EXPOSURE")), c(1, 2, 1, 0))
})

test_that("module checks honour a cohort", {
  connectionDetails <- createModuleTestDatabase()
  connection <- DatabaseConnector::connect(connectionDetails)
  DatabaseConnector::executeSql(
    connection,
    "CREATE TABLE cohort (cohort_definition_id INTEGER, subject_id INTEGER, cohort_start_date TEXT, cohort_end_date TEXT);
     INSERT INTO cohort VALUES (1, 1, '2000-01-01', '2030-01-01');",
    progressBar = FALSE, reportOverallTime = FALSE
  )
  DatabaseConnector::disconnect(connection)

  checkResults <- runModuleChecks(
    connectionDetails, "waveform",
    c("cdmTable", "cdmField", "measureValueCompleteness", "waveformFileWithinOccurrence"),
    cohortDefinitionId = 1,
    cohortDatabaseSchema = "main"
  )
  # only the two files of person 1 are in scope, and one of them ends after the occurrence
  expect_equal(unname(countsFor(checkResults, "waveformFileWithinOccurrence", "WAVEFORM_REGISTRY")), c(1, 2, 1, 0))
})

test_that("module checks are written by sqlOnly mode and re-evaluated with new thresholds", {
  connectionDetails <- createModuleTestDatabase()
  outputFolder <- file.path(tempdir(), "modules-sqlonly")
  executeDqChecks(
    connectionDetails = connectionDetails,
    cdmDatabaseSchema = "main",
    resultsDatabaseSchema = "main",
    cdmSourceName = "test",
    cdmVersion = "5.4",
    outputFolder = outputFolder,
    sqlOnly = TRUE,
    checkNames = c("cdmTable", "cdmField", "measureValueCompleteness", "gisNumericValueHasUnit"),
    modulePaths = "gis"
  )
  expect_true(file.exists(file.path(outputFolder, "gisNumericValueHasUnit.sql")))

  coreTables <- listDqChecks(cdmVersion = "5.4")$tableChecks$cdmTableName
  results <- executeDqChecks(
    connectionDetails = connectionDetails,
    cdmDatabaseSchema = "main",
    resultsDatabaseSchema = "main",
    cdmSourceName = "test",
    cdmVersion = "5.4",
    outputFolder = outputFolder,
    outputFile = "modules.json",
    writeToTable = FALSE,
    checkNames = c("cdmTable", "cdmField", "measureValueCompleteness", "gisNumericValueHasUnit"),
    tablesToExclude = coreTables,
    modulePaths = "gis"
  )
  expect_equal(results$CheckResults$failed[results$CheckResults$checkName == "gisNumericValueHasUnit"], 1)

  # 1 of 2 rows (50%) violates the check, so a threshold of 60% passes it
  looseThresholds <- file.path(tempdir(), "gis-table-level.csv")
  gisTableLevel <- read.csv(
    system.file("modules", "gis", "table_level.csv", package = "DataQualityDashboard"),
    check.names = FALSE
  )
  gisTableLevel$gisNumericValueHasUnitThreshold <- 60
  write.csv(gisTableLevel, looseThresholds, row.names = FALSE, na = "")

  reEvaluated <- reEvaluateThresholds(
    jsonFilePath = file.path(outputFolder, "modules.json"),
    outputFolder = outputFolder,
    outputFile = "modules-reEvaluated.json",
    cdmVersion = "5.4",
    modulePaths = createTestModuleWithTableFile(looseThresholds)
  )
  expect_equal(reEvaluated$CheckResults$failed[reEvaluated$CheckResults$checkName == "gisNumericValueHasUnit"], 0)
})
