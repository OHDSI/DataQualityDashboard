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
#     module.json              optional metadata: name, version, description, maintainer, minDqdVersion
#     check_descriptions.csv   new check types (same columns as inst/csv/OMOP_CDM_Check_Descriptions.csv)
#     table_level.csv          table level thresholds, one row per table the module adds
#     field_level.csv          field level thresholds
#     concept_level.csv        concept level thresholds
#     sql/                     SQL templates referenced by the sqlFile column of check_descriptions.csv
#
# The CSV files may also sit in a csv/ folder, and a file name may carry a prefix (pet_table_level.csv). This is the
# layout of an R package that has the module in inst/csv and inst/sql, so a module can be developed in its own repository
# and used from a checkout or from the installed package. Every data file is optional. A module that only adds rows to
# field_level.csv, for example, runs the existing check types against extension tables. See vignette("CustomModules").

# file name patterns of the module files; a prefix such as "pet_" is allowed, and so is the singular "check_description"
.moduleFiles <- list(
  checkDescriptions = "(^|_)check_descriptions?\\.csv$",
  tableChecks = "(^|_)table_level\\.csv$",
  fieldChecks = "(^|_)field_level\\.csv$",
  conceptChecks = "(^|_)concept_level\\.csv$"
)

.moduleMetadataFile <- "module.json"

#' Internal function to resolve a module location
#'
#' A module is given as a path to a directory, which wins if it exists. Otherwise the name is looked up among the modules
#' bundled with the package (see \code{system.file("modules", package = "DataQualityDashboard")}), and then among the
#' installed R packages: a package that has a module in its \code{inst/csv} and \code{inst/sql} folders can be used by its
#' package name.
#'
#' @param modulePath The path, bundled name or package name of a module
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
  installed <- system.file(package = modulePath)
  if (nzchar(installed) && !is.null(.locateModuleFiles(installed)$found)) {
    return(normalizePath(installed))
  }
  stop(sprintf(
    "Module '%s' was not found. Pass the path to a module directory, the name of an installed package that contains a module, or one of the bundled modules: %s.",
    modulePath,
    paste(list.files(system.file("modules", package = "DataQualityDashboard")), collapse = ", ")
  ))
}

#' Internal function to find the files of a module
#'
#' Looks in the module directory, in its \code{csv} folder, and, for a source checkout of an R package, in \code{inst}.
#'
#' @param path The module directory
#'
#' @return A list with the \code{root} of the module, the \code{found} files by type (NULL when there are none) and the
#'         \code{sqlDir}
#'
#' @keywords internal
.locateModuleFiles <- function(path) {
  root <- path
  if (dir.exists(file.path(path, "inst")) && any(dir.exists(file.path(path, "inst", c("csv", "sql"))))) {
    root <- file.path(path, "inst")
  }
  found <- list()
  for (type in names(.moduleFiles)) {
    candidates <- unlist(lapply(c(root, file.path(root, "csv")), function(dir) {
      if (dir.exists(dir)) list.files(dir, pattern = .moduleFiles[[type]], full.names = TRUE) else character(0)
    }))
    if (length(candidates) > 1) {
      stop(sprintf("Module '%s' has more than one file for %s: %s", basename(path), type, paste(basename(candidates), collapse = ", ")))
    }
    if (length(candidates) == 1) {
      found[[type]] <- candidates
    }
  }
  list(root = root, found = if (length(found) > 0) found else NULL, sqlDir = file.path(root, "sql"))
}

#' Internal function to read and validate the metadata of a module
#'
#' The optional \code{module.json} describes and versions a module. It must be valid JSON with a \code{name} and a
#' \code{version}; \code{description}, \code{maintainer} and \code{minDqdVersion} are optional. A module that needs a
#' newer DQD than the installed one gives a warning.
#'
#' @param root The module root directory
#'
#' @return The metadata as a list, or NULL if the module has none
#'
#' @keywords internal
.readModuleMetadata <- function(root) {
  file <- file.path(root, .moduleMetadataFile)
  if (!file.exists(file)) {
    return(NULL)
  }
  metadata <- tryCatch(
    jsonlite::read_json(file, simplifyVector = TRUE),
    error = function(e) stop(sprintf("Module metadata %s is not valid JSON: %s", file, conditionMessage(e)), call. = FALSE)
  )
  missingFields <- setdiff(c("name", "version"), names(metadata))
  if (length(missingFields) > 0) {
    stop(sprintf("Module metadata %s is missing: %s", file, paste(missingFields, collapse = ", ")), call. = FALSE)
  }
  if (!is.character(metadata$name) || length(metadata$name) != 1 || !nzchar(metadata$name)) {
    stop(sprintf("Module metadata %s: name must be a non-empty string.", file), call. = FALSE)
  }
  if (is.null(tryCatch(numeric_version(as.character(metadata$version)), error = function(e) NULL))) {
    stop(sprintf("Module metadata %s: version '%s' is not a valid version number.", file, metadata$version), call. = FALSE)
  }
  if (!is.null(metadata$minDqdVersion)) {
    installed <- utils::packageVersion("DataQualityDashboard")
    if (installed < numeric_version(as.character(metadata$minDqdVersion))) {
      warning(sprintf(
        "Module '%s' requires DataQualityDashboard %s or later, but %s is installed.",
        metadata$name, metadata$minDqdVersion, installed
      ), call. = FALSE)
    }
  }
  metadata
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
  located <- .locateModuleFiles(path)
  files <- located$found
  sqlDir <- located$sqlDir
  metadata <- .readModuleMetadata(located$root)
  moduleName <- if (is.null(metadata)) basename(path) else metadata$name

  if (is.null(files)) {
    stop(sprintf(
      "Module '%s' contains none of the expected files (check_descriptions.csv, table_level.csv, field_level.csv, concept_level.csv).",
      moduleName
    ))
  }
  present <- stats::setNames(names(.moduleFiles) %in% names(files), names(.moduleFiles))

  module <- list(name = moduleName, path = path, metadata = metadata)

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
        moduleName, basename(files$checkDescriptions), paste(missingColumns, collapse = ", ")
      ))
    }
    if (!all(descriptions$checkLevel %in% c("TABLE", "FIELD", "CONCEPT"))) {
      stop(sprintf("Module '%s': checkLevel must be one of TABLE, FIELD, CONCEPT.", moduleName))
    }
    if (anyDuplicated(descriptions$checkName) > 0) {
      stop(sprintf("Module '%s': duplicate checkName in %s.", moduleName, basename(files$checkDescriptions)))
    }
    missingSql <- descriptions$sqlFile[!file.exists(file.path(sqlDir, descriptions$sqlFile))]
    if (length(missingSql) > 0) {
      stop(sprintf(
        "Module '%s': SQL template(s) not found in %s: %s",
        moduleName, sqlDir, paste(unique(missingSql), collapse = ", ")
      ))
    }
    descriptions <- descriptions[, checkDescriptionColumns, drop = FALSE]
    descriptions$sqlDir <- sqlDir
    module$checkDescriptions <- descriptions
  }

  for (level in c("tableChecks", "fieldChecks", "conceptChecks")) {
    if (present[[level]]) {
      thresholds <- .readThresholdFile(checkThresholdLoc = files[[level]], defaultLoc = NULL)
      if (!"cdmTableName" %in% names(thresholds)) {
        stop(sprintf("Module '%s': %s must have a cdmTableName column.", moduleName, basename(files[[level]])))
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
          warning(sprintf(
            "Module '%s' defines check(s) that already exist and will not be executed: %s. Check names must be unique across the package and all modules.",
            module$name, paste(clashing, collapse = ", ")
          ), call. = FALSE)
          module$checkDescriptions <- module$checkDescriptions[!module$checkDescriptions$checkName %in% clashing, , drop = FALSE]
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

      version <- if (is.null(module$metadata)) "" else sprintf(" version %s", module$metadata$version)
      ParallelLogger::logInfo(sprintf("Added module '%s'%s from %s", module$name, version, module$path))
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
