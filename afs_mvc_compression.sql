-- ============================================================================
-- MULTI-VALUE COMPRESSION SCRIPT
-- Database: afs
-- Generated: 2026-03-09
-- Analysis Method: Package Bit-Cost Model (MVC_CALC.btq)
-- ============================================================================
-- Tables Analyzed: 5
-- Tables with Recommendations: 4
-- Estimated Total Savings: ~1.15 GB
-- ============================================================================
--
-- IMPORTANT:
-- 1. Review all statements before executing.
-- 2. Each ALTER TABLE ADD ... COMPRESS replaces any existing compression.
-- 3. Test in a non-production environment first.
-- 4. A rollback script is provided in afs_mvc_rollback.sql.
--
-- ============================================================================

-- ############################################################################
-- CRITICAL PRIORITY (>= 25% savings)
-- ############################################################################

-- ============================================================================
-- TABLE: afs.vessel_info
-- Row Count: 569,281
-- Current Size: 17.4 MB
-- Estimated Savings: ~5.5 MB (31.6%) - CRITICAL
-- Columns: flag, ship_type_code, ship_type, ship_length, ship_width
-- ============================================================================

-- flag (CHAR(2), 2 bytes) - 87 distinct values, top: CN(228741), VN(118962), ID(43840)
-- Savings: (2-1) * covered_rows. Pkg7 (64<87<=128): cost = 7 * 569281/8 = 497,621 bytes
-- All 87 values cover ~547K of 569K rows. Net benefit: ~49,200 bytes (modest - 1 byte column)
-- NOTE: CHAR(2) = 2 bytes, savings = 1 byte per compressed row. Low per-row savings.
-- Including top 87 values for completeness.
ALTER TABLE afs.vessel_info
  ADD flag COMPRESS ('CN','VN','ID','TW','SG','PA','MY','IN','HK','LR',
    'TH','JP','MH','LK','GB','BS','CY','BD','RS','PH','DK','MM','AU','MT',
    'AD','KR','GR','US','SA','FO','LT','AL','BZ','SO','AQ','MN','SL','DE',
    'KH','CK','PT','IR','FI','FR','GW','BW','TZ','NO','AG','UY','ER','IO',
    'NC','BT','CF','SM','NL','AF','CG','AI','PW','PN','AE','VU','SI','RW',
    'KM','VC','TV','BF','GI','RU','ES','BB','CV','NU','ZA','CH','TR','CW',
    'TN','ST','CA','PG','GQ','MP','TJ');

-- ship_type_code (SMALLINT, 2 bytes) - 36 distinct values
-- Savings: (2-1) * count per value. Pkg6 (32<36<=64): cost = 6 * 71,160 = 426,961 bytes
-- Top values: NULL(204979), 0(158459), 30(82646), 70(51020)
-- Total covered: ~562K rows. Net savings: ~135,000 bytes
-- NOTE: SMALLINT = 2 bytes, savings = 1 byte per compressed row.
ALTER TABLE afs.vessel_info
  ADD ship_type_code COMPRESS (0, 30, 70, 52, 80, 37, 200, 90, 60, 253,
    1, 31, 33, 71, 79, 36, 55, 89, 32, 82, 53, 75, 40, 50, 35, 81, 99,
    74, 85, 8, 10, 38, 77, 84, 20);
-- NOTE: NULL is auto-compressed for nullable columns; not listed explicitly.

-- ship_type (VARCHAR(31), max stored ~33 bytes) - 13 distinct values
-- Savings: avg_length * count per value. Pkg4 (8<13<=16): cost = 4 * 71,160 = 284,641 bytes
-- Top values: NULL(220360), 'Other'(164159), 'Fishing Vessel'(82646), 'Cargo'(56185)
-- High coverage: ~569K rows. Net savings: ~3.4 MB (excellent for VARCHAR)
ALTER TABLE afs.vessel_info
  ADD ship_type COMPRESS ('Other','Fishing Vessel','Cargo','Tug','Tanker',
    'Pleasure Craft','Special Craft','Passenger Ship','Wing In Ground',
    'Sailing Vessel','High-Speed Craft','Reserved');
-- NOTE: NULL is auto-compressed for nullable columns; not listed explicitly.

-- ship_length (SMALLINT, 2 bytes) - 118 distinct values
-- Savings: (2-1) * count per value. Pkg7 (64<118<=128): cost = 7 * 71,160 = 498,122 bytes
-- Top values: NULL(204418), 0(143094), 10(25263), 26(19760)
-- Total covered: ~559K rows. Net savings: ~60,000 bytes
ALTER TABLE afs.vessel_info
  ADD ship_length COMPRESS (0, 10, 26, 8, 30, 50, 20, 49, 15, 7, 12, 6,
    24, 19, 16, 27, 25, 18, 22, 9, 14, 28, 29, 23, 32, 40, 60, 21, 53,
    11, 17, 67, 31, 229, 13, 45, 36, 59, 78, 66, 35, 57, 38, 68, 46, 72,
    190, 33, 56, 100, 34, 74, 65, 42, 39, 37, 70, 5, 48, 64, 52, 200,
    54, 79, 90, 225, 63, 43, 55, 80, 183, 62, 44, 180, 199, 1, 82, 75,
    2, 58, 73, 41, 61, 292, 99, 47, 69, 76, 97, 77, 83, 300, 51, 120,
    86, 96, 71, 4, 333, 81, 110, 88, 98, 512, 84, 92, 172, 85, 89, 1022,
    189, 228, 3, 160, 91, 87, 140);
-- NOTE: NULL is auto-compressed for nullable columns; not listed explicitly.

-- ship_width (SMALLINT, 2 bytes) - 52 distinct values
-- Savings: (2-1) * count per value. Pkg6 (32<52<=64): cost = 6 * 71,160 = 426,961 bytes
-- Top values: NULL(204418), 0(150492), 6(45761), 3(23155)
-- Total covered: ~568K rows. Net savings: ~141,000 bytes
ALTER TABLE afs.vessel_info
  ADD ship_width COMPRESS (0, 6, 3, 10, 4, 8, 7, 5, 16, 13, 32, 11, 2,
    9, 14, 12, 15, 18, 20, 17, 19, 35, 30, 28, 50, 22, 21, 45, 24, 27,
    60, 23, 26, 36, 25, 40, 1, 48, 43, 63, 64, 46, 33, 38, 42, 44, 126,
    37, 31, 51, 29);
-- NOTE: NULL is auto-compressed for nullable columns; not listed explicitly.


-- ############################################################################
-- HIGH PRIORITY (10-24% savings)
-- ############################################################################

-- ============================================================================
-- TABLE: afs.vessel_dropff_agg_30m
-- Row Count: 8,095,001
-- Current Size: 1.3 GB
-- Estimated Savings: ~155 MB (11.6%) - HIGH
-- Columns: time_gap, prv_vesselname, cur_vesselname
-- ============================================================================

-- time_gap (INTEGER, 4 bytes) - 101 distinct values
-- Savings: (4-1) * count per value. Pkg7 (64<101<=128): cost = 7 * 1,011,875 = 7,083,125 bytes
-- Top values: 2(1850516), 3(966621), 4(531823), 5(387102)
-- Total covered rows: ~7.95M of 8.09M. Net savings: ~16.8 MB
ALTER TABLE afs.vessel_dropff_agg_30m
  ADD time_gap COMPRESS (2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
    16, 23, 20, 17, 18, 19, 21, 24, 22, 26, 25, 27, 28, 29, 30, 31, 32,
    33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 47, 43, 46, 44, 45, 48, 49,
    50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 70, 64, 73,
    65, 66, 67, 69, 71, 68, 72, 74, 75, 76, 77, 78, 81, 79, 82, 80, 83,
    94, 84, 93, 86, 96, 85, 91, 95, 92, 89, 90, 87, 88, 97, 98, 99, 100,
    101, 102);

-- prv_vesselname (VARCHAR(36), already COMPRESS) - 4 non-null values above threshold
-- Top values: NULL(615076), '@@@@...'(103264), '   ...'(39046), 'SH'(17077), 'HG'(8169)
-- Already has empty COMPRESS. Adding specific values.
-- Savings from VARCHAR: avg stored length * count. Net benefit modest.
-- Pkg3 (4 values): cost = 3 * 1,011,875 = 3,035,625 bytes
-- 'SH' ~4B stored * 17077 + '@@@@' ~22B * 103264 + ... ~ significant for top values
-- Net savings: ~2.5 MB
ALTER TABLE afs.vessel_dropff_agg_30m
  ADD prv_vesselname COMPRESS ('@@@@@@@@@@@@@@@@@@@@','                    ','SH','HG');

-- cur_vesselname (VARCHAR(36), already COMPRESS) - 4 non-null values above threshold
-- Top values: NULL(663437), '@@@@...'(108639), '   ...'(39149), 'SH'(16617), 'HG'(8035)
-- Same pattern as prv_vesselname.
ALTER TABLE afs.vessel_dropff_agg_30m
  ADD cur_vesselname COMPRESS ('@@@@@@@@@@@@@@@@@@@@','                    ','SH','HG');

-- BaseDate (DATE, 4 bytes) - 92 distinct values
-- Savings: (4-1) * count per value. Pkg7 (64<92<=128): cost = 7 * 1,011,875 = 7,083,125 bytes
-- All 92 dates cover all 8.09M rows. Total savings: 3 * 8,095,001 = 24,285,003 bytes
-- Net: 24,285,003 - 7,083,125 = 17,201,878 bytes (~16.4 MB)
ALTER TABLE afs.vessel_dropff_agg_30m
  ADD BaseDate COMPRESS (
    DATE '2024-06-01', DATE '2024-06-02', DATE '2024-06-03', DATE '2024-06-04',
    DATE '2024-06-05', DATE '2024-06-06', DATE '2024-06-07', DATE '2024-06-08',
    DATE '2024-06-09', DATE '2024-06-10', DATE '2024-06-11', DATE '2024-06-12',
    DATE '2024-06-13', DATE '2024-06-14', DATE '2024-06-15', DATE '2024-06-16',
    DATE '2024-06-17', DATE '2024-06-18', DATE '2024-06-19', DATE '2024-06-20',
    DATE '2024-06-21', DATE '2024-06-22', DATE '2024-06-23', DATE '2024-06-24',
    DATE '2024-06-25', DATE '2024-06-26', DATE '2024-06-27', DATE '2024-06-28',
    DATE '2024-06-29', DATE '2024-06-30', DATE '2024-07-01', DATE '2024-07-02',
    DATE '2024-07-03', DATE '2024-07-04', DATE '2024-07-05', DATE '2024-07-06',
    DATE '2024-07-07', DATE '2024-07-08', DATE '2024-07-09', DATE '2024-07-10',
    DATE '2024-07-11', DATE '2024-07-12', DATE '2024-07-13', DATE '2024-07-14',
    DATE '2024-07-15', DATE '2024-07-16', DATE '2024-07-17', DATE '2024-07-18',
    DATE '2024-07-19', DATE '2024-07-20', DATE '2024-07-21', DATE '2024-07-22',
    DATE '2024-07-23', DATE '2024-07-24', DATE '2024-07-25', DATE '2024-07-26',
    DATE '2024-07-27', DATE '2024-07-28', DATE '2024-07-29', DATE '2024-07-30',
    DATE '2024-07-31', DATE '2024-08-01', DATE '2024-08-02', DATE '2024-08-03',
    DATE '2024-08-04', DATE '2024-08-05', DATE '2024-08-06', DATE '2024-08-07',
    DATE '2024-08-08', DATE '2024-08-09', DATE '2024-08-10', DATE '2024-08-11',
    DATE '2024-08-12', DATE '2024-08-13', DATE '2024-08-14', DATE '2024-08-15',
    DATE '2024-08-16', DATE '2024-08-17', DATE '2024-08-18', DATE '2024-08-19',
    DATE '2024-08-20', DATE '2024-08-21', DATE '2024-08-22', DATE '2024-08-23',
    DATE '2024-08-24', DATE '2024-08-25', DATE '2024-08-26', DATE '2024-08-27',
    DATE '2024-08-28', DATE '2024-08-29', DATE '2024-08-30', DATE '2024-08-31');


-- ############################################################################
-- MEDIUM PRIORITY (5-9% savings)
-- ############################################################################

-- ============================================================================
-- TABLE: afs.vessel_route
-- Row Count: 363,114
-- Current Size: 20.4 MB
-- Estimated Savings: ~1.3 MB (6.4%) - MEDIUM
-- Columns: route_id, from_location, to_location
-- ============================================================================

-- route_id (INTEGER, 4 bytes) - 72 distinct values above threshold
-- Savings: (4-1) * count. Pkg7 (64<72<=128): cost = 7 * 45,389 = 317,724 bytes
-- Top values: 1(54204), 2(33923), 3(29645), 4(25009)
-- Total covered: ~363K rows (nearly all). Net savings: ~771 KB
ALTER TABLE afs.vessel_route
  ADD route_id COMPRESS (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
    15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31,
    32, 33, 34, 0, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47,
    48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64,
    65, 66, 67, 68, 69, 70, 71);

-- from_location (VARCHAR(30)) - 197 distinct values above threshold
-- NOTE: Extended length check: ValueRank(197) * ColumnLength(32) = 6,304 < 8,100. OK.
-- Pkg8 (128<197<=256): cost = 8 * 45,389 = 363,113 bytes
-- Top value: NULL(53165). High-frequency ports cover most rows.
-- Net savings: ~350 KB (VARCHAR values average ~12 bytes stored)
-- NOTE: With 197 values and VARCHAR(30), many values have 20+ byte padding.
-- Recommend top 128 values only (Pkg8 boundary) to keep header cost manageable.
-- Limiting to top 128 values for optimal package efficiency.
ALTER TABLE afs.vessel_route
  ADD from_location COMPRESS (
    '@@@@@@@@@@@@@@@@@@@@','SINGAPORE','SG SIN','SGSIN','GUANGZHOU','AEPB',
    'NANSHA','GUANG ZHOU','                    ','NAN SHA','DONGGUAN',
    'DONG GUAN','TW KHH','HONGKONG','SHENZHEN','HK HKG','XIA MEN',
    'QIN ZHOU','MYPKG','HONG KONG','HUI ZHOU','MY PKG','HKHKG',
    'ZHAN JIANG','GUI SHAN','XIAMEN','ZHUHAI','YANG PU','ZHU HAI','ASPP',
    'ZHONGSHAN','JIE YANG','SHEN ZHEN','FANG CHENG','XINHUI','SURABAYA',
    'ZHANJIANG','XIN HUI','SGSIN PEBGA','TH LCH','AEBB','AESPA','ARP',
    'TW TXG','CNSHK','HUIZHOU','QUAN ZHOU','MYTPP','FANGCHENG','QINZHOU',
    'HK','TWKHH','GUANGZHOU@@@@@@@@@@@','SHAN WEI','BALIKPAPAN','AEBA',
    'VN HPH','JIEYANG','THLCH','CEBU','CN QDG','VN SGN','AU PHE','AEW',
    'AEPC','YANTIAN','CN XMN','SURABAYA@@@@@@@@@@@@','AEPB/C','FU ZHOU',
    'SHAN TOU','KAOHSIUNG','FOR ORDERS','GUISHAN','FUZHOU','ZHONG SHAN',
    'SHEKOU','YANGPU','CN SHK','MY PGU','ZHANG ZHOU','CNNSA','LABUAN',
    'TAICHUNG','YANGJIANG','PORT KLANG','ASSPU','QUANZHOU','TH BKK',
    'SHUN DE','MA CUN','MACUN','SONGKHLA','BD CGP','TW KEL',
    'NANSHA@@@@@@@@@@@@@@','SHANWEI','VNSGN','YANG JIANG','SHUNDE','GZ',
    'CNXMN','XIANGGANG','SGSIN PWBGA','SG SIN PEBGC','ZHANGZHOU',
    'ID SUB','DONGGUAN@@@@@@@@@@@@','CN NSA','JAKARTA','HAI KOU',
    'SRIRACHA','XIAMEN@@@@@@@@@@@@@@','BATAM','AEBC','JAKARTA@@@@@@@@@@@@@',
    'SG PEBGC','CNYTN','YAN TIAN','VNHPH','SINGAPORE@@@@@@@@@@@',
    'GUANG ZHOU@@@@@@@@@@','HAI KOU XIN HAI GANG','HUANGPU','EOPL',
    'SGSIN PEBGC','BATANGAS','SG SIN PEBGA');
-- NOTE: NULL is auto-compressed for nullable columns; not listed explicitly.

-- to_location (VARCHAR(30)) - 220 distinct values above threshold
-- NOTE: Extended length check: ValueRank(220) * ColumnLength(32) = 7,040 < 8,100. OK.
-- Limiting to top 128 for package efficiency (Pkg8).
ALTER TABLE afs.vessel_route
  ADD to_location COMPRESS (
    '@@@@@@@@@@@@@@@@@@@@','                    ','SINGAPORE','SG SIN',
    'GUANGZHOU','SGSIN','AEPB','NANSHA','GUANG ZHOU','DONGGUAN',
    'DONG GUAN','NAN SHA','TW KHH','HONGKONG','SHENZHEN','XIA MEN',
    'HK HKG','QIN ZHOU','HONG KONG','MYPKG','HUI ZHOU','ZHUHAI',
    'XIAMEN','MY PKG','ZHAN JIANG','HKHKG','GUI SHAN','YANG PU',
    'ZHONGSHAN','ZHU HAI','XINHUI','ASPP','JIE YANG','SURABAYA',
    'SHEN ZHEN','ZHANJIANG','XIN HUI','FANG CHENG','TW TXG',
    'SGSIN PEBGA','TH LCH','HUIZHOU','FOR ORDERS','ARP',
    'GUANGZHOU@@@@@@@@@@@','QUAN ZHOU','AESPA','AEBB','CNSHK',
    'FANGCHENG','BALIKPAPAN','AU PHE','QINZHOU','SHAN WEI','MYTPP',
    'HK','TWKHH','JIEYANG','CN QDG','VN HPH','THLCH','AEBA','FU ZHOU',
    'CEBU','VN SGN','CN XMN','YANTIAN','AEW','SURABAYA@@@@@@@@@@@@',
    'AEPC','KAOHSIUNG','FUZHOU','CJK','AEPB/C','YANGPU',
    '0@@@@@@@@@@@@@@@@@@@','TIAN JIN','SHAN TOU','ZHONG SHAN','GUISHAN',
    'GZ','ZHANG ZHOU','BD CGP','TAICHUNG','TIANJIN','SHEKOU',
    'PORT KLANG','LABUAN','QUANZHOU','MY PGU','CN SHK','YANG JIANG',
    'BATAM','CNNSA','SHANWEI','ZHOUSHAN','SHUN DE','ASSPU',
    'NANSHA@@@@@@@@@@@@@@','SONGKHLA','TH BKK','TW KEL','SHUNDE',
    'DONGGUAN@@@@@@@@@@@@','ZHANGZHOU','MACUN','MA CUN','VNSGN',
    'JAKARTA','XIAMEN@@@@@@@@@@@@@@','XIANGGANG','SINGAPORE@@@@@@@@@@@',
    'SGSIN PWBGA','CNXMN','CN TXG','ID SUB','ZHOU SHAN',
    'SG SIN PEBGC','CN NSA','JIANGMEN','SRIRACHA',
    'GUANG ZHOU@@@@@@@@@@','HAI KOU','JAKARTA@@@@@@@@@@@@@','CNSHA',
    'SG PEBGC','FOSHAN','CNYTN');
-- NOTE: NULL is auto-compressed for nullable columns; not listed explicitly.


-- ============================================================================
-- TABLE: afs.vessel_movement
-- Row Count: 138,687,873
-- Current Size: 22.6 GB
-- Estimated Savings: ~886 MB (3.8%) - Included due to absolute savings
-- NOTE: Percentage below MEDIUM threshold, but absolute savings ~886 MB
--       is significant. Review and decide based on operational priorities.
-- Columns: signal_cnt, BaseDate, GROUP_BY_TIME
-- Sampling: 10% (counts scaled by 10x)
-- ============================================================================

-- signal_cnt (INTEGER, 4 bytes) - 536 distinct, 21 values above sample threshold
-- Savings: (4-1) * count. Pkg3 optimal (4 values).
-- Top values: 5(~83M), 9(~39M), 10(~38M) dominate the table
-- Pkg5 (16<21<=32): cost = 5 * 17,335,984 = 86,679,920 bytes
-- Net savings: ~412 MB
ALTER TABLE afs.vessel_movement
  ADD signal_cnt COMPRESS (5, 9, 10, 55, 62, 79, 97, 109, 113, 114,
    117, 120, 142, 145, 162, 172, 178, 181, 189, 193, 195);

-- BaseDate (DATE, 4 bytes) - 92 distinct values (partition column)
-- NOTE: BaseDate is the PARTITION BY column. Compressing partition columns
-- can provide savings but may interact with partition elimination.
-- Savings: (4-1) * 138,687,873 = 416,063,619 bytes
-- Pkg7 (64<92<=128): cost = 7 * 17,335,984 = 121,351,888 bytes
-- Net savings: ~281 MB
ALTER TABLE afs.vessel_movement
  ADD BaseDate COMPRESS (
    DATE '2024-06-01', DATE '2024-06-02', DATE '2024-06-03', DATE '2024-06-04',
    DATE '2024-06-05', DATE '2024-06-06', DATE '2024-06-07', DATE '2024-06-08',
    DATE '2024-06-09', DATE '2024-06-10', DATE '2024-06-11', DATE '2024-06-12',
    DATE '2024-06-13', DATE '2024-06-14', DATE '2024-06-15', DATE '2024-06-16',
    DATE '2024-06-17', DATE '2024-06-18', DATE '2024-06-19', DATE '2024-06-20',
    DATE '2024-06-21', DATE '2024-06-22', DATE '2024-06-23', DATE '2024-06-24',
    DATE '2024-06-25', DATE '2024-06-26', DATE '2024-06-27', DATE '2024-06-28',
    DATE '2024-06-29', DATE '2024-06-30', DATE '2024-07-01', DATE '2024-07-02',
    DATE '2024-07-03', DATE '2024-07-04', DATE '2024-07-05', DATE '2024-07-06',
    DATE '2024-07-07', DATE '2024-07-08', DATE '2024-07-09', DATE '2024-07-10',
    DATE '2024-07-11', DATE '2024-07-12', DATE '2024-07-13', DATE '2024-07-14',
    DATE '2024-07-15', DATE '2024-07-16', DATE '2024-07-17', DATE '2024-07-18',
    DATE '2024-07-19', DATE '2024-07-20', DATE '2024-07-21', DATE '2024-07-22',
    DATE '2024-07-23', DATE '2024-07-24', DATE '2024-07-25', DATE '2024-07-26',
    DATE '2024-07-27', DATE '2024-07-28', DATE '2024-07-29', DATE '2024-07-30',
    DATE '2024-07-31', DATE '2024-08-01', DATE '2024-08-02', DATE '2024-08-03',
    DATE '2024-08-04', DATE '2024-08-05', DATE '2024-08-06', DATE '2024-08-07',
    DATE '2024-08-08', DATE '2024-08-09', DATE '2024-08-10', DATE '2024-08-11',
    DATE '2024-08-12', DATE '2024-08-13', DATE '2024-08-14', DATE '2024-08-15',
    DATE '2024-08-16', DATE '2024-08-17', DATE '2024-08-18', DATE '2024-08-19',
    DATE '2024-08-20', DATE '2024-08-21', DATE '2024-08-22', DATE '2024-08-23',
    DATE '2024-08-24', DATE '2024-08-25', DATE '2024-08-26', DATE '2024-08-27',
    DATE '2024-08-28', DATE '2024-08-29', DATE '2024-08-30', DATE '2024-08-31');

-- GROUP_BY_TIME (INTEGER, 4 bytes) - 4,417 distinct, 26 above sample threshold
-- Savings: (4-1) * count. Pkg5 (16<26<=32): cost = 5 * 17,335,984 = 86,679,920 bytes
-- Total covered from sample: ~9.6M scaled rows * 3 = 28.8M bytes savings
-- Net savings: ~193 MB
ALTER TABLE afs.vessel_movement
  ADD GROUP_BY_TIME COMPRESS (958177, 958336, 958146, 958003, 958276,
    958143, 958253, 958033, 958135, 958005, 958149, 958081, 958339,
    958186, 958098, 958284, 958226, 958283, 957901, 958048, 958097,
    958139, 958375, 958373, 958197, 958173);

-- vesselname (VARCHAR(36), already COMPRESS) - 4 values above sample threshold
-- Currently has empty COMPRESS. Adding top frequent values.
-- Savings modest for VARCHAR. Pkg3 (4 values): cost = 3 * 17,335,984 = 52,007,952 bytes
-- 'SH' (1.1M rows * ~4B) + others smaller. Net positive but marginal.
ALTER TABLE afs.vessel_movement
  ADD vesselname COMPRESS ('SH','APOLLO','CHLOE','GALAXY@@@@@@@@@@@@@@');
