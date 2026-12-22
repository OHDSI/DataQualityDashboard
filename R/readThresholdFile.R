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

#' Internal function to read threshold files
#'
#' @param checkThresholdLoc The location of the threshold file
#' @param defaultLoc The default location of the threshold file
#'
#' @return A dataframe containing the threshold data
#'
#' @keywords internal
.readThresholdFile <- function(checkThresholdLoc, defaultLoc) {
  thresholdFile <- checkThresholdLoc

  if (checkThresholdLoc == "default") {
    thresholdFile <- system.file(
      "csv",
      defaultLoc,
      package = "DataQualityDashboard"
    )
  }

  colspec <- readr::spec_csv(thresholdFile)

  # plausibleUnitConceptIds is a comma-separated list of concept ids, but it is being interpreted as col_double()
  if ("plausibleUnitConceptIds" %in% names(colspec$cols)) {
    colspec$cols$plausibleUnitConceptIds <- readr::col_character()
  }

  result <- readr::read_csv(
    file = thresholdFile,
    col_types = colspec,
    na = c(" ", "")
  )
  result <- as.data.frame(result)

  if (.isLongFormat(result)) {
    result <- .pivotThresholdWider(result)
  }

  return(result)
}

#' Internal function to stop when the concept level threshold file has more than one row for a concept
#'
#' @param conceptChecks A dataframe containing the concept level thresholds
#'
#' @noRd
#' @keywords internal
.stopIfDuplicateConcepts <- function(conceptChecks) {
  keys <- paste(
    toupper(conceptChecks$cdmTableName),
    toupper(conceptChecks$cdmFieldName),
    conceptChecks$conceptId,
    sep = " / "
  )
  duplicates <- unique(keys[duplicated(keys)])
  if (length(duplicates) > 0) {
    stop(paste(
      "The concept level threshold file has more than one row for the same",
      "cdmTableName, cdmFieldName and conceptId.",
      "Rows that differ only in unitConceptId also count.",
      "Keep one row for each of:",
      paste(duplicates, collapse = ", ")
    ))
  }
}

#' Internal function to determine a thresholds object is in long format
#'
#' @param thresholds The thresholds object
#'
#' @return Boolean
#'
#' @noRd
#' @keywords internal
.isLongFormat <- function(thresholds) {
  'checkName' %in% names(thresholds)
}