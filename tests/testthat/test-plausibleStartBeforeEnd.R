
# DataQualityDashboard
# Regression tests for issue #708

library(testthat)

get_sql_template <- function() {

  filename <- "field_plausible_start_before_end.sql"

  candidates <- c(
    file.path("inst", "sql", "sql_server", filename),
    file.path("..", "..", "inst", "sql",
              "sql_server", filename),
    system.file(
      "sql", "sql_server", filename,
      package = "DataQualityDashboard"
    )
  )

  available <- candidates[file.exists(candidates)]

  if (length(available) == 0) {
    stop("SQL template not found")
  }

  paste(
    readLines(available[1], warn = FALSE),
    collapse = "\n"
  )
}

render_check <- function(field_type) {

  SqlRender::render(
    sql = get_sql_template(),
    schema = "main",
    cdmTableName = "drug_exposure",
    cdmFieldName = paste0(
      "drug_exposure_start_", field_type
    ),
    plausibleStartBeforeEndFieldName = paste0(
      "drug_exposure_end_", field_type
    ),
    cohort = FALSE,
    runForCohort = "No",
    warnOnMissingParameters = FALSE
  )
}

test_that(
  "startBeforeEnd preserves DATETIME precision (#708)",
  {

    sql <- render_check("datetime")

    expect_match(
      sql,
      paste0(
        "cdmTable\\.drug_exposure_start_datetime",
        "\\s*>\\s*",
        "cdmTable\\.drug_exposure_end_datetime"
      ),
      perl = TRUE
    )

    expect_false(
      grepl(
        paste0(
          "CAST\\s*\\(\\s*",
          "cdmTable\\.drug_exposure_start_datetime",
          "\\s+AS\\s+DATE"
        ),
        sql,
        perl = TRUE,
        ignore.case = TRUE
      )
    )
  }
)

test_that(
  "startBeforeEnd preserves DATE and NULL handling",
  {

    sql <- render_check("date")

    expect_match(
      sql,
      paste0(
        "cdmTable\\.drug_exposure_start_date",
        "\\s*>\\s*",
        "cdmTable\\.drug_exposure_end_date"
      ),
      perl = TRUE
    )

    expect_match(
      sql,
      paste0(
        "cdmTable\\.drug_exposure_start_date",
        "\\s+IS\\s+NOT\\s+NULL"
      ),
      perl = TRUE
    )

    expect_match(
      sql,
      paste0(
        "cdmTable\\.drug_exposure_end_date",
        "\\s+IS\\s+NOT\\s+NULL"
      ),
      perl = TRUE
    )
  }
)
