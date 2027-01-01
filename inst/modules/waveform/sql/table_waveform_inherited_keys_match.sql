/*********
WAVEFORM_INHERITED_KEYS_MATCH
Waveform extension, table level (WAVEFORM_REGISTRY).
person_id, visit_occurrence_id and visit_detail_id are inherited from the parent WAVEFORM_OCCURRENCE and must not be
derived independently from file metadata. A NULL on one side and a value on the other counts as a mismatch.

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
        WHERE cdmTable.person_id <> wo.person_id
            OR cdmTable.visit_occurrence_id <> wo.visit_occurrence_id
            OR (cdmTable.visit_detail_id <> wo.visit_detail_id)
            OR (cdmTable.visit_detail_id IS NULL AND wo.visit_detail_id IS NOT NULL)
            OR (cdmTable.visit_detail_id IS NOT NULL AND wo.visit_detail_id IS NULL)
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
