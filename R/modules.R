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

# A module is a directory that extends DQD without modifying the package:
#
#   <module>/
#     check_descriptions.csv   new check types (same columns as inst/csv/OMOP_CDM_Check_Descriptions.csv)
#     table_level.csv          table level thresholds, one row per table the module adds
#     field_level.csv          field level thresholds
#     concept_level.csv        concept level thresholds
#     sql/                     SQL templates referenced by the sqlFile column of check_descriptions.csv
#
# Every file is optional. A module that only adds rows to field_level.csv, for example, runs the existing check
# types against extension tables. See vignette("CustomModules").

.moduleFiles <- list(
  checkDescriptions = "check_descriptions.csv",
  tableChecks = "table_level.csv",
  fieldChecks = "field_level.csv",
  conceptChecks = "concept_level.csv"
)

#' Internal function to resolve a module location
#'
#' A module is given as a path to a directory. For convenience, the name of a module bundled with the package
#' (see \code{system.file("modules", package = "DataQualityDashboard")}) is also accepted, unless a directory of that
#' name exists relative to the working directory.
#'
#' @param modulePath The path or bundled name of a module
#'
#' @return The normalized path to the module directory
#'
#' @keywords internal
.resolveModulePath <- function(modulePath) {
  if (!is.character(modulePath) || length(modulePath) != 1 || is.na(modulePath)) {
    stop("Each element of modulePaths must be a single path to a module directory.")
  }
  if (dir.exists(modulePath)) {
    return(normalizePath(modulePath))
  }
  bundled <- system.file("modules", modulePath, package = "DataQualityDashboard")
  if (nzchar(bundled)) {
    return(normalizePath(bundled))
  }
  stop(sprintf(
    "Module '%s' was not found. Pass the path to a module directory, or one of the bundled modules: %s.",
    modulePath,
    paste(list.files(system.file("modules", package = "DataQualityDashboard")), collapse = ", ")
  ))
}

#' Internal function to read and validate one module
#'
#' @param modulePath                The path to the module directory
#' @param checkDescriptionColumns   The columns a check description must have (those of the packaged check descriptions)
#'
#' @return A list with the module name and its check descriptions, table, field and concept level thresholds. Elements
#'         the module does not provide are NULL.
#'
#' @keywords internal
.readModule <- function(modulePath, checkDescriptionColumns) {
  path <- .resolveModulePath(modulePath)
  moduleName <- basename(path)

  files <- lapply(.moduleFiles, function(f) file.path(path, f))
  present <- vapply(files, file.exists, logical(1))
  if (!any(present)) {
    stop(sprintf(
      "Module '%s' contains none of the expected files (%s).",
      moduleName, paste(unlist(.moduleFiles), collapse = ", ")
    ))
  }

  module <- list(name = moduleName, path = path)

  if (present[["checkDescriptions"]]) {
    descriptions <- as.data.frame(readr::read_csv(
      files$checkDescriptions,
      col_types = readr::cols(.default = readr::col_character()),
      na = c(" ", ""),
      progress = FALSE
    ))
    missingColumns <- setdiff(checkDescriptionColumns, names(descriptions))
    if (length(missingColumns) > 0) {
      stop(sprintf(
        "Module '%s': %s is missing column(s): %s",
        moduleName, .moduleFiles$checkDescriptions, paste(missingColumns, collapse = ", ")
      ))
    }
    if (!all(descriptions$checkLevel %in% c("TABLE", "FIELD", "CONCEPT"))) {
      stop(sprintf("Module '%s': checkLevel must be one of TABLE, FIELD, CONCEPT.", moduleName))
    }
    if (anyDuplicated(descriptions$checkName) > 0) {
      stop(sprintf("Module '%s': duplicate checkName in %s.", moduleName, .moduleFiles$checkDescriptions))
    }
    missingSql <- descriptions$sqlFile[!file.exists(file.path(path, "sql", descriptions$sqlFile))]
    if (length(missingSql) > 0) {
      stop(sprintf(
        "Module '%s': SQL template(s) not found in %s: %s",
        moduleName, file.path(path, "sql"), paste(unique(missingSql), collapse = ", ")
      ))
    }
    descriptions <- descriptions[, checkDescriptionColumns, drop = FALSE]
    descriptions$sqlDir <- file.path(path, "sql")
    module$checkDescriptions <- descriptions
  }

  for (level in c("tableChecks", "fieldChecks", "conceptChecks")) {
    if (present[[level]]) {
      thresholds <- .readThresholdFile(checkThresholdLoc = files[[level]], defaultLoc = NULL)
      if (!"cdmTableName" %in% names(thresholds)) {
        stop(sprintf("Module '%s': %s must have a cdmTableName column.", moduleName, .moduleFiles[[level]]))
      }
      thresholds$cdmTableName <- toupper(thresholds$cdmTableName)
      module[[level]] <- thresholds
    }
  }

  module
}

#' Internal function to add the checks of one or more modules to the packaged checks
#'
#' Module rows are appended to the threshold data frames. Columns a module introduces (the thresholds of its own check
#' types) are NA for the packaged rows, so a module check only runs on the rows of its module, and packaged checks do not
#' run on module rows unless the module sets the corresponding columns.
#'
#' @param modulePaths         Paths (or bundled names) of the modules to add
#' @param checkDescriptions   The packaged check descriptions
#' @param tableChecks         The table level thresholds
#' @param fieldChecks         The field level thresholds
#' @param conceptChecks       The concept level thresholds
#'
#' @return A list with the extended checkDescriptions, tableChecks, fieldChecks and conceptChecks. checkDescriptions
#'         gains a \code{sqlDir} column that is NA for packaged checks and the module's SQL folder otherwise.
#'
#' @keywords internal
.applyModules <- function(modulePaths, checkDescriptions, tableChecks, fieldChecks, conceptChecks) {
  checkDescriptions <- as.data.frame(checkDescriptions)
  descriptionColumns <- setdiff(names(checkDescriptions), "sqlDir")
  if (!"sqlDir" %in% names(checkDescriptions)) {
    checkDescriptions$sqlDir <- NA_character_
  }

  if (length(modulePaths) > 0) {
    if (anyDuplicated(normalizePath(vapply(modulePaths, .resolveModulePath, character(1)))) > 0) {
      stop("modulePaths lists the same module more than once.")
    }
    for (modulePath in modulePaths) {
      module <- .readModule(modulePath, descriptionColumns)

      if (!is.null(module$checkDescriptions)) {
        clashing <- intersect(module$checkDescriptions$checkName, checkDescriptions$checkName)
        if (length(clashing) > 0) {
          stop(sprintf(
            "Module '%s' defines check(s) that already exist: %s. Check names must be unique across the package and all modules.",
            module$name, paste(clashing, collapse = ", ")
          ))
        }
        checkDescriptions <- rbind(checkDescriptions, module$checkDescriptions)
      }

      if (!is.null(module$tableChecks)) {
        clashing <- intersect(module$tableChecks$cdmTableName, tableChecks$cdmTableName)
        if (length(clashing) > 0) {
          stop(sprintf(
            "Module '%s' defines table(s) that already have table level thresholds: %s",
            module$name, paste(clashing, collapse = ", ")
          ))
        }
        tableChecks <- .bindThresholds(tableChecks, module$tableChecks)
      }

      if (!is.null(module$fieldChecks)) {
        moduleKeys <- paste(module$fieldChecks$cdmTableName, toupper(module$fieldChecks$cdmFieldName))
        existingKeys <- paste(fieldChecks$cdmTableName, toupper(fieldChecks$cdmFieldName))
        clashing <- intersect(moduleKeys, existingKeys)
        if (length(clashing) > 0) {
          stop(sprintf(
            "Module '%s' defines field(s) that already have field level thresholds: %s",
            module$name, paste(clashing, collapse = ", ")
          ))
        }
        fieldChecks <- .bindThresholds(fieldChecks, module$fieldChecks)
      }

      if (!is.null(module$conceptChecks)) {
        conceptChecks <- .bindThresholds(conceptChecks, module$conceptChecks)
      }

      ParallelLogger::logInfo(sprintf("Added module '%s' from %s", module$name, module$path))
    }
  }

  list(
    checkDescriptions = checkDescriptions,
    tableChecks = tableChecks,
    fieldChecks = fieldChecks,
    conceptChecks = conceptChecks
  )
}

#' Internal function to append module rows to a threshold data frame
#'
#' Threshold files are read with column types guessed from their content, so a column can be numeric in a module
#' (e.g. a \code{plausibleValueLow} of 0) and character in the packaged file (e.g. a date expression). Such columns are
#' combined as character.
#'
#' @param thresholds       The packaged threshold data frame
#' @param moduleThresholds The module's threshold data frame
#'
#' @return The combined data frame
#'
#' @keywords internal
.bindThresholds <- function(thresholds, moduleThresholds) {
  for (column in intersect(names(thresholds), names(moduleThresholds))) {
    if (is.character(thresholds[[column]]) != is.character(moduleThresholds[[column]])) {
      thresholds[[column]] <- as.character(thresholds[[column]])
      moduleThresholds[[column]] <- as.character(moduleThresholds[[column]])
    }
  }
  as.data.frame(dplyr::bind_rows(thresholds, moduleThresholds))
}
