const { S3Client } = require('@aws-sdk/client-s3');

/**
 * Cloudflare R2 client configuration
 * R2 is S3-compatible, so we use the AWS SDK
 */

const getR2Client = () => {
    const accountId = process.env.R2_ACCOUNT_ID;
    const accessKeyId = process.env.R2_ACCESS_KEY_ID;
    const secretAccessKey = process.env.R2_SECRET_ACCESS_KEY;

    if (!accountId || !accessKeyId || !secretAccessKey) {
        console.warn('⚠️  R2 credentials not configured - image backup disabled');
        return null;
    }

    const client = new S3Client({
        region: 'auto',
        endpoint: `https://${accountId}.r2.cloudflarestorage.com`,
        credentials: {
            accessKeyId,
            secretAccessKey,
        },
    });

    console.log('✅ R2 client configured');
    return client;
};

const getBucketName = () => process.env.R2_BUCKET_NAME || 'ootd-images';

const isR2Configured = () => {
    return !!(
        process.env.R2_ACCOUNT_ID &&
        process.env.R2_ACCESS_KEY_ID &&
        process.env.R2_SECRET_ACCESS_KEY &&
        process.env.R2_BUCKET_NAME
    );
};

module.exports = {
    getR2Client,
    getBucketName,
    isR2Configured,
};
