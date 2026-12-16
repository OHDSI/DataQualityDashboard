library(testthat)

test_that("Execute reEvaluateThresholds on Synthea/Eunomia", {
  testthat::skip_if_not_installed("Eunomia")
  outputFolder <- tempfile("dqd_")
  on.exit(unlink(outputFolder, recursive = TRUE))

  withCallingHandlers(
    results <- executeDqChecks(
      connectionDetails = connectionDetailsEunomia,
      cdmDatabaseSchema = cdmDatabaseSchemaEunomia,
      resultsDatabaseSchema = resultsDatabaseSchemaEunomia,
      cdmSourceName = "Eunomia",
      checkNames = "measurePersonCompleteness",
      outputFolder = outputFolder,
      writeToTable = FALSE
    ),
    warning = function(w) {
      if (grepl("^Missing check names", w$message)) {
        invokeRestart("muffleWarning")
      }
    }
  )

  jsonPath <- list.files(outputFolder, ".json", full.names = TRUE)

  results2 <- reEvaluateThresholds(
    jsonFilePath = jsonPath,
    outputFolder = outputFolder,
    outputFile = "reEvaluated.txt"
  )

  expect_type(results2, "list")

  conceptChecks <- read.csv(
    system.file("csv", "OMOP_CDM_Concept_Level.csv", package = "DataQualityDashboard"),
    stringsAsFactors = FALSE
  )
  unitRow <- conceptChecks[1, ]
  unitRow$unitConceptId <- 8840
  conceptCheckThresholdLoc <- tempfile(fileext = ".csv")
  on.exit(unlink(conceptCheckThresholdLoc), add = TRUE)
  write.csv(rbind(conceptChecks, unitRow), conceptCheckThresholdLoc, row.names = FALSE, na = "")

  expect_error(
    reEvaluateThresholds(
      jsonFilePath = jsonPath,
      outputFolder = outputFolder,
      outputFile = "reEvaluated2.txt",
      conceptCheckThresholdLoc = conceptCheckThresholdLoc
    ),
    regexp = "^The concept level threshold file has more than one row"
  )
})
