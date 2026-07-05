/* ============================================================================
   Q4 · Snowflake airport geography
   ----------------------------------------------------------------------------
   I normalise airport geography into Country -> City -> Airport. This removes
   repeated country/city text from DimAirport while preserving airport_sk for the
   already-loaded fact table.
   ============================================================================ */
USE VayuAir;
GO

IF OBJECT_ID('dw.fk_DimAirport_city', 'F') IS NOT NULL
    ALTER TABLE dw.DimAirport DROP CONSTRAINT fk_DimAirport_city;
GO

DROP TABLE IF EXISTS dw.DimCity;
DROP TABLE IF EXISTS dw.DimCountry;
GO

CREATE TABLE dw.DimCountry (
    country_sk INT IDENTITY(1,1) NOT NULL,
    country    NVARCHAR(100)     NOT NULL,
    region     NVARCHAR(100)     NOT NULL,
    CONSTRAINT pk_DimCountry PRIMARY KEY (country_sk),
    CONSTRAINT uq_DimCountry_country UNIQUE (country)
);

CREATE TABLE dw.DimCity (
    city_sk    INT IDENTITY(1,1) NOT NULL,
    city       NVARCHAR(100)     NOT NULL,
    country_sk INT               NOT NULL,
    CONSTRAINT pk_DimCity PRIMARY KEY (city_sk),
    CONSTRAINT uq_DimCity_city_country UNIQUE (city, country_sk),
    CONSTRAINT fk_DimCity_country FOREIGN KEY (country_sk) REFERENCES dw.DimCountry(country_sk)
);
GO

INSERT dw.DimCountry (country, region)
SELECT country, MIN(region) AS region
FROM dbo.bronze_airports
GROUP BY country
ORDER BY country;

INSERT dw.DimCity (city, country_sk)
SELECT a.city, c.country_sk
FROM dbo.bronze_airports AS a
INNER JOIN dw.DimCountry AS c ON c.country = a.country
GROUP BY a.city, c.country_sk
ORDER BY a.city;
GO

IF COL_LENGTH('dw.DimAirport', 'city_sk') IS NULL
    ALTER TABLE dw.DimAirport ADD city_sk INT NULL;
GO

UPDATE a
SET city_sk = c.city_sk
FROM dw.DimAirport AS a
INNER JOIN dw.DimCity AS c
  ON c.city = a.city
INNER JOIN dw.DimCountry AS co
  ON co.country_sk = c.country_sk
 AND co.country = a.country;
GO

ALTER TABLE dw.DimAirport ALTER COLUMN city_sk INT NOT NULL;
ALTER TABLE dw.DimAirport ADD CONSTRAINT fk_DimAirport_city FOREIGN KEY (city_sk) REFERENCES dw.DimCity(city_sk);
GO

SELECT TOP (24)
    a.airport_code,
    a.airport_name,
    c.city,
    co.country,
    co.region
FROM dw.DimAirport AS a
INNER JOIN dw.DimCity    AS c  ON c.city_sk = a.city_sk
INNER JOIN dw.DimCountry AS co ON co.country_sk = c.country_sk
ORDER BY co.country, c.city, a.airport_code;

SELECT 'DimCountry' AS tbl, COUNT(*) AS rows FROM dw.DimCountry
UNION ALL SELECT 'DimCity', COUNT(*) FROM dw.DimCity
UNION ALL SELECT 'DimAirport', COUNT(*) FROM dw.DimAirport;

-- Trade-off: I repeat fewer geography values in airport rows, but every airport geography query now needs more joins.
GO

