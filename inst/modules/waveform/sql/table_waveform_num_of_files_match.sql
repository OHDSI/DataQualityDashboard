/*********
WAVEFORM_NUM_OF_FILES_MATCH
Waveform extension, table level (WAVEFORM_OCCURRENCE).
num_of_files is populated after registry ingestion and should equal the number of WAVEFORM_REGISTRY rows of the occurrence.
Occurrences without a num_of_files value are not evaluated; use measureValueCompleteness on num_of_files for that.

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
        SELECT cdmTable.waveform_occurrence_id
        FROM @cdmDatabaseSchema.@cdmTableName cdmTable
        {@cohort & '@runForCohort' == 'Yes'}?{
            JOIN @cohortDatabaseSchema.@cohortTableName c
                ON cdmTable.person_id = c.subject_id
                AND c.cohort_definition_id = @cohortDefinitionId
        }
        LEFT JOIN (
            SELECT waveform_occurrence_id, COUNT_BIG(*) AS num_files
            FROM @cdmDatabaseSchema.waveform_registry
            GROUP BY waveform_occurrence_id
        ) registry_counts
            ON cdmTable.waveform_occurrence_id = registry_counts.waveform_occurrence_id
        WHERE cdmTable.num_of_files IS NOT NULL
            AND cdmTable.num_of_files <> COALESCE(registry_counts.num_files, 0)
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
    WHERE cdmTable.num_of_files IS NOT NULL
) denominator
;
