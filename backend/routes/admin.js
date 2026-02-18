const express = require('express');
const router = express.Router();
const crypto = require('crypto');
const { updateGeoIPDatabase } = require('../utils/geoipUpdate');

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
 */
router.post('/update-geoip', async (req, res) => {
    // Respond immediately — update runs in background
    res.json({
        success: true,
        message: 'GeoIP database update started (runs in background)',
    });

    // Fire-and-forget
    updateGeoIPDatabase();
});

module.exports = router;
