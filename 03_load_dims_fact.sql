/* ============================================================================
   Q3 · Load dimensions and FactTicketSales
   ----------------------------------------------------------------------------
   Builds DimDate across the source booking/travel/flight date range, then loads
   conformed dimensions and the ticket-sales fact with all surrogate keys resolved.
   ============================================================================ */
USE VayuAir;
GO

DELETE FROM dw.FactTicketSales;
DELETE FROM dw.DimFlight;
DELETE FROM dw.DimPassenger;
DELETE FROM dw.DimAircraft;
DELETE FROM dw.DimAirport;
DELETE FROM dw.DimDate;
GO

DECLARE @min_date DATE, @max_date DATE;
SELECT @min_date = MIN(d), @max_date = MAX(d)
FROM (
    SELECT booking_date AS d FROM dbo.bronze_bookings
    UNION ALL SELECT travel_date FROM dbo.bronze_bookings
    UNION ALL SELECT flight_date FROM dbo.bronze_flights
) AS x;

;WITH n AS (
    SELECT 0 AS i
    UNION ALL
    SELECT i + 1 FROM n WHERE DATEADD(DAY, i + 1, @min_date) <= @max_date
)
INSERT dw.DimDate (DateKey, FullDate, [Year], [Quarter], [Month], MonthName, DayOfMonth, DayOfWeekName)
SELECT
    YEAR(DATEADD(DAY, i, @min_date)) * 10000 + MONTH(DATEADD(DAY, i, @min_date)) * 100 + DAY(DATEADD(DAY, i, @min_date)) AS DateKey,
    DATEADD(DAY, i, @min_date) AS FullDate,
    YEAR(DATEADD(DAY, i, @min_date)) AS [Year],
    DATEPART(QUARTER, DATEADD(DAY, i, @min_date)) AS [Quarter],
    MONTH(DATEADD(DAY, i, @min_date)) AS [Month],
    DATENAME(MONTH, DATEADD(DAY, i, @min_date)) AS MonthName,
    DAY(DATEADD(DAY, i, @min_date)) AS DayOfMonth,
    DATENAME(WEEKDAY, DATEADD(DAY, i, @min_date)) AS DayOfWeekName
FROM n
OPTION (MAXRECURSION 0);

INSERT dw.DimAirport (airport_code, airport_name, city, country, region)
SELECT airport_code, airport_name, city, country, region
FROM dbo.bronze_airports
ORDER BY airport_code;

INSERT dw.DimAircraft (aircraft_code, model, manufacturer, seat_capacity)
SELECT aircraft_code, model, manufacturer, seat_capacity
FROM dbo.bronze_aircraft
ORDER BY aircraft_code;

INSERT dw.DimPassenger (passenger_id, passenger_name, home_airport_code, frequent_flyer_tier, signup_date)
SELECT passenger_id, passenger_name, home_airport_code, frequent_flyer_tier, signup_date
FROM dbo.bronze_passengers
ORDER BY passenger_id;

INSERT dw.DimFlight (flight_id, flight_number, origin_airport_sk, dest_airport_sk, aircraft_sk, flight_date_key)
SELECT
    f.flight_id,
    f.flight_number,
    oa.airport_sk,
    da.airport_sk,
    ac.aircraft_sk,
    YEAR(f.flight_date) * 10000 + MONTH(f.flight_date) * 100 + DAY(f.flight_date) AS flight_date_key
FROM dbo.bronze_flights AS f
INNER JOIN dw.DimAirport AS oa ON oa.airport_code = f.origin_airport_code
INNER JOIN dw.DimAirport AS da ON da.airport_code = f.dest_airport_code
INNER JOIN dw.DimAircraft AS ac ON ac.aircraft_code = f.aircraft_code
ORDER BY f.flight_id;

INSERT dw.FactTicketSales (booking_id, booking_date_key, travel_date_key, passenger_sk, flight_sk, fare_amount, tax_amount, miles_earned)
SELECT
    b.booking_id,
    YEAR(b.booking_date) * 10000 + MONTH(b.booking_date) * 100 + DAY(b.booking_date) AS booking_date_key,
    YEAR(b.travel_date)  * 10000 + MONTH(b.travel_date)  * 100 + DAY(b.travel_date)  AS travel_date_key,
    p.passenger_sk,
    fl.flight_sk,
    b.fare_amount,
    b.tax_amount,
    b.miles_earned
FROM dbo.bronze_bookings AS b
INNER JOIN dw.DimPassenger AS p ON p.passenger_id = b.passenger_id
INNER JOIN dw.DimFlight    AS fl ON fl.flight_id = b.flight_id
ORDER BY b.booking_id;
GO

SELECT 'DimDate' AS tbl, COUNT(*) AS rows FROM dw.DimDate
UNION ALL SELECT 'DimAirport', COUNT(*) FROM dw.DimAirport
UNION ALL SELECT 'DimAircraft', COUNT(*) FROM dw.DimAircraft
UNION ALL SELECT 'DimPassenger', COUNT(*) FROM dw.DimPassenger
UNION ALL SELECT 'DimFlight', COUNT(*) FROM dw.DimFlight
UNION ALL SELECT 'FactTicketSales', COUNT(*) FROM dw.FactTicketSales;

SELECT
    (SELECT COUNT(*) FROM dbo.bronze_bookings) AS bronze_booking_rows,
    (SELECT COUNT(*) FROM dw.FactTicketSales)  AS fact_ticket_sales_rows;

SELECT COUNT(*) AS unresolved_fact_fk_rows
FROM dw.FactTicketSales AS f
LEFT JOIN dw.DimDate      AS bd ON bd.DateKey = f.booking_date_key
LEFT JOIN dw.DimDate      AS td ON td.DateKey = f.travel_date_key
LEFT JOIN dw.DimPassenger AS p  ON p.passenger_sk = f.passenger_sk
LEFT JOIN dw.DimFlight    AS fl ON fl.flight_sk = f.flight_sk
WHERE bd.DateKey IS NULL
   OR td.DateKey IS NULL
   OR p.passenger_sk IS NULL
   OR fl.flight_sk IS NULL;

SELECT
    SUM(CASE WHEN b.booking_status = 'Confirmed' THEN f.fare_amount ELSE 0 END) AS confirmed_fare_revenue,
    SUM(CASE WHEN b.booking_status = 'Confirmed' THEN f.tax_amount  ELSE 0 END) AS confirmed_tax_revenue,
    SUM(CASE WHEN b.booking_status = 'Confirmed' THEN f.fare_amount + f.tax_amount ELSE 0 END) AS confirmed_total_revenue
FROM dw.FactTicketSales AS f
INNER JOIN dbo.bronze_bookings AS b ON b.booking_id = f.booking_id;
GO
