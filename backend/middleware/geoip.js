const geoip = require('geoip-lite');

/**
 * Check if an IP is private/local (RFC 1918 + loopback).
 * Covers: 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 127.0.0.0/8,
 *         ::1, ::ffff:127.x.x.x, fc00::/7 (IPv6 ULA)
 */
function isPrivateIP(ip) {
    if (!ip) return true;

    // Strip IPv6-mapped IPv4 prefix (e.g. ::ffff:10.0.0.1 → 10.0.0.1)
    let normalized = ip;
    if (normalized.startsWith('::ffff:')) {
        normalized = normalized.slice(7);
    }

    if (normalized === '127.0.0.1' || normalized === '::1') return true;
    if (normalized.startsWith('10.') || normalized.startsWith('192.168.')) return true;
    if (normalized.startsWith('fc') || normalized.startsWith('fd')) return true; // IPv6 ULA

    // 172.16.0.0 - 172.31.255.255 (172.16/12)
    if (normalized.startsWith('172.')) {
        const second = parseInt(normalized.split('.')[1], 10);
        if (second >= 16 && second <= 31) return true;
    }

    return false;
}

const resolveGeoIP = (req, res, next) => {
    const forwarded = req.headers['x-forwarded-for'];
    const ip = forwarded
        ? forwarded.split(',')[0].trim()
        : req.connection?.remoteAddress || req.socket?.remoteAddress;

    let geo = null;

    if (!isPrivateIP(ip)) {
        const lookup = geoip.lookup(ip);
        if (lookup) {
            geo = {
                country: lookup.country,
                city: lookup.city || undefined,
                timezone: lookup.timezone || undefined,
                region: lookup.region || undefined,
                ll: lookup.ll || undefined,
            };
            // Log only on state-changing requests (not GET) to reduce noise
            if (req.method !== 'GET') {
                console.log(`[GeoIP] ${req.method} ${req.path} | IP: ${ip} → ${geo.country}, ${geo.city || 'N/A'} (${geo.timezone || 'N/A'})`);
            }
        } else if (req.method !== 'GET') {
            // Only log failed lookups on mutating requests to avoid noise
            console.log(`[GeoIP] ${req.method} ${req.path} | IP: ${ip} → No geo data found`);
        }
    }

    req.geo = geo;
    next();
};

module.exports = resolveGeoIP;
