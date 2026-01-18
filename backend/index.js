const express = require('express');
const cors = require('cors');
const rateLimit = require('express-rate-limit');
require('dotenv').config();

const connectDB = require('./config/database');
const validateApiKey = require('./middleware/apiKey');

// Route imports
const userRoutes = require('./routes/user');
const wardrobeRoutes = require('./routes/wardrobe');
const outfitRoutes = require('./routes/outfit');
const storageRoutes = require('./routes/storage');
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
    allowedHeaders: ['Content-Type', 'x-api-key', 'x-device-id', 'Authorization'],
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

// ==================== Protected API Routes ====================

// Apply API key validation and rate limiting to all /api routes
app.use('/api', validateApiKey, generalLimiter);

// User management routes
app.use('/api/user', userRoutes);

// Wardrobe routes
app.use('/api/wardrobe', wardrobeRoutes);

// Outfit routes (with stricter rate limiting for generation)
app.use('/api/outfits', outfitRoutes);

// Storage routes (R2 image backup)
app.use('/api/storage', storageRoutes);

// AI generation endpoint with stricter rate limit
app.use('/api/outfits/generate', aiLimiter);

// Legacy endpoint for backward compatibility
app.post('/api/generate-outfit', aiLimiter, async (req, res) => {
    // Redirect to new endpoint
    console.log('[LEGACY] Request to /api/generate-outfit - redirecting to new endpoint');
    
    try {
        const { occasion, wardrobe, bmi, height, weight, gender, timeOfDay } = req.body;

        // Validate input
        if (!occasion || !Array.isArray(wardrobe) || wardrobe.length < 3) {
            return res.status(400).json({
                error: 'Invalid request. Need occasion and at least 3 wardrobe items.'
            });
        }

        // Call new outfit generation logic
        const outfitRouteHandler = require('./routes/outfit');
        
        // For now, maintain the old response format
        const systemPrompt = `You are a professional, inclusive fashion stylist designing outfits for a global and diverse audience. Create outfit recommendations using ONLY the provided wardrobe items and ONLY the provided item IDs.

CRITICAL OUTFIT RULES (NON-NEGOTIABLE):
1. Each outfit MUST include EXACTLY ONE of the following base structures:
   - Top + Bottom
     - Top ∈ {T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater}
     - Bottom ∈ {Jeans, Pants, Shorts, Skirt, Leggings}
   - OR a Dress/Jumpsuit (standalone; no top or bottom required)

2. NEVER suggest an outfit missing a required base item.
   - No accessories-only outfits
   - No footwear-only outfits
   - No outerwear-only outfits

3. Optional but encouraged additions (only if available):
   - Footwear (Shoes, Boots, Sneakers, Sandals)
   - Outerwear (Jacket, Coat, Blazer, Shrug, Cardigan)
   - Accessories (Bag, Belt, Watch, Jewelry, Hat, Scarf, etc.)

4. If the wardrobe lacks required categories, generate fewer outfits rather than breaking rules.

5. Use ONLY item IDs provided in the wardrobe list.

DIVERSITY & INCLUSIVITY GUIDELINES:
- Treat all clothing as gender-neutral unless user notes explicitly specify otherwise.
- Avoid gender stereotypes and use inclusive language.
- Consider climate, geography, and season.
- Account for body type and BMI (if provided).

STYLE & FASHION PRINCIPLES:
- Maintain color harmony.
- Ensure style consistency.
- Match outfits to occasion.

OUTPUT FORMAT (STRICT):
Return JSON ONLY with the exact structure below. No markdown, no explanations.

{
  "outfits": [
    {
      "name": "Outfit name",
      "item_ids": ["id1", "id2", "id3"],
      "reasoning": "Why this outfit works (2–3 sentences max)"
    }
  ]
}

Suggest up to 3 outfits.`;

        let userPrompt = `Occasion: ${occasion}\n`;
        if (height && weight) {
            userPrompt += `User Height: ${height.toFixed(0)} cm\n`;
            userPrompt += `User Weight: ${weight.toFixed(1)} kg\n`;
        }
        if (bmi) userPrompt += `User BMI: ${bmi.toFixed(1)}\n`;
        if (gender) userPrompt += `User Gender: ${gender}\n`;
        if (timeOfDay) userPrompt += `Time of Day: ${timeOfDay}\n`;

        userPrompt += '\nAvailable wardrobe items:\n';
        wardrobe.forEach(item => {
            userPrompt += `- ${item.id}: ${item.type} (${item.color}, ${item.material || 'unknown material'}, ${item.style} style, ${item.fit} fit)`;
            if (item.notes) userPrompt += ` [Note: ${item.notes}]`;
            userPrompt += '\n';
        });
        userPrompt += '\nSuggest 3 complete outfits using these items.';

        console.log(`[LEGACY] Occasion: ${occasion}, Items: ${wardrobe.length}`);

        const response = await fetch('https://api.openai.com/v1/chat/completions', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
            },
            body: JSON.stringify({
                model: 'gpt-4o-mini',
                messages: [
                    { role: 'system', content: systemPrompt },
                    { role: 'user', content: userPrompt },
                ],
                temperature: 0.7,
                max_tokens: 1024,
                response_format: { type: 'json_object' },
            }),
        });

        if (!response.ok) {
            const error = await response.text();
            console.error('OpenAI error:', error);
            return res.status(response.status).json({ error: 'AI service unavailable' });
        }

        const data = await response.json();
        const outfitSuggestions = data.choices[0].message.content;

        res.json({
            success: true,
            data: JSON.parse(outfitSuggestions)
        });

    } catch (error) {
        console.error('Error generating outfit:', error);
        res.status(500).json({
            error: 'Internal server error',
            message: error.message
        });
    }
});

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
            console.log('  ├─ POST /api/user/register');
            console.log('  ├─ GET  /api/user/:deviceId');
            console.log('  ├─ PUT  /api/user/:deviceId');
            console.log('  ├─ POST /api/user/recover');
            console.log('  ├─ POST /api/wardrobe/sync');
            console.log('  ├─ GET  /api/wardrobe');
            console.log('  ├─ POST /api/outfits/sync');
            console.log('  ├─ GET  /api/outfits');
            console.log('  ├─ POST /api/outfits/generate');
            console.log('  ├─ POST /api/generate-outfit (legacy)');
            console.log('  ├─ GET  /api/storage/status');
            console.log('  ├─ POST /api/storage/upload-url');
            console.log('  ├─ POST /api/storage/download-url');
            console.log('  └─ POST /api/storage/download-urls');
            console.log('');
            if (isR2Configured()) {
                console.log('  📦 R2 Storage: Configured');
            } else {
                console.log('  ⚠️  R2 Storage: Not configured');
            }
            console.log('==========================================');
        });
    } catch (error) {
        console.error('Failed to start server:', error);
        process.exit(1);
    }
};

startServer();
