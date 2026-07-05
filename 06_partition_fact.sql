/* ============================================================================
   Q6 · Monthly partitioning for ticket sales
   ----------------------------------------------------------------------------
   Creates a monthly RANGE RIGHT partition function on DateKey (travel date),
   loads a partitioned ticket-sales copy, and compares a partition-key filter
   with a non-partition-column filter.
   ============================================================================ */
USE VayuAir;
GO

DROP TABLE IF EXISTS dw.FactTicketSales_Partitioned;
IF EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = 'ps_VayuAir_MonthlyDateKey') DROP PARTITION SCHEME ps_VayuAir_MonthlyDateKey;
IF EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = 'pf_VayuAir_MonthlyDateKey') DROP PARTITION FUNCTION pf_VayuAir_MonthlyDateKey;
GO

DECLARE @min_date DATE = (SELECT DATEFROMPARTS(MIN(travel_date_key) / 10000, (MIN(travel_date_key) / 100) % 100, MIN(travel_date_key) % 100) FROM dw.FactTicketSales);
DECLARE @max_date DATE = (SELECT DATEFROMPARTS(MAX(travel_date_key) / 10000, (MAX(travel_date_key) / 100) % 100, MAX(travel_date_key) % 100) FROM dw.FactTicketSales);
DECLARE @first_boundary DATE = DATEADD(MONTH, 1, DATEFROMPARTS(YEAR(@min_date), MONTH(@min_date), 1));
DECLARE @last_boundary  DATE = DATEADD(MONTH, 1, DATEFROMPARTS(YEAR(@max_date), MONTH(@max_date), 1));
DECLARE @values NVARCHAR(MAX) = N'';
DECLARE @d DATE = @first_boundary;

WHILE @d <= @last_boundary
BEGIN
    SET @values += CASE WHEN LEN(@values) = 0 THEN N'' ELSE N',' END
        + CONVERT(NVARCHAR(8), YEAR(@d) * 10000 + MONTH(@d) * 100 + DAY(@d));
    SET @d = DATEADD(MONTH, 1, @d);
END;

EXEC(N'CREATE PARTITION FUNCTION pf_VayuAir_MonthlyDateKey (INT) AS RANGE RIGHT FOR VALUES (' + @values + N');');
EXEC(N'CREATE PARTITION SCHEME ps_VayuAir_MonthlyDateKey AS PARTITION pf_VayuAir_MonthlyDateKey ALL TO ([PRIMARY]);');
GO

CREATE TABLE dw.FactTicketSales_Partitioned (
    ticket_sales_sk  BIGINT        NOT NULL,
    booking_id       INT           NOT NULL,
    DateKey          INT           NOT NULL,
    booking_date_key INT           NOT NULL,
    passenger_sk     INT           NOT NULL,
    flight_sk        INT           NOT NULL,
    fare_class       NVARCHAR(30)  NOT NULL,
    fare_amount      DECIMAL(18,2) NOT NULL,
    tax_amount       DECIMAL(18,2) NOT NULL,
    miles_earned     INT           NOT NULL
) ON ps_VayuAir_MonthlyDateKey(DateKey);
GO

INSERT dw.FactTicketSales_Partitioned
    (ticket_sales_sk, booking_id, DateKey, booking_date_key, passenger_sk, flight_sk, fare_class, fare_amount, tax_amount, miles_earned)
SELECT f.ticket_sales_sk, f.booking_id, f.travel_date_key, f.booking_date_key, f.passenger_sk, f.flight_sk,
       b.fare_class, f.fare_amount, f.tax_amount, f.miles_earned
FROM dw.FactTicketSales AS f
INNER JOIN dbo.bronze_bookings AS b ON b.booking_id = f.booking_id;
GO

CREATE CLUSTERED INDEX cix_FactTicketSales_Partitioned_DateKey
ON dw.FactTicketSales_Partitioned(DateKey, ticket_sales_sk)
ON ps_VayuAir_MonthlyDateKey(DateKey);
GO

SELECT
    $PARTITION.pf_VayuAir_MonthlyDateKey(DateKey) AS partition_number,
    MIN(DateKey) AS min_date_key,
    MAX(DateKey) AS max_date_key,
    COUNT(*) AS rows_in_partition
FROM dw.FactTicketSales_Partitioned
GROUP BY $PARTITION.pf_VayuAir_MonthlyDateKey(DateKey)
ORDER BY partition_number;

SELECT COUNT(*) AS partitioned_fact_rows FROM dw.FactTicketSales_Partitioned;

SET STATISTICS IO ON;

-- Query A filters on DateKey, the partitioning column, so the optimizer can eliminate monthly partitions outside this range.
SELECT COUNT(*) AS june_2025_ticket_rows,
       SUM(fare_amount + tax_amount) AS june_2025_total_amount
FROM dw.FactTicketSales_Partitioned
WHERE DateKey >= 20250601 AND DateKey < 20250701;

-- Query B filters on fare_class, not the partitioning column, so every monthly partition remains eligible for scanning.
SELECT COUNT(*) AS business_ticket_rows,
       SUM(fare_amount + tax_amount) AS business_total_amount
FROM dw.FactTicketSales_Partitioned
WHERE fare_class = 'Business';

SET STATISTICS IO OFF;
GO

