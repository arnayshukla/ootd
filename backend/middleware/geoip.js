const geoip = require('geoip-lite');

const resolveGeoIP = (req, res, next) => {
    const forwarded = req.headers['x-forwarded-for'];
    const ip = forwarded
        ? forwarded.split(',')[0].trim()
        : req.connection?.remoteAddress || req.socket?.remoteAddress;

    let geo = null;

    if (ip && ip !== '127.0.0.1' && ip !== '::1' && !ip.startsWith('192.168.') && !ip.startsWith('10.')) {
        const lookup = geoip.lookup(ip);
        if (lookup) {
            geo = {
                country: lookup.country,
                city: lookup.city || undefined,
                timezone: lookup.timezone || undefined,
                region: lookup.region || undefined,
                ll: lookup.ll || undefined,
            };
        }
    }

    req.geo = geo;
    next();
};

module.exports = resolveGeoIP;
