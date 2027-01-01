/*********
WAVEFORM_TARGET_URI_UNIQUE
Waveform extension, table level (WAVEFORM_REGISTRY).
waveform_target_file_uri must be unique, or at least unique within an occurrence. This check applies the less strict
rule: it counts files that share a target URI with another file of the same occurrence.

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
        JOIN (
            SELECT waveform_occurrence_id, waveform_target_file_uri
            FROM @cdmDatabaseSchema.@cdmTableName
            WHERE waveform_target_file_uri IS NOT NULL
            GROUP BY waveform_occurrence_id, waveform_target_file_uri
            HAVING COUNT_BIG(*) > 1
        ) duplicated
            ON cdmTable.waveform_occurrence_id = duplicated.waveform_occurrence_id
            AND cdmTable.waveform_target_file_uri = duplicated.waveform_target_file_uri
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
    WHERE cdmTable.waveform_target_file_uri IS NOT NULL
) denominator
;
