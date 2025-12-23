const express = require('express');
const cors = require('cors');
const rateLimit = require('express-rate-limit');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json({ limit: '10mb' }));

// Rate limiting - 100 requests per 15 minutes per IP
const limiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    max: 100,
    message: 'Too many requests, please try again later.',
});
app.use('/api/', limiter);

// Health check
app.get('/', (req, res) => {
    res.json({
        status: 'ok',
        service: 'OOTD Backend',
        version: '1.0.0'
    });
});

// Outfit generation endpoint
app.post('/api/generate-outfit', async (req, res) => {
    try {
        const { occasion, wardrobe, bmi } = req.body;

        // Validate input
        if (!occasion || !Array.isArray(wardrobe) || wardrobe.length < 3) {
            return res.status(400).json({
                error: 'Invalid request. Need occasion and at least 3 wardrobe items.'
            });
        }

        // Build OpenAI request
        const systemPrompt = `You are a professional fashion stylist. Create outfit recommendations using ONLY the provided wardrobe items.

CRITICAL OUTFIT RULES:
1. Each outfit MUST include ONE of these combinations:
   - Top (T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater) + Bottom (Jeans, Pants, Shorts, Skirt, Leggings)
   - OR Dress/Jumpsuit (standalone, no top/bottom needed)

2. Additional items (optional but recommended):
   - Footwear (Shoes, Boots, Sneakers, Sandals)
   - Outerwear (Coat, Jacket)
   - Accessories (Bag, Hat, Scarf, etc.)

3. If wardrobe lacks required items for a complete outfit, generate fewer outfits.
4. NEVER suggest an outfit missing essential items (top OR dress).

Consider:
- Color harmony (complementary and analogous colors)
- Style consistency (don't mix formal with athletic)
- Occasion appropriateness  
- Weather and season
- Body type (BMI provided for fit suggestions)
- Fashion principles and current trends
- User notes on items (if provided)

CRITICAL OUTFIT RULES:
1. Each outfit MUST include EITHER:
   - A top (T-Shirt, Shirt, Blouse, Tank, Hoodie, or Sweater) + bottom (Jeans, Pants, Shorts, Skirt, or Leggings)
   - OR a dress/jumpsuit (standalone, no top/bottom needed)
2. Footwear is recommended but optional
3. Accessories are optional

If wardrobe lacks required categories, return fewer outfits.

Return JSON with this EXACT structure (no markdown, just JSON):
{
  "outfits": [
    {
      "name": "Outfit name",
      "item_ids": ["id1", "id2", "id3"],
      "reasoning": "Why this outfit works (2-3 sentences max)"
    }
  ]
}

Suggest 3 outfits. Use only the item IDs provided in the wardrobe list.`;

        const userPrompt = buildPrompt(occasion, wardrobe, req.body.bmi, req.body.height, req.body.weight, req.body.gender, req.body.timeOfDay);

        // Call OpenAI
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
            return res.status(response.status).json({
                error: 'AI service unavailable'
            });
        }

        const data = await response.json();
        const outfitSuggestions = data.choices[0].message.content;

        // Log for monitoring (remove in production)
        console.log(`Generated outfit for ${occasion} with ${wardrobe.length} items`);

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

// Helper function to build prompt
function buildPrompt(occasion, wardrobe, bmi, height, weight, gender, timeOfDay) {
    let prompt = `Occasion: ${occasion}\n`;

    // Add height and weight if both provided
    if (height && weight) {
        prompt += `User Height: ${height.toFixed(0)} cm\n`;
        prompt += `User Weight: ${weight.toFixed(1)} kg\n`;
        prompt += `Consider appropriate fits and proportions.\n`;
    }

    if (bmi) {
        prompt += `User BMI: ${bmi.toFixed(1)}\n`;
    }

    if (gender) {
        prompt += `User Gender: ${gender}\n`;
        prompt += `Consider gender-appropriate styles and fits.\n`;
    }

    if (timeOfDay) {
        prompt += `Time of Day: ${timeOfDay}\n`;
        prompt += `Consider time-appropriate outfit choices.\n`;
    }

    prompt += '\nAvailable wardrobe items:\n';

    wardrobe.forEach(item => {
        prompt += `- ${item.id}: ${item.type} (${item.color}, ${item.material || 'unknown material'}, ${item.style} style, ${item.fit} fit)`;
        if (item.notes) {
            prompt += ` [Note: ${item.notes}]`;
        }
        prompt += '\n';
    });

    prompt += '\nSuggest 3 complete outfits using these items.';

    return prompt;
}

// 404 handler
app.use((req, res) => {
    res.status(404).json({ error: 'Not found' });
});

// Start server
app.listen(PORT, () => {
    console.log(`🚀 OOTD Backend running on port ${PORT}`);
    console.log(`📍 Health check: http://localhost:${PORT}`);
    console.log(`📍 API endpoint: http://localhost:${PORT}/api/generate-outfit`);
});
