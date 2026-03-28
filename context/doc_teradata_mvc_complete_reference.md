
# Teradata COMPRESS / DECOMPRESS — Multi‑Value Compression (MVC)

> **Audience:** builders of automated DDL generators, validators, and agents targeting Teradata Vantage/VantageCloud.
>
> **Goal:** provide an **AI‑ready** specification for **Multi‑Value Compression (MVC)** and related `COMPRESS`/`DECOMPRESS` behavior: validation rules, grammar, examples (CREATE/ALTER), and negative tests.

---

## 0) Canonical syntax (what the parser must accept)

Teradata `COMPRESS`/`DECOMPRESS` phrases are Teradata extensions and support two approaches:

### MVC (multi‑value / dictionary compression)

```sql
COMPRESS [ constant | ( { constant | NULL } [ , ... ] ) ]
```

- `COMPRESS` with **no argument** compresses **NULLs only**.  
- A **single constant** may be specified without parentheses.
- A **multi‑value list** must be enclosed in parentheses.
- `NULL` may be specified **only inside parentheses** and can appear alone (`(NULL)`) or mixed with constants.  

**Source:** Teradata documentation for `COMPRESS and DECOMPRESS Syntax`. citeturn2search7

### ALC (algorithmic compression with UDFs)

```sql
COMPRESS USING [ dbname . ] compress_udf
DECOMPRESS USING [ dbname . ] decompress_udf
```

- The **order** of `COMPRESS USING` and `DECOMPRESS USING` is **not important**.  
- If database is omitted, default is **SYSUDTLIB**; Teradata provides some functions in **TD_SYSFNLIB**.  

**Source:** Teradata documentation for `COMPRESS and DECOMPRESS Syntax`. citeturn2search7

---

## 1) MVC semantics (what it *means*)

### 1.1 How MVC works (high level)

MVC is **lossless, dictionary‑based** compression at the **column level**. You declare a set of values to compress. When inserted values match the declared list, Teradata stores a **bit pattern** (presence/encoding) rather than storing the literal value in each row, saving space for repeated values. citeturn2search7

### 1.2 Null compression behavior

- If you specify `COMPRESS` with **no arguments**, Teradata compresses **NULLs only** for nullable columns. citeturn2search7  
- For **nullable columns**, **NULLs are always compressed automatically**, even if not explicitly included in the multi‑value list. citeturn2search13  
- For **NOT NULL** columns, you **cannot** specify `NULL` in the compression list (or as `(NULL)`). citeturn2search9turn2search13

### 1.3 Interaction of MVC with ALC

You can specify **both** MVC and ALC on the same column. MVC applies to the listed values; ALC is applied to **non‑null values not in the MVC list** (the remaining values). citeturn2search7

---

## 2) MVC specification rules (validator-ready)

This section is written as **machine-checkable rules** your validator/agent can implement.

### 2.1 Structural and syntactic rules

**R1.** `COMPRESS` with **no argument** is valid and means “compress NULLs only.” citeturn2search7  
**R2.** If `NULL` is specified, it **must be inside parentheses**: `COMPRESS(NULL)` or `COMPRESS(constant, NULL, ...)`. citeturn2search7  
**R3.** Multi‑value lists must be **comma-separated** and enclosed in parentheses: `COMPRESS (v1, v2, ...)`. citeturn2search7  
**R4.** In a multi‑value list, `NULL` may appear **at any position** in the list. citeturn2search7  

### 2.2 Cardinality and uniqueness rules

**R5.** A column may compress **up to 255 distinct constant values**, plus optional `NULL`. citeturn2search7turn2search13  
**R6.** Multi‑value lists must not contain **duplicate values**; duplicates cause an error. citeturn2search13  

### 2.3 Nullability rules

**R7.** If the column is declared `NOT NULL`, the compression list **must not** include `NULL`. citeturn2search9turn2search13  
**R8.** If the column is nullable, NULL compression is **always active** when `COMPRESS` is used (even if `NULL` is not in the list). citeturn2search13

### 2.4 Type compatibility rules

**R9.** Each compression constant must be **type compatible** with the column data type; incompatible constants are rejected. citeturn2search13  
**R10.** For `DATE`, `TIME`, and `TIMESTAMP`, use proper **ANSI literals** (`DATE 'YYYY-MM-DD'`, etc.) when specifying compression values. citeturn2search24turn2search7

### 2.5 Allowed / disallowed target columns

**R11.** You cannot apply MVC to a **Primary Index column** (value compression disallowed for PI columns). citeturn2search13  
**R12.** You cannot apply MVC to a **partitioning column set** in a **row-partitioned** table. citeturn2search13  
**R13.** You cannot apply MVC to an **IDENTITY** column. citeturn2search13  
**R14.** You cannot apply MVC to certain types including **LONG VARCHAR, BLOB, CLOB, UDT** (as described in ALTER rules). citeturn2search13

### 2.6 ALTER TABLE behaviors and metadata limits

**R15.** `ALTER TABLE ... ADD col COMPRESS (...)` on an existing column **replaces the entire existing MVC set** (not incremental). citeturn2search13  
**R16.** Use `NO COMPRESS` to remove compression from an existing column (or explicitly mark a new column as not compressible). citeturn2search13  
**R17.** Validator should guard against metadata/header/journal limits (e.g., compression list text length constraints); Teradata lists these as constraints for MODIFY/ADD compression. citeturn2search13

### 2.7 Case sensitivity rules (CHAR/VARCHAR)

**R18.** For character types, case behavior depends on column/session case rules (e.g., `CASESPECIFIC` vs `NOT CASESPECIFIC`). Case-sensitive columns require exact-case matches for MVC to trigger. citeturn2search20turn2search24

---

## 3) MVC grammar outline (EBNF)

> This grammar is intentionally **focused** on MVC and on the ALC phrases when present. It’s appropriate as an internal grammar for an AI validator or parser.

```ebnf
ColumnAttribute        ::= MvcCompress | AlcCompress | MvcCompress AlcCompress | AlcCompress MvcCompress ;

MvcCompress            ::= "COMPRESS" ( ε | Constant | "(" MvcList ")" ) ;
MvcList                ::= MvcItem ( "," MvcItem )* ;
MvcItem                ::= Constant | "NULL" ;

AlcCompress            ::= ( "COMPRESS" "USING" [ DbName "." ] UdfName
                           "DECOMPRESS" "USING" [ DbName "." ] UdfName )
                        | ( "DECOMPRESS" "USING" [ DbName "." ] UdfName
                           "COMPRESS" "USING" [ DbName "." ] UdfName ) ;

Constant               ::= NumericLiteral | CharLiteral | DateLiteral | TimeLiteral | TimestampLiteral | ByteLiteral ;

DateLiteral            ::= "DATE" "'" YYYY "-" MM "-" DD "'" ;
TimeLiteral            ::= "TIME" "'" hh ":" mm ":" ss "'" ;
TimestampLiteral       ::= "TIMESTAMP" "'" YYYY "-" MM "-" DD " " hh ":" mm ":" ss [ Fraction ] "'" ;

DbName                 ::= Identifier ;
UdfName                ::= Identifier ;
Identifier             ::= Letter { Letter | Digit | "_" } ;
```

**Normative support:** MVC list form, NULL-in-parentheses constraint, 255 values, and ALC ordering rules are described in Teradata syntax docs. citeturn2search7

---

## 4) CREATE TABLE examples (good patterns)

### 4.1 Compress NULLs only

```sql
CREATE TABLE Accounts (
  Notes VARCHAR(200) COMPRESS,   -- NULLs only
  Opened DATE
);
```

- `COMPRESS` with no arguments means NULL-only compression. citeturn2search7

### 4.2 Single constant (and NULLs for nullable columns)

```sql
CREATE TABLE Sales (
  Status CHAR(1) COMPRESS 'A',
  Amount DECIMAL(9,2)
);
```

- A single constant may be specified without parentheses. citeturn2search7

### 4.3 Multi-value list (distinct, ≤255)

```sql
CREATE TABLE Customer (
  Region VARCHAR(10) COMPRESS ('North','South','East','West'),
  Segment VARCHAR(20)
);
```

- Multi-value list requires parentheses and commas; max 255 distinct constants. citeturn2search7

### 4.4 Explicit NULL in list (nullable column)

```sql
CREATE TABLE Inventory (
  Condition VARCHAR(20) COMPRESS (NULL, 'New', 'Used', 'Refurbished')
);
```

- `NULL` may appear anywhere in the list. citeturn2search7

### 4.5 DATE/TIME/TIMESTAMP compression values

```sql
CREATE TABLE Orders (
  OrderDate DATE      COMPRESS (DATE '2025-01-01'),
  ShipTime  TIME      COMPRESS (TIME '08:30:00'),
  AuditTS   TIMESTAMP COMPRESS (TIMESTAMP '2025-01-01 08:30:00')
);
```

- Date/time constants should use proper ANSI literal form. citeturn2search24turn2search7

### 4.6 MVC + ALC combined (order flexible)

```sql
CREATE TABLE Events (
  Severity BYTEINT
    COMPRESS (0,1,2)
    COMPRESS USING TD_SYSFNLIB.LZCOMP
    DECOMPRESS USING TD_SYSFNLIB.LZDECOMP
);
```

- ALC phrases can appear in either order; MVC + ALC can coexist on a column. citeturn2search7

---

## 5) ALTER TABLE examples (modify compression correctly)

### 5.1 Add or replace MVC set on an existing column

```sql
ALTER TABLE Customer
  ADD Region COMPRESS ('North','South','East','West');
```

- When `Region` already has an MVC set, the new list **replaces** it. citeturn2search13

### 5.2 Add NULL-only compression on an existing column

```sql
ALTER TABLE Accounts
  ADD Notes COMPRESS;
```

- Equivalent to compressing NULLs only. citeturn2search13

### 5.3 Remove compression

```sql
ALTER TABLE Sales
  ADD Status NO COMPRESS;
```

- `NO COMPRESS` drops the COMPRESS attribute from an existing column. citeturn2search13

### 5.4 Multiple column changes in one request

```sql
ALTER TABLE Events
  ADD Severity COMPRESS (0,1,2),
  ADD Category COMPRESS ('Ops','Security','Network'),
  DROP OldFlag;
```

- Multiple column modifications in a single request are supported. citeturn2search13

---

## 6) Negative examples (invalid syntax / disallowed semantics)

Use these as **unit tests** for your validator.

### 6.1 Duplicate values in list

```sql
CREATE TABLE Bad1 (
  c1 VARCHAR(10) COMPRESS ('A','A','B')
);
```

- Duplicates in the MVC list are not allowed. citeturn2search13

### 6.2 Exceeding 255 distinct constants

```sql
-- Pseudo-example: 256 distinct values
CREATE TABLE Bad2 (
  c1 INTEGER COMPRESS ( /* 256 distinct integers */ )
);
```

- Maximum is 255 distinct constants per column. citeturn2search7turn2search13

### 6.3 NULL in NOT NULL column

```sql
CREATE TABLE Bad3 (
  c1 INTEGER NOT NULL COMPRESS (NULL, 1, 2)
);
```

- NULL cannot be specified in a COMPRESS phrase for a NOT NULL column. citeturn2search9turn2search13

### 6.4 Wrong literal type

```sql
ALTER TABLE T
  ADD c1 INTEGER COMPRESS ('ABC');
```

- Compression constants must be compatible with the column data type. citeturn2search13

### 6.5 Wrong literal form for DATE

```sql
CREATE TABLE Bad5 (
  d1 DATE COMPRESS ('2025-01-01')
);
```

- Use `DATE 'YYYY-MM-DD'` for DATE compression literals. citeturn2search24

### 6.6 Disallowed target: primary index / partitioning / identity

```sql
-- Example: attempting to compress a primary index column
ALTER TABLE Bad6
  ADD PrimaryKeyCol COMPRESS (0,1);
```

- PI columns cannot be value-compressed; also restricted for row partitioning and identity columns. citeturn2search13

### 6.7 Metadata limits exceeded (length/header/journal)

```sql
-- Huge compress list that exceeds dictionary/header limits
ALTER TABLE Bad7
  ADD c1 COMPRESS ( /* very large list of long strings */ );
```

- Teradata lists constraints including compression list size limits and table header/journal constraints. citeturn2search13

---

## 7) Practical guidance for an agent (generation strategy)

### 7.1 Choosing MVC values

- MVC is best for columns with **high-frequency repeating values** (low cardinality and skewed frequency distribution). Prefer compressing the most common values first. citeturn2search7

### 7.2 DDL generation checklist (recommended)

1. Confirm target column is eligible (not PI/partitioning/identity; supported type). citeturn2search13  
2. Build candidate value list (≤255 distinct constants). citeturn2search7turn2search13  
3. If NOT NULL, ensure list contains no NULL. citeturn2search9turn2search13  
4. Ensure correct literal forms (especially DATE/TIME/TIMESTAMP). citeturn2search24turn2search7  
5. De-duplicate values (exact duplicates) before emitting DDL. citeturn2search13  
6. On ALTER, treat new list as replacement and warn that it overwrites the previous list. citeturn2search13

### 7.3 Case sensitivity for CHAR/VARCHAR

- If the column is **CASESPECIFIC**, case must match exactly for compression to apply. If **NOT CASESPECIFIC**, case-insensitive behavior applies. Design value lists accordingly. citeturn2search20turn2search24

---

## 8) Quick reference (do/don’t)

### Do
- ✅ Use `COMPRESS` alone to compress NULLs only. citeturn2search7  
- ✅ Use `COMPRESS (NULL)` if you want explicit NULL-only compression. citeturn2search7  
- ✅ Keep MVC value list ≤255 distinct constants. citeturn2search7turn2search13  
- ✅ Use ANSI literal formats for DATE/TIME/TIMESTAMP. citeturn2search24turn2search7

### Don’t
- ❌ Don’t specify `NULL` for `NOT NULL` columns. citeturn2search9turn2search13  
- ❌ Don’t include duplicates in MVC lists. citeturn2search13  
- ❌ Don’t attempt MVC on PI/partitioning/identity columns. citeturn2search13  
- ❌ Don’t treat ALTER “ADD … COMPRESS (…)” as incremental; it replaces the list. citeturn2search13

---

## Appendix A — Minimal test corpus (copy/paste for unit tests)

### Valid
```sql
-- NULL-only
CREATE TABLE UT1 ( c1 INTEGER COMPRESS );

-- Single constant
CREATE TABLE UT2 ( c1 CHAR(1) COMPRESS 'Y' );

-- Multi-value
CREATE TABLE UT3 ( c1 VARCHAR(10) COMPRESS ('A','B','C') );

-- NULL in list
CREATE TABLE UT4 ( c1 VARCHAR(10) COMPRESS (NULL,'A') );

-- Date literal
CREATE TABLE UT5 ( d1 DATE COMPRESS (DATE '2025-01-01') );

-- Alter replace
ALTER TABLE UT3 ADD c1 COMPRESS ('A','B','C','D');

-- Remove compression
ALTER TABLE UT3 ADD c1 NO COMPRESS;
```

### Invalid
```sql
-- Duplicate values
CREATE TABLE UX1 ( c1 VARCHAR(10) COMPRESS ('A','A') );

-- NULL on NOT NULL
CREATE TABLE UX2 ( c1 INTEGER NOT NULL COMPRESS (NULL, 1) );

-- Wrong date literal
CREATE TABLE UX3 ( d1 DATE COMPRESS ('2025-01-01') );

-- Type mismatch
CREATE TABLE UX4 ( c1 INTEGER COMPRESS ('ABC') );
```

---

## Sources

- Teradata Docs: **COMPRESS and DECOMPRESS Syntax** (MVC list forms, NULL-only compression, 255 constants, ALC UDF syntax, phrase ordering, UDF database default). citeturn2search7  
- Teradata Docs: **Rules for Adding or Modifying Multivalue Compression for a Column** (NULL auto-compressed for nullable columns, replacement semantics on ALTER, NO COMPRESS, disallowed targets/types, metadata limits, PI/partition restrictions, identity restrictions). citeturn2search13  
- Teradata Docs: **COMPRESS (column attribute)** (NULL disallowed for NOT NULL; type support overview). citeturn2search9  
- Teradata Docs: **Compress Values of a CHAR or VARCHAR Column in SHOW TABLE** (literal forms and supporting guidance for MVC; ties into date/time literal handling section in the same topic area). citeturn2search24  
- Teradata Docs: **CASESPECIFIC Usage Notes** (case sensitivity behavior relevant for CHAR/VARCHAR matching). citeturn2search20
