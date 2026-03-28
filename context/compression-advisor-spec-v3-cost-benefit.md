# Teradata Multi-Value Compression Advisor Agent - Specification v3.0
## Cost-Benefit Analysis Framework

## Agent Name
`compression-advisor`

## Purpose
Analyze Teradata tables using rigorous cost-benefit analysis to identify optimal Multi-Value Compression (MVC) candidates and generate production-ready ALTER TABLE statements with accurate space savings estimates based on the compression equation.

---

## Core Principles

### The Compression Equation (FUNDAMENTAL)
```
Net Benefit = ValueSavings - ValueCost

Where:
  ValueSavings = (ColumnLength - 1) × ValueOccurrenceCount
  ValueCost = HeaderStorageOverhead (varies by data type)

Compress ONLY IF: Net Benefit > 0
```

**Key Insight**: A value is worth compressing ONLY if savings exceed header storage cost.

---

## 1. Analysis Scope

### 1.1 Database Scope
- **Default**: Analyze all tables across entire database
- **System Database Exclusion**: Automatically ignore system databases (DBC, SYSDBA, SYSLIB, SYSUDTLIB, SYSBAR, SystemFe, TD_SERVER_DB, TD_SYSFNLIB, TD_SYSXML, TDSTATS, TDQCD, TDMaps, SQLJ, PUBLIC, LockLogShredder, External_AP)
- **Custom Scope**: Accept specific database name or table list

### 1.2 Object Type Filtering (CRITICAL)
**Analyze ONLY permanent base tables:**
- **INCLUDE**: TableKind = 'T' (permanent tables)
- **EXCLUDE**: TableKind = 'V' (views)
- **EXCLUDE**: TableKind = 'O' (no primary index tables)
- **EXCLUDE**: Foreign tables (check ForeignTableFlag)
- **EXCLUDE**: DATALAKE objects (Delta, Iceberg, Hudi)
- **EXCLUDE**: Temporary, volatile, global temporary tables

### 1.3 Table Size Threshold
- **Minimum Row Count**: 100,000 rows (compression benefits scale with size)
- **Rationale**: Small tables (<100K rows) rarely justify compression overhead
- **Configurable**: Allow override for testing or specific use cases
- **Large Table Handling**: Use sampling for >10M rows during initial analysis

---

## 2. Column Selection Criteria (Cost-Benefit Based)

### 2.1 Column Width Analysis
**Optimal Candidates:**
- **2-50 bytes**: Best candidates (high savings per occurrence)
- **50-200 bytes**: Good candidates if values repeat frequently
- **200+ bytes**: Requires very high frequency to justify header cost

**Automatic Exclusions:**
- **1 byte columns (BYTEINT)**: ZERO savings possible (formula: (1-1) × count = 0)
- **Rationale**: ValueSavings = (ColumnLength - 1) × Count; when ColumnLength = 1, savings = 0

### 2.2 Cardinality Analysis with Scoring

**Cardinality Categories:**
- **2-10 distinct values**: ⭐⭐⭐⭐⭐ EXCELLENT (status flags, booleans)
- **11-50 distinct values**: ⭐⭐⭐⭐ VERY GOOD (categories, types)
- **51-200 distinct values**: ⭐⭐⭐ GOOD (regions, products)
- **201-255 distinct values**: ⭐⭐ FAIR (approaching MVC limit)
- **255+ distinct values**: ⭐ POOR (can only compress top 255)

**Hard Limit**: Maximum 255 non-NULL values per column (Teradata MVC limit)

### 2.3 Value Distribution Requirements
- **Skewed Distributions Preferred**: 80/20 rule - 20% of values cover 80% of rows
- **Minimum Occurrence Calculation** (per value):
  ```
  Minimum_Occurrences = CEIL(ValueCost / (ColumnLength - 1))
  ```
- **Dynamic Threshold**: Varies by column width and data type header cost

---

## 3. Header Cost Calculation (Data Type Specific)

### 3.1 Header Storage Costs by Data Type

| Data Type | Base Cost | Variable Cost | Notes |
|-----------|-----------|---------------|-------|
| BYTEINT (I1) | ~4 bytes | Fixed | Rarely beneficial |
| SMALLINT (I2) | ~4 bytes | Fixed | |
| INTEGER (I) | ~6 bytes | Fixed | |
| BIGINT (I8) | ~10 bytes | Fixed | Higher cost |
| DECIMAL/NUMERIC | ~6+ bytes | Based on precision | Calculate actual |
| CHAR (CF) | ~6+ bytes | Based on length | Include actual value length |
| VARCHAR (CV) | ~6+ bytes | Based on average length | Use trimmed length |
| DATE (DA) | ~6 bytes | Fixed | |
| TIME (AT) | ~6-8 bytes | Based on precision | |
| TIMESTAMP (TS) | ~8-10 bytes | Based on precision | |
| BYTE (BF) | ~6+ bytes | Based on length | |
| VARBYTE (BV) | ~6+ bytes | Based on average length | |
| NULL | ~2 bytes | Fixed | **LOWEST cost - almost always compress** |

### 3.2 Header Cost Formula
```
ValueCost = BaseHeaderSize + ActualValueLength + ControlBytes
```

**Implementation Notes:**
- Query actual value lengths from data samples
- For VARCHAR/VARBYTE: Use TRIM and AVG(LENGTH(column))
- For DECIMAL: Factor in precision/scale
- Track cumulative header costs per column

---

## 4. Value Selection Algorithm (Greedy with Net Benefit)

### 4.1 Step-by-Step Algorithm

```
FOR EACH column IN table:
    1. Calculate ColumnLength from DBC.ColumnsV
    2. IF ColumnLength = 1 THEN SKIP (no savings possible)
    
    3. Query value distribution:
       SELECT Value, COUNT(*) as Occurrences
       FROM table
       GROUP BY Value
    
    4. FOR EACH value IN distribution:
         a. Calculate ValueCost based on data type
         b. Calculate ValueSavings = (ColumnLength - 1) × Occurrences
         c. Calculate NetBenefit = ValueSavings - ValueCost
         d. Store (Value, NetBenefit, ValueCost, ValueSavings)
    
    5. RANK values BY NetBenefit DESC
    
    6. Package Selection (Greedy):
       CumulativeCost = 0
       CumulativeSavings = 0
       SelectedValues = []
       
       FOR EACH value IN ranked_values:
           IF NetBenefit > 0 AND 
              COUNT(SelectedValues) < 255 AND
              CumulativeCost + ValueCost < HeaderSizeLimit THEN
              
              ADD value to SelectedValues
              CumulativeCost += ValueCost
              CumulativeSavings += ValueSavings
           ELSE
              BREAK
    
    7. IF CumulativeSavings > CumulativeCost THEN
          Column is compression candidate
       ELSE
          SKIP column
```

### 4.2 NULL Handling (Special Case)

**NULL Cost-Benefit Decision:**
```
IF column allows NULL THEN
    NullCount = COUNT(*) WHERE column IS NULL
    NullSavings = (ColumnLength - 1) × NullCount
    NullCost = 2 bytes (fixed low cost)
    NullNetBenefit = NullSavings - NullCost
    
    IF NullNetBenefit > 0 THEN
        # NULL is almost always worth compressing
        IF other_values_selected > 0 THEN
            # NULL automatically compressed - don't list explicitly
            COMPRESS ('value1', 'value2', ...)
        ELSE
            # NULL-only compression
            COMPRESS
        END IF
    END IF
END IF
```

**Critical Rules:**
- **Never list NULL explicitly** when other values are compressed
- **Use COMPRESS alone** for NULL-only compression
- NULL has ~2 byte cost - lowest of all values

---

## 5. Constraint Validation

### 5.1 Automatic Exclusions (Cost-Benefit Based)

**Always Exclude:**
- **1-byte columns**: Zero savings by formula
- **Identity columns**: High update frequency, performance impact
- **Partitioning columns**: Critical for partition elimination
- **Columns with > 255 distinct values**: Cannot compress beyond limit
- **Views, foreign tables, DATALAKE objects**: Not physical tables

**Evaluate Carefully (Don't Auto-Exclude):**
- **Primary Index (PI) columns**:
  - ✅ **Compress IF**: Low cardinality + part of composite PI + low query frequency
  - ❌ **Don't compress IF**: Single-column PI OR heavily queried OR high cardinality
  - **Rationale**: PI columns accessed frequently - compression adds CPU overhead
  - **Decision**: Calculate net benefit including query overhead estimation

### 5.2 Warnings Generated

**Yellow Flags:**
- Columns with existing COMPRESS definitions (will be replaced)
- PI columns selected for compression (review query patterns)
- Columns with 245-255 distinct values (near limit)
- Columns with volatile data patterns (if DBQL analysis enabled)

**Red Flags:**
- Table UPDATE frequency > 1% of rows daily (compression overhead on DML)
- Column net benefit < 1000 bytes (marginal improvement)
- Table-level savings < 5% (not worth effort)

---

## 6. Table-Level Analysis

### 6.1 Aggregate Savings Calculation

```
FOR EACH table:
    UncompressedSpace = SUM(column_length × row_count) for all columns
    CompressedSpace = UncompressedSpace - SUM(ColumnSavings) + SUM(HeaderCosts)
    
    NetSavings = UncompressedSpace - CompressedSpace
    PercentSaved = 100 × NetSavings / UncompressedSpace
```

### 6.2 Savings Thresholds (Priority Classification)

| Savings % | Priority | Recommendation |
|-----------|----------|----------------|
| < 5% | ⚪ LOW | Not worth effort/risk - SKIP |
| 5-10% | 🟡 MEDIUM | Consider if easy implementation |
| 10-25% | 🟠 HIGH | Good candidate - PROCEED |
| 25%+ | 🔴 CRITICAL | Excellent candidate - HIGH PRIORITY |

### 6.3 DML Impact Assessment

**If DBQL access available:**
```sql
-- Calculate UPDATE frequency
SELECT 
    DatabaseName, TableName,
    COUNT(*) as UpdateCount,
    COUNT(*) / MAX(row_count) as UpdatePct
FROM DBC.DBQLogTbl
WHERE StatementType IN ('Update', 'Delete', 'Merge')
  AND LogDate >= CURRENT_DATE - 30
GROUP BY 1, 2
HAVING UpdatePct > 0.01;  -- Flag if >1% daily updates
```

**Decision Rule:**
```
IF daily_updates > 1% of total_rows THEN
    Flag table for careful evaluation
    Consider compression overhead on DML
    May still compress if savings > 25%
END IF
```

---

## 7. SQL Generation with Cost-Benefit Details

### 7.1 Enhanced Comment Structure

```sql
-- ============================================================================
-- TABLE: database.tablename
-- Total Rows: 1,500,000
-- Table-Level Savings: 145 MB (18.2%) - HIGH PRIORITY
-- DML Impact: Low (0.3% daily updates)
-- ============================================================================

-- COLUMN: order_status (VARCHAR(10))
-- Cardinality: 5 distinct values (⭐⭐⭐⭐⭐ EXCELLENT)
-- Column Length: 10 bytes
-- Distribution Analysis:
--   'COMPLETE'  : 750,000 occurrences → Savings: 6,750,000 bytes, Cost: 17 bytes, Net: +6,749,983 ✅
--   'PENDING'   : 450,000 occurrences → Savings: 4,050,000 bytes, Cost: 16 bytes, Net: +4,049,984 ✅
--   'SHIPPED'   : 200,000 occurrences → Savings: 1,800,000 bytes, Cost: 16 bytes, Net: +1,799,984 ✅
--   'CANCELLED' : 100,000 occurrences → Savings: 900,000 bytes, Cost: 18 bytes, Net: +899,982 ✅
--   NULL        : 50,000 occurrences  → Savings: 450,000 bytes, Cost: 2 bytes, Net: +449,998 ✅ (auto-compressed)
-- Total Net Benefit: 13,949,931 bytes (~13.3 MB per column)
-- Estimated Column Savings: 88.7%

ALTER TABLE database.tablename
  ADD order_status COMPRESS ('COMPLETE', 'PENDING', 'SHIPPED', 'CANCELLED');

-- COLUMN: optional_field (CHAR(50))
-- Cardinality: NULL only
-- Column Length: 50 bytes
-- NULL Distribution: 45% of rows (675,000 occurrences)
-- NULL Net Benefit: (50-1) × 675,000 - 2 = 33,074,998 bytes (~31.5 MB) ✅
-- Compression: NULL-only (no other values meet criteria)

ALTER TABLE database.tablename
  ADD optional_field COMPRESS;
```

### 7.2 Rollback Script Generation

```sql
-- ROLLBACK SCRIPT: database.tablename
-- Generated: 2026-01-07 14:35:22
-- WARNING: This removes compression - space will increase

ALTER TABLE database.tablename
  DROP order_status,
  DROP optional_field;
  
ALTER TABLE database.tablename
  ADD order_status VARCHAR(10),
  ADD optional_field CHAR(50);
```

---

## 8. Configuration File (Enhanced)

**File**: `compression-advisor-config.yaml`

```yaml
# Teradata Multi-Value Compression Advisor - Cost-Benefit Configuration

analysis:
  # Table size thresholds
  min_table_rows: 100000  # Compression benefits scale with size
  large_table_threshold: 10000000  # Use sampling above this
  
  # Column width criteria
  min_column_width: 2  # Bytes (exclude 1-byte columns - zero savings)
  optimal_column_width_min: 2  # Sweet spot start
  optimal_column_width_max: 50  # Sweet spot end
  
  # Cardinality thresholds
  max_distinct_values: 255  # Teradata MVC hard limit
  excellent_cardinality_max: 10  # ⭐⭐⭐⭐⭐
  very_good_cardinality_max: 50  # ⭐⭐⭐⭐
  good_cardinality_max: 200  # ⭐⭐⭐
  fair_cardinality_max: 255  # ⭐⭐
  
  # Cost-benefit thresholds
  min_net_benefit: 0  # Must be positive (bytes)
  meaningful_net_benefit: 1000  # Prefer values with >1KB benefit (bytes)
  
  # Table-level savings targets (percent)
  skip_savings_threshold: 5  # < 5% not worth effort
  medium_priority_threshold: 10  # 10-25% good candidate
  high_priority_threshold: 25  # 25%+ excellent candidate
  
  # DML impact thresholds
  high_update_frequency: 0.01  # Flag if daily updates > 1% of rows
  
  # NULL-specific settings
  null_header_cost: 2  # Fixed cost in bytes
  null_auto_compress_threshold: 0.05  # Compress NULL if >5% of rows

cost_model:
  # Header storage costs by data type (bytes)
  byteint: 4
  smallint: 4
  integer: 6
  bigint: 10
  decimal_base: 6  # + precision/scale factor
  char_base: 6  # + actual value length
  varchar_base: 6  # + average trimmed length
  date: 6
  time_base: 6  # + precision factor
  timestamp_base: 8  # + precision factor
  byte_base: 6  # + actual value length
  varbyte_base: 6  # + average length
  null: 2
  
  # Control byte overhead
  control_bytes: 2  # Additional overhead per value

execution:
  # Execution modes
  default_mode: 'analysis'  # 'analysis', 'execute', 'dry-run'
  
  # Output settings
  generate_rollback: true
  output_directory: './compression-scripts'
  
  # Batch processing
  batch_size: 50
  parallel_processing: false
  
  # Sampling for large tables
  sample_percentage: 10  # Use 10% sample for >10M rows
  min_sample_rows: 100000

exclusions:
  # System databases (always exclude)
  system_databases:
    - 'DBC'
    - 'SYSDBA'
    - 'SYSLIB'
    - 'SYSUDTLIB'
    - 'SYSBAR'
    - 'SystemFe'
    - 'TD_SERVER_DB'
    - 'TD_SYSFNLIB'
    - 'TD_SYSXML'
    - 'TDSTATS'
    - 'TDQCD'
    - 'TDMaps'
    - 'SQLJ'
    - 'PUBLIC'
    - 'LockLogShredder'
    - 'External_AP'
  
  # Object types (CRITICAL)
  excluded_table_kinds:
    - 'V'  # Views
    - 'O'  # No PI tables
  check_foreign_tables: true
  check_datalake_objects: true
  
  # Column types (cost-benefit excludes)
  excluded_data_types:
    - 'BLOB'
    - 'CLOB'
    - 'FLOAT'
    - 'REAL'
    - 'PERIOD'
    - 'JSON'
    - 'XML'
  
  # Column attributes (always exclude)
  exclude_identity_columns: true
  exclude_partitioning_columns: true
  
  # Primary Index handling (evaluate, don't auto-exclude)
  pi_careful_evaluation: true
  pi_exclude_single_column: true  # Exclude single-column PI
  pi_exclude_high_query_frequency: true  # Exclude if heavily queried

reporting:
  # Report sections
  include_executive_summary: true
  include_cost_benefit_analysis: true
  include_net_benefit_calculations: true
  include_priority_classification: true
  include_dml_impact_assessment: true
  include_cardinality_scoring: true
  show_rejected_columns: true
  show_excluded_objects_summary: true
  
  # Detail levels
  show_value_level_analysis: true  # Show per-value calculations
  show_header_cost_breakdown: true
  show_cumulative_costs: true
  
  # Sorting and prioritization
  sort_by_table_savings: true
  sort_by_net_benefit: true
  group_by_priority: true
  
  # Visualization
  generate_charts: false
  generate_sankey_diagram: false  # Savings flow visualization

advanced:
  # Existing compression handling
  check_existing_compression: true
  
  # Volatility analysis (requires DBQL)
  analyze_volatility: false
  volatility_lookback_days: 30
  
  # Query pattern analysis (requires DBQL)
  analyze_query_patterns: false
  query_pattern_lookback_days: 30
  
  # Validation
  validate_case_sensitivity: true
  validate_constraints: true
  
  # Performance optimization
  use_statistics: true  # Use COLLECT STATISTICS if available
  cache_metadata: true
  
  # Safety checks
  dry_run_before_execute: true
  require_user_confirmation: true
```

---

## 9. Minimum Occurrence Calculation (Dynamic)

### 9.1 Formula Implementation

```python
def calculate_minimum_occurrences(column_length, value_cost):
    """
    Calculate minimum occurrences for a value to justify compression.
    
    Formula: Minimum_Occurrences = CEIL(ValueCost / (ColumnLength - 1))
    
    Args:
        column_length: Width of column in bytes
        value_cost: Header storage cost for this data type
    
    Returns:
        Minimum number of occurrences to break even
    """
    if column_length <= 1:
        return float('inf')  # Never compress 1-byte columns
    
    return math.ceil(value_cost / (column_length - 1))
```

### 9.2 Practical Thresholds by Column Width

| Column Width | Typical Value Cost | Minimum Occurrences |
|--------------|-------------------|---------------------|
| 2 bytes | ~6 bytes | ~6 occurrences (not meaningful) |
| 5 bytes | ~6 bytes | ~2 occurrences (use higher threshold) |
| 10 bytes | ~6 bytes | ~1 occurrence (always check) |
| 20 bytes | ~6 bytes | ~1 occurrence |
| 50 bytes | ~6 bytes | ~1 occurrence |

**Practical Rule**: For columns < 10 bytes, use higher thresholds (1000+ occurrences) to ensure meaningful benefit.

---

## 10. Edge Cases and Special Scenarios

### 10.1 Edge Case Handling

| Scenario | Detection | Action |
|----------|-----------|--------|
| Zero rows | Row count = 0 | Skip with info message |
| All unique values | Distinct count = row count | Skip - no compression benefit |
| All NULL values | Non-NULL count = 0 | Use COMPRESS alone if >5% benefit |
| Mixed NULL + values | Has both NULL and values | Auto-compress NULL, list others |
| NOT NULL column | No NULLs possible | List values only |
| Single repeated value | 1 dominant value | Compress single value + NULL if present |
| 1-byte column | ColumnLength = 1 | Skip - zero savings by formula |
| Near 255 limit | 250-255 distinct values | Warn - limited headroom |
| PI column | In DBC.Indices | Evaluate carefully - don't auto-exclude |
| High UPDATE table | DML frequency > 1% | Flag for review - may still compress |
| Foreign table | Check foreign metadata | Skip - not physical storage |
| DATALAKE object | Check table type | Skip - not Teradata storage |
| View | TableKind = 'V' | Skip at query level |

### 10.2 Primary Index Column Decision Matrix

| PI Type | Cardinality | Query Frequency | Decision |
|---------|-------------|-----------------|----------|
| Single-column | Any | Any | ❌ Don't compress |
| Composite | Low (<50) | Low | ✅ Evaluate (may compress) |
| Composite | Low (<50) | High | ⚠️ Careful - calculate query overhead |
| Composite | High (>200) | Any | ❌ Don't compress |

---

## 11. Reporting Structure (Enhanced)

### 11.1 Executive Summary Template

```markdown
# Teradata Multi-Value Compression Analysis Report
**Database**: PROD_DB
**Analysis Date**: 2026-01-07 14:35:22
**Analyzer Version**: 3.0 (Cost-Benefit)

## Summary Statistics
- **Tables Analyzed**: 127 (permanent base tables only)
- **Tables Excluded**: 43 (15 views, 8 foreign tables, 12 DATALAKE objects, 8 temporary)
- **Columns Analyzed**: 1,843
- **Columns Excluded**: 421 (312 1-byte, 45 PI, 28 identity, 36 partitioning)
- **Compression Candidates**: 287 columns across 89 tables

## Priority Classification
- 🔴 **CRITICAL** (25%+ savings): 23 tables, ~1.2 TB potential savings
- 🟠 **HIGH** (10-25% savings): 41 tables, ~890 GB potential savings
- 🟡 **MEDIUM** (5-10% savings): 25 tables, ~340 GB potential savings
- ⚪ **LOW** (< 5% savings): 38 tables, ~120 GB (NOT RECOMMENDED)

## Total Estimated Savings
- **Uncompressed Space**: 8.4 TB
- **Compressed Space**: 6.1 TB
- **Net Savings**: 2.3 TB (27.4%)
- **Header Overhead**: ~145 MB (0.002%)

## Recommendations
1. **Immediate Action**: Implement compression on 23 CRITICAL priority tables
2. **Phase 2**: Evaluate 41 HIGH priority tables
3. **Skip**: 38 LOW priority tables (not worth effort)

## DML Impact Assessment
- **Low Impact**: 78 tables (< 0.1% daily updates)
- **Medium Impact**: 9 tables (0.1-1% daily updates)
- **High Impact**: 2 tables (> 1% daily updates) - REVIEW CAREFULLY

## Top 10 Tables by Savings
| Rank | Table | Current Size | Savings | Priority |
|------|-------|--------------|---------|----------|
| 1 | ORDERS | 1.2 TB | 456 GB (38%) | 🔴 CRITICAL |
| 2 | CUSTOMER_HISTORY | 890 GB | 312 GB (35%) | 🔴 CRITICAL |
...
```

### 11.2 Detailed Table Analysis Template

```markdown
## Table: PROD_DB.ORDERS

### Table Metadata
- **Row Count**: 150,000,000
- **Current Size**: 1.2 TB
- **Compression Candidates**: 8 columns
- **Estimated Savings**: 456 GB (38%)
- **Priority**: 🔴 CRITICAL
- **DML Impact**: Low (0.05% daily updates)

### Cardinality Analysis
| Column | Type | Width | Distinct Values | Cardinality Score | Net Benefit |
|--------|------|-------|-----------------|-------------------|-------------|
| order_status | VARCHAR(10) | 10 | 5 | ⭐⭐⭐⭐⭐ EXCELLENT | 13.3 MB |
| priority_code | CHAR(1) | 1 | 3 | ⭐ (1-byte excluded) | SKIP |
| shipping_method | VARCHAR(20) | 20 | 12 | ⭐⭐⭐⭐ VERY GOOD | 45.2 MB |
...

### Column: order_status
**Data Type**: VARCHAR(10), **Width**: 10 bytes, **Nullability**: NULL allowed

**Value Distribution (Top 5):**
| Value | Occurrences | % of Rows | Value Savings | Value Cost | Net Benefit | Include? |
|-------|-------------|-----------|---------------|------------|-------------|----------|
| 'COMPLETE' | 75,000,000 | 50.0% | 675 MB | 17 bytes | +674,999,983 | ✅ YES |
| 'PENDING' | 45,000,000 | 30.0% | 405 MB | 16 bytes | +404,999,984 | ✅ YES |
| 'SHIPPED' | 20,000,000 | 13.3% | 180 MB | 16 bytes | +179,999,984 | ✅ YES |
| 'CANCELLED' | 7,500,000 | 5.0% | 67.5 MB | 18 bytes | +67,499,982 | ✅ YES |
| 'REFUNDED' | 2,400,000 | 1.6% | 21.6 MB | 17 bytes | +21,599,983 | ✅ YES |
| NULL | 100,000 | 0.07% | 900 KB | 2 bytes | +899,998 | ✅ (auto) |

**Cumulative Analysis:**
- Total values selected: 5 (+ NULL auto-compressed)
- Cumulative header cost: 84 bytes
- Cumulative savings: 1,349,999,930 bytes (~1.26 GB)
- Net benefit: +1,349,999,846 bytes (~1.26 GB)
- Column savings: 88.7%

**Recommendation**: ✅ **COMPRESS** - Excellent candidate
```

---

## 12. Testing Requirements (Always Works™)

### 12.1 Pre-Implementation Testing

**Test Suite Coverage:**

1. **Cost-Benefit Formula Validation**
   - Test: Create column with known dimensions (10 bytes, 1000 rows, 5 values)
   - Verify: ValueSavings = (10-1) × ValueCount calculated correctly
   - Verify: ValueCost assigned correctly per data type
   - Verify: NetBenefit = ValueSavings - ValueCost
   - Expected: Accurate to the byte

2. **1-Byte Column Exclusion**
   - Test: BYTEINT column with repeating values
   - Verify: Agent skips with message "1-byte column - zero savings"
   - Expected: 0 false positives

3. **NULL Handling Logic**
   - Test 3a: Column with values + NULLs
     - Verify: NULL NOT in COMPRESS list
     - Verify: Comment says "NULL auto-compressed"
   - Test 3b: Column with ONLY NULL worth compressing
     - Verify: Generates `COMPRESS` alone (no value list)
   - Test 3c: NOT NULL column
     - Verify: No NULL-related code or comments
   - Expected: 100% correct NULL handling

4. **Object Type Filtering**
   - Test: Database with views, foreign tables, DATALAKE objects, base tables
   - Verify: ONLY base tables (TableKind='T') analyzed
   - Verify: Excluded object counts reported accurately
   - Expected: 0% false positives

5. **Minimum Occurrence Threshold**
   - Test: Column with value appearing CEIL(ValueCost/(ColumnLength-1)) times
   - Verify: Value included if occurrences >= threshold
   - Verify: Value excluded if occurrences < threshold
   - Expected: Correct break-even calculation

6. **Table-Level Savings Classification**
   - Test: Tables with 4%, 8%, 15%, 30% savings
   - Verify: 4% → LOW (skip), 8% → MEDIUM, 15% → HIGH, 30% → CRITICAL
   - Expected: Correct priority assignment

7. **Primary Index Evaluation**
   - Test 7a: Single-column PI
     - Verify: Excluded with message
   - Test 7b: Composite PI with low cardinality column
     - Verify: Evaluated (not auto-excluded)
     - Verify: Warning generated
   - Expected: Nuanced PI handling

8. **SQL Generation Accuracy**
   - Test: Execute generated SQL in dev environment
   - Verify: No syntax errors
   - Verify: Values quoted correctly (char types)
   - Verify: NULL never in value list when other values present
   - Expected: 100% executable SQL

9. **Space Savings Validation**
   - Test: Implement compression on test table
   - Measure: Actual space savings using DBC.TableSize
   - Compare: Actual vs. estimated savings
   - Expected: Within 20% accuracy

10. **Edge Cases**
    - Test: 0-row table, all-unique values, all-NULL, 255-value column, foreign table
    - Verify: Appropriate handling and messaging for each
    - Expected: No crashes, clear messages

### 12.2 Performance Benchmarks

**Performance Targets:**
- Analyze 100 tables in < 5 minutes
- Analyze 1,000 columns in < 2 minutes
- Memory usage < 1 GB for 1M rows
- No database locks during analysis

---

## 13. Implementation Workflow

### 13.1 Analysis Phase

```
1. INITIALIZE
   ├─ Load configuration from compression-advisor-config.yaml
   ├─ Connect to Teradata via MCP server
   ├─ Validate DBC access permissions
   └─ Initialize cost model with header costs

2. DATABASE SCANNING
   ├─ Query DBC.TablesV for permanent tables (TableKind='T')
   ├─ Exclude system databases
   ├─ Exclude foreign tables, DATALAKE objects
   ├─ Filter by row count (>= min_table_rows)
   └─ Create table analysis queue

3. TABLE-LEVEL ANALYSIS (for each table)
   ├─ Query table row count
   ├─ If rows < 100,000: Skip with message
   ├─ If rows > 10M: Use sampling
   ├─ Query DBC.ColumnsV for column metadata
   ├─ Query DBC.Indices for PI columns
   └─ Create column analysis queue

4. COLUMN-LEVEL ANALYSIS (for each column)
   ├─ IF ColumnLength = 1: SKIP (zero savings)
   ├─ IF Identity/Partitioning column: SKIP
   ├─ Query value distribution: SELECT Value, COUNT(*)
   ├─ Calculate ValueCost per data type
   ├─ FOR EACH value:
   │   ├─ Calculate ValueSavings = (ColumnLength-1) × Occurrences
   │   ├─ Calculate NetBenefit = ValueSavings - ValueCost
   │   └─ Store (Value, NetBenefit, ValueCost, ValueSavings)
   ├─ RANK values by NetBenefit DESC
   └─ Apply greedy packaging algorithm

5. PACKAGE SELECTION
   ├─ Initialize: CumulativeCost = 0, CumulativeSavings = 0
   ├─ FOR EACH value in ranked list:
   │   ├─ IF NetBenefit > 0 AND count < 255:
   │   │   ├─ Add value to package
   │   │   ├─ CumulativeCost += ValueCost
   │   │   └─ CumulativeSavings += ValueSavings
   │   └─ ELSE: BREAK
   └─ IF CumulativeSavings > CumulativeCost: Column qualifies

6. TABLE-LEVEL AGGREGATION
   ├─ Sum column savings across table
   ├─ Calculate PercentSaved = 100 × NetSavings / UncompressedSpace
   ├─ Classify priority: CRITICAL/HIGH/MEDIUM/LOW
   └─ Generate table-level recommendation

7. DML IMPACT ASSESSMENT (if DBQL access)
   ├─ Query UPDATE frequency from DBC.DBQLogTbl
   ├─ Calculate daily_updates / total_rows
   └─ Flag if > 1% daily updates

8. SQL GENERATION
   ├─ Group statements by table
   ├─ Generate cost-benefit comments
   ├─ Generate ALTER TABLE statements
   └─ Generate rollback scripts

9. REPORTING
   ├─ Executive summary with priorities
   ├─ Detailed table analysis
   ├─ Per-column cost-benefit breakdown
   └─ Excluded objects summary
```

---

## 14. Success Criteria (Always Works™)

**The agent is considered successful when:**

✅ **Accuracy:**
- Identifies 95%+ of valid compression candidates based on cost-benefit
- 0% false positives (views, foreign tables, DATALAKE objects)
- Space savings estimates within 20% of actual
- 100% correct NULL handling logic

✅ **SQL Quality:**
- Generated SQL executes without syntax errors
- Values properly quoted and escaped
- NULL never listed when other values present
- Rollback scripts generated correctly

✅ **Cost-Benefit Fidelity:**
- ValueCost calculated accurately per data type
- NetBenefit formula applied correctly
- 1-byte columns never recommended
- Minimum occurrence thresholds respected

✅ **Performance:**
- Analyze 100 tables in < 5 minutes
- No database locks or performance degradation
- Memory usage < 1 GB

✅ **Reporting:**
- Priority classification correct (5%/10%/25% thresholds)
- Per-value cost-benefit shown
- Excluded objects counted and reported
- DML impact assessment included

---

## 15. Future Enhancements

### Phase 2 Features
- **Machine Learning**: Predict compression effectiveness from metadata alone
- **Automatic Scheduling**: Periodic re-analysis and maintenance
- **Workload Integration**: Integration with Teradata workload management
- **Historical Tracking**: Track compression benefits over time

### Phase 3 Features
- **Multi-Database Comparison**: Compare compression across environments
- **Industry Templates**: Pre-built policies by vertical (retail, finance, healthcare)
- **Compression Governance**: Approval workflows and change tracking
- **Real-Time Monitoring**: Alert on compression degradation

---

## 16. Configuration Override Examples

### Example 1: Conservative Mode (High Confidence Only)
```yaml
analysis:
  min_table_rows: 500000  # Only very large tables
  meaningful_net_benefit: 10000  # Require 10KB+ benefit per value
  skip_savings_threshold: 10  # Skip if < 10% table savings
```

### Example 2: Aggressive Mode (Maximize Compression)
```yaml
analysis:
  min_table_rows: 10000  # Include smaller tables
  meaningful_net_benefit: 100  # Accept low benefit values
  skip_savings_threshold: 2  # Accept even 2% table savings
```

### Example 3: Safety-First Mode (Avoid Risks)
```yaml
exclusions:
  pi_exclude_single_column: true
  pi_exclude_high_query_frequency: true

analysis:
  high_update_frequency: 0.001  # Flag if > 0.1% daily updates

execution:
  dry_run_before_execute: true
  require_user_confirmation: true
```

---

## Document Version
**Version**: 3.0  
**Date**: 2026-01-07  
**Based on**: MVC_CALC.btq script analysis + Teradata MVC documentation  
**Author**: Compression Advisor Agent Specification  
**Status**: Production Ready
