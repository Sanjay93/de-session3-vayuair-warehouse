# Vayu Air · Session 3 — Data Modeling and Warehouse Engineering

My solutions to the Codebasics *DE for DA* Session 3 data warehouse assignment. Engine: **SQL Server 2022 Express (T-SQL)** on `localhost\SQLEXPRESS`, run via `sqlcmd` / SSMS. I built the bronze load, star schema, snowflake geography, SCD Type 2 passenger dimension, monthly fact partitioning, and the written medallion/data-contract answer, then validated every script against the loaded dataset.

## Repo layout

| File | What it does |
|------|--------------|
| `00_setup_load.sql` | Creates `VayuAir`, the 6 bronze/staging tables, bulk-loads the CSVs, adds primary keys |
| `01_grain_and_columns.sql` | Q1 — fact grain and candidate column classification |
| `02_star_schema_ddl.sql` | Q2 — `dw` star-schema DDL with surrogate keys and foreign keys |
| `03_load_dims_fact.sql` | Q3 — loads dimensions and `dw.FactTicketSales`, then validates row counts and FK resolution |
| `04_snowflake_geography.sql` | Q4 — normalises airport geography into country/city/airport tables |
| `05_scd2_passengers.sql` | Q5 — rebuilds passenger history as SCD Type 2 and applies the update feed |
| `06_partition_fact.sql` | Q6 — creates the monthly partition function/scheme and loads a partitioned fact copy |
| `07_medallion_and_contract.md` | Q7 — medallion mapping and `bronze_bookings` data contract |
| `data/` | Copy of the 6 CSVs plus the pack's original `load.sql` |
| `results/` | Captured `sqlcmd` outputs plus Q6 actual execution plans |

## How to run

1. Copy the 6 CSVs from `data/` to `C:\cb_data\`:
   ```
   mkdir C:\cb_data 2>nul & copy data\*.csv C:\cb_data\
   ```
   The CSVs are **CRLF**, so `00_setup_load.sql` uses `ROWTERMINATOR='0x0d0a'`.
2. Load bronze data:
   ```
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 00_setup_load.sql
   ```
3. Run the solution scripts in order:
   ```
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 01_grain_and_columns.sql
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 02_star_schema_ddl.sql
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 03_load_dims_fact.sql
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 04_snowflake_geography.sql
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 05_scd2_passengers.sql
   sqlcmd -S localhost\SQLEXPRESS -E -b -i 06_partition_fact.sql
   ```

Row counts after load: bronze_airports 24, bronze_aircraft 10, bronze_passengers 1500, bronze_flights 2000, bronze_bookings 40000, stg_passenger_updates 250.

## Approach & results per question

**Q1 — Grain and columns.** I modelled the sales fact at one confirmed ticket = one booking made by one passenger on one flight. I classified IDs, dates, categorical descriptors, and joined flight descriptors as dimension keys, while `fare_amount`, `tax_amount`, and `miles_earned` are additive measures. A rate, ratio, or average fare is not additive because it must be recalculated at the requested grain.

**Q2 — Star schema DDL.** I created `dw.DimDate`, `dw.DimPassenger`, `dw.DimFlight`, `dw.DimAirport`, `dw.DimAircraft`, and central `dw.FactTicketSales`. Every dimension has an integer surrogate key and keeps its business key; the fact keeps surrogate FKs, `booking_id` as a degenerate dimension, and only the additive measures.

**Q3 — Dimension and fact load.** `DimDate` covers 515 calendar days across the booking, travel, and flight date range. Loaded counts: DimAirport 24, DimAircraft 10, DimPassenger 1500, DimFlight 2000, FactTicketSales 40000. Fact rows match `bronze_bookings` exactly (40000 vs 40000), and the unresolved-FK check returned **0**. Confirmed revenue validates to fare ₹562,881,028.00 + tax ₹83,786,223.36 = **₹646,667,251.36**.

**Q4 — Snowflake geography.** I loaded geography as 13 countries, 24 cities, and 24 airports, with `DimAirport -> DimCity -> DimCountry` foreign keys. The validation query resolves every airport up to country and region. Trade-off: I repeat fewer geography values, but airport geography queries need more joins.

**Q5 — SCD Type 2 passengers.** I loaded 1500 initial current passengers, expired 200 changed current rows from the daily feed, inserted 200 replacement current versions, and inserted 50 brand-new passengers. Final validation: **1750 SCD rows**, **1550 current**, **200 expired**, **1550 distinct passengers**. Passenger `700000` shows the expected old row ending `2026-07-04` and new current row from `2026-07-05`; passenger `900000` shows one current row.

**Q6 — Monthly partitioned fact.** I created monthly `RANGE RIGHT` partitions on travel `DateKey`, loaded 40000 rows into `dw.FactTicketSales_Partitioned`, and validated 15 populated monthly partitions from Jan-2025 through Mar-2026. The DateKey query for Jun-2025 returned **3120 rows** and ₹54,701,588.96 with 37 logical reads; its actual plan runtime partition summary shows **PartitionCount=2, Range=6-7**. The non-partition `fare_class='Business'` query returned **4779 rows** and ₹230,429,680.24 with 447 logical reads; its actual plan shows **PartitionCount=16, Range=1-16**. Actual plans are saved as `results/06_plan_partition_key.sqlplan` and `results/06_plan_non_partition.sqlplan`.

**Q7 — Medallion and contract.** I mapped the raw `bronze_*` and staging feeds to Bronze, conformed dimensions/SCD/snowflake tables to Silver, and the analytic ticket-sales facts to Gold. I also wrote a `bronze_bookings` contract covering schema, allowed `fare_class` and `booking_status` values, daily freshness, ownership, and breaking/non-breaking change examples.

## Notes

- `results/*.out.txt` are the captured `sqlcmd` outputs for each executable question.
- `results/06_plan_partition_key.sqlplan` and `results/06_plan_non_partition.sqlplan` can be opened in SSMS to inspect the actual execution plans and runtime partition summaries.
- Built and validated on SQL Server 2022 Express (instance `localhost\SQLEXPRESS`).
