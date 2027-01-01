/*********
GIS_LOCATION_HISTORY_OVERLAP
GIS extension, table level (LOCATION_HISTORY).
Counts persons that have two LOCATION_HISTORY records of the same relationship type (e.g. "Lives at") with overlapping
date ranges. A NULL end_date is an open-ended record. Only records of the Person domain (domain_id 1147314, with
entity_id = person_id) are evaluated. Exact duplicate rows overlap each other and are reported.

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
        COUNT_BIG(DISTINCT violated_rows.entity_id) AS num_violated_rows
    FROM
    (
        /*violatedRowsBegin*/
        SELECT a.entity_id
        FROM @cdmDatabaseSchema.@cdmTableName a
        JOIN @cdmDatabaseSchema.@cdmTableName b
            ON a.entity_id = b.entity_id
            AND a.domain_id = b.domain_id
            AND a.relationship_type_concept_id = b.relationship_type_concept_id
            AND (b.end_date IS NULL OR a.start_date <= b.end_date)
            AND (a.end_date IS NULL OR b.start_date <= a.end_date)
        {@cohort & '@runForCohort' == 'Yes'}?{
        JOIN @cohortDatabaseSchema.@cohortTableName c
            ON a.entity_id = c.subject_id
            AND c.cohort_definition_id = @cohortDefinitionId
        }
        WHERE a.domain_id = 1147314
        GROUP BY a.entity_id, a.location_id, a.relationship_type_concept_id, a.start_date, a.end_date
        HAVING COUNT_BIG(*) > 1
        /*violatedRowsEnd*/
    ) violated_rows
) violated_row_count,
(
    SELECT
        COUNT_BIG(DISTINCT cdmTable.entity_id) AS num_rows
    FROM @cdmDatabaseSchema.@cdmTableName cdmTable
    {@cohort & '@runForCohort' == 'Yes'}?{
    JOIN @cohortDatabaseSchema.@cohortTableName c
        ON cdmTable.entity_id = c.subject_id
        AND c.cohort_definition_id = @cohortDefinitionId
    }
    WHERE cdmTable.domain_id = 1147314
) denominator
;
