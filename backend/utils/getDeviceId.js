/**
 * Extract deviceId from the request.
 * Prefers JWT-derived deviceId (set by authenticateJWT middleware)
 * over the x-device-id header.
 *
 * @param {import('express').Request} req
 * @returns {string|undefined}
 */
function getDeviceId(req) {
    return req.deviceId || req.headers['x-device-id'];
}

module.exports = { getDeviceId };
