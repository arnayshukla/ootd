const express = require('express');
const router = express.Router();
const crypto = require('crypto');

const ADMIN_SECRET = process.env.ADMIN_SECRET;

/**
 * Middleware: verify admin secret for all admin routes.
 * Uses timing-safe comparison to prevent timing attacks.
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
    if (!provided) {
        return res.status(403).json({
            success: false,
            error: 'Forbidden',
            code: 'INVALID_ADMIN_SECRET',
        });
    }

    // Timing-safe comparison to prevent timing attacks
    const expected = Buffer.from(ADMIN_SECRET, 'utf8');
    const actual = Buffer.from(provided, 'utf8');

    if (expected.length !== actual.length || !crypto.timingSafeEqual(expected, actual)) {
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
 * Triggers a GeoIP MaxMind database update (non-blocking).
 *
 * Requires ADMIN_SECRET header and optionally MAXMIND_LICENSE_KEY env var.
 */
router.post('/update-geoip', async (req, res) => {
    try {
        const { exec } = require('child_process');

        console.log('[Admin] Starting GeoIP database update...');

        // Non-blocking: exec runs in a child process, does NOT block event loop
        exec(
            'node node_modules/geoip-lite/scripts/updatedb.js',
            {
                cwd: process.cwd(),
                timeout: 180000, // 3 min timeout
                env: {
                    ...process.env,
                    ...(process.env.MAXMIND_LICENSE_KEY && {
                        LICENSE_KEY: process.env.MAXMIND_LICENSE_KEY,
                    }),
                },
            },
            (error, stdout, stderr) => {
                if (error) {
                    console.error('[Admin] GeoIP update failed:', error.message);
                    // Response already sent — just log
                    return;
                }

                // Reload the in-memory DB
                try {
                    const geoip = require('geoip-lite');
                    geoip.reloadDataSync();
                    console.log('[Admin] GeoIP database updated and reloaded successfully');
                } catch (reloadErr) {
                    console.error('[Admin] GeoIP reload failed:', reloadErr.message);
                }
            }
        );

        // Respond immediately — update continues in background
        res.json({
            success: true,
            message: 'GeoIP database update started (runs in background)',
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
