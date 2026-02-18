const express = require('express');
const router = express.Router();
const WardrobeItem = require('../models/WardrobeItem');
const User = require('../models/User');
const { validate, schemas } = require('../middleware/validators');

function getDeviceId(req) {
    return req.deviceId || req.headers['x-device-id'];
}

/**
 * POST /api/wardrobe/sync
 * Bulk upsert wardrobe items (fire-and-forget from app)
 */
router.post('/sync', validate(schemas.wardrobeSync), async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required in x-device-id header',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const { items } = req.body;
        
        if (!items || items.length === 0) {
            return res.json({
                success: true,
                message: 'No items to sync',
                data: { synced: 0, created: 0, updated: 0, deleted: 0 },
            });
        }

        let created = 0;
        let updated = 0;
        let deleted = 0;

        // Process each item
        for (const item of items) {
            const existingItem = await WardrobeItem.findOne({ 
                deviceId, 
                localId: item.localId 
            });

            if (item.isDeleted) {
                // Soft delete
                if (existingItem) {
                    existingItem.isDeleted = true;
                    existingItem.deletedAt = new Date();
                    await existingItem.save();
                    deleted++;
                }
            } else if (existingItem) {
                // Update existing item
                Object.assign(existingItem, {
                    ...item,
                    deviceId, // Ensure deviceId is not changed
                    syncedAt: new Date(),
                });
                await existingItem.save();
                updated++;
            } else {
                // Create new item
                const newItem = new WardrobeItem({
                    ...item,
                    deviceId,
                    syncedAt: new Date(),
                });
                await newItem.save();
                created++;
            }
        }

        console.log(`[WARDROBE] Sync for ${deviceId.substring(0, 8)}...: ${created} created, ${updated} updated, ${deleted} deleted`);

        // Update user stats asynchronously
        User.findOne({ deviceId }).then(async (user) => {
            if (!user) return;
            const allItems = await WardrobeItem.find({ deviceId, isDeleted: { $ne: true } });
            const breakdown = {};
            for (const item of allItems) {
                breakdown[item.category] = (breakdown[item.category] || 0) + 1;
            }
            user.stats.itemCount = allItems.length;
            user.stats.categoryBreakdown = breakdown;
            await user.save();
        }).catch(err => console.error('Stats update error:', err));

        res.json({
            success: true,
            message: 'Sync complete',
            data: {
                synced: items.length,
                created,
                updated,
                deleted,
            },
        });

    } catch (error) {
        console.error('Error syncing wardrobe:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to sync wardrobe',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * GET /api/wardrobe
 * Get all wardrobe items for a user
 */
router.get('/', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const items = await WardrobeItem.find({ 
            deviceId, 
            isDeleted: { $ne: true } 
        }).sort({ createdAt: -1 });

        res.json({
            success: true,
            data: {
                count: items.length,
                items,
            },
        });

    } catch (error) {
        console.error('Error fetching wardrobe:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to fetch wardrobe',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/wardrobe/item
 * Create a single wardrobe item
 */
router.post('/item', validate(schemas.wardrobeItem), async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const item = new WardrobeItem({
            ...req.body,
            deviceId,
        });

        await item.save();

        res.status(201).json({
            success: true,
            message: 'Item created',
            data: { localId: item.localId },
        });

    } catch (error) {
        console.error('Error creating item:', error);
        
        if (error.code === 11000) {
            return res.status(409).json({
                success: false,
                error: 'Item already exists',
                code: 'DUPLICATE_ITEM',
            });
        }

        res.status(500).json({
            success: false,
            error: 'Failed to create item',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * PUT /api/wardrobe/item/:localId
 * Update a single wardrobe item
 */
router.put('/item/:localId', validate(schemas.wardrobeItem), async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        const { localId } = req.params;
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const item = await WardrobeItem.findOne({ deviceId, localId });

        if (!item) {
            return res.status(404).json({
                success: false,
                error: 'Item not found',
                code: 'ITEM_NOT_FOUND',
            });
        }

        Object.assign(item, {
            ...req.body,
            deviceId, // Ensure deviceId is not changed
            localId, // Ensure localId is not changed
        });

        await item.save();

        res.json({
            success: true,
            message: 'Item updated',
        });

    } catch (error) {
        console.error('Error updating item:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to update item',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * DELETE /api/wardrobe/item/:localId
 * Delete a wardrobe item (soft delete)
 */
router.delete('/item/:localId', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        const { localId } = req.params;
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const item = await WardrobeItem.findOne({ deviceId, localId });

        if (!item) {
            return res.status(404).json({
                success: false,
                error: 'Item not found',
                code: 'ITEM_NOT_FOUND',
            });
        }

        // Soft delete
        item.isDeleted = true;
        item.deletedAt = new Date();
        await item.save();

        res.json({
            success: true,
            message: 'Item deleted',
        });

    } catch (error) {
        console.error('Error deleting item:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to delete item',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * GET /api/wardrobe/categories
 * Get category counts for the user's wardrobe (for "lock item" feature)
 */
router.get('/categories', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const categories = await WardrobeItem.aggregate([
            { $match: { deviceId, isDeleted: { $ne: true } } },
            { $group: { _id: '$category', count: { $sum: 1 } } },
            { $sort: { count: -1 } },
        ]);

        res.json({
            success: true,
            data: {
                categories: categories.map(c => ({
                    category: c._id,
                    count: c.count,
                })),
            },
        });

    } catch (error) {
        console.error('Error fetching categories:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to fetch categories',
            code: 'INTERNAL_ERROR',
        });
    }
});

module.exports = router;
