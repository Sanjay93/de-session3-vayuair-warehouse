/* ============================================================================
   Q5 · Passenger dimension as SCD Type 2
   ----------------------------------------------------------------------------
   Rebuilds passenger history with current-row flags and effective dating, then
   applies the daily passenger update feed by expiring changed rows and inserting
   the replacement current versions.
   ============================================================================ */
SET QUOTED_IDENTIFIER ON;
GO
USE VayuAir;
GO

DROP TABLE IF EXISTS dw.DimPassengerSCD;
GO

CREATE TABLE dw.DimPassengerSCD (
    passenger_sk        INT IDENTITY(1,1) NOT NULL,
    passenger_id        INT               NOT NULL,
    passenger_name      NVARCHAR(100)     NOT NULL,
    home_airport_code   CHAR(3)           NOT NULL,
    frequent_flyer_tier NVARCHAR(20)      NOT NULL,
    is_current          BIT               NOT NULL,
    effective_from      DATE              NOT NULL,
    effective_to        DATE              NOT NULL,
    CONSTRAINT pk_DimPassengerSCD PRIMARY KEY (passenger_sk)
);
GO

CREATE UNIQUE INDEX ux_DimPassengerSCD_current
ON dw.DimPassengerSCD(passenger_id)
WHERE is_current = 1;
GO

INSERT dw.DimPassengerSCD (passenger_id, passenger_name, home_airport_code, frequent_flyer_tier, is_current, effective_from, effective_to)
SELECT passenger_id, passenger_name, home_airport_code, frequent_flyer_tier, 1, signup_date, CONVERT(date, '9999-12-31')
FROM dbo.bronze_passengers
ORDER BY passenger_id;
GO

DECLARE @change_date DATE = CONVERT(date, '2026-07-05');

IF OBJECT_ID('tempdb..#expired_candidates') IS NOT NULL DROP TABLE #expired_candidates;
CREATE TABLE #expired_candidates (passenger_id INT NOT NULL PRIMARY KEY);

INSERT #expired_candidates (passenger_id)
SELECT u.passenger_id
FROM dbo.stg_passenger_updates AS u
INNER JOIN dw.DimPassengerSCD AS d
  ON d.passenger_id = u.passenger_id
 AND d.is_current = 1
WHERE d.home_airport_code <> u.home_airport_code
   OR d.frequent_flyer_tier <> u.frequent_flyer_tier;

MERGE dw.DimPassengerSCD AS target
USING dbo.stg_passenger_updates AS source
   ON target.passenger_id = source.passenger_id
  AND target.is_current = 1
WHEN MATCHED AND (
       target.home_airport_code <> source.home_airport_code
    OR target.frequent_flyer_tier <> source.frequent_flyer_tier
) THEN
    UPDATE SET is_current = 0,
               effective_to = DATEADD(DAY, -1, @change_date)
WHEN NOT MATCHED BY TARGET THEN
    INSERT (passenger_id, passenger_name, home_airport_code, frequent_flyer_tier, is_current, effective_from, effective_to)
    VALUES (source.passenger_id, source.passenger_name, source.home_airport_code, source.frequent_flyer_tier, 1, @change_date, CONVERT(date, '9999-12-31'));

INSERT dw.DimPassengerSCD (passenger_id, passenger_name, home_airport_code, frequent_flyer_tier, is_current, effective_from, effective_to)
SELECT u.passenger_id, u.passenger_name, u.home_airport_code, u.frequent_flyer_tier, 1, @change_date, CONVERT(date, '9999-12-31')
FROM dbo.stg_passenger_updates AS u
INNER JOIN #expired_candidates AS x ON x.passenger_id = u.passenger_id
ORDER BY u.passenger_id;

SELECT
    COUNT(*) AS scd_rows,
    SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) AS current_rows,
    SUM(CASE WHEN is_current = 0 THEN 1 ELSE 0 END) AS expired_rows,
    COUNT(DISTINCT passenger_id) AS distinct_passengers
FROM dw.DimPassengerSCD;

SELECT COUNT(*) AS changed_passengers_with_two_versions
FROM (
    SELECT passenger_id
    FROM dw.DimPassengerSCD
    GROUP BY passenger_id
    HAVING COUNT(*) = 2
       AND SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) = 1
       AND SUM(CASE WHEN is_current = 0 THEN 1 ELSE 0 END) = 1
) AS v;

SELECT COUNT(*) AS brand_new_passengers_with_one_current_row
FROM dw.DimPassengerSCD AS d
WHERE d.passenger_id NOT IN (SELECT passenger_id FROM dbo.bronze_passengers)
  AND d.is_current = 1;

SELECT 'changed passenger sample' AS sample_type, d.*
FROM dw.DimPassengerSCD AS d
WHERE d.passenger_id IN (SELECT TOP (1) passenger_id FROM #expired_candidates ORDER BY passenger_id)
ORDER BY d.passenger_id, d.effective_from;

SELECT 'new passenger sample' AS sample_type, d.*
FROM dw.DimPassengerSCD AS d
WHERE d.passenger_id IN (
    SELECT TOP (1) u.passenger_id
    FROM dbo.stg_passenger_updates AS u
    WHERE NOT EXISTS (SELECT 1 FROM dbo.bronze_passengers AS p WHERE p.passenger_id = u.passenger_id)
    ORDER BY u.passenger_id
)
ORDER BY d.passenger_id, d.effective_from;
GO

