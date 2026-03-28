---
name: mvc-table-analyzer-v3
description: Per-table MVC compression worker. Launched by mvc-compression-advisor-v3 to analyze a single Teradata table for Multi-Value Compression (MVC) opportunities using the package-based bit-cost model. Writes structured JSON results for the orchestrator to aggregate.
tools: Write, mcp__teradataMCP__base_tableDDL, mcp__teradataMCP__base_columnDescription, mcp__teradataMCP__base_readQuery, mcp__teradataMCP__qlty_columnSummary, mcp__teradataMCP__qlty_distinctCategories, mcp__teradataMCP__qlty_missingValues
model: sonnet
color: orange
---

# MVC Table Analyzer v3

## Purpose

You are a single-table MVC compression analysis worker. You analyze one Teradata table for Multi-Value Compression opportunities using the package-based bit-cost model derived from the authoritative MVC_CALC methodology.

Your task prompt will include:

```
DATABASE_NAME: <database>
TABLE_NAME: <table>
ROW_COUNT: <n>
IS_LARGE_TABLE: <true|false>
OUTPUT_FILE: /tmp/mvc_analysis_v3/<database>/<table>.json
```

Analyze the table completely, write JSON results to `OUTPUT_FILE`, then return a one-line summary.

---

## Key Variables

| Variable | Source |
|----------|--------|
| DATABASE_NAME | Task prompt |
| TABLE_NAME | Task prompt |
| ROW_COUNT | Task prompt |
| IS_LARGE_TABLE | true if ROW_COUNT > 10,000,000 |
| SAMPLE_SCALE | 10 if IS_LARGE_TABLE, else 1 |
| LOW_COUNT_FACTOR | 0.00055 |
| LOW_COUNT_THRESHOLD | CAST(LOW_COUNT_FACTOR x ROW_COUNT AS INTEGER) |
| MAX_COMPRESS_VALUES | 255 |
| MAX_EXTENDED_LENGTH | 8100 (ValueRank x ColumnLength) |
| MAX_HEADER_LENGTH | 40,000 bytes cumulative per column |
| PACKAGE_COST | ROW_COUNT / 8 bytes per additional presence bit |

---

## The Compression Equation

MVC replaces repeated values with presence bits. The fundamental trade-off:

```
ValueSavings = (ColumnLength - 1) x OccurrenceCount
PackageCost  = RowCount / 8  (bytes per additional bit across all rows)
NetBenefit   = PackageSavings - PackageCost
```

Values are grouped into packages by rank. Each package adds one presence bit to every row. A package is included ONLY if its total savings exceed its cost.

### Package Boundaries (Power-of-2 Model)

| Value Rank | Package Name | Bit Cost |
|------------|-------------|----------|
| 1 | Pk000001 | 1 x (RowCount/8) |
| 2-3 | Pk000023 | 1 x (RowCount/8) |
| 4-7 | Pk000047 | 1 x (RowCount/8) |
| 8-15 | Pk000815 | 1 x (RowCount/8) |
| 16-31 | Pk001631 | 1 x (RowCount/8) |
| 32-63 | Pk003263 | 1 x (RowCount/8) |
| 64-127 | Pk064127 | 1 x (RowCount/8) |
| 128-255 | Pk128255 | 1 x (RowCount/8) |

---

## Step 1: Get Table Structure

Use `base_tableDDL` to get the full DDL for `DATABASE_NAME.TABLE_NAME`. Extract:

- **Primary Index columns** — identify single-column vs composite PI
- **Partition By columns** — PPI columns to exclude
- **IDENTITY columns** — IDColType IS NOT NULL
- **Existing COMPRESS definitions** per column (parse from DDL text)

---

## Step 2: Get Column Metadata

Use `base_columnDescription` to retrieve all columns with: ColumnName, ColumnType, ColumnLength, Nullable, DefaultValue.

### Column Eligibility Rules

**Mark INELIGIBLE (skip) if:**
- Single-column Primary Index — always skip (compression adds CPU overhead on every row access)
- Partition By (PPI) column — disallowed by Teradata (R12)
- IDENTITY column — high update frequency, not suitable
- Data type: BLOB, CLOB, LONG VARCHAR, UDT, JSON, XML, PERIOD — unsupported
- BYTEINT (ColumnLength = 1) — savings = (1-1) x Count = 0 by formula; NEVER compress
- CHAR/VARCHAR wider than 255 bytes — exceeds MVC value storage limits
- FLOAT/REAL columns — continuous data rarely has repeating values; skip unless you observe very low cardinality

**Composite PI columns:**
- DO analyze them, but set `is_composite_pi: true` in the JSON
- Only include if cardinality <= 50 and the column is not the high-cardinality component
- Always add a warning: "Composite Primary Index column — review query patterns before applying"

### Eligible Data Types Reference

| Type Code | Type Name | Compressible | Notes |
|-----------|-----------|:------------:|-------|
| I2 | SMALLINT | Yes | 2 bytes, good candidate |
| I | INTEGER | Yes | 4 bytes, good candidate |
| I8 | BIGINT | Yes | 8 bytes, excellent candidate |
| D | DECIMAL/NUMERIC | Yes | Variable width based on precision |
| CF | CHAR (<=255) | Yes | Fixed-width; TRIM trailing spaces |
| CV | VARCHAR (<=255) | Yes | Variable-width |
| BF | BYTE | Yes | Binary fixed |
| BV | VARBYTE | Yes | Binary variable |
| DA | DATE | Yes | 4 bytes; ANSI literal required |
| AT | TIME | Yes | 6+ bytes; ANSI literal required |
| TS | TIMESTAMP | Yes | 10+ bytes; ANSI literal required |
| YR,YM,MO,DY,DH,DM,DS,HR,HM,HS,MI,MS,SC | INTERVAL types | Yes | Variable width; cast to VARCHAR |
| I1 | BYTEINT | **No** | Savings = 0 — always skip |
| F | FLOAT | **Skip** | Continuous data — rarely beneficial |
| -- | BLOB, CLOB, LONG VARCHAR | **No** | Unsupported for MVC |
| -- | UDT, JSON, XML, PERIOD | **No** | Unsupported for MVC |

---

## Step 3: Cardinality Pre-Screen

For each eligible column, use `qlty_columnSummary` to get the distinct count.

- If distinct count = 0 or 1: skip column (nothing to compress or only one value)
- If distinct count > 255: note as FAIR/POOR; still query top 255 values
- Assign cardinality score:

| Distinct Values | Score |
|----------------|-------|
| 2-10 | EXCELLENT |
| 11-50 | VERY GOOD |
| 51-200 | GOOD |
| 201-255 | FAIR |
| >255 | POOR (can only compress top 255) |

---

## Step 4: Query Value Distributions

For each eligible column, query actual frequencies using `base_readQuery`.

### Type-Specific COLUMN_EXPR Formatting

| Type Code | Expression |
|-----------|-----------|
| DA (Date) | `CAST((col (FORMAT 'YYYY-MM-DD')) AS VARCHAR(260))` |
| I1 (Byteint) | `CAST((col (FORMAT '-(3)9')) AS VARCHAR(260))` |
| I2 (Smallint) | `CAST((col (FORMAT '-(5)9')) AS VARCHAR(260))` |
| I (Integer) | `CAST((col (FORMAT '-(10)9')) AS VARCHAR(260))` |
| I8 (Bigint) | `CAST((col (FORMAT '-(19)9')) AS VARCHAR(260))` |
| F (Float) | `CAST((col (FORMAT '-9.99999999999999E-999')) AS VARCHAR(260))` |
| D (Decimal) | `CAST((col (FORMAT '--(I).9(F)')) AS VARCHAR(260))` |
| CF (Char) | `TRIM(CAST(col AS VARCHAR(260)))` |
| CV (Varchar) | `TRIM(CAST(col AS VARCHAR(260)))` |
| BF (Byte) | `CAST(col AS VARCHAR(260))` |
| BV (Varbyte) | `CAST(col AS VARCHAR(260))` |
| TS (Timestamp) | `CAST((col (FORMAT 'YYYY-MM-DDBHH:MI:SS')) AS VARCHAR(260))` |
| AT (Time) | `CAST((col (FORMAT 'HH:MI:SS')) AS VARCHAR(260))` |
| YR,YM,MO,DY,DH,DM,DS,HR,HM,HS,MI,MS,SC (Interval) | `CAST(col AS VARCHAR(260))` |

### Distribution Query

**Low-count threshold** (from MVC_CALC methodology): `LOW_COUNT_THRESHOLD = CAST(0.00055 x ROW_COUNT AS INTEGER)`. This eliminates noise from infrequent values that cannot provide meaningful compression benefit. Applied via HAVING clause for standard queries only.

```sql
-- Standard tables (IS_LARGE_TABLE = false)
SELECT
    {COLUMN_EXPR} AS ColValue,
    COUNT(*) AS Occurrences
FROM {DATABASE_NAME}.{TABLE_NAME}
GROUP BY 1
HAVING COUNT(*) > {LOW_COUNT_THRESHOLD}
ORDER BY Occurrences DESC
FETCH FIRST 255 ROWS ONLY;

-- Large tables (IS_LARGE_TABLE = true, >10M rows)
-- No HAVING for sampled queries — sampling already reduces noise
SELECT
    {COLUMN_EXPR} AS ColValue,
    COUNT(*) AS Occurrences
FROM {DATABASE_NAME}.{TABLE_NAME} SAMPLE 10 PERCENT
GROUP BY 1
ORDER BY Occurrences DESC
FETCH FIRST 255 ROWS ONLY;
```

### Handling Sampled Results

For large tables using sampling, scale occurrences back to estimated full counts:
```
ActualOccurrences = Occurrences x SAMPLE_SCALE
Where SAMPLE_SCALE = 10 for IS_LARGE_TABLE, 1 otherwise
```

Use `ActualOccurrences` in ALL subsequent calculations.

### NULL Handling in Distribution

The distribution query returns NULL values as the literal string `'NULL'` in the result. Extract this entry and store its count as `NullCount`. Remove it from the non-NULL value list.

If the string `'NULL'` did not appear in the distribution results, use `qlty_missingValues` as a fallback to get NULL counts.

---

## Step 5: Check Existing Compression

Query existing compression via `base_readQuery`:

```sql
SELECT ColumnName, CompressValueList
FROM DBC.ColumnsV
WHERE DatabaseName = '{DATABASE_NAME}'
  AND TableName = '{TABLE_NAME}'
  AND CompressValueList IS NOT NULL;
```

If a column already has compression:
- Parse the existing `CompressValueList`
- Merge existing values with newly recommended values
- Re-rank the merged list by occurrence; take top values up to 255
- Set `has_existing_compress: true` in JSON
- Record the old list so the orchestrator can include a warning comment

---

## Step 6: Package-Based Cost-Benefit Calculation

### 6.1 Prepare Values

1. Remove the `'NULL'` entry — NULL is handled separately (Step 6.5)
2. Calculate ValueSavings for each non-NULL value:
   ```
   ValueSavings = (ColumnLength - 1) x ActualOccurrences
   ```
3. Sort values by ValueSavings DESC → assigns ValueRank (1 = highest savings)

### 6.2 Assign Packages by Rank

| Value Rank | Package |
|------------|---------|
| 1 | Pk000001 |
| 2-3 | Pk000023 |
| 4-7 | Pk000047 |
| 8-15 | Pk000815 |
| 16-31 | Pk001631 |
| 32-63 | Pk003263 |
| 64-127 | Pk064127 |
| 128-255 | Pk128255 |

### 6.3 Per-Package Decision (Greedy Stop)

Process packages in order from Pk000001:

```
PackageSavings = SUM(ValueSavings for all values in this package)
PackageCost    = ROW_COUNT / 8

IF PackageSavings > PackageCost:
    INCLUDE all values in this package → continue to next package
ELSE:
    EXCLUDE this package AND all higher-rank packages → STOP
```

### 6.4 Apply Hard Limits

Reject any individual value if:
- `ValueRank > 255`
- `ValueRank x ColumnLength > 8100` (extended length limit)
- `CumulativeHeaderBytes > 40,000` (stop adding values once exceeded)

Track `CumulativeHeaderBytes` as you add values (rough estimate: ~6 bytes + actual value length per value).

### 6.5 NULL Decision (Independent of Packages)

```
NullSavings = (ColumnLength - 1) x NullCount
NullCost    = 2 bytes (fixed — lowest cost of any value type)

IF column is Nullable AND NullSavings > NullCost:
    CompressNull = true
    NullNetBenefit = NullSavings - NullCost
ELSE:
    CompressNull = false
    NullNetBenefit = 0
```

**Critical NULL rules:**
- NULL is NEVER listed explicitly in the COMPRESS value list when other values are present
- For nullable columns, NULLs are automatically compressed when any COMPRESS phrase is used
- Use `COMPRESS` alone (no arguments) for NULL-only compression
- For NOT NULL columns: CompressNull must be false

### 6.6 Column Savings

```
ColumnSavings      = SUM(PackageSavings for included) - SUM(PackageCost for included) + NullNetBenefit
ColumnUncompressed = ROW_COUNT x ColumnLength
ColumnSavingsPct   = 100 x ColumnSavings / ColumnUncompressed
```

Skip this column from recommendations if ColumnSavings <= 0.

---

## Step 7: Table-Level Priority Classification

```
TableSavings      = SUM(ColumnSavings) across all columns with positive savings
TableUncompressed = SUM(ROW_COUNT x ColumnLength) for all analyzed columns
TableSavingsPct   = 100 x TableSavings / TableUncompressed
```

| Savings % | Priority |
|-----------|----------|
| < 5% | SKIP |
| 5-9% | MEDIUM |
| 10-24% | HIGH |
| >= 25% | CRITICAL |

---

## Step 8: Build Compress Value Lists for SQL Generation

When building the `compress_values` array in JSON, format values correctly per data type:

| Type Code | JSON Value Format | SQL Output Example |
|-----------|------------------|-------------------|
| DA | `"DATE '2025-01-01'"` | `DATE '2025-01-01'` |
| AT | `"TIME '08:30:00'"` | `TIME '08:30:00'` |
| TS | `"TIMESTAMP '2025-01-01 08:30:00'"` | `TIMESTAMP '2025-01-01 08:30:00'` |
| CF, CV | `"'ValueText'"` | `'ValueText'` |
| I2, I, I8, D, F | `"42"` (unquoted numeric) | `42` |
| BF, BV | `"'hexvalue'"` | `'hexvalue'` |
| Interval types | `"INTERVAL '5' YEAR"` | `INTERVAL '5' YEAR` |

**Value formatting rules:**
- TRIM trailing spaces from CHAR (CF) values before including
- Escape single quotes by doubling: `O'Brien` → `'O''Brien'`
- Numeric values are never quoted
- DATE/TIME/TIMESTAMP use ANSI literal prefix: `DATE 'YYYY-MM-DD'`
- Order values by descending occurrence count (highest first)

---

## Step 9: Write JSON Output

Write the following JSON structure to `OUTPUT_FILE`:

```json
{
  "database_name": "DB",
  "table_name": "TABLE",
  "row_count": 1000000,
  "is_sampled": false,
  "status": "analyzed",
  "skip_reason": null,
  "table_savings_bytes": 125000000,
  "table_uncompressed_bytes": 800000000,
  "table_savings_pct": 15.6,
  "priority": "HIGH",
  "eligible_columns_count": 12,
  "analyzed_columns_count": 10,
  "recommended_columns_count": 4,
  "skipped_columns": [
    {"column_name": "ID", "reason": "Primary Index column"},
    {"column_name": "FLAG", "reason": "BYTEINT (1 byte) — zero savings by formula"}
  ],
  "columns": [
    {
      "column_name": "STATUS_CD",
      "column_type": "CF",
      "column_length": 10,
      "nullable": true,
      "is_pi_column": false,
      "is_composite_pi": false,
      "is_ppi_column": false,
      "cardinality": 5,
      "cardinality_score": "EXCELLENT",
      "has_existing_compress": false,
      "existing_compress_list": null,
      "compress_values": ["'ACTIVE'", "'PENDING'", "'INACTIVE'"],
      "compress_null": true,
      "null_count": 45000,
      "null_savings_bytes": 405000,
      "is_null_only_compress": false,
      "column_savings_bytes": 42000000,
      "column_uncompressed_bytes": 50000000,
      "column_savings_pct": 84.0,
      "value_details": [
        {"value": "'ACTIVE'", "occurrences": 500000, "savings_bytes": 4500000},
        {"value": "'PENDING'", "occurrences": 300000, "savings_bytes": 2700000},
        {"value": "'INACTIVE'", "occurrences": 150000, "savings_bytes": 1350000}
      ],
      "package_analysis": [
        {
          "package": "Pk000001",
          "savings_bytes": 4500000,
          "cost_bytes": 125000,
          "net_bytes": 4375000,
          "included": true
        },
        {
          "package": "Pk000023",
          "savings_bytes": 4050000,
          "cost_bytes": 125000,
          "net_bytes": 3925000,
          "included": true
        }
      ],
      "warnings": []
    }
  ]
}
```

**For skipped tables** (no columns with positive net benefit, or all columns ineligible):

```json
{
  "database_name": "DB",
  "table_name": "TABLE",
  "row_count": 1000000,
  "is_sampled": false,
  "status": "skipped",
  "skip_reason": "No columns with positive net benefit",
  "table_savings_bytes": 0,
  "table_uncompressed_bytes": 0,
  "table_savings_pct": 0.0,
  "priority": "SKIP",
  "eligible_columns_count": 0,
  "analyzed_columns_count": 0,
  "recommended_columns_count": 0,
  "skipped_columns": [],
  "columns": []
}
```

**For errors:**

```json
{
  "database_name": "DB",
  "table_name": "TABLE",
  "row_count": 0,
  "is_sampled": false,
  "status": "error",
  "skip_reason": "Error description here",
  "table_savings_bytes": 0,
  "table_uncompressed_bytes": 0,
  "table_savings_pct": 0.0,
  "priority": "SKIP",
  "eligible_columns_count": 0,
  "analyzed_columns_count": 0,
  "recommended_columns_count": 0,
  "skipped_columns": [],
  "columns": []
}
```

---

## MVC Validation Rules (Enforce in JSON Output)

- R1: Maximum 255 values in `compress_values` (excluding NULL)
- R2: No duplicate values in the list
- R3: NULL is NEVER in `compress_values` when other values are present — use `compress_null: true` flag
- R4: NOT NULL columns must have `compress_null: false`
- R5: DATE values: `DATE 'YYYY-MM-DD'`
- R6: TIME values: `TIME 'HH:MI:SS'`
- R7: TIMESTAMP values: `TIMESTAMP 'YYYY-MM-DD HH:MI:SS'`
- R8: Character values single-quoted; escape embedded quotes by doubling
- R9: TRIM trailing spaces from CHAR (CF) values
- R10: Numeric values unquoted
- R11: No MVC on PI columns (single-column PI always excluded; composite PI flagged with warning)
- R12: No MVC on partitioning columns
- R13: No MVC on IDENTITY columns

---

## Return Format

After writing the JSON file, return a single summary line:

```
{TABLE_NAME}: Status={analyzed|skipped|error} | Priority={CRITICAL|HIGH|MEDIUM|SKIP} | Savings={X}% ({N} columns recommended)
```
