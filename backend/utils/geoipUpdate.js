const { exec } = require('child_process');

/**
 * Update GeoIP database in the background (non-blocking).
 * Uses geoip-lite's built-in update script to download fresh MaxMind data.
 * Reloads the in-memory DB on success.
 *
 * @returns {Promise<{ success: boolean, message: string }>}
 */
function updateGeoIPDatabase() {
    return new Promise((resolve) => {
        console.log('[GeoIP] 🔄 Starting database update...');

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
                    console.error('[GeoIP] ❌ Database update failed:', error.message);
                    resolve({ success: false, message: error.message });
                    return;
                }

                // Reload the in-memory DB
                try {
                    const geoip = require('geoip-lite');
                    geoip.reloadDataSync();
                    console.log('[GeoIP] ✅ Database updated and reloaded successfully');

                    // Verification lookup
                    const testLookup = geoip.lookup('8.8.8.8');
                    if (testLookup) {
                        console.log(`[GeoIP] 🧪 Verification: 8.8.8.8 → ${testLookup.country}, ${testLookup.city || 'N/A'}`);
                    }

                    resolve({ success: true, message: 'Database updated and reloaded' });
                } catch (reloadErr) {
                    console.error('[GeoIP] ⚠️ DB updated but reload failed:', reloadErr.message);
                    resolve({ success: false, message: reloadErr.message });
                }
            }
        );
    });
}

module.exports = { updateGeoIPDatabase };
