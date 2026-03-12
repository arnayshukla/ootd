const admin = require('firebase-admin');

// Initialize Firebase Admin (requires FIREBASE_SERVICE_ACCOUNT in env)
try {
    if (process.env.FIREBASE_SERVICE_ACCOUNT) {
        const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
        admin.initializeApp({
            credential: admin.credential.cert(serviceAccount)
        });
        console.log('Firebase Admin initialized for App Check');
    } else {
        console.warn('⚠️ FIREBASE_SERVICE_ACCOUNT not provided in environment variables.');
    }
} catch (error) {
    console.error('Failed to initialize Firebase Admin:', error);
}

const verifyAppCheckToken = async (req, res, next) => {
    const appCheckToken = req.header('X-Firebase-AppCheck');
    const enforceAppCheck = process.env.ENFORCE_APP_CHECK === 'true';

    if (!appCheckToken) {
        if (enforceAppCheck) {
            return res.status(401).json({
                success: false,
                error: 'Unauthorized: Missing App Check token.',
                code: 'APP_CHECK_MISSING'
            });
        } else {
            console.log('App Check Token Missing - Allowed for Legacy App (Audit Mode)');
            return next();
        }
    }

    try {
        const appCheckClaims = await admin.appCheck().verifyToken(appCheckToken);
        // If verifyToken() succeeds, the request is valid.
        req.appCheckClaims = appCheckClaims;
        return next();
    } catch (err) {
        console.error('App Check Token verification failed:', err.message);
        if (enforceAppCheck) {
            return res.status(401).json({
                success: false,
                error: 'Unauthorized: Invalid App Check token.',
                code: 'APP_CHECK_INVALID'
            });
        } else {
            console.log('App Check Token Invalid - Allowed for Legacy App (Audit Mode)');
            return next();
        }
    }
};

module.exports = verifyAppCheckToken;
