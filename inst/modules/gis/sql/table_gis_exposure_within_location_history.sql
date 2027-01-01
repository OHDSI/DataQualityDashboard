/*********
GIS_EXPOSURE_WITHIN_LOCATION_HISTORY
GIS extension, table level (EXTERNAL_EXPOSURE).
The date range of an exposure should represent the temporal overlap between the exposure data point and the LOCATION_HISTORY
record of the linked location. This check counts exposures not contained in any Person-domain LOCATION_HISTORY record of the
same person and location (start_date <= exposure_start_date and end_date NULL or >= exposure_end_date).

Parameters used in this template:
cdmDatabaseSchema = @cdmDatabaseSchema
cdmTableName = @cdmTableName
{@cohort & '@runForCohort' == 'Yes'}?{
cohortDefinitionId = @cohortDefinitionId
cohortDatabaseSchema = @cohortDatabaseSchema
cohortTableName = @cohortTableName
}
**********/

SELECT
    num_violated_rows,
    CASE
        WHEN denominator.num_rows = 0 THEN 0
        ELSE 1.0*num_violated_rows/denominator.num_rows
    END AS pct_violated_rows,
    denominator.num_rows AS num_denominator_rows
FROM
(
    SELECT
        COUNT_BIG(*) AS num_violated_rows
    FROM
    (
        /*violatedRowsBegin*/
        SELECT cdmTable.external_exposure_id
        FROM @cdmDatabaseSchema.@cdmTableName cdmTable
        {@cohort & '@runForCohort' == 'Yes'}?{
            JOIN @cohortDatabaseSchema.@cohortTableName c
                ON cdmTable.person_id = c.subject_id
                AND c.cohort_definition_id = @cohortDefinitionId
        }
        WHERE cdmTable.location_id IS NOT NULL
            AND NOT EXISTS (
                SELECT 1
                FROM @cdmDatabaseSchema.location_history lh
                WHERE lh.domain_id = 1147314
                    AND lh.entity_id = cdmTable.person_id
                    AND lh.location_id = cdmTable.location_id
                    AND lh.start_date <= cdmTable.exposure_start_date
                    AND (lh.end_date IS NULL OR lh.end_date >= cdmTable.exposure_end_date)
            )
        /*violatedRowsEnd*/
    ) violated_rows
) violated_row_count,
(
    SELECT
        COUNT_BIG(*) AS num_rows
    FROM @cdmDatabaseSchema.@cdmTableName cdmTable
    {@cohort & '@runForCohort' == 'Yes'}?{
        JOIN @cohortDatabaseSchema.@cohortTableName c
            ON cdmTable.person_id = c.subject_id
            AND c.cohort_definition_id = @cohortDefinitionId
    }
    WHERE cdmTable.location_id IS NOT NULL
) denominator
;
