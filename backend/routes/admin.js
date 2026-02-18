const express = require('express');
const router = express.Router();

const ADMIN_SECRET = process.env.ADMIN_SECRET;

/**
 * Middleware: verify admin secret for all admin routes
 */
router.use((req, res, next) => {
    if (!ADMIN_SECRET) {
        return res.status(503).json({
            success: false,
            error: 'Admin routes not configured',
            code: 'ADMIN_NOT_CONFIGURED',
        });
    }

    const provided = req.headers['x-admin-secret'];
    if (!provided || provided !== ADMIN_SECRET) {
        return res.status(403).json({
            success: false,
            error: 'Forbidden',
            code: 'INVALID_ADMIN_SECRET',
        });
    }

    next();
});

/**
 * POST /api/admin/update-geoip
 * Triggers a GeoIP MaxMind database update.
 * The geoip-lite package ships a bundled DB that gets stale over time.
 * This endpoint triggers a fresh download from MaxMind.
 *
 * Requires ADMIN_SECRET header and optionally MAXMIND_LICENSE_KEY env var.
 */
router.post('/update-geoip', async (req, res) => {
    try {
        // geoip-lite uses a child process to update, so we shell out to the update script
        const { execSync } = require('child_process');

        console.log('[Admin] Starting GeoIP database update...');

        // The geoip-lite package provides an update script
        // MAXMIND_LICENSE_KEY env var is optional but recommended for direct MaxMind downloads
        const result = execSync(
            'node node_modules/geoip-lite/scripts/updatedb.js',
            {
                cwd: process.cwd(),
                timeout: 120000, // 2 min timeout
                encoding: 'utf8',
                env: {
                    ...process.env,
                    // Pass license key if available
                    ...(process.env.MAXMIND_LICENSE_KEY && {
                        LICENSE_KEY: process.env.MAXMIND_LICENSE_KEY,
                    }),
                },
            }
        );

        // Reload the geoip-lite module to pick up new data
        // geoip-lite caches data in memory, so we need to tell it to reload
        const geoip = require('geoip-lite');
        geoip.reloadDataSync();

        console.log('[Admin] GeoIP database updated successfully');

        res.json({
            success: true,
            message: 'GeoIP database updated and reloaded',
            output: result.substring(0, 500), // Truncate long output
        });
    } catch (error) {
        console.error('[Admin] GeoIP update failed:', error.message);
        res.status(500).json({
            success: false,
            error: 'GeoIP update failed',
            details: error.message,
            code: 'GEOIP_UPDATE_FAILED',
        });
    }
});

module.exports = router;
