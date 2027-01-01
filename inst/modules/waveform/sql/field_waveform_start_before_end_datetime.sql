/*********
WAVEFORM_START_BEFORE_END_DATETIME
Waveform extension, field level.
@cdmFieldName is the start datetime and @waveformStartBeforeEndDatetimeFieldName the end datetime. Unlike
plausibleStartBeforeEnd, the comparison is made at datetime precision.

Parameters used in this template:
cdmDatabaseSchema = @cdmDatabaseSchema
cdmTableName = @cdmTableName
cdmFieldName = @cdmFieldName
waveformStartBeforeEndDatetimeFieldName = @waveformStartBeforeEndDatetimeFieldName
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
        SELECT
            '@cdmTableName.@cdmFieldName' AS violating_field,
            cdmTable.@cdmFieldName
        FROM @cdmDatabaseSchema.@cdmTableName cdmTable
        {@cohort & '@runForCohort' == 'Yes'}?{
            JOIN @cohortDatabaseSchema.@cohortTableName c
                ON cdmTable.person_id = c.subject_id
                AND c.cohort_definition_id = @cohortDefinitionId
        }
        WHERE cdmTable.@cdmFieldName IS NOT NULL
            AND cdmTable.@waveformStartBeforeEndDatetimeFieldName IS NOT NULL
            AND cdmTable.@cdmFieldName > cdmTable.@waveformStartBeforeEndDatetimeFieldName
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
    WHERE cdmTable.@cdmFieldName IS NOT NULL
        AND cdmTable.@waveformStartBeforeEndDatetimeFieldName IS NOT NULL
) denominator
;
