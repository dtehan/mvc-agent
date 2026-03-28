-- ============================================================================
-- MULTI-VALUE COMPRESSION ROLLBACK SCRIPT
-- Database: afs
-- Generated: 2026-03-09
-- ============================================================================
--
-- WARNING: Executing this script removes compression from the listed columns.
-- Space usage will INCREASE after running this script.
-- Each statement uses NO COMPRESS (does NOT drop/recreate the column).
-- Original compression values are noted in comments for re-application.
--
-- ============================================================================

-- ############################################################################
-- Rollback for afs.vessel_info
-- ############################################################################

-- Original: no compression on flag
ALTER TABLE afs.vessel_info ADD flag NO COMPRESS;
-- To re-apply: see afs_mvc_compression.sql vessel_info section

-- Original: no compression on ship_type_code
ALTER TABLE afs.vessel_info ADD ship_type_code NO COMPRESS;

-- Original: no compression on ship_type
ALTER TABLE afs.vessel_info ADD ship_type NO COMPRESS;

-- Original: no compression on ship_length
ALTER TABLE afs.vessel_info ADD ship_length NO COMPRESS;

-- Original: no compression on ship_width
ALTER TABLE afs.vessel_info ADD ship_width NO COMPRESS;


-- ############################################################################
-- Rollback for afs.vessel_dropff_agg_30m
-- ############################################################################

-- Original: no compression on time_gap
ALTER TABLE afs.vessel_dropff_agg_30m ADD time_gap NO COMPRESS;

-- Original: vesselname had COMPRESS (empty/null compress)
-- To restore original: ALTER TABLE afs.vessel_dropff_agg_30m ADD prv_vesselname COMPRESS;
ALTER TABLE afs.vessel_dropff_agg_30m ADD prv_vesselname COMPRESS;
-- NOTE: Restoring to original empty COMPRESS, not NO COMPRESS

-- Original: vesselname had COMPRESS (empty/null compress)
ALTER TABLE afs.vessel_dropff_agg_30m ADD cur_vesselname COMPRESS;
-- NOTE: Restoring to original empty COMPRESS, not NO COMPRESS

-- Original: no compression on BaseDate
ALTER TABLE afs.vessel_dropff_agg_30m ADD BaseDate NO COMPRESS;


-- ############################################################################
-- Rollback for afs.vessel_route
-- ############################################################################

-- Original: no compression on route_id
ALTER TABLE afs.vessel_route ADD route_id NO COMPRESS;

-- Original: no compression on from_location
ALTER TABLE afs.vessel_route ADD from_location NO COMPRESS;

-- Original: no compression on to_location
ALTER TABLE afs.vessel_route ADD to_location NO COMPRESS;


-- ############################################################################
-- Rollback for afs.vessel_movement
-- ############################################################################

-- Original: no compression on signal_cnt
ALTER TABLE afs.vessel_movement ADD signal_cnt NO COMPRESS;

-- Original: no compression on BaseDate
ALTER TABLE afs.vessel_movement ADD BaseDate NO COMPRESS;

-- Original: no compression on GROUP_BY_TIME
ALTER TABLE afs.vessel_movement ADD GROUP_BY_TIME NO COMPRESS;

-- Original: vesselname had COMPRESS (empty/null compress)
ALTER TABLE afs.vessel_movement ADD vesselname COMPRESS;
-- NOTE: Restoring to original empty COMPRESS, not NO COMPRESS
