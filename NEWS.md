# DataQualityDashboard (unreleased)
This release adds support for OMOP CDM v5.5, drops support for OMOP CDM v5.2, consolidates the concept level threshold files, and refreshes the CDM documentation columns in the threshold files.

### Removed CDM v5.2 support

**`cdmVersion = "5.2"` is no longer accepted, and the `OMOP_CDMv5.2_Table_Level.csv`, `OMOP_CDMv5.2_Field_Level.csv`, and `OMOP_CDMv5.2_Check_Descriptions.csv` files have been removed.** CDM v5.2 is no longer published in the [CommonDataModel](https://github.com/OHDSI/CommonDataModel) repository, so its threshold files could not be kept in step with the specification, and the package was never tested against it. Sites still on v5.2 should either remain on an earlier release of this package or pass their own threshold files via `tableCheckThresholdLoc` and `fieldCheckThresholdLoc`.

### CDM v5.5 support

`cdmVersion = "5.5"` is now accepted, backed by new `OMOP_CDMv5.5_Table_Level.csv`, `OMOP_CDMv5.5_Field_Level.csv` threshold files. The v5.5 files are a superset of the v5.4 files, covering [the 24 fields and 3 tables that CDM v5.5 adds](https://ohdsi.github.io/CommonDataModel/cdm55Changes.html).

Note that `observation.value_as_date` records an observation *value* rather than an event date, so the temporal plausibility checks (`plausibleAfterBirth`, `plausibleBeforeDeath`, `plausibleValueLow`/`High`) are disabled for it by default to avoid false positives on legitimately out-of-lifespan values.

### Refreshed CDM documentation columns

The CDM documentation columns in the v5.3, v5.4, and v5.5 threshold files have been updated to match the current [CommonDataModel](https://github.com/OHDSI/CommonDataModel) specification: `userGuidance` and `etlConventions` in both the table and field level files, plus `tableDescription` in the table level files. These columns are documentation only and do not affect which checks run or how they are evaluated.

### Concept level threshold files

**The per-version concept level threshold files have been replaced by a single file, `OMOP_CDM_Concept_Level.csv`.** Concept level thresholds do not vary by CDM version, and the three files had drifted apart unintentionally. If you pass `conceptCheckThresholdLoc` you are unaffected; if you rely on the default file, note the following changes:

- v5.4 results are unchanged; the consolidated file is identical to the previous v5.4 file
- For v5.3, unit concepts 8784 and 8785 have been removed from `plausibleUnitConceptIds` for concept 3019550 (Sodium [Moles/volume] in Serum or Plasma). These are cell count units and are not plausible for a molar concentration measurement; they had been added to the v5.3 file in error and were never present in the v5.4 file

### Custom modules

**`executeDqChecks` has a new `modulePaths` argument for adding checks without modifying the package.** A module is a folder with its own check descriptions, threshold files and SQL templates. It can run the packaged checks on tables the CDM does not define, and add new check types. `listDqChecks` and `reEvaluateThresholds` accept the same argument. Two example modules are bundled in `inst/modules`: `waveform` ([Waveform extension tables](https://ohdsi.github.io/WaveformWG/)) and `gis` ([GIS extension tables](https://ohdsi.github.io/GIS/)). See the new [Custom Modules](https://ohdsi.github.io/DataQualityDashboard/articles/CustomModules.html) article. Modules can live in their own repository or R package (files in `inst/csv` and `inst/sql`, optional `module.json` with name and version) and be referred to by path or installed package name. A module check whose name already exists is skipped with a warning. Existing runs are unaffected: no module is used unless `modulePaths` is given.

The `isForeignKey` check can now reference any table in the CDM schema. It was previously limited to a fixed list of tables, so a foreign key to, for example, `MEASUREMENT` produced invalid SQL.

### Bugfixes

- `plausibleUnitConceptIds` no longer accepts units that cannot express the measurand: picogram for MCHC [Mass/volume] (3009744), international unit per liter for Urate [Mass/volume] (3037556), and international unit per liter and millimole per mole for Hemoglobin A1c [Mass/volume] (3034639). Micromole per liter is now accepted for Urate [Mass/volume] (#725)
- `executeDqChecks` and `reEvaluateThresholds` now stop at the start with a clear error when the concept level threshold file has more than one row for the same `cdmTableName`, `cdmFieldName` and `conceptId`. Previously such a file could stop `executeDqChecks` after all checks had executed, with the error `replacement has 2 rows, data has 1`. The concept level files of earlier releases, such as 2.9.1, have unit-specific rows for 4 OBSERVATION concepts that only removed checks use. Delete those rows from a custom file that is based on them
- `executeDqChecks` no longer stops with `Duplicate table names in emptyTables` when a `measureValueCompleteness` check errors, for example on a field the database lacks (a CDM v5.4 database checked as v5.3). The errored check has no denominator; it is now left out when deciding whether its table is empty. In v2.8.6 and earlier the same case returned every check of that table twice
- Added unit concept 8647 (per microliter) to `plausibleUnitConceptIds` for concept 3004327 (Lymphocytes [#/volume] in Blood by Automated count)

# DataQualityDashboard 2.8.9 <small class="text-muted">2026-05-17</small>
This release contains fixes to testthat to comply with CRAN policies.

# DataQualityDashboard 2.8.8 <small class="text-muted">2026-05-17</small>
This release contains the following fixes and enhancements:

### Bugfixes

- Fixed an issue where running `executeDqChecks` with `checkSeverity = "fatal"` (or any subset of severities that excludes `characterization`) caused all passed check counts to display as zero in the Shiny app. The fix was to *skip calculating Not Applicable status* when the requisite checks to do so are not included in the DQD run
- Fixed the warning about missing Not Applicable checks so that it fires based on the checks that will actually be executed (after all filtering)
- Fixed a database connection bug causing multi-threaded runs to fail

### Enhancements

- Added release dates to NEWS.md
- Remote database tests and JDBC driver downloads are now skipped on CRAN

# DataQualityDashboard 2.8.7 <small class="text-muted">2026-03-23</small>
This release contains a bugfix for an issue in calculation of the "Not Applicable" status, which caused errors to be thrown in some scenarios.  More missing plausible units were also added to the `plausibleUnitConceptIds` check.

# DataQualityDashboard 2.8.6 <small class="text-muted">2026-01-24</small>
This release contains minor changes needed to support CRAN submission.

# DataQualityDashboard 2.8.5 <small class="text-muted">2026-01-17</small>
This release contains updates to the GitHub Actions workflow files to resolve some issues with workflow errors.

# DataQualityDashboard 2.8.4 <small class="text-muted">2026-01-09</small>
This release contains minor changes needed to support CRAN submission.

# DataQualityDashboard 2.8.3 <small class="text-muted">2025-12-26</small>
This release adds missing plausible units to the `plausibleUnitConceptIds` check.

# DataQualityDashboard 2.8.2 <small class="text-muted">2025-12-23</small>
This release contains an update to the GitHub Actions workflow file to resolve an issue pushing the package to drat.

# DataQualityDashboard 2.8.1 <small class="text-muted">2025-12-23</small>
This release contains some minor bug fixes:

- Adds missing plausible units to the `plausibleUnitConceptIds` check
- Fixes schema references causing errors for users with cohort and/or vocabulary tables stored outside the CDM schema

It also contains some changes to enable CRAN submission.

# DataQualityDashboard 2.8.0 <small class="text-muted">2025-09-24</small>
This release includes a bugfix in the `isStandardValidConcept` check.  Previously, this check was not flagging records with a valid, non-standard concept in the concept ID field.  It was only flagging classification concepts and invalid concepts.

# DataQualityDashboard 2.7.0 <small class="text-muted">2025-08-28</small>
This release includes:

### New Checks

- **measureObservationPeriodOverlap**: This new check identifies overlapping and back-to-back observation periods, which violate CDM conventions and can cause critical issues in analyses using OHDSI tools.  See the [check documentation](https://ohdsi.github.io/DataQualityDashboard/articles/checks/measureObservationPeriodOverlap.html) for more details!

### Check Updates

**Note that these updates may result in significant changes to your DQD results. However, we hope that the results will be more accurate and actionable! Please reach out with any questions or unexpected findings.**

- Corrected [measureConditionEraCompleteness](https://ohdsi.github.io/DataQualityDashboard/articles/checks/measureConditionEraCompleteness.html) logic such that persons with no non-zero `condition_concept_id`s will *not* fail the check (it is not required or recommended to create a condition era for unmapped condition occurrences)
- Improved [standardConceptRecordCompleteness](https://ohdsi.github.io/DataQualityDashboard/articles/checks/standardConceptRecordCompleteness.html) and [sourceConceptRecordCompleteness](https://ohdsi.github.io/DataQualityDashboard/articles/checks/sourceConceptRecordCompleteness.html) logic:
  - Expanded numerator *for non-required concept ID fields* to include records with NULL concept ID and non-NULL source value
    - Previously, missing source value mappings - a critical error - were not checked for non-required concept ID fields
    - NULL required concept ID fields are already checked in `isRequired`
  - Limited denominator to non-NULL concept ID for required fields, and to non-NULL concept ID *or* non-NULL source value for non-required fields
  - Removed the exception which only checked `unit_concept_id` fields if `value_as_number` was non-NULL (a missing numeric value does not necessarily mean that a value of 0 is acceptable for the unit concept)
  - These changes discourage use of 0 as placeholder for missing units/statuses/etc.  For non-required fields, concept ID of 0 should only be used if a source value is available
- Refined `isStandardValidConcept`, adding non-NULL requirements for numerator and denominator in order to remove the overlap between this check and `isRequired`
- Refined `plausibleUnitConceptIds` logic:
  - Added some missing plausible units to the default threshold files
  - Removed the filter which limited the check to rows with a non-NULL `value_as_number` - a wrong unit is a wrong unit, regardless of whether a value is available
  - Added a filter which limits the check to rows with either a non-zero unit or a missing unit, thus removing the overlap between this check and `measureStandardConceptCompleteness`

### Bugfixes

- Fixed Not Applicable status assignment - in certain cases, checks were being marked as NA when they should actually have been failing or passing
- Removed `PAYER_PLAN_PERIOD.family_source_value` from `sourceValueCompleteness` check in v5.3 default threshold file (this field has no corresponding concept ID field and had this check enabled in error)
- Disabled `plausibleValueHigh` check for `DRUG_EXPOSURE.quantity` to prevent false positive failures (the default value was in fact plausible for some liquid formulations; in order to accurately measure drug quantity plausibility this check would need to be customized at the concept level)
- Casted `birth_datetime` to date in `plausibleAfterBirth` to prevent false positive failures for events occurring on the date of birth

### Enhancements

- Made `executeDqChecks` return value invisible
- Write-to-table functionality improvements:
  - In the public `writeJsonResultsToTable` function, an option is now provided to write all results to a single table (the approach used in `executeDqChecks` when `writeToTable` = TRUE). **Ultimately, the approach which writes results to 3 separate tables will be deprecated**; for now, a warning is added to prepare users for this change
  - Raise warning when write to table fails (previously, failures were silent)
- Added automated tests on DuckDB and IRIS databases
- Minor documentation updates

# DataQualityDashboard 2.6.3 <small class="text-muted">2024-12-25</small>
This release includes a patch bugfix for the `standardConceptFieldName` update described below. The added field names had previously been added in the wrong column of the threshold file; this has now been fixed.

# DataQualityDashboard 2.6.2 <small class="text-muted">2024-12-22</small>
This release includes:

### Bugfixes

- Some fields were missing a standardConceptFieldName for the sourceValueCompleteness check, causing those checks to fail with an error. The missing field names have now been added
- Many unit plausibility checks were missing legitimate units from the list of plausible units - these have now been updated
- Sample results files in the shinyApps folder which had been causing issues for some users in rendering the Shiny app have now been removed
- The fkDomain check has been disabled for the episode.episode_object_concept_id and measurement.value_as_concept_id fields, as these fields have multiple acceptable domains. The check can only currently support a single accepted domain
- The withinVisitDates check was previously incorrectly categorized as a Conformance check; it has been recategorized as Plausibility

### New executeDqChecks Parameter

There is now a parameter, `checkSeverity`, which can be used to limit the execution of DQD to `fatal`, `convention`, and/or `characterization` checks.  Fatal checks are checks that should never fail, under any circumstance, as they relate to the relational integrity of the CDM.  Convention checks are checks on critical OMOP CDM conventions for which failures should be resolved whenever possible; however, some level of failure is unavoidable (i.e., standard concept mapping for source concepts with no suitable standard concept).  Characterization checks provide users with an understanding of the quality of the underlying data and generally will need their thresholds modified to match expectations of the source.

### Documentation

- We added 2 more check documentation pages - all DQ checks now have documentation!  Check out the newly added pages [here](https://ohdsi.github.io/DataQualityDashboard/articles/checkIndex.html) and please reach out with feedback as we continue improving our documentation!
- We fixed a bug in the exclude checks sample code in CodeToRun.R

# DataQualityDashboard 2.6.1 <small class="text-muted">2024-07-13</small>
This release includes:

### Bugfixes

- Checks
  - `plausibleStartBeforeEnd` was failing if SOURCE_RELEASE_DATE was before CDM_RELEASE_DATE in the CDM_SOURCE table. This is the opposite of the correct logic!  The check is now updated to fail if the CDM_RELEASE_DATE is before the SOURCE_RELEASE_DATE
  - `plausibleTemporalAfter` was throwing a syntax error in BigQuery due to the format of a hardcoded date in the SQL query.  This query has now been updated to be compliant with SqlRender and the issue has been resolved
- A dependency issue was causing `viewDqDashboard` to error out in newer versions of R.  This has now been resolved
- `SqlOnly` mode was failing due to the format of the new check `plausibleGenderUseDescendants`, which takes multiple concepts as an input.  This has now been fixed

### New Results Field

- A new field has been added to the DQD results output - `executionTimeSeconds`.  This field stores the execution time in seconds of each check in numeric format.  (The existing `executionTime` field stores execution time as a string, making it difficult to use in analysis.)

### Check Threshold Updates

The default thresholds for 2 checks were discovered to be inconsistently populated and occasionally set to illogical levels.  These have now been fixed as detailed below.

- The default thresholds for `sourceValueCompleteness` have been updated as follows:
  - 10% for `_source_value` columns in condition_occurrence, measurement, procedure_occurrence, drug_exposure, and visit_occurrence tables
  - 100% for all other `_source_value` columns
- The default thresholds for `sourceConceptRecordCompleteness` have been updated as follows:
  - 10% for `_source_concept_id` columns in condition_occurrence, drug_exposure, measurement, procedure_occurrence, device_exposure, and observation tables
  - 100% for all other `_source_concept_id` columns

### New Documentation
We have continued (and nearly completed) our initiative to add more comprehensive user documentation at the data quality check level.  A dedicated documentation page is being created for each check type.  Each check's page includes detailed information about how its result is generated and what to do if it fails.  Guidance is provided for both ETL developers and data users.

Check out the newly added pages [here](https://ohdsi.github.io/DataQualityDashboard/articles/checkIndex.html) and please reach out with feedback as we continue improving our documentation!

# DataQualityDashboard 2.6.0 <small class="text-muted">2024-02-22</small>
This release includes:

### New Checks
4 new data quality check types have been added in this release:

- `plausibleStartBeforeEnd`: The number and percent of records with a value in the **cdmFieldName** field of the **cdmTableName** that occurs after the date in the **plausibleStartBeforeEndFieldName**.
- `plausibleAfterBirth`: The number and percent of records with a date value in the **cdmFieldName** field of the **cdmTableName** table that occurs prior to birth.
- `plausibleBeforeDeath`: The number and percent of records with a date value in the **cdmFieldName** field of the **cdmTableName** table that occurs after death.
- `plausibleGenderUseDescendants`: For descendants of CONCEPT_ID **conceptId** (**conceptName**), the number and percent of records associated with patients with an implausible gender (correct gender = **plausibleGenderUseDescendants**).

The 3 temporal plausibilty checks are intended to **replace** `plausibleTemporalAfter` and `plausibleDuringLife`, for a more comprehensive and clear approach to various temporality scenarios.  `plausibleGenderUseDescendants` is intended to **replace** `plausibleGender`, to enhance readability of the DQD results and improve performance.  The replaced checks are still available and enabled by default in DQD; however, in a future major release, these checks will be deprecated.  Please plan accordingly.

For more information on the new checks, please check the [Check Type Definitions](https://ohdsi.github.io/DataQualityDashboard/articles/CheckTypeDescriptions.html) documentation page.  If you'd like to disable the deprecated checks, please see the suggested check exclusion workflow in our Getting Started code [here](https://ohdsi.github.io/DataQualityDashboard/articles/DataQualityDashboard.html).

### Check Updates
- The number of measurements checked in `plausibleUnitConceptIds` has been reduced, and the lists of plausible units for those measurements have been re-reviewed and updated for accuracy.  This change is intended to improve performance and reliability of this check.  Please file an issue if you would like to contribute additional measurements + plausible units to be checked in the future
- Some erroneous `plausibleValueLow` thresholds have been corrected to prevent false positive failures from occurring

### New Documentation
We have begun an initiative to add more comprehensive user documentation at the data quality check level.  A dedicated documentation page is being created for each check type.  Each check's page will include detailed information about how its result is generated and what to do if it fails.  Guidance is provided for both ETL developers and data users.

9 pages have been added so far, and the rest will come in a future release.  Check them out [here](https://ohdsi.github.io/DataQualityDashboard/articles/checkIndex.html) and please reach out with feedback as we continue improving our documentation!

# DataQualityDashboard 2.5.0 <small class="text-muted">2023-11-04</small>
This release includes:

### New Feature
A new function `writeDBResultsToJson` which can be used to write DQD results previously written to a database table (by setting `writeToTable` = TRUE in `executeDqChecks` or by using the `writeJsonResultsToTable` function) into a JSON file in the standard DQD JSON format.

### Bugfixes
- DQD previously threw an error if the CDM_SOURCE table contained more than 1 row. It has now been updated to select a random row from CDM_SOURCE to use for its metadata and warn the user upon doing this. Whether or not CDM_SOURCE *should* ever contain more than 1 row is still an unresolved discussion in the community. Either way, DQD should be allowed to run if the table has been improperly populated - and perhaps check(s) should be added for its proper use once a convention is finalized
- Fixed additional field level checks (fkDomain, fkClass, plausibleTemporalAfter) to incorporate user-specified `vocabDatabaseSchema` where appropriate
- Additional minor bugfixes & refactors

# DataQualityDashboard 2.4.1 <small class="text-muted">2023-10-19</small>
This release includes:

- Minor documentation updates
- A patch for an issue in one of DQD's transitive dependencies, `vroom`
- Test suite upgrades to run remote DB tests against OMOP v5.4, and to add Redshift to remote DB tests

# DataQualityDashboard 2.4.0 <small class="text-muted">2023-07-27</small>
This release includes:

### Threshold file updates
**The following changes involve updates to the default data quality check threshold files. If you are currently using an older version of DQD and update to v2.4.0, you may see changes in your DQD results. The failure threshold changes are fixes to incorrect thresholds in the v5.4 files and thus should result in more accurate, easier to interpret results. The unit concept ID changes ensure that long-invalid concepts will no longer be accepted as plausible measurement units.**

- The incorrect failure thresholds for `measurePersonCompleteness` and `measureValueCompleteness` were fixed in the v5.4 table & field level threshold files.  This issue has existed since v5.4 support was initially added in March 2022
  - Many `measurePersonCompleteness` checks had a threshold of 0 when it should have been 95 or 100
  - Many `measureValueCompleteness` checks had a threshold of 100 when it should have been 0, and many had no threshold (defaulting to 0) when it should have been 100
  - The thresholds have now been updated to match expectations for required/non-required tables/fields
- In the v5.2, v5.3, and v5.4 table level threshold files, `measurePersonCompleteness` for the DEATH table has been toggled to `Yes`, with a threshold of 100
- In the v5.2, v5.3, and v5.4 concept level threshold files, all references to unit concept 9117 in `plausibleUnitConceptIds` have been updated to 720870.  Concept 9117 became non-standard and was replaced with concept 720870, on 28-Mar-2022
- In the v5.2, v5.3, and v5.4 concept level threshold files, all references to unit concepts 9258 and 9259 in `plausibleUnitConceptIds` have been removed. These concepts were deprecated on 05-May-2022

### Bugfix
- Call to new function `convertJsonResultsFileCase` in Shiny app was appended with `DataQualityDashboard::`. This prevents potential issues related to package loading and function naming conflicts

Some minor refactoring of testthat files and package build configuration and some minor documentation updates were also added in this release.

# DataQualityDashboard 2.3.0 <small class="text-muted">2023-05-21</small>
This release includes:

### New features

- *New SQL-only Mode:* Setting `sqlOnly` and `sqlOnlyIncrementalInsert` to TRUE in `executeDqChecks` will return (but not run) a set of SQL queries that, when executed, will calculate the results of the DQ checks and insert them into a database table. Additionally, `sqlOnlyUnionCount` can be used to specify a number of SQL queries to union for each check type, allowing for parallel execution of these queries and potentially large performance gains. See the [SqlOnly vignette](https://ohdsi.github.io/DataQualityDashboard/articles/SqlOnly.html) for details
- *Results File Case Converter:* The new function `convertJsonResultsFileCase` can be used to convert the keys in a DQD results JSON file between snakecase and camelcase. This allows reading of v2.1.0+ JSON files in older DQD versions, and other conversions which may be necessary for secondary use of the DQD results file. See [function documentation](https://ohdsi.github.io/DataQualityDashboard/reference/convertJsonResultsFileCase.html) for details

### Bugfixes

- In the v2.1.0 release, all DQD variables were converted from snakecase to camelcase, including those in the results JSON file. This resulted in errors for users trying to view results files generated by older DQD versions in DQD v2.1.0+. This issue has now been fixed. `viewDqDashboard` will now automatically convert the case of pre-v2.1.0 results files to camelcase so that older results files may be viewed in v2.3.0+


# DataQualityDashboard 2.2.0 <small class="text-muted">2023-05-05</small>
This release includes:

### New features

- `cohortTableName` parameter added to `executeDqChecks`. Allows user to specify the name of the cohort table when running DQD on a cohort. Defaults to `"cohort"`


### Bugfixes

- Fixed several bugs in the default threshold files:
  - Updated plausible low value for specimen quantity from 1 to 0
  - Removed foreign key domains for episode object concept ID (multitude of plausible domains make checking this field infeasible)
  - Updated date format for hard-coded dates to `YYYYMMDD` to conform to SqlRender standard
  - Added DEATH checks to v5.2 and v5.3
  - Fixed field level checks to incorporate user-specified `vocabDatabaseSchema` and `cohortDatabaseSchema` where appropriate
- Removed `outputFile` parameter from DQD setup vignette (variable not set in script)
- Removed hidden BOM character from several threshold csv files, and updated csv read method to account for BOM character moving forward. This character caused an error on some operating systems

And some minor documentation updates for clarity/accuracy.

# DataQualityDashboard 2.1.2 <small class="text-muted">2023-03-16</small>

1. Fixing bug in cdmDatatype check SQL that was causing NULL values to fail the check.

# DataQualityDashboard 2.1.1 <small class="text-muted">2023-02-28</small>

1. Updating author list in DESCRIPTION.

# DataQualityDashboard 2.1.0 <small class="text-muted">2023-02-21</small>
This release includes:

### Bugfixes

  - cdmDatatype check, which checks that values in integer columns are integers, updated so that float values will now fail the check
  - Quotes removed from `offset` column name in v5.4 thresholds file so that this column is skipped by DQD in all cases (use of reserved word causes failures in some SQL dialects)
  - Broken images fixed in addNewCheck vignette

### HADES requirements

  - All snakecase variables updated to camelcase
  - Global variable binding R Check note resolved

# DataQualityDashboard 2.0.0 <small class="text-muted">2022-12-08</small>
This release includes:

### New check statuses

  - **Not Applicable** identifies checks with no data to support them
  - **Error** identifies checks that failed due to a SQL error

### New Checks

  - **measureConditionEraCompleteness** checks to make sure that every person with a Condition_Era record have a record in Condition_Occurrence as well
  - **withinVisitDates** looks at clinical facts and the visits they are associated with to make sure that the visit dates occur within one week on either side of the visit
  - **plausibleUnitConceptIds** identifies records with invalid Unit_Concept_Ids by Measurement_Concept_Id

### outputFolder input parameter

  - The `outputFolder` parameter for the `executeDqChecks` function is now REQUIRED and no longer has a default value.  **This may be a breaking change for users who have not specified this parameter in their script to run DQD.**

### Removal of measurement plausibility checks

  - Most plausibleValueLow and plausibleValueHigh measurement values were removed from the concept check threshold files, due to feedback from the community that many of these ranges included plausible values and as such were causing unexpected check failures. An initiative is planned to reinterrogate these ranges and add them back once the team has higher confidence that they will only flag legitimately implausible values

### Integrated testing was also added and the package was refactored on the backend

# DataQualityDashboard 1.4.1 <small class="text-muted">2022-05-05</small>
No material changes from v1.4, this adds a correct `DESCRIPTION` file
with the correct DQD version

# DataQualityDashboard 1.4 <small class="text-muted">2022-03-04</small>
This release provides support for `CDM v5.4` and incorporates minor bug fixes
related to incorrectly assigned checks in the control files.

# DataQualityDashboard 1.3.1 <small class="text-muted">2020-10-16</small>
This fixes a small bug and removes a duplicate record in the concept level checks
that was throwing an error.

# DataQualityDashboard 1.3 <small class="text-muted">2020-10-12</small>
This release includes additional concept level checks to support
the OHDSI Symposium 2020 study-a-thon and bug fixes to the `writeJSONToTable` function.
This is the release that study-a-thon data partners should use.

# DataQualityDashboard 1.2 <small class="text-muted">2020-08-12</small>
This is a bug fix release that updates how notes are viewed in the UI and adds
CDM table, field, and check name to the final table.

# DataQualityDashboard 1.1 <small class="text-muted">2020-08-07</small>
This release of the Data Quality Dashboard incorporates the following features:
- Addition of notes fields in the threshold files
- Addition of notes to the UI
- Functionality to run the DQD on a cohort
- Fixes the `writeToTable`, `writeJsonToTable` functions

# DataQualityDashboard 1.0 <small class="text-muted">2020-01-31</small>
This is the first release of the OHDSI Data Quality Dashboard tool.
