# Q7 — Medallion mapping and bronze_bookings data contract

## Medallion layer mapping

| Table | Layer | Reason |
|------|-------|--------|
| `dbo.bronze_airports` | Bronze | I load the airport CSV as source-aligned raw reference data with only sensible SQL types added. |
| `dbo.bronze_aircraft` | Bronze | I preserve the aircraft feed as the raw system extract for aircraft reference attributes. |
| `dbo.bronze_passengers` | Bronze | I keep the original passenger feed unchanged so history can be rebuilt from a known source snapshot. |
| `dbo.bronze_flights` | Bronze | I store the flight extract at source grain before resolving airport, aircraft, and date keys. |
| `dbo.bronze_bookings` | Bronze | I store each source booking record before dimensional conformance or revenue filtering. |
| `dbo.stg_passenger_updates` | Bronze | I treat the daily change feed as a raw landing/staging input for SCD processing. |
| `dw.DimDate` | Silver | I conform source dates into a reusable calendar dimension with a stable integer date key. |
| `dw.DimPassenger` | Silver | I conform passenger business keys to surrogate keys for the star schema. |
| `dw.DimPassengerSCD` | Silver | I preserve Type 2 passenger history with current flags and effective dates. |
| `dw.DimAircraft` | Silver | I conform aircraft business keys to surrogate keys and standard attributes. |
| `dw.DimFlight` | Silver | I resolve each flight into conformed airport, aircraft, and date surrogate keys. |
| `dw.DimCountry` | Silver | I deduplicate country and region geography values for conformed airport analysis. |
| `dw.DimCity` | Silver | I deduplicate cities within countries and link them to countries. |
| `dw.DimAirport` | Silver | I keep airport business keys and connect each airport to conformed geography. |
| `dw.FactTicketSales` | Gold | I publish additive ticket-sales measures at the booking grain for analytics. |
| `dw.FactTicketSales_Partitioned` | Gold | I optimize the published ticket-sales fact for date-range analytics by monthly travel-date partitions. |

## Data contract: `bronze_bookings`

**Purpose:** booking-level commercial feed for Vayu Air ticket sales, loyalty miles, and revenue analysis.

**Owner:** Vayu Air commercial data engineering team.

**Freshness and delivery SLA:** one complete daily file is delivered by 06:00 local time for the previous business day. The file must be available before downstream warehouse loads start.

**Schema and types**

| Column | Type | Required | Rule |
|-------|------|----------|------|
| `booking_id` | `INT` | Yes | Unique booking business key. |
| `passenger_id` | `INT` | Yes | Must resolve to the passenger feed or an accepted late-arriving passenger process. |
| `flight_id` | `INT` | Yes | Must resolve to the flight feed. |
| `booking_date` | `DATE` | Yes | Date the booking was made. |
| `travel_date` | `DATE` | Yes | Date of travel; must be on or after `booking_date`. |
| `fare_class` | `NVARCHAR(30)` | Yes | Allowed values: `Economy`, `Premium Economy`, `Business`, `First`. |
| `fare_amount` | `DECIMAL(18,2)` | Yes | Non-negative fare value. |
| `tax_amount` | `DECIMAL(18,2)` | Yes | Non-negative tax value. |
| `booking_status` | `NVARCHAR(20)` | Yes | Allowed values: `Confirmed`, `Cancelled`, `NoShow`. |
| `miles_earned` | `INT` | Yes | Non-negative loyalty miles. |

**Breaking change example:** renaming `fare_amount` to `base_fare` or changing it from a numeric amount to a formatted string would break the warehouse load and downstream revenue calculations.

**Non-breaking change example:** adding a nullable `promo_code` column at the end of the file is non-breaking if the existing columns, order, types, and allowed values remain unchanged.
