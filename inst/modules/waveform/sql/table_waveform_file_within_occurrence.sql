/*********
WAVEFORM_FILE_WITHIN_OCCURRENCE
Waveform extension, table level (WAVEFORM_REGISTRY).
A file cannot start before, or end after, the acquisition session of its WAVEFORM_OCCURRENCE.
Files whose occurrence does not exist are not evaluated here (the isForeignKey check on waveform_occurrence_id reports them).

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
        SELECT cdmTable.waveform_registry_id
        FROM @cdmDatabaseSchema.@cdmTableName cdmTable
        {@cohort & '@runForCohort' == 'Yes'}?{
            JOIN @cohortDatabaseSchema.@cohortTableName c
                ON cdmTable.person_id = c.subject_id
                AND c.cohort_definition_id = @cohortDefinitionId
        }
        JOIN @cdmDatabaseSchema.waveform_occurrence wo
            ON cdmTable.waveform_occurrence_id = wo.waveform_occurrence_id
        WHERE cdmTable.waveform_file_start_datetime < wo.waveform_occurrence_start_datetime
            OR cdmTable.waveform_file_end_datetime > wo.waveform_occurrence_end_datetime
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
    JOIN @cdmDatabaseSchema.waveform_occurrence wo
        ON cdmTable.waveform_occurrence_id = wo.waveform_occurrence_id
) denominator
;
