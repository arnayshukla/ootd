const express = require('express');
const cors = require('cors');
const rateLimit = require('express-rate-limit');
require('dotenv').config();

const connectDB = require('./config/database');
const validateApiKey = require('./middleware/apiKey');
const { authenticateJWT } = require('./middleware/jwt');
const resolveGeoIP = require('./middleware/geoip');

// Route imports
const userRoutes = require('./routes/user');
const wardrobeRoutes = require('./routes/wardrobe');
const outfitRoutes = require('./routes/outfit');
const storageRoutes = require('./routes/storage');
const otpRoutes = require('./routes/otp');
const adminRoutes = require('./routes/admin');
const { isR2Configured } = require('./config/r2');

const app = express();
const PORT = process.env.PORT || 3000;

// Trust proxy - Railway runs behind a load balancer
// This is required for express-rate-limit to work correctly
app.set('trust proxy', 1);

// ==================== Middleware ====================

// CORS configuration
app.use(cors({
    origin: '*', // Allow all origins for mobile app
    methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'x-api-key', 'x-device-id', 'x-admin-secret', 'Authorization'],
}));

// Body parser with size limit
app.use(express.json({ limit: '10mb' }));

// Request logging (development)
if (process.env.NODE_ENV !== 'production') {
    app.use((req, res, next) => {
        console.log(`${new Date().toISOString()} | ${req.method} ${req.path}`);
        next();
    });
}

// Rate limiting - different limits for different routes
const generalLimiter = rateLimit({
    windowMs: 15 * 60 * 1000, // 15 minutes
    max: 100,
    message: { success: false, error: 'Too many requests', code: 'RATE_LIMIT' },
    standardHeaders: true,
    legacyHeaders: false,
});

const aiLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    max: 30, // Stricter for AI endpoints
    message: { success: false, error: 'Too many AI requests', code: 'AI_RATE_LIMIT' },
});

// ==================== Health Check (no auth) ====================

app.get('/', (req, res) => {
    res.json({
        status: 'ok',
        service: 'OOTD Backend',
        version: '2.0.0',
        features: [
            'User sync',
            'Wardrobe management',
            'AI outfit generation',
            'Cloud backup',
        ],
    });
});

app.get('/health', (req, res) => {
    res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

// ==================== GeoIP (all requests) ====================
app.use(resolveGeoIP);

// ==================== Public Routes (no JWT) ====================

// OTP routes: public, API key protected
app.use('/api/otp', validateApiKey, generalLimiter, otpRoutes);

// Admin routes: no JWT, protected by ADMIN_SECRET header
app.use('/api/admin', adminRoutes);

// Public user routes: specific POST endpoints that need to work before JWT is obtained.
// We apply path-specific middleware inline rather than mounting the router at sub-paths
// (which would break path-stripping for Express Router).
app.post('/api/user/register', validateApiKey, generalLimiter, (req, res, next) => {
    // Forward to the user router with the correct path
    req.url = '/register';
    userRoutes(req, res, next);
});

app.post('/api/user/refresh-token', generalLimiter, (req, res, next) => {
    req.url = '/refresh-token';
    userRoutes(req, res, next);
});

app.post('/api/user/recover', validateApiKey, generalLimiter, (req, res, next) => {
    req.url = '/recover';
    userRoutes(req, res, next);
});

// ==================== Protected Routes (JWT required) ====================

app.use('/api', authenticateJWT, generalLimiter);

// User profile routes (GET, PUT, DELETE -- requires JWT)
app.use('/api/user', userRoutes);

// Wardrobe routes
app.use('/api/wardrobe', wardrobeRoutes);

// Outfit routes — apply stricter AI rate limit on /generate BEFORE mounting router
// (aiLimiter must run first; the router handles and responds, so middleware
//  mounted after the router is unreachable)
app.use('/api/outfits/generate', aiLimiter);
app.use('/api/outfits', outfitRoutes);

// Storage routes (R2 image backup)
app.use('/api/storage', storageRoutes);

// ==================== Error Handlers ====================

// 404 handler
app.use((req, res) => {
    res.status(404).json({
        success: false,
        error: 'Not found',
        code: 'NOT_FOUND',
    });
});

// Global error handler
app.use((err, req, res, next) => {
    console.error('Unhandled error:', err);
    res.status(500).json({
        success: false,
        error: 'Internal server error',
        code: 'INTERNAL_ERROR',
    });
});

// ==================== Server Startup ====================

const startServer = async () => {
    try {
        // Connect to MongoDB
        await connectDB();

        // Start Express server
        app.listen(PORT, () => {
            console.log('');
            console.log('==========================================');
            console.log(`  OOTD Backend v2.0.0`);
            console.log('==========================================');
            console.log(`  🚀 Server running on port ${PORT}`);
            console.log(`  📍 Health: http://localhost:${PORT}/health`);
            console.log('');
            console.log('  API Endpoints:');
            console.log('  ├─ POST /api/user/register (API key)');
            console.log('  ├─ POST /api/user/refresh-token');
            console.log('  ├─ GET  /api/user/:deviceId');
            console.log('  ├─ PUT  /api/user/:deviceId');
            console.log('  ├─ POST /api/user/recover');
            console.log('  ├─ POST /api/otp/send');
            console.log('  ├─ POST /api/otp/verify');
            console.log('  ├─ POST /api/wardrobe/sync');
            console.log('  ├─ GET  /api/wardrobe');
            console.log('  ├─ POST /api/outfits/sync');
            console.log('  ├─ GET  /api/outfits');
            console.log('  ├─ POST /api/outfits/generate');
            console.log('  ├─ GET  /api/storage/status');
            console.log('  ├─ POST /api/storage/upload-url');
            console.log('  ├─ POST /api/storage/download-url');
            console.log('  ├─ POST /api/storage/download-urls');
            console.log('  └─ POST /api/admin/update-geoip (admin)');
            console.log('');
            if (isR2Configured()) {
                console.log('  📦 R2 Storage: Configured');
            } else {
                console.log('  ⚠️  R2 Storage: Not configured');
            }
            console.log('==========================================');

            // Background GeoIP DB update (non-blocking)
            updateGeoIPDatabase();
        });
    } catch (error) {
        console.error('Failed to start server:', error);
        process.exit(1);
    }
};

/**
 * Update GeoIP database in the background after server start.
 * Non-blocking — server is already accepting requests with the bundled DB.
 * The updated DB is reloaded into memory once download completes.
 */
async function updateGeoIPDatabase() {
    try {
        const { exec } = require('child_process');

        console.log('[GeoIP] 🔄 Starting background database update...');

        exec(
            'node node_modules/geoip-lite/scripts/updatedb.js',
            {
                cwd: process.cwd(),
                timeout: 180000, // 3 min timeout
                env: {
                    ...process.env,
                    ...(process.env.MAXMIND_LICENSE_KEY && {
                        LICENSE_KEY: process.env.MAXMIND_LICENSE_KEY,
                    }),
                },
            },
            (error, stdout, stderr) => {
                if (error) {
                    console.error('[GeoIP] ❌ Database update failed:', error.message);
                    console.error('[GeoIP] Server continues with bundled DB');
                    return;
                }

                // Reload the in-memory DB
                try {
                    const geoip = require('geoip-lite');
                    geoip.reloadDataSync();
                    console.log('[GeoIP] ✅ Database updated and reloaded successfully');

                    // Test with a known IP to verify
                    const testLookup = geoip.lookup('8.8.8.8');
                    if (testLookup) {
                        console.log(`[GeoIP] 🧪 Verification: 8.8.8.8 → ${testLookup.country}, ${testLookup.city || 'N/A'}`);
                    }
                } catch (reloadErr) {
                    console.error('[GeoIP] ⚠️ DB updated but reload failed:', reloadErr.message);
                }
            }
        );
    } catch (err) {
        console.error('[GeoIP] ❌ Background update error:', err.message);
    }
}

startServer();
