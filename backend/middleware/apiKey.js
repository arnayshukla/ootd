/**
 * API Key validation middleware
 * 
 * The app must include an API key in the x-api-key header.
 * This prevents unauthorized access to the API.
 */

const validateApiKey = (req, res, next) => {
    const apiKey = req.headers['x-api-key'];
    const expectedKey = process.env.API_KEY;

    // Skip validation if no API key is configured (development mode)
    if (!expectedKey) {
        console.warn('⚠️  API_KEY not set - running in development mode without API key validation');
        return next();
    }

    if (!apiKey) {
        return res.status(401).json({
            success: false,
            error: 'API key required',
            code: 'MISSING_API_KEY',
        });
    }

    if (apiKey !== expectedKey) {
        return res.status(403).json({
            success: false,
            error: 'Invalid API key',
            code: 'INVALID_API_KEY',
        });
    }

    next();
};

module.exports = validateApiKey;
