const express = require('express');
const router = express.Router();
const User = require('../models/User');
const { validate, schemas } = require('../middleware/validators');

/**
 * POST /api/user/register
 * Register a new user with deviceId, optional email
 */
router.post('/register', validate(schemas.register), async (req, res) => {
    try {
        const { deviceId, email, profile, preferences, metadata } = req.body;

        // Check if user already exists
        let user = await User.findOne({ deviceId });

        if (user) {
            // User exists - update their info and return
            if (email) user.email = email;
            if (profile) user.profile = { ...user.profile, ...profile };
            if (preferences) user.preferences = { ...user.preferences, ...preferences };
            if (metadata) {
                // Only update specific metadata fields, not cfHeaders
                if (metadata.appVersion) user.metadata.appVersion = metadata.appVersion;
                if (metadata.platform) user.metadata.platform = metadata.platform;
                user.metadata.lastSyncedAt = new Date();
            }

            // Capture Cloudflare headers if available (Railway doesn't pass these by default)
            const cfCountry = req.headers['cf-ipcountry'];
            const cfCity = req.headers['cf-ipcity'];
            const cfTimezone = req.headers['cf-timezone'];
            if (cfCountry && cfCity) {
                user.metadata.cfHeaders = {
                    country: cfCountry,
                    city: cfCity,
                    timezone: cfTimezone || undefined,
                };
            }

            await user.save();

            return res.json({
                success: true,
                message: 'User updated',
                data: {
                    deviceId: user.deviceId,
                    email: user.email,
                    isNew: false,
                },
            });
        }

        // Create new user
        const newMetadata = {
            lastSyncedAt: new Date(),
        };
        if (metadata?.appVersion) newMetadata.appVersion = metadata.appVersion;
        if (metadata?.platform) newMetadata.platform = metadata.platform;
        
        // Capture Cloudflare headers if available
        const cfCountry = req.headers['cf-ipcountry'];
        const cfCity = req.headers['cf-ipcity'];
        const cfTimezone = req.headers['cf-timezone'];
        if (cfCountry && cfCity) {
            newMetadata.cfHeaders = {
                country: cfCountry,
                city: cfCity,
                timezone: cfTimezone || undefined,
            };
        }

        user = new User({
            deviceId,
            email: email || undefined,
            profile: profile || {},
            preferences: preferences || {},
            metadata: newMetadata,
        });

        await user.save();

        console.log(`[USER] New user registered: ${deviceId.substring(0, 8)}...`);

        res.status(201).json({
            success: true,
            message: 'User registered',
            data: {
                deviceId: user.deviceId,
                email: user.email,
                isNew: true,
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
 * GET /api/user/:deviceId
 * Get user profile
 */
router.get('/:deviceId', async (req, res) => {
    try {
        const { deviceId } = req.params;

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
        const { email, profile, preferences, metadata } = req.body;

        const user = await User.findOne({ deviceId });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'User not found',
                code: 'USER_NOT_FOUND',
            });
        }

        // Update fields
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

        await user.save();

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
 * Recover deviceId by email
 */
router.post('/recover', validate(schemas.recover), async (req, res) => {
    try {
        const { email } = req.body;

        const user = await User.findOne({ email: email.toLowerCase() });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'No account found with this email',
                code: 'EMAIL_NOT_FOUND',
            });
        }

        console.log(`[USER] Recovery request for: ${email}`);

        res.json({
            success: true,
            message: 'Account found',
            data: {
                deviceId: user.deviceId,
                email: user.email,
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

        const user = await User.findOneAndDelete({ deviceId });

        if (!user) {
            return res.status(404).json({
                success: false,
                error: 'User not found',
                code: 'USER_NOT_FOUND',
            });
        }

        // Note: Wardrobe items and outfits should also be deleted
        // This will be handled by the wardrobe and outfit routes
        // or we can add cascade delete here

        console.log(`[USER] User deleted: ${deviceId.substring(0, 8)}...`);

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
