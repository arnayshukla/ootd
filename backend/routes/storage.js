const express = require('express');
const router = express.Router();
const { PutObjectCommand, GetObjectCommand, DeleteObjectCommand, ListObjectsV2Command } = require('@aws-sdk/client-s3');
const { getSignedUrl } = require('@aws-sdk/s3-request-presigner');
const { getR2Client, getBucketName, isR2Configured } = require('../config/r2');

function getDeviceId(req) {
    return req.deviceId || req.headers['x-device-id'];
}

// Signed URL expiration times
const UPLOAD_URL_EXPIRY = 60 * 10; // 10 minutes for upload
const DOWNLOAD_URL_EXPIRY = 60 * 60 * 24; // 24 hours for download

/**
 * GET /api/storage/status
 * Check if R2 storage is configured
 */
router.get('/status', (req, res) => {
    res.json({
        success: true,
        data: {
            configured: isR2Configured(),
            bucket: isR2Configured() ? getBucketName() : null,
        },
    });
});

/**
 * POST /api/storage/upload-url
 * Generate a presigned URL for uploading an image
 * 
 * Body: { itemId: string, contentType?: string }
 */
router.post('/upload-url', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        if (!isR2Configured()) {
            return res.status(503).json({
                success: false,
                error: 'Image storage not configured',
                code: 'STORAGE_NOT_CONFIGURED',
            });
        }

        const { itemId, contentType = 'image/jpeg' } = req.body;

        if (!itemId) {
            return res.status(400).json({
                success: false,
                error: 'Item ID required',
                code: 'MISSING_ITEM_ID',
            });
        }

        const r2Client = getR2Client();
        const bucket = getBucketName();
        const key = `${deviceId}/${itemId}.jpg`;

        const command = new PutObjectCommand({
            Bucket: bucket,
            Key: key,
            ContentType: contentType,
        });

        const uploadUrl = await getSignedUrl(r2Client, command, {
            expiresIn: UPLOAD_URL_EXPIRY,
        });

        console.log(`[STORAGE] Upload URL generated: ${key}`);

        res.json({
            success: true,
            data: {
                uploadUrl,
                key,
                expiresIn: UPLOAD_URL_EXPIRY,
            },
        });

    } catch (error) {
        console.error('Error generating upload URL:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to generate upload URL',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/storage/download-url
 * Generate a presigned URL for downloading an image
 * 
 * Body: { itemId: string }
 */
router.post('/download-url', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        if (!isR2Configured()) {
            return res.status(503).json({
                success: false,
                error: 'Image storage not configured',
                code: 'STORAGE_NOT_CONFIGURED',
            });
        }

        const { itemId } = req.body;

        if (!itemId) {
            return res.status(400).json({
                success: false,
                error: 'Item ID required',
                code: 'MISSING_ITEM_ID',
            });
        }

        const r2Client = getR2Client();
        const bucket = getBucketName();
        const key = `${deviceId}/${itemId}.jpg`;

        const command = new GetObjectCommand({
            Bucket: bucket,
            Key: key,
        });

        const downloadUrl = await getSignedUrl(r2Client, command, {
            expiresIn: DOWNLOAD_URL_EXPIRY,
        });

        res.json({
            success: true,
            data: {
                downloadUrl,
                key,
                expiresIn: DOWNLOAD_URL_EXPIRY,
            },
        });

    } catch (error) {
        console.error('Error generating download URL:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to generate download URL',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/storage/download-urls
 * Generate presigned URLs for multiple images (batch)
 * 
 * Body: { itemIds: string[] }
 */
router.post('/download-urls', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        if (!isR2Configured()) {
            return res.status(503).json({
                success: false,
                error: 'Image storage not configured',
                code: 'STORAGE_NOT_CONFIGURED',
            });
        }

        const { itemIds } = req.body;

        if (!itemIds || !Array.isArray(itemIds) || itemIds.length === 0) {
            return res.status(400).json({
                success: false,
                error: 'Item IDs array required',
                code: 'MISSING_ITEM_IDS',
            });
        }

        const r2Client = getR2Client();
        const bucket = getBucketName();

        const urls = await Promise.all(
            itemIds.map(async (itemId) => {
                const key = `${deviceId}/${itemId}.jpg`;
                const command = new GetObjectCommand({
                    Bucket: bucket,
                    Key: key,
                });
                
                try {
                    const downloadUrl = await getSignedUrl(r2Client, command, {
                        expiresIn: DOWNLOAD_URL_EXPIRY,
                    });
                    return { itemId, downloadUrl, key };
                } catch (err) {
                    return { itemId, error: 'Failed to generate URL' };
                }
            })
        );

        res.json({
            success: true,
            data: {
                urls,
                expiresIn: DOWNLOAD_URL_EXPIRY,
            },
        });

    } catch (error) {
        console.error('Error generating download URLs:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to generate download URLs',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * DELETE /api/storage/:itemId
 * Delete an image from storage
 */
router.delete('/:itemId', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        const { itemId } = req.params;
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        if (!isR2Configured()) {
            return res.status(503).json({
                success: false,
                error: 'Image storage not configured',
                code: 'STORAGE_NOT_CONFIGURED',
            });
        }

        const r2Client = getR2Client();
        const bucket = getBucketName();
        const key = `${deviceId}/${itemId}.jpg`;

        const command = new DeleteObjectCommand({
            Bucket: bucket,
            Key: key,
        });

        await r2Client.send(command);

        console.log(`[STORAGE] Image deleted: ${key}`);

        res.json({
            success: true,
            message: 'Image deleted',
        });

    } catch (error) {
        console.error('Error deleting image:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to delete image',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * GET /api/storage/list
 * List all images for a user (for recovery)
 */
router.get('/list', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        if (!isR2Configured()) {
            return res.status(503).json({
                success: false,
                error: 'Image storage not configured',
                code: 'STORAGE_NOT_CONFIGURED',
            });
        }

        const r2Client = getR2Client();
        const bucket = getBucketName();

        const command = new ListObjectsV2Command({
            Bucket: bucket,
            Prefix: `${deviceId}/`,
        });

        const response = await r2Client.send(command);
        
        const images = (response.Contents || []).map(obj => ({
            key: obj.Key,
            itemId: obj.Key.replace(`${deviceId}/`, '').replace('.jpg', ''),
            size: obj.Size,
            lastModified: obj.LastModified,
        }));

        res.json({
            success: true,
            data: {
                count: images.length,
                images,
            },
        });

    } catch (error) {
        console.error('Error listing images:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to list images',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * DELETE /api/storage/all
 * Delete all images for a user (account deletion)
 */
router.delete('/all', async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        if (!isR2Configured()) {
            return res.status(503).json({
                success: false,
                error: 'Image storage not configured',
                code: 'STORAGE_NOT_CONFIGURED',
            });
        }

        const r2Client = getR2Client();
        const bucket = getBucketName();

        // First, list all objects
        const listCommand = new ListObjectsV2Command({
            Bucket: bucket,
            Prefix: `${deviceId}/`,
        });

        const listResponse = await r2Client.send(listCommand);
        const objects = listResponse.Contents || [];

        if (objects.length === 0) {
            return res.json({
                success: true,
                message: 'No images to delete',
                data: { deleted: 0 },
            });
        }

        // Delete each object
        let deleted = 0;
        for (const obj of objects) {
            try {
                const deleteCommand = new DeleteObjectCommand({
                    Bucket: bucket,
                    Key: obj.Key,
                });
                await r2Client.send(deleteCommand);
                deleted++;
            } catch (err) {
                console.error(`Failed to delete ${obj.Key}:`, err);
            }
        }

        console.log(`[STORAGE] Deleted ${deleted} images for ${deviceId.substring(0, 8)}...`);

        res.json({
            success: true,
            message: 'Images deleted',
            data: { deleted },
        });

    } catch (error) {
        console.error('Error deleting all images:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to delete images',
            code: 'INTERNAL_ERROR',
        });
    }
});

module.exports = router;
