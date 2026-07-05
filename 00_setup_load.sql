/* ============================================================================
   00_setup_load.sql  ·  Vayu Air · Session 3 — environment setup
   ----------------------------------------------------------------------------
   Creates the VayuAir database, the 6 bronze/staging tables, and bulk-loads
   the CSVs from C:\cb_data\.

   Prereq: copy the 6 CSV files from data_modelling_assignment_assets/data/ into
           C:\cb_data\  (the SQL Server service account must be able to read it).
           The bundled CSVs have CRLF line endings, so ROWTERMINATOR='0x0d0a'.
   Run:    sqlcmd -S localhost\SQLEXPRESS -E -i 00_setup_load.sql
   ============================================================================ */

IF DB_ID('VayuAir') IS NULL
    CREATE DATABASE VayuAir;
GO
USE VayuAir;
GO

IF SCHEMA_ID('dw') IS NOT NULL
BEGIN
    DROP TABLE IF EXISTS dw.FactTicketSales_Partitioned;
    DROP TABLE IF EXISTS dw.FactTicketSales;
    DROP TABLE IF EXISTS dw.DimPassengerSCD;
    DROP TABLE IF EXISTS dw.DimPassenger;
    DROP TABLE IF EXISTS dw.DimFlight;
    DROP TABLE IF EXISTS dw.DimAirport;
    DROP TABLE IF EXISTS dw.DimCity;
    DROP TABLE IF EXISTS dw.DimCountry;
    DROP TABLE IF EXISTS dw.DimAircraft;
    DROP TABLE IF EXISTS dw.DimDate;
END;
IF EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = 'ps_VayuAir_MonthlyDateKey') DROP PARTITION SCHEME ps_VayuAir_MonthlyDateKey;
IF EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = 'pf_VayuAir_MonthlyDateKey') DROP PARTITION FUNCTION pf_VayuAir_MonthlyDateKey;
GO

DROP TABLE IF EXISTS dbo.stg_passenger_updates;
DROP TABLE IF EXISTS dbo.bronze_bookings;
DROP TABLE IF EXISTS dbo.bronze_flights;
DROP TABLE IF EXISTS dbo.bronze_passengers;
DROP TABLE IF EXISTS dbo.bronze_aircraft;
DROP TABLE IF EXISTS dbo.bronze_airports;
GO

CREATE TABLE dbo.bronze_airports (
  airport_code CHAR(3)       NOT NULL,
  airport_name NVARCHAR(100) NOT NULL,
  city         NVARCHAR(100) NOT NULL,
  country      NVARCHAR(100) NOT NULL,
  region       NVARCHAR(100) NOT NULL
);
CREATE TABLE dbo.bronze_aircraft (
  aircraft_code CHAR(4)       NOT NULL,
  model         NVARCHAR(100) NOT NULL,
  manufacturer  NVARCHAR(100) NOT NULL,
  seat_capacity INT           NOT NULL
);
CREATE TABLE dbo.bronze_passengers (
  passenger_id        INT           NOT NULL,
  passenger_name      NVARCHAR(100) NOT NULL,
  home_airport_code   CHAR(3)       NOT NULL,
  frequent_flyer_tier NVARCHAR(20)  NOT NULL,
  signup_date         DATE          NOT NULL
);
CREATE TABLE dbo.bronze_flights (
  flight_id           INT           NOT NULL,
  flight_number       NVARCHAR(20)  NOT NULL,
  origin_airport_code CHAR(3)       NOT NULL,
  dest_airport_code   CHAR(3)       NOT NULL,
  aircraft_code       CHAR(4)       NOT NULL,
  flight_date         DATE          NOT NULL
);
CREATE TABLE dbo.bronze_bookings (
  booking_id     INT           NOT NULL,
  passenger_id   INT           NOT NULL,
  flight_id      INT           NOT NULL,
  booking_date   DATE          NOT NULL,
  travel_date    DATE          NOT NULL,
  fare_class     NVARCHAR(30)  NOT NULL,
  fare_amount    DECIMAL(18,2) NOT NULL,
  tax_amount     DECIMAL(18,2) NOT NULL,
  booking_status NVARCHAR(20)  NOT NULL,
  miles_earned   INT           NOT NULL
);
CREATE TABLE dbo.stg_passenger_updates (
  passenger_id        INT           NOT NULL,
  passenger_name      NVARCHAR(100) NOT NULL,
  home_airport_code   CHAR(3)       NOT NULL,
  frequent_flyer_tier NVARCHAR(20)  NOT NULL
);
GO

BULK INSERT dbo.bronze_airports       FROM 'C:\cb_data\bronze_airports.csv'       WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0d0a', TABLOCK);
BULK INSERT dbo.bronze_aircraft       FROM 'C:\cb_data\bronze_aircraft.csv'       WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0d0a', TABLOCK);
BULK INSERT dbo.bronze_passengers     FROM 'C:\cb_data\bronze_passengers.csv'     WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0d0a', TABLOCK);
BULK INSERT dbo.bronze_flights        FROM 'C:\cb_data\bronze_flights.csv'        WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0d0a', TABLOCK);
BULK INSERT dbo.bronze_bookings       FROM 'C:\cb_data\bronze_bookings.csv'       WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0d0a', TABLOCK);
BULK INSERT dbo.stg_passenger_updates FROM 'C:\cb_data\stg_passenger_updates.csv' WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0d0a', TABLOCK);
GO

ALTER TABLE dbo.bronze_airports   ADD CONSTRAINT pk_bronze_airports   PRIMARY KEY (airport_code);
ALTER TABLE dbo.bronze_aircraft   ADD CONSTRAINT pk_bronze_aircraft   PRIMARY KEY (aircraft_code);
ALTER TABLE dbo.bronze_passengers ADD CONSTRAINT pk_bronze_passengers PRIMARY KEY (passenger_id);
ALTER TABLE dbo.bronze_flights    ADD CONSTRAINT pk_bronze_flights    PRIMARY KEY (flight_id);
ALTER TABLE dbo.bronze_bookings   ADD CONSTRAINT pk_bronze_bookings   PRIMARY KEY (booking_id);
GO

SELECT 'bronze_airports' AS tbl, COUNT(*) AS rows FROM dbo.bronze_airports
UNION ALL SELECT 'bronze_aircraft',       COUNT(*) FROM dbo.bronze_aircraft
UNION ALL SELECT 'bronze_passengers',     COUNT(*) FROM dbo.bronze_passengers
UNION ALL SELECT 'bronze_flights',        COUNT(*) FROM dbo.bronze_flights
UNION ALL SELECT 'bronze_bookings',       COUNT(*) FROM dbo.bronze_bookings
UNION ALL SELECT 'stg_passenger_updates', COUNT(*) FROM dbo.stg_passenger_updates;
GO
