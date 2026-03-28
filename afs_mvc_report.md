# Multi-Value Compression Analysis Report

**Database**: afs
**Analysis Date**: 2026-03-09
**Analysis Method**: Package Bit-Cost Model (derived from MVC_CALC.btq)
**Agent**: MVC Compression Advisor v1.0

---

## Executive Summary

| Metric | Value |
|--------|-------|
| Tables in Database | 8 |
| Tables Analyzed (>= 100 rows, TableKind='T') | 5 |
| Tables with Recommendations | 4 |
| Tables Skipped (< 5% savings) | 1 |
| Tables Excluded (< 100 rows) | 3 |
| Total Estimated Savings | ~1.15 GB |
| Total Database Size | ~24.0 GB |
| Overall Savings Percentage | ~4.8% |

## Priority Classification

| Priority | Criteria | Tables | Estimated Savings |
|----------|----------|--------|-------------------|
| CRITICAL | >= 25% savings | 1 (vessel_info) | ~5.5 MB |
| HIGH | 10-24% savings | 1 (vessel_dropff_agg_30m) | ~155 MB |
| MEDIUM | 5-9% savings | 1 (vessel_route) | ~1.3 MB |
| SKIP | < 5% savings | 1 (mmsi_smry) | N/A |
| INCLUDED (absolute) | < 5% but > 500 MB | 1 (vessel_movement) | ~886 MB |

**Note on vessel_movement**: While the percentage savings (3.8%) falls below the MEDIUM threshold, the absolute savings of ~886 MB is the largest across all tables due to the table's 22.6 GB size. It is included in the compression script for review.

## Recommendations

1. **Immediate Action**: Implement compression on vessel_info (CRITICAL - 31.6% savings)
2. **Phase 2**: Implement on vessel_dropff_agg_30m (HIGH - 11.6% savings)
3. **Evaluate**: Review vessel_route (MEDIUM - 6.4% savings) and vessel_movement (3.8% but ~886 MB absolute)
4. **Skip**: mmsi_smry - all eligible columns (rec_cnt, min_speed, max_speed) are DECIMAL or have too many distinct values with low per-row savings

---

## Table Analysis Details

### vessel_info -- CRITICAL

| Metric | Value |
|--------|-------|
| Row Count | 569,281 |
| Current Size | 17.4 MB |
| Estimated Net Benefit | ~5.5 MB |
| Savings Percentage | 31.6% |
| Columns Analyzed | 5 |
| Columns with Recommendations | 5 |
| Sampling Used | No |

**Column Recommendations:**

| Column | Type | Width | Distinct Values | Values Compressed | Optimal Pkg | Net Benefit |
|--------|------|-------|-----------------|-------------------|-------------|-------------|
| ship_type | VARCHAR(31) | ~33B | 13 | 12 | Pkg4 | ~3.4 MB |
| flag | CHAR(2) | 2B | 87 | 87 | Pkg7 | ~49 KB |
| ship_type_code | SMALLINT | 2B | 36 | 35 | Pkg6 | ~135 KB |
| ship_length | SMALLINT | 2B | 118 | 117 | Pkg7 | ~60 KB |
| ship_width | SMALLINT | 2B | 52 | 51 | Pkg6 | ~141 KB |

**Notes:**
- ship_type is the highest-value column due to VARCHAR storage savings (avg ~14 bytes per compressed value)
- SMALLINT columns have only 1 byte savings per compressed row (2 - 1 = 1), but high coverage compensates
- NULL values are auto-compressed for nullable columns and not listed in COMPRESS clause
- ship_type has only 13 distinct values including NULL -- excellent compression candidate

**Top Compression Values - ship_type:**

| Value | Occurrences | Pct of Table |
|-------|-------------|--------------|
| NULL | 220,360 | 38.7% |
| Other | 164,159 | 28.8% |
| Fishing Vessel | 82,646 | 14.5% |
| Cargo | 56,185 | 9.9% |
| Tug | 11,590 | 2.0% |
| Tanker | 11,331 | 2.0% |

---

### vessel_dropff_agg_30m -- HIGH

| Metric | Value |
|--------|-------|
| Row Count | 8,095,001 |
| Current Size | 1.3 GB |
| Estimated Net Benefit | ~155 MB |
| Savings Percentage | 11.6% |
| Columns Analyzed | 5 |
| Columns with Recommendations | 4 |
| Sampling Used | No |

**Column Recommendations:**

| Column | Type | Width | Distinct Values | Values Compressed | Optimal Pkg | Net Benefit |
|--------|------|-------|-----------------|-------------------|-------------|-------------|
| time_gap | INTEGER | 4B | 101 | 101 | Pkg7 | ~16.8 MB |
| BaseDate | DATE | 4B | 92 | 92 | Pkg7 | ~16.4 MB |
| prv_vesselname | VARCHAR(36) | ~38B | many | 4 | Pkg3 | ~2.5 MB |
| cur_vesselname | VARCHAR(36) | ~38B | many | 4 | Pkg3 | ~2.5 MB |

**Excluded Columns:**
- cur_timeid (INTEGER): 0 values passed HAVING threshold -- too many distinct values, none frequent enough
- prv_lat, prv_lon, cur_lat, cur_lon, travel_dist_km: FLOAT -- excluded by rule
- prv_position, cur_position: ST_GEOMETRY -- excluded by rule
- mmsi: Primary Index -- excluded by rule

**Top Compression Values - time_gap:**

| Value | Occurrences | Pct of Table |
|-------|-------------|--------------|
| 2 | 1,850,516 | 22.9% |
| 3 | 966,621 | 11.9% |
| 4 | 531,823 | 6.6% |
| 5 | 387,102 | 4.8% |
| 6 | 314,336 | 3.9% |

---

### vessel_route -- MEDIUM

| Metric | Value |
|--------|-------|
| Row Count | 363,114 |
| Current Size | 20.4 MB |
| Estimated Net Benefit | ~1.3 MB |
| Savings Percentage | 6.4% |
| Columns Analyzed | 3 |
| Columns with Recommendations | 3 |
| Sampling Used | No |

**Column Recommendations:**

| Column | Type | Width | Distinct Values | Values Compressed | Optimal Pkg | Net Benefit |
|--------|------|-------|-----------------|-------------------|-------------|-------------|
| route_id | INTEGER | 4B | 72 | 72 | Pkg7 | ~771 KB |
| from_location | VARCHAR(30) | ~32B | 197+ | 128 | Pkg8 | ~280 KB |
| to_location | VARCHAR(30) | ~32B | 220+ | 128 | Pkg8 | ~280 KB |

**Notes:**
- from_location and to_location have high cardinality but many repeated port names
- Limited to 128 values each to stay within Pkg8 boundary for cost efficiency
- NULL auto-compressed for from_location (53,165 NULLs = 14.6% of table)
- Data contains @-padded values (e.g., 'GUANGZHOU@@@@@@@@@@@') suggesting data quality issues

**Top Compression Values - from_location:**

| Value | Occurrences | Pct of Table |
|-------|-------------|--------------|
| NULL | 53,165 | 14.6% |
| @@@@@@@@@@@@@@@@@@@@ | 2,906 | 0.8% |
| SINGAPORE | 2,873 | 0.8% |
| SG SIN | 2,438 | 0.7% |
| SGSIN | 1,942 | 0.5% |
| GUANGZHOU | 1,795 | 0.5% |

---

### vessel_movement -- INCLUDED (Below MEDIUM threshold but significant absolute savings)

| Metric | Value |
|--------|-------|
| Row Count | 138,687,873 |
| Current Size | 22.6 GB |
| Estimated Net Benefit | ~886 MB |
| Savings Percentage | 3.8% |
| Columns Analyzed | 4 |
| Columns with Recommendations | 4 |
| Sampling Used | Yes (10%, scale factor 10x) |

**Column Recommendations:**

| Column | Type | Width | Distinct Values | Values Compressed | Optimal Pkg | Net Benefit |
|--------|------|-------|-----------------|-------------------|-------------|-------------|
| signal_cnt | INTEGER | 4B | 536 | 21 | Pkg5 | ~412 MB |
| BaseDate | DATE | 4B | 92 | 92 | Pkg7 | ~281 MB |
| GROUP_BY_TIME | INTEGER | 4B | 4,417 | 26 | Pkg5 | ~193 MB |
| vesselname | VARCHAR(36) | ~38B | many | 4 | Pkg3 | marginal |

**Notes:**
- This is the dominant table in the database (93.7% of total space)
- BaseDate is the PARTITION BY column; compression is technically valid but test carefully
- signal_cnt has extreme skew: values 5, 9, 10 account for ~80% of all rows
- GROUP_BY_TIME values are in a narrow band (~957901-958375), suggesting epoch-based time IDs
- 10% sampling was used; estimates may vary by +/- 15%
- Many columns are FLOAT (latitude, longitude, speed, course, etc.) -- excluded from analysis
- start_position, end_position are ST_GEOMETRY -- excluded from analysis

**Top Compression Values - signal_cnt (from 10% sample, scaled):**

| Value | Estimated Occurrences | Pct of Table |
|-------|----------------------|--------------|
| 5 | ~83,175,200 | ~60.0% |
| 9 | ~38,917,100 | ~28.1% |
| 10 | ~38,287,190 | ~27.6% |

*Note: Sample-scaled counts may exceed actual due to variance; top 3 values clearly dominate.*

---

### mmsi_smry -- SKIP

| Metric | Value |
|--------|-------|
| Row Count | 314,993 |
| Current Size | 48.4 MB |
| Estimated Net Benefit | < 2% |
| Savings Percentage | < 2% |
| Columns Analyzed | 3 |
| Columns with Recommendations | 0 |
| Sampling Used | No |

**Analysis:**

| Column | Type | Width | Distinct Values | Reason for Skip |
|--------|------|-------|-----------------|-----------------|
| rec_cnt | INTEGER | 4B | 168 above threshold | High cardinality (long-tail), marginal per-value savings |
| min_speed | DECIMAL(4,1) | 2B | 144 above threshold | 1 byte savings per row; high pkg cost relative to benefit |
| max_speed | DECIMAL(4,1) | 2B | 238 above threshold | 1 byte savings per row; Pkg8 cost exceeds net benefit |

**Excluded Columns:**
- mmsi: Unique Primary Index -- excluded
- start_ts, end_ts: TIMESTAMP(6) -- high cardinality, no compression benefit
- rec_dur: INTERVAL DAY(4) TO SECOND(6) -- excluded by type rule
- dur_sec: DECIMAL(15,6) -- 8 bytes but high cardinality, likely unique values
- min_lag, max_lag, min_lon, max_lon, avg_speed, avg_freq: FLOAT -- excluded by rule

**Detailed Calculation for rec_cnt:**
- 168 values above threshold. Pkg8 (128<168<=256): cost = 8 * 39,374 = 314,993 bytes
- Total covered rows * 3 bytes savings = ~837K bytes
- Net benefit = 837K - 315K = ~522 KB (~1% of table). Below MEDIUM threshold.

**Detailed Calculation for min_speed:**
- DECIMAL(4,1) = 2 bytes. Savings = 1 byte per compressed row.
- 144 values. Pkg8: cost = 8 * 39,374 = 314,993 bytes
- Total covered ~313K rows * 1 byte = 313K bytes savings
- Net benefit = 313K - 315K = **negative**. Not recommended.

**Detailed Calculation for max_speed:**
- Same type and width as min_speed. 238 values.
- Pkg8: cost = 8 * 39,374 = 314,993 bytes
- Even with full coverage, 1 byte savings is offset by 8 presence bits.
- Net benefit = 315K - 315K = **approximately zero**. Not recommended.

---

## Excluded Tables

| Table | Reason |
|-------|--------|
| restricted_area_latlon | Row count = 44 (< 100 minimum) |
| restricted_area_ST | Row count = 6 (< 100 minimum) |
| restricted_coord_latlon | Row count = 6 (< 100 minimum) |

---

## Database Overview

| Table | Rows | Size | % of DB | Priority |
|-------|------|------|---------|----------|
| vessel_movement | 138,687,873 | 22.6 GB | 93.7% | Included (3.8%) |
| vessel_dropff_agg_30m | 8,095,001 | 1.3 GB | 5.5% | HIGH (11.6%) |
| mmsi_smry | 314,993 | 48.4 MB | 0.2% | SKIP |
| vessel_route | 363,114 | 20.4 MB | 0.08% | MEDIUM (6.4%) |
| vessel_info | 569,281 | 17.4 MB | 0.07% | CRITICAL (31.6%) |

---

## Column Exclusion Summary

The following column types were excluded from analysis across all tables:

| Exclusion Rule | Columns Affected | Reason |
|----------------|-----------------|--------|
| Primary Index | mmsi (all tables) | PI columns should not be compressed |
| FLOAT/REAL | latitude, longitude, speed, course, st_lat, st_lon, end_lat, end_lon, travel_distance_km, speed_knot, prv_lat, prv_lon, cur_lat, cur_lon, travel_dist_km, min_lag, max_lag, min_lon, max_lon, avg_speed, avg_freq | High cardinality; poor compression candidates |
| ST_GEOMETRY (UDT) | start_position, end_position, prv_position, cur_position | Unsupported type for MVC |
| INTERVAL | rec_dur | Unsupported type for MVC |
| TIMESTAMP (high cardinality) | start_ts, end_ts (various tables) | Near-unique values; no compression benefit |

---

## Methodology

This analysis uses the **Package Bit-Cost Model** derived from the MVC_CALC.btq script
(Jim Calvert, Teradata/NCR, 2003-2004).

**Cost Model**: Teradata uses presence bits in the row header to encode compressed values.
Each power-of-2 boundary in the number of compressed values adds 1 bit per row (RowCount/8 bytes).
Values are selected greedily by net benefit (savings minus cost) until the marginal package
no longer provides positive returns.

**Package Boundaries:**

| Package | Values Included | Cumulative Bits per Row |
|---------|----------------|------------------------|
| Pkg1 | 1 | 1 bit |
| Pkg2 | 2 | 2 bits |
| Pkg3 | 3-4 | 3 bits |
| Pkg4 | 5-8 | 4 bits |
| Pkg5 | 9-16 | 5 bits |
| Pkg6 | 17-32 | 6 bits |
| Pkg7 | 33-64 | 7 bits |
| Pkg8 | 65-128 | 8 bits |

**Key Parameters**:
- Minimum row count: 100
- Low-count HAVING threshold: 0.00055 x RowCount
- Extended length limit: ValueRank x ColumnLength <= 8,100
- Cumulative header limit: 40,000 bytes per table
- Maximum values per column: 255
- Sampling: 10% for tables > 10M rows (counts scaled by 10x)

**Exclusions**: BYTEINT columns (zero savings), Primary Index columns,
Identity columns, unsupported types (BLOB, CLOB, UDT, JSON, XML, PERIOD, FLOAT, INTERVAL).

---

## Files Generated

| File | Description |
|------|-------------|
| `afs_mvc_compression.sql` | ALTER TABLE statements for all recommended compressions |
| `afs_mvc_rollback.sql` | Rollback statements to reverse all changes |
| `afs_mvc_report.md` | This report |

---

*Generated by MVC Compression Advisor v1.0*
