/* ============================================================================
   Q2 · Star schema DDL for Vayu Air ticket sales
   ----------------------------------------------------------------------------
   Creates the dw schema, conformed dimensions with surrogate keys, and the
   central FactTicketSales table at the ticket booking grain.
   ============================================================================ */
USE VayuAir;
GO

IF SCHEMA_ID('dw') IS NULL
    EXEC('CREATE SCHEMA dw');
GO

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
GO

CREATE TABLE dw.DimDate (
    DateKey       INT          NOT NULL,
    FullDate      DATE         NOT NULL,
    [Year]        SMALLINT     NOT NULL,
    [Quarter]     TINYINT      NOT NULL,
    [Month]       TINYINT      NOT NULL,
    MonthName     NVARCHAR(20) NOT NULL,
    DayOfMonth    TINYINT      NOT NULL,
    DayOfWeekName NVARCHAR(20) NOT NULL,
    CONSTRAINT pk_DimDate PRIMARY KEY (DateKey),
    CONSTRAINT uq_DimDate_FullDate UNIQUE (FullDate)
);

CREATE TABLE dw.DimAirport (
    airport_sk    INT IDENTITY(1,1) NOT NULL,
    airport_code  CHAR(3)           NOT NULL,
    airport_name  NVARCHAR(100)     NOT NULL,
    city          NVARCHAR(100)     NOT NULL,
    country       NVARCHAR(100)     NOT NULL,
    region        NVARCHAR(100)     NOT NULL,
    CONSTRAINT pk_DimAirport PRIMARY KEY (airport_sk),
    CONSTRAINT uq_DimAirport_airport_code UNIQUE (airport_code)
);

CREATE TABLE dw.DimAircraft (
    aircraft_sk   INT IDENTITY(1,1) NOT NULL,
    aircraft_code CHAR(4)           NOT NULL,
    model         NVARCHAR(100)     NOT NULL,
    manufacturer  NVARCHAR(100)     NOT NULL,
    seat_capacity INT               NOT NULL,
    CONSTRAINT pk_DimAircraft PRIMARY KEY (aircraft_sk),
    CONSTRAINT uq_DimAircraft_aircraft_code UNIQUE (aircraft_code)
);

CREATE TABLE dw.DimPassenger (
    passenger_sk        INT IDENTITY(1,1) NOT NULL,
    passenger_id        INT               NOT NULL,
    passenger_name      NVARCHAR(100)     NOT NULL,
    home_airport_code   CHAR(3)           NOT NULL,
    frequent_flyer_tier NVARCHAR(20)      NOT NULL,
    signup_date         DATE              NOT NULL,
    CONSTRAINT pk_DimPassenger PRIMARY KEY (passenger_sk),
    CONSTRAINT uq_DimPassenger_passenger_id UNIQUE (passenger_id)
);

CREATE TABLE dw.DimFlight (
    flight_sk         INT IDENTITY(1,1) NOT NULL,
    flight_id         INT               NOT NULL,
    flight_number     NVARCHAR(20)      NOT NULL,
    origin_airport_sk INT               NOT NULL,
    dest_airport_sk   INT               NOT NULL,
    aircraft_sk       INT               NOT NULL,
    flight_date_key   INT               NOT NULL,
    CONSTRAINT pk_DimFlight PRIMARY KEY (flight_sk),
    CONSTRAINT uq_DimFlight_flight_id UNIQUE (flight_id),
    CONSTRAINT fk_DimFlight_origin_airport FOREIGN KEY (origin_airport_sk) REFERENCES dw.DimAirport(airport_sk),
    CONSTRAINT fk_DimFlight_dest_airport   FOREIGN KEY (dest_airport_sk)   REFERENCES dw.DimAirport(airport_sk),
    CONSTRAINT fk_DimFlight_aircraft       FOREIGN KEY (aircraft_sk)       REFERENCES dw.DimAircraft(aircraft_sk),
    CONSTRAINT fk_DimFlight_flight_date    FOREIGN KEY (flight_date_key)   REFERENCES dw.DimDate(DateKey)
);

CREATE TABLE dw.FactTicketSales (
    ticket_sales_sk  BIGINT IDENTITY(1,1) NOT NULL,
    booking_id       INT                  NOT NULL,
    booking_date_key INT                  NOT NULL,
    travel_date_key  INT                  NOT NULL,
    passenger_sk     INT                  NOT NULL,
    flight_sk        INT                  NOT NULL,
    fare_amount      DECIMAL(18,2)        NOT NULL,
    tax_amount       DECIMAL(18,2)        NOT NULL,
    miles_earned     INT                  NOT NULL,
    CONSTRAINT pk_FactTicketSales PRIMARY KEY (ticket_sales_sk),
    CONSTRAINT uq_FactTicketSales_booking_id UNIQUE (booking_id),
    CONSTRAINT fk_FactTicketSales_booking_date FOREIGN KEY (booking_date_key) REFERENCES dw.DimDate(DateKey),
    CONSTRAINT fk_FactTicketSales_travel_date  FOREIGN KEY (travel_date_key)  REFERENCES dw.DimDate(DateKey),
    CONSTRAINT fk_FactTicketSales_passenger    FOREIGN KEY (passenger_sk)     REFERENCES dw.DimPassenger(passenger_sk),
    CONSTRAINT fk_FactTicketSales_flight       FOREIGN KEY (flight_sk)        REFERENCES dw.DimFlight(flight_sk)
);
GO
