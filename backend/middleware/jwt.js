const jwt = require('jsonwebtoken');
const User = require('../models/User');

const JWT_SECRET = process.env.JWT_SECRET;
const JWT_EXPIRY = '30d';
const JWT_REFRESH_WINDOW = 7 * 24 * 60 * 60; // 7 days in seconds

function signToken(deviceId) {
    if (!JWT_SECRET) {
        throw new Error('JWT_SECRET not configured');
    }
    return jwt.sign({ deviceId }, JWT_SECRET, { expiresIn: JWT_EXPIRY });
}

function verifyToken(token) {
    if (!JWT_SECRET) {
        throw new Error('JWT_SECRET not configured');
    }
    return jwt.verify(token, JWT_SECRET);
}

const authenticateJWT = async (req, res, next) => {
    if (!JWT_SECRET) {
        console.warn('JWT_SECRET not set -- running in development mode without JWT validation');
        return next();
    }

    const authHeader = req.headers['authorization'];
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
        return res.status(401).json({
            success: false,
            error: 'Authentication required',
            code: 'MISSING_TOKEN',
        });
    }

    const token = authHeader.slice(7);

    try {
        const decoded = verifyToken(token);
        req.deviceId = decoded.deviceId;

        // Single atomic query: verify user exists + update lastActiveAt
        // Uses findOneAndUpdate to bypass pre-save hook (which overwrites updatedAt)
        const user = await User.findOneAndUpdate(
            { deviceId: decoded.deviceId },
            { $set: { lastActiveAt: new Date() } },
            { projection: { _id: 1 } } // minimal — no route uses req.user
        );
        if (!user) {
            return res.status(401).json({
                success: false,
                error: 'User not found',
                code: 'INVALID_TOKEN',
            });
        }

        next();
    } catch (err) {
        if (err.name === 'TokenExpiredError') {
            return res.status(401).json({
                success: false,
                error: 'Token expired',
                code: 'TOKEN_EXPIRED',
            });
        }
        if (err.name === 'JsonWebTokenError' || err.name === 'NotBeforeError') {
            return res.status(401).json({
                success: false,
                error: 'Invalid token',
                code: 'INVALID_TOKEN',
            });
        }
        // DB or other unexpected errors — don't tell client their token is bad
        console.error('[JWT] Unexpected error during authentication:', err.message);
        return res.status(503).json({
            success: false,
            error: 'Authentication service temporarily unavailable',
            code: 'SERVER_ERROR',
        });
    }
};

module.exports = {
    signToken,
    verifyToken,
    authenticateJWT,
    JWT_REFRESH_WINDOW,
};
