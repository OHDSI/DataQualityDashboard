# Copyright 2026 Observational Health Data Sciences and Informatics
#
# This file is part of DataQualityDashboard
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

#' Internal function to summarize the results of the DQD run.
#'
#' @param checkResults              A dataframe containing the results of the checks after running against the database
#'
#' @return A list containing summary statistics of the check results
#'
#' @keywords internal
#'

.summarizeResults <- function(checkResults) {
  countTotal <- nrow(checkResults)

  # Classify each check into exactly one mutually exclusive status, so the
  # four counts below always sum to countTotal. A missing table/field on a
  # cdmTable/cdmField check is scored failed = 1, isError = 0 by
  # .evaluateThresholds(), so it lands in thresholdFailed only and is not
  # double-counted as an error.
  notApplicable <- if ("notApplicable" %in% colnames(checkResults)) {
    checkResults$notApplicable
  } else {
    rep(0, countTotal)
  }
  isErrorColumn <- if ("isError" %in% colnames(checkResults)) {
    checkResults$isError
  } else {
    rep(0, countTotal)
  }
  failed <- if ("failed" %in% colnames(checkResults)) {
    checkResults$failed
  } else {
    rep(0, countTotal)
  }

  isNotApplicable <- notApplicable %in% 1
  isError <- !isNotApplicable & isErrorColumn %in% 1
  isThresholdFailed <- !isNotApplicable & !isError & failed %in% 1
  isPassed <- !isNotApplicable & !isError & !isThresholdFailed

  countPassed <- sum(isPassed)
  countThresholdFailed <- sum(isThresholdFailed)
  countErrorFailed <- sum(isError)
  countNotApplicable <- sum(isNotApplicable)
  countOverallFailed <- countThresholdFailed + countErrorFailed

  # Only checks that completed threshold evaluation (passed or threshold
  # failure) belong in the percentPassed/percentFailed denominator. Errored
  # and not-applicable checks were never evaluated against a threshold.
  countEvaluated <- countPassed + countThresholdFailed
  percentPassed <- if (countEvaluated > 0) {
    round(countPassed / countEvaluated * 100, 2)
  } else {
    NA_real_
  }
  percentFailed <- if (countEvaluated > 0) {
    round(countThresholdFailed / countEvaluated * 100, 2)
  } else {
    NA_real_
  }

  countTotalPlausibility <- nrow(checkResults[checkResults$category == "Plausibility", ])

  countTotalConformance <- nrow(checkResults[checkResults$category == "Conformance", ])

  countTotalCompleteness <- nrow(checkResults[checkResults$category == "Completeness", ])

  countFailedPlausibility <- nrow(checkResults[checkResults$category == "Plausibility" &
    checkResults$failed == 1, ])

  countFailedConformance <- nrow(checkResults[checkResults$category == "Conformance" &
    checkResults$failed == 1, ])

  countFailedCompleteness <- nrow(checkResults[checkResults$category == "Completeness" &
    checkResults$failed == 1, ])

  countPassedPlausibility <- nrow(checkResults[checkResults$category == "Plausibility" &
    checkResults$passed == 1, ])

  countPassedConformance <- nrow(checkResults[checkResults$category == "Conformance" &
    checkResults$passed == 1, ])

  countPassedCompleteness <- nrow(checkResults[checkResults$category == "Completeness" &
    checkResults$passed == 1, ])

  list(
    countTotal = countTotal,
    countPassed = countPassed,
    countErrorFailed = countErrorFailed,
    countThresholdFailed = countThresholdFailed,
    countNotApplicable = countNotApplicable,
    countOverallFailed = countOverallFailed,
    percentPassed = percentPassed,
    percentFailed = percentFailed,
    countTotalPlausibility = countTotalPlausibility,
    countTotalConformance = countTotalConformance,
    countTotalCompleteness = countTotalCompleteness,
    countFailedPlausibility = countFailedPlausibility,
    countFailedConformance = countFailedConformance,
    countFailedCompleteness = countFailedCompleteness,
    countPassedPlausibility = countPassedPlausibility,
    countPassedConformance = countPassedConformance,
    countPassedCompleteness = countPassedCompleteness
  )
}
