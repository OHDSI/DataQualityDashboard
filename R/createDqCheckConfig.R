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

#' Create a DQ check configuration
#'
#' Creates and validates the configuration that determines which data quality
#' checks are executed and which thresholds are used to evaluate them.
#'
#' @param checkLevels DQ check levels to execute. Valid values are `"TABLE"`,
#'   `"FIELD"`, and `"CONCEPT"`.
#' @param checkSeverity DQ check severity levels to execute. Valid values are
#'   `"fatal"`, `"convention"`, and `"characterization"`.
#' @param checkNames Optional character vector containing the check names to
#'   execute.
#' @param tablesToExclude Optional character vector containing CDM tables to
#'   exclude.
#' @param tableCheckThresholdLoc Location of the table level threshold file, or
#'   `"default"` to use the packaged thresholds.
#' @param fieldCheckThresholdLoc Location of the field level threshold file, or
#'   `"default"` to use the packaged thresholds.
#' @param conceptCheckThresholdLoc Location of the concept level threshold file,
#'   or `"default"` to use the packaged thresholds.
#' @param cdmVersion CDM version to target. Valid values are `"5.3"`, `"5.4"`,
#'   and `"5.5"`.
#'
#' @return An object of class `DqCheckConfig`.
#'
#' @export
createDqCheckConfig <- function(
  checkLevels = c("TABLE", "FIELD", "CONCEPT"),
  checkSeverity = c("fatal", "convention", "characterization"),
  checkNames = character(),
  tablesToExclude = c(
    "CONCEPT", "VOCABULARY", "CONCEPT_ANCESTOR", "CONCEPT_RELATIONSHIP",
    "CONCEPT_CLASS", "CONCEPT_SYNONYM", "RELATIONSHIP", "DOMAIN",
    "DRUG_STRENGTH", "PACK_CONTENT", "CONCEPT_METADATA",
    "CONCEPT_RELATIONSHIP_METADATA"
  ),
  checkDescription = "default",
  tableCheckThresholdLoc = "default",
  fieldCheckThresholdLoc = "default",
  conceptCheckThresholdLoc = "default",
  cdmVersion = "5.3") {
  if (!is.character(checkLevels) ||
      !all(checkLevels %in% c("TABLE", "FIELD", "CONCEPT"))) {
    stop(
      'checkLevels must be a character vector containing a subset of c("TABLE", "FIELD", "CONCEPT").',
      call. = FALSE
    )
  }

  if (!is.character(checkSeverity) ||
      !all(checkSeverity %in% c("fatal", "convention", "characterization"))) {
    stop(
      'checkSeverity must be a character vector containing a subset of c("fatal", "convention", "characterization").',
      call. = FALSE
    )
  }

  if (!is.null(checkNames) && !is.character(checkNames)) {
    stop("checkNames must be NULL or a character vector.", call. = FALSE)
  }

  if (!is.null(tablesToExclude) && !is.character(tablesToExclude)) {
    stop("tablesToExclude must be NULL or a character vector.", call. = FALSE)
  }

  thresholdLocations <- list(
    tableCheckThresholdLoc = tableCheckThresholdLoc,
    fieldCheckThresholdLoc = fieldCheckThresholdLoc,
    conceptCheckThresholdLoc = conceptCheckThresholdLoc
  )
  for (argumentName in names(thresholdLocations)) {
    location <- thresholdLocations[[argumentName]]
    if (!is.character(location) || length(location) != 1 || is.na(location) || !nzchar(location)) {
      stop(sprintf("%s must be a single non-empty character value.", argumentName), call. = FALSE)
    }
    if (location != "default" && !file.exists(location)) {
      stop(sprintf("%s does not exist: %s", argumentName, location), call. = FALSE)
    }
  }

  if (!is.character(cdmVersion) || length(cdmVersion) != 1 ||
      is.na(cdmVersion) || !stringr::str_detect(cdmVersion, stringr::regex(acceptedCdmRegex))) {
    stop(
      "cdmVersion must contain a version of the form '5.X' where X is an integer between 3 and 5 inclusive.",
      call. = FALSE
    )
  }

  # load Threshold CSVs ----------------------------------------------------------------------------------------
  checkDescriptionsDf <- read_csv(
    file = system.file(
      "csv",
      "OMOP_CDM_Check_Descriptions.csv",
      package = "DataQualityDashboard"
    )
  )
  checkDescriptionsDf <- as.data.frame(checkDescriptionsDf)

  tableChecks <- .readThresholdFile(
    checkThresholdLoc = tableCheckThresholdLoc,
    defaultLoc = sprintf("OMOP_CDMv%s_Table_Level.csv", cdmVersion)
  )

  fieldChecks <- .readThresholdFile(
    checkThresholdLoc = fieldCheckThresholdLoc,
    defaultLoc = sprintf("OMOP_CDMv%s_Field_Level.csv", cdmVersion)
  )

  conceptChecks <- .readThresholdFile(
    checkThresholdLoc = conceptCheckThresholdLoc,
    defaultLoc = "OMOP_CDM_Concept_Level.csv"
  )
  .stopIfDuplicateConcepts(conceptChecks)
  # ensure we use only checks that are intended to be run -----------------------------------------

  if (length(tablesToExclude) > 0) {
    tablesToExclude <- toupper(tablesToExclude)
    ParallelLogger::logInfo(sprintf("CDM Tables skipped: %s", paste(tablesToExclude, collapse = ", ")))
    tableChecks <- tableChecks[!tableChecks$cdmTableName %in% tablesToExclude, ]
    fieldChecks <- fieldChecks[!fieldChecks$cdmTableName %in% tablesToExclude, ]
    conceptChecks <- conceptChecks[!conceptChecks$cdmTableName %in% tablesToExclude, ]
  }

  ## remove offset from being checked as it is a reserved word in some databases
  fieldChecks <- subset(fieldChecks, fieldChecks$cdmFieldName != "offset")

  tableChecks <- dplyr::mutate(tableChecks, schema = dplyr::case_when(
    schema == "CDM" ~ cdmDatabaseSchema,
    schema == "VOCAB" ~ vocabDatabaseSchema,
    schema == "COHORT" ~ cohortDatabaseSchema,
    TRUE ~ cdmDatabaseSchema
  ))

  structure(
    list(
      checkLevels = checkLevels,
      checkSeverity = checkSeverity,
      checkNames = checkNames,
      tablesToExclude = tablesToExclude,
      checkDescriptionLoc = checkDescriptionLoc,
      tableCheckThresholdLoc = tableCheckThresholdLoc,
      fieldCheckThresholdLoc = fieldCheckThresholdLoc,
      conceptCheckThresholdLoc = conceptCheckThresholdLoc,
      cdmVersion = cdmVersion
    ),
    class = "DqCheckConfig"
  )
}
