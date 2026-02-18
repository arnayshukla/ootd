const express = require('express');
const router = express.Router();
const User = require('../models/User');
const Otp = require('../models/Otp');
const WardrobeItem = require('../models/WardrobeItem');
const Outfit = require('../models/Outfit');
const { validate, schemas } = require('../middleware/validators');
const { signToken, verifyToken, JWT_REFRESH_WINDOW } = require('../middleware/jwt');

/**
 * POST /api/user/register
 * Register a new user with deviceId, optional email
 */
router.post('/register', validate(schemas.register), async (req, res) => {
    try {
        const { deviceId, email, profile, preferences, metadata } = req.body;

        // Generate token FIRST — if JWT_SECRET is missing, fail before persisting
        const token = signToken(deviceId);

        let user = await User.findOne({ deviceId });
        let isNew = false;

        if (user) {
            if (email) user.email = email;
            if (profile) user.profile = { ...user.profile, ...profile };
            if (preferences) user.preferences = { ...user.preferences, ...preferences };
            if (metadata) {
                if (metadata.appVersion) user.metadata.appVersion = metadata.appVersion;
                if (metadata.platform) user.metadata.platform = metadata.platform;
                user.metadata.lastSyncedAt = new Date();
            }

            if (req.geo) {
                user.lastGeo = req.geo;
            }

            user.lastActiveAt = new Date();
            await user.save();
            console.log(`[USER] Registered (existing): ${deviceId.substring(0, 8)}...${req.geo ? ` | Geo: ${req.geo.country}, ${req.geo.city || 'N/A'}` : ''}`);
        } else {
            isNew = true;
            const newMetadata = { lastSyncedAt: new Date() };
            if (metadata?.appVersion) newMetadata.appVersion = metadata.appVersion;
            if (metadata?.platform) newMetadata.platform = metadata.platform;

            user = new User({
                deviceId,
                email: email || undefined,
                profile: profile || {},
                preferences: preferences || {},
                metadata: newMetadata,
                lastGeo: req.geo || undefined,
                lastActiveAt: new Date(),
            });

            await user.save();
            console.log(`[USER] New user registered: ${deviceId.substring(0, 8)}...${req.geo ? ` | Geo saved: ${JSON.stringify(req.geo)}` : ' | No geo data'}`);
        }

        res.status(isNew ? 201 : 200).json({
            success: true,
            message: isNew ? 'User registered' : 'User updated',
            data: {
                deviceId: user.deviceId,
                email: user.email,
                token,
                isNew,
            },
        });

    } catch (error) {
        console.error('Error registering user:', error);

        // Handle duplicate key error
        if (error.code === 11000) {
            return res.status(409).json({
                success: false,
                error: 'User already exists',
                code: 'DUPLICATE_USER',
            });
        }

        res.status(500).json({
            success: false,
            error: 'Failed to register user',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/user/refresh-token
 * Refresh JWT (requires a valid, non-expired token)
 */
router.post('/refresh-token', async (req, res) => {
    try {
        const authHeader = req.headers['authorization'];
        if (!authHeader || !authHeader.startsWith('Bearer ')) {
            return res.status(401).json({
                success: false,
                error: 'Token required',
                code: 'MISSING_TOKEN',
            });
        }

        const token = authHeader.slice(7);
        let decoded;
        try {
            decoded = verifyToken(token);
        } catch (err) {
            if (err.name === 'TokenExpiredError') {
                let payload;
                try {
                    payload = JSON.parse(
                        Buffer.from(token.split('.')[1], 'base64').toString()
                    );
                } catch (_parseErr) {
                    return res.status(401).json({
                        success: false,
                        error: 'Malformed token',
                        code: 'INVALID_TOKEN',
                    });
                }
                const expiredAgo = Math.floor(Date.now() / 1000) - payload.exp;
                if (expiredAgo <= JWT_REFRESH_WINDOW) {
                    decoded = payload;
                } else {
                    return res.status(401).json({
                        success: false,
                        error: 'Token expired beyond refresh window',
                        code: 'TOKEN_EXPIRED',
                    });
                }
            } else {
                return res.status(401).json({
                    success: false,
                    error: 'Invalid token',
                    code: 'INVALID_TOKEN',
                });
            }
        }

        const user = await User.findOne({ deviceId: decoded.deviceId });
        if (!user) {
            return res.status(401).json({
                success: false,
                error: 'User not found',
                code: 'INVALID_TOKEN',
            });
        }

        const newToken = signToken(decoded.deviceId);
        user.lastActiveAt = new Date();
        await user.save();

        res.json({
            success: true,
            data: { token: newToken },
        });
    } catch (error) {
        console.error('Error refreshing token:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to refresh token',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * GET /api/user/:deviceId
 * Get user profile
 */
router.get('/:deviceId', async (req, res) => {
    try {
        const { deviceId } = req.params;

        // Authorization: ensure user can only access their own data
        if (req.deviceId && req.deviceId !== deviceId) {
            return res.status(403).json({
                success: false,
                error: 'Not authorized to access this user',
                code: 'FORBIDDEN',
            });
        }

        const user = await User.findOne({ deviceId });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'User not found',
                code: 'USER_NOT_FOUND',
            });
        }

        res.json({
            success: true,
            data: {
                deviceId: user.deviceId,
                email: user.email,
                profile: user.profile,
                preferences: user.preferences,
                stats: user.stats,
                metadata: {
                    appVersion: user.metadata.appVersion,
                    platform: user.metadata.platform,
                    lastSyncedAt: user.metadata.lastSyncedAt,
                },
                createdAt: user.createdAt,
                updatedAt: user.updatedAt,
            },
        });

    } catch (error) {
        console.error('Error fetching user:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to fetch user',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * PUT /api/user/:deviceId
 * Update user profile
 */
router.put('/:deviceId', validate(schemas.updateUser), async (req, res) => {
    try {
        const { deviceId } = req.params;

        // Authorization: ensure user can only update their own data
        if (req.deviceId && req.deviceId !== deviceId) {
            return res.status(403).json({
                success: false,
                error: 'Not authorized to update this user',
                code: 'FORBIDDEN',
            });
        }

        const { email, profile, preferences, metadata } = req.body;

        const user = await User.findOne({ deviceId });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'User not found',
                code: 'USER_NOT_FOUND',
            });
        }

        if (email !== undefined) user.email = email || undefined;
        if (profile) user.profile = { ...user.profile, ...profile };
        if (preferences) user.preferences = { ...user.preferences, ...preferences };
        if (metadata) {
            user.metadata = {
                ...user.metadata,
                ...metadata,
                lastSyncedAt: new Date(),
            };
        }
        if (req.geo) {
            user.lastGeo = req.geo;
        }

        await user.save();

        console.log(`[USER] Updated: ${deviceId.substring(0, 8)}...${req.geo ? ` | Geo updated: ${req.geo.country}, ${req.geo.city || 'N/A'}` : ''}`);

        res.json({
            success: true,
            message: 'User updated',
            data: {
                deviceId: user.deviceId,
                email: user.email,
            },
        });

    } catch (error) {
        console.error('Error updating user:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to update user',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/user/recover
 * Recover account by email -- requires prior OTP verification
 * Body: { email }
 * 
 * Flow: client calls /api/otp/send (purpose: recover) -> user gets code ->
 *       client calls /api/otp/verify -> on success, client calls this endpoint
 */
router.post('/recover', validate(schemas.recover), async (req, res) => {
    try {
        const { email } = req.body;

        const verifiedOtp = await Otp.findOne({
            email: email.toLowerCase(),
            purpose: 'recover',
            verified: true,
            expiresAt: { $gt: new Date() }, // Application-level check — TTL cleanup has ~60s lag
        });

        if (!verifiedOtp) {
            return res.status(403).json({
                success: false,
                error: 'Email not verified. Please verify with OTP first.',
                code: 'OTP_NOT_VERIFIED',
            });
        }

        const user = await User.findOne({ email: email.toLowerCase() });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'No account found with this email',
                code: 'EMAIL_NOT_FOUND',
            });
        }

        await verifiedOtp.deleteOne();

        const token = signToken(user.deviceId);

        console.log(`[USER] Recovery completed for: ${email}`);

        res.json({
            success: true,
            message: 'Account recovered',
            data: {
                deviceId: user.deviceId,
                email: user.email,
                token,
                profile: {
                    name: user.profile.name,
                },
            },
        });

    } catch (error) {
        console.error('Error recovering user:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to recover account',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * DELETE /api/user/:deviceId
 * Delete user and all their data
 */
router.delete('/:deviceId', async (req, res) => {
    try {
        const { deviceId } = req.params;

        // Authorization: ensure user can only delete their own data
        if (req.deviceId && req.deviceId !== deviceId) {
            return res.status(403).json({
                success: false,
                error: 'Not authorized to delete this user',
                code: 'FORBIDDEN',
            });
        }

        const user = await User.findOneAndDelete({ deviceId });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'User not found',
                code: 'USER_NOT_FOUND',
            });
        }

        // Cascade delete: remove all user data
        const deleteOps = [
            WardrobeItem.deleteMany({ deviceId }),
            Outfit.deleteMany({ deviceId }),
        ];
        // Only delete OTPs if user had an email (email is optional)
        if (user.email) {
            deleteOps.push(Otp.deleteMany({ email: user.email }));
        }
        const [wardrobeResult, outfitResult] = await Promise.all(deleteOps);

        console.log(`[USER] User deleted: ${deviceId.substring(0, 8)}... | Cleaned up: ${wardrobeResult.deletedCount} items, ${outfitResult.deletedCount} outfits`);

        res.json({
            success: true,
            message: 'User deleted',
        });

    } catch (error) {
        console.error('Error deleting user:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to delete user',
            code: 'INTERNAL_ERROR',
        });
    }
});

module.exports = router;
