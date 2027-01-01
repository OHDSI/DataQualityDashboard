/*********
WAVEFORM_VALUE_POPULATED
Waveform extension, table level (WAVEFORM_CHANNEL_METADATA and WAVEFORM_FEATURE).
At least one of value_as_number, value_as_concept_id or value_as_string must be populated.
Neither table has a person_id, so this check is not restricted to a cohort.

Parameters used in this template:
cdmDatabaseSchema = @cdmDatabaseSchema
cdmTableName = @cdmTableName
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
        SELECT 1 AS violating_row
        FROM @cdmDatabaseSchema.@cdmTableName cdmTable
        WHERE cdmTable.value_as_number IS NULL
            AND cdmTable.value_as_concept_id IS NULL
            AND cdmTable.value_as_string IS NULL
        /*violatedRowsEnd*/
    ) violated_rows
) violated_row_count,
(
    SELECT
        COUNT_BIG(*) AS num_rows
    FROM @cdmDatabaseSchema.@cdmTableName cdmTable
) denominator
;
