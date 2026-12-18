/*********
GIS_PERSON_LOCATION_HISTORY_COMPLETENESS
GIS extension, table level (LOCATION_HISTORY).
Counts persons that have no Person-domain record (domain_id 1147314, entity_id = person_id) in LOCATION_HISTORY.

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
        SELECT p.person_id
        FROM @cdmDatabaseSchema.person p
        {@cohort & '@runForCohort' == 'Yes'}?{
            JOIN @cohortDatabaseSchema.@cohortTableName c
                ON p.person_id = c.subject_id
                AND c.cohort_definition_id = @cohortDefinitionId
        }
        LEFT JOIN @cdmDatabaseSchema.@cdmTableName cdmTable
            ON p.person_id = cdmTable.entity_id
            AND cdmTable.domain_id = 1147314
        WHERE cdmTable.entity_id IS NULL
        /*violatedRowsEnd*/
    ) violated_rows
) violated_row_count,
(
    SELECT
        COUNT_BIG(p.person_id) AS num_rows
    FROM @cdmDatabaseSchema.person p
    {@cohort & '@runForCohort' == 'Yes'}?{
        JOIN @cohortDatabaseSchema.@cohortTableName c
            ON p.person_id = c.subject_id
            AND c.cohort_definition_id = @cohortDefinitionId
    }
) denominator
;
