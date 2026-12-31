library(testthat)

makeCheckResults <- function(failed, passed, isError, notApplicable, error) {
  data.frame(
    category = "Completeness",
    checkName = "measureValueCompleteness",
    failed = failed,
    passed = passed,
    isError = isError,
    notApplicable = notApplicable,
    error = error,
    stringsAsFactors = FALSE
  )
}

test_that("summarizeResults counts are mutually exclusive and sum to countTotal", {
  checkResults <- makeCheckResults(
    failed = c(0, 0, 1, 0, 0, 1),
    passed = c(1, 1, 0, 0, 0, 0),
    isError = c(0, 0, 0, 1, 0, 0),
    notApplicable = c(0, 0, 0, 0, 1, 0),
    error = c(NA, NA, NA, "syntax error", NA, "relation \"foo\" does not exist")
  )
  # Last row is a cdmField/cdmTable-style missing table/field failure:
  # failed = 1, isError = 0, with an error message. It must count once,
  # as a threshold failure, not also as an error.
  checkResults$checkName[6] <- "cdmField"

  overview <- DataQualityDashboard:::.summarizeResults(checkResults)

  expect_equal(overview$countTotal, 6)
  expect_equal(overview$countPassed, 2)
  expect_equal(overview$countThresholdFailed, 2)
  expect_equal(overview$countErrorFailed, 1)
  expect_equal(overview$countNotApplicable, 1)
  expect_equal(
    overview$countPassed + overview$countThresholdFailed +
      overview$countErrorFailed + overview$countNotApplicable,
    overview$countTotal
  )
  expect_equal(
    overview$countThresholdFailed + overview$countErrorFailed,
    overview$countOverallFailed
  )
  # Denominator is passed + thresholdFailed only (2 + 2), so the errored
  # and not-applicable checks do not inflate percentPassed.
  expect_equal(overview$percentPassed, 50)
  expect_equal(overview$percentFailed, 50)
})

test_that("summarizeResults handles pure error results", {
  checkResults <- makeCheckResults(
    failed = c(0, 0),
    passed = c(0, 0),
    isError = c(1, 1),
    notApplicable = c(0, 0),
    error = c("syntax error", "connection lost")
  )

  overview <- DataQualityDashboard:::.summarizeResults(checkResults)

  expect_equal(overview$countPassed, 0)
  expect_equal(overview$countErrorFailed, 2)
  expect_equal(overview$countOverallFailed, 2)
  expect_true(is.na(overview$percentPassed))
  expect_true(is.na(overview$percentFailed))
})

test_that("summarizeResults handles pure not-applicable results", {
  checkResults <- makeCheckResults(
    failed = c(0, 0),
    passed = c(0, 0),
    isError = c(0, 0),
    notApplicable = c(1, 1),
    error = c(NA, NA)
  )

  overview <- DataQualityDashboard:::.summarizeResults(checkResults)

  expect_equal(overview$countPassed, 0)
  expect_equal(overview$countNotApplicable, 2)
  expect_equal(overview$countOverallFailed, 0)
  expect_true(is.na(overview$percentPassed))
  expect_true(is.na(overview$percentFailed))
})
