/* ============================================================================
   Q1 · Fact grain and column classification
   ----------------------------------------------------------------------------
   I define the ticket-sales fact before building the warehouse schema.
   Output: candidate column, classification, and modelling note.
   ============================================================================ */
USE VayuAir;
GO

-- GRAIN: one confirmed ticket = one booking made by one passenger on one flight.

SELECT candidate_column, classification, modelling_note
FROM (VALUES
    ('booking_id',          'DIMENSION KEY', 'Degenerate dimension kept directly on the fact for ticket traceability.'),
    ('passenger_id',        'DIMENSION KEY', 'Business key resolved to DimPassenger.passenger_sk.'),
    ('flight_id',           'DIMENSION KEY', 'Business key resolved to DimFlight.flight_sk.'),
    ('booking_date',        'DIMENSION KEY', 'Calendar role resolved to DimDate as booking_date_key.'),
    ('travel_date',         'DIMENSION KEY', 'Calendar role resolved to DimDate as travel_date_key.'),
    ('fare_class',          'DIMENSION KEY', 'Categorical descriptor; I would model it as a small fare-class dimension if analysis required it.'),
    ('booking_status',      'DIMENSION KEY', 'Categorical descriptor used for revenue filtering.'),
    ('fare_amount',         'MEASURE',       'Additive monetary measure.'),
    ('tax_amount',          'MEASURE',       'Additive monetary measure.'),
    ('miles_earned',        'MEASURE',       'Additive loyalty measure.'),
    ('flight_number',       'DIMENSION KEY', 'Flight descriptor from the joined bronze flight row.'),
    ('origin_airport_code', 'DIMENSION KEY', 'Business key resolved to DimAirport for the origin airport.'),
    ('dest_airport_code',   'DIMENSION KEY', 'Business key resolved to DimAirport for the destination airport.'),
    ('aircraft_code',       'DIMENSION KEY', 'Business key resolved to DimAircraft.'),
    ('flight_date',         'DIMENSION KEY', 'Calendar role resolved to DimDate for scheduled flight date.')
) AS c(candidate_column, classification, modelling_note)
ORDER BY CASE classification WHEN 'DIMENSION KEY' THEN 1 ELSE 2 END, candidate_column;

-- Additivity: fare_amount, tax_amount, and miles_earned are additive across tickets, flights, airports, and dates.
-- A fare-class rate, percentage, ratio, or average fare is not additive because it must be recalculated at the requested grain.
GO
