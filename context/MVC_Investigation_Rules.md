# Multi-Value Compression (MVC) Investigation Rules & Criteria
## Extracted from Teradata MVC_CALC Script Analysis

---

## Executive Summary

This document provides comprehensive rules and criteria for investigating Multi-Value Compression (MVC) candidates in Teradata databases. These rules are based on analysis of the MVC_CALC.btq script, which automates the identification and implementation of optimal compression strategies.

---

## 1. Script Purpose & Functionality

### Primary Objectives
1. **Identify optimal compression candidates** by analyzing column value distributions
2. **Calculate space savings vs. overhead costs** for each potential compression value
3. **Generate optimized DDL** with COMPRESS clauses for table recreation
4. **Estimate space savings** at column and table levels

### Workflow Overview
```
Input Table → Value Analysis → Cost-Benefit Calculation → 
Package Selection → DDL Generation → Savings Report
```

---

## 2. Core MVC Principles

### The Fundamental Trade-off
Multi-value compression involves a trade-off between:
- **SAVINGS**: Space saved by replacing repeated values with 1-byte presence bits
- **COST**: Overhead of storing compressed values in table header

### The Compression Equation
```
Net Benefit = ValueSavings - ValueCost

Where:
  ValueSavings = (ColumnLength - 1) × ValueOccurrenceCount
  ValueCost = HeaderStorageOverhead (varies by data type)
```

**Key Insight**: A value is only worth compressing if its savings exceed its header storage cost.

---

## 3. Column Selection Criteria

### 3.1 Column Types Eligible for Compression

**Supported Data Types:**
- **Integers**: BYTEINT (I1), SMALLINT (I2), INTEGER (I), BIGINT (I8)
- **Decimals**: DECIMAL/NUMERIC (D)
- **Characters**: CHAR (CF), VARCHAR (CV), BYTE (BF), VARBYTE (BV)
- **Dates/Times**: DATE (DA), TIME (AT/TS), TIMESTAMP (TS)
- **Intervals**: All interval types (YR, YM, DY, etc.)

**Data Types with Special Handling:**
- DATE: Formatted as 'YYYY-MM-DD'
- Numeric types: Handled with specific format masks
- Character types: Trimmed and quoted appropriately
- NULL values: Handled explicitly

### 3.2 Columns to EXCLUDE from Compression

The script provides for explicit exclusion of columns via the `IncludedColumns` table mechanism:

**Exclude if:**
1. **Primary Index columns** (script preserves but may limit compression)
2. **Frequently updated columns** (compression overhead on updates)
3. **Highly unique columns** (no repeated values to compress)
4. **Large object columns** (BLOB/CLOB - overhead too high)
5. **Columns with uniform random distribution** (no dominant values)
6. **External table columns** (script explicitly excludes these)

### 3.3 Column Length Considerations

**Optimal Column Lengths for Compression:**
- **2-50 bytes**: Best candidates (significant savings per occurrence)
- **50-200 bytes**: Good candidates if values repeat frequently
- **200+ bytes**: Requires very high frequency to justify header cost
- **1 byte (BYTEINT)**: Rarely beneficial (saves 0 bytes per occurrence)

**Formula from Script (line 255):**
```sql
ValueSavings = (ColumnLength - 1) × ValueOccurrenceCount
```
This means a 1-byte column saves NOTHING, making it unsuitable for compression.

---

## 4. Value Selection Criteria

### 4.1 Value Frequency Analysis

The script performs COUNT(*) grouping to identify:
- **Distinct values** in each column
- **Occurrence count** for each value
- **Frequency distribution** across the table

**SQL Pattern (lines 248-458):**
```sql
SELECT ColValue, COUNT(*) as Value_Count
FROM database.table
GROUP BY ColValue
```

### 4.2 Value Ranking by Savings

Values are ranked by **Net Benefit** (ValueSavings - ValueCost):

**Ranking Formula:**
```sql
RANK() OVER (PARTITION BY ColumnName 
             ORDER BY (ValueSavings - ValueCost) DESC)
```

**Key Thresholds:**
- **Positive net benefit**: Value is a compression candidate
- **Negative net benefit**: Value should NOT be compressed
- **Zero/near-zero benefit**: Borderline - usually excluded

### 4.3 Value Cost Calculation

**Cost Components (lines 520-630):**

For each data type, the script calculates header storage overhead:

| Data Type | Base Cost | Variable Cost |
|-----------|-----------|---------------|
| BYTEINT (I1) | ~4 bytes | Fixed |
| SMALLINT (I2) | ~4 bytes | Fixed |
| INTEGER (I) | ~6 bytes | Fixed |
| BIGINT (I8) | ~10 bytes | Fixed |
| DECIMAL | ~6+ bytes | Based on precision |
| CHAR/VARCHAR | ~6+ bytes | Based on actual length |
| DATE | ~6 bytes | Fixed |
| TIME/TIMESTAMP | ~6-10 bytes | Based on precision |
| NULL | ~2 bytes | Fixed (minimal cost) |

**Header Overhead Formula:**
```
ValueCost = BaseHeaderSize + ActualValueLength + ControlBytes
```

### 4.4 NULL Handling

**NULL is Special:**
- **Almost always compress**: Very low header cost (~2 bytes)
- **High potential savings**: If NULLs are frequent
- **Script explicitly checks**: `CASE when CVS.CompressValue = 'NULL'`
- **Automatic consideration**: NULL treated as a distinct value

**NULL Decision Rule:**
```
IF NULL_Count × (ColumnLength - 1) > 2 bytes THEN compress
```

---

## 5. Package Selection Strategy

### 5.1 Package Constraints

**Hard Limits:**
- **Maximum 255 values** per column (Teradata MVC limit)
- **Maximum header size**: Varies by table, typically 64KB-1MB
- **Cumulative cost tracking**: Script sums header overhead (line 640-705)

### 5.2 Value Packaging Algorithm

The script implements a **greedy algorithm** (lines 460-705):

1. **Rank all values** by net benefit (descending)
2. **Select top values** one by one
3. **Track cumulative header length**
4. **Stop when:**
   - 255 values reached, OR
   - Net benefit becomes negative, OR
   - Header size limit approached

**Pseudo-code:**
```
FOR EACH value IN (ranked by net_benefit DESC):
    IF value_count <= 255 AND net_benefit > 0:
        ADD value to package
        cumulative_cost += value_cost
        cumulative_savings += value_savings
    ELSE:
        BREAK
```

### 5.3 Package Types

The script creates packages named (line 498):
- **'PKG001'**, **'PKG002'**, etc.
- One package per column with multiple values
- Package metadata tracks cumulative costs

---

## 6. Practical Investigation Rules

### 6.1 Initial Screening Criteria

**Run MVC analysis if:**
1. ✅ Table has > 100,000 rows (compression benefits scale with size)
2. ✅ Columns are 2+ bytes wide
3. ✅ Visual inspection shows repeated values
4. ✅ Table is relatively static (few UPDATEs/INSERTs)
5. ✅ Storage savings > 10% is desired

**Skip MVC analysis if:**
1. ❌ Table is transient/temporary
2. ❌ Table has high UPDATE frequency
3. ❌ Columns are mostly unique (high cardinality)
4. ❌ Table is small (< 10,000 rows)
5. ❌ All columns are 1 byte (no savings possible)

### 6.2 Value Distribution Analysis

**Good Compression Candidates:**
- **Skewed distributions**: 80/20 rule - 20% of values cover 80% of rows
- **Status/flag columns**: Limited distinct values (Y/N, 0/1, Active/Inactive)
- **Category columns**: Product categories, regions, departments
- **Default values**: Common defaults that apply to most rows
- **Historical data**: Old records with standard legacy codes

**Poor Compression Candidates:**
- **Uniform distributions**: All values equally frequent
- **High cardinality**: Near-unique values (IDs, timestamps)
- **Random data**: UUID, hash values, encrypted data
- **Wide variance**: No dominant patterns

### 6.3 Row Count Thresholds

**Minimum Occurrence Thresholds** (derived from cost-benefit analysis):

| Column Width | Minimum Occurrences for Compression |
|--------------|-------------------------------------|
| 2 bytes | ~1,000 occurrences |
| 5 bytes | ~400 occurrences |
| 10 bytes | ~200 occurrences |
| 20 bytes | ~100 occurrences |
| 50 bytes | ~40 occurrences |
| 100+ bytes | ~20 occurrences |

**Formula:**
```
Minimum_Occurrences = CEIL(ValueCost / (ColumnLength - 1))
```

### 6.4 Cardinality Guidelines

**Optimal Cardinality Ranges:**
- **2-10 distinct values**: Excellent (status flags, booleans)
- **11-50 distinct values**: Very Good (categories, types)
- **51-200 distinct values**: Good (regions, products with repeated values)
- **201-255 distinct values**: Fair (approaching MVC limit)
- **255+ distinct values**: Poor (can only compress top 255)

**Cardinality Check:**
```sql
SELECT ColumnName, COUNT(DISTINCT ColumnValue) as Distinct_Values
FROM table
GROUP BY ColumnName
HAVING Distinct_Values < 255;
```

---

## 7. Cost-Benefit Thresholds

### 7.1 Minimum Savings Threshold

**Break-even Analysis:**
```
Net_Benefit = (ColumnLength - 1) × ValueCount - HeaderCost

Compress IF: Net_Benefit > 0
Prefer IF: Net_Benefit > 1000 bytes (meaningful savings)
```

### 7.2 Table-Level Savings Target

The script calculates table-wide savings (lines 906-974):

**Target Thresholds:**
- **< 5% savings**: Not worth the effort/risk
- **5-10% savings**: Consider if easy implementation
- **10-25% savings**: Good candidate - proceed
- **25%+ savings**: Excellent candidate - high priority

**Calculation:**
```sql
Percent_Saved = 100 × (Uncompressed_Space - Compressed_Space) 
                     / Uncompressed_Space
```

---

## 8. Special Considerations

### 8.1 Primary Index Impact

**The script carefully handles Primary Index columns** (lines 796-841):
- Preserves PI definition
- PI columns CAN be compressed but with caution
- Consider impact on index performance
- PI values are accessed frequently - compression adds CPU overhead

**Recommendation:**
- Avoid compressing heavily-queried PI columns
- OK for PI columns if they're part of composite PI and have low cardinality

### 8.2 Partitioned Primary Index (PPI)

**Script preserves PPI definitions** (lines 844-857):
```sql
PARTITION BY expression
```

**PPI Considerations:**
- Compression works independently of partitioning
- Each partition's header contains compressed values
- Partition columns themselves may be compression candidates
- Evaluate compression per partition if skew exists

### 8.3 UPDATE/INSERT Performance Impact

**Compression Overhead on DML:**
- **INSERT**: Must check if value is compressed and update presence bits
- **UPDATE**: May require header modifications if new values introduced
- **DELETE**: Minimal impact (presence bits cleared)

**Rule of Thumb:**
```
IF daily_updates > 1% of total_rows THEN
    Carefully evaluate compression benefit vs DML overhead
```

---

## 9. Implementation Recommendations

### 9.1 Pre-Implementation Checklist

Before running MVC analysis:
1. ✅ **Gather statistics**: COLLECT STATISTICS on candidate tables
2. ✅ **Identify load patterns**: Understand INSERT/UPDATE frequency
3. ✅ **Review table DDL**: Note PI, PPI, constraints
4. ✅ **Check table size**: Compression benefits scale with size
5. ✅ **Assess query patterns**: Heavy PI access may negate benefits
6. ✅ **Plan maintenance window**: Table must be recreated

### 9.2 Execution Strategy

**Recommended Approach:**
1. **Test on subset**: Use sample data first (10-20% of rows)
2. **Analyze results**: Review generated DDL and savings estimates
3. **Validate package selection**: Ensure top values are correctly identified
4. **Review exclusions**: Verify excluded columns make sense
5. **Test DML performance**: Benchmark INSERT/UPDATE/DELETE
6. **Measure query performance**: Ensure no regression
7. **Monitor compression ratio**: Actual vs. estimated savings

### 9.3 Post-Implementation Validation

**Verify Compression Effectiveness:**
```sql
-- Check actual space saved
SELECT DatabaseName, TableName, 
       SUM(CurrentPerm) as Current_Space
FROM DBC.TableSize
WHERE TableName = 'original_table'
  OR TableName = 'compressed_table'
GROUP BY 1, 2;

-- Verify compressed values
SHOW TABLE database.table;
```

---

## 10. Monitoring and Maintenance

### 10.1 When to Re-evaluate Compression

**Trigger Re-analysis When:**
1. Data distribution changes significantly (new value patterns)
2. Table grows by 50%+ in size
3. New columns added
4. Query performance degrades
5. DML patterns change (more/less frequent updates)
6. Annually as best practice

### 10.2 Compression Effectiveness Metrics

**Track These Metrics:**
- **Space savings**: Compare actual vs. estimated
- **Query response time**: Before vs. after compression
- **DML throughput**: INSERT/UPDATE rates
- **CPU utilization**: Compression/decompression overhead
- **Header size growth**: Monitor for unexpected increases

---

## 11. Decision Tree for MVC Investigation

```
START: Should I investigate MVC for this table?
│
├─> Is table > 100K rows? ──NO──> Skip MVC
│   │
│   YES
│   │
├─> Are columns > 1 byte? ──NO──> Skip MVC
│   │
│   YES
│   │
├─> Are there repeated values? ──NO──> Skip MVC
│   │
│   YES
│   │
├─> Is UPDATE frequency low? ──NO──> Evaluate carefully
│   │
│   YES
│   │
├─> Run MVC_CALC script
│   │
├─> Review Compression_Values results
│   │
├─> Are net savings > 10%? ──NO──> Not worth effort
│   │
│   YES
│   │
├─> Review generated DDL
│   │
├─> Test on development system
│   │
├─> Benchmark performance
│   │
├─> Net benefit positive? ──NO──> Do not implement
│   │
│   YES
│   │
└─> Implement in production with monitoring
```

---

## 12. Summary of Key Rules

### **Golden Rules for MVC Investigation:**

1. **Frequency Rule**: Value must occur ≥ [ValueCost ÷ (ColumnLength - 1)] times
2. **Net Benefit Rule**: ValueSavings - ValueCost > 0 (minimum threshold)
3. **Cardinality Rule**: Column must have < 255 distinct values worth compressing
4. **Width Rule**: Columns < 2 bytes wide are not compressible
5. **NULL Rule**: Almost always compress NULL if it occurs frequently
6. **Ranking Rule**: Compress top N values by net benefit (up to 255)
7. **Cost Tracking Rule**: Sum header overhead; stop when cumulative cost > benefit
8. **Table Size Rule**: Compression benefits scale with row count (> 100K optimal)
9. **DML Rule**: High UPDATE frequency reduces compression benefit
10. **Validation Rule**: Always test and measure actual savings vs. estimates

### **Quick Reference Formula:**

```
Is Value Worth Compressing?

IF (ColumnLength - 1) × ValueOccurrences > HeaderStorageCost THEN
    YES - Add to compression package
ELSE
    NO - Skip this value
```

---

## 13. Example Scenarios

### Scenario 1: Status Column (Excellent Candidate)
```
Column: ORDER_STATUS VARCHAR(10)
Values: 'PENDING' (500K rows), 'COMPLETE' (1M rows), 'CANCELLED' (100K rows)
ColumnLength: 10 bytes

Analysis:
- PENDING: (10-1) × 500,000 - 16 = 4,499,984 bytes saved ✅
- COMPLETE: (10-1) × 1,000,000 - 17 = 8,999,983 bytes saved ✅
- CANCELLED: (10-1) × 100,000 - 19 = 899,981 bytes saved ✅

Decision: COMPRESS ALL THREE VALUES
Estimated Savings: ~13.4 MB (likely 20-30% of column space)
```

### Scenario 2: Timestamp Column (Poor Candidate)
```
Column: TRANSACTION_TIMESTAMP TIMESTAMP(6)
Values: 1,000,000 unique timestamps
ColumnLength: 10 bytes

Analysis:
- Each value occurs once or twice
- (10-1) × 2 - 10 = 8 bytes saved per value (minimal)
- 255 values × 8 = 2,040 bytes total savings
- NOT WORTH IT - skip compression

Decision: DO NOT COMPRESS
Reasoning: High cardinality, minimal benefit, adds complexity
```

### Scenario 3: Integer ID Column (Borderline)
```
Column: PRODUCT_CATEGORY_ID INTEGER
Values: 25 distinct category IDs, each appearing 40,000 times
ColumnLength: 4 bytes

Analysis:
- Per value: (4-1) × 40,000 - 6 = 119,994 bytes saved ✅
- Total: 25 × 119,994 = ~3 MB saved
- Cardinality well under 255 limit

Decision: COMPRESS - Good candidate
Savings: ~3 MB (assuming 100M total bytes in column = 3%)
```

---

## 14. Common Pitfalls to Avoid

1. **Don't compress frequently updated columns** - DML overhead negates savings
2. **Don't compress high-cardinality columns** - Wasted effort, minimal benefit
3. **Don't compress 1-byte columns** - Zero savings by definition
4. **Don't exceed 255 values** - Teradata hard limit
5. **Don't ignore header cost** - Can exceed savings for infrequent values
6. **Don't compress without testing** - Always validate performance impact
7. **Don't forget NULL** - Often the best compression candidate
8. **Don't compress PI columns blindly** - Consider query performance
9. **Don't skip statistics** - Outdated stats lead to poor decisions
10. **Don't ignore data evolution** - Re-evaluate periodically

---

## 15. Tools and Queries for Investigation

### Query 1: Identify High-Cardinality Columns (Skip These)
```sql
SELECT DatabaseName, TableName, ColumnName,
       COUNT(DISTINCT ColumnValue) as Distinct_Values
FROM (
    SELECT * FROM database.table SAMPLE 10000
) sampled
GROUP BY 1, 2, 3
HAVING Distinct_Values > 1000;
```

### Query 2: Find Columns with Repeated Values (Good Candidates)
```sql
SELECT ColumnName, ColumnValue, COUNT(*) as Occurrences
FROM database.table
GROUP BY 1, 2
HAVING COUNT(*) > 1000
ORDER BY 3 DESC;
```

### Query 3: Estimate NULL Frequency
```sql
SELECT ColumnName, 
       SUM(CASE WHEN ColumnValue IS NULL THEN 1 ELSE 0 END) as Null_Count,
       COUNT(*) as Total_Rows,
       (Null_Count / Total_Rows) * 100 as Null_Pct
FROM database.table
GROUP BY 1
HAVING Null_Pct > 5;  -- Compress if > 5% NULL
```

### Query 4: Column Width Analysis
```sql
SELECT ColumnName, ColumnLength
FROM DBC.Columns
WHERE DatabaseName = 'your_db'
  AND TableName = 'your_table'
  AND ColumnLength >= 2  -- Only compressible columns
ORDER BY ColumnLength DESC;
```

---

## Conclusion

Multi-Value Compression is most effective when applied to:
- **Wide columns** (high savings per occurrence)
- **Low cardinality** (repeated values)
- **Large tables** (scale benefits)
- **Stable data** (low UPDATE frequency)
- **Skewed distributions** (dominant values)

By following these investigation rules and criteria, you can systematically identify optimal compression candidates and maximize space savings while minimizing performance impact.

---

**Document Version**: 1.0  
**Based on**: MVC_CALC.btq Script (Version 1.5, 2004.04.29)  
**Author**: Extracted from Teradata MVC calculation routine  
**Date**: 2026-01-07
