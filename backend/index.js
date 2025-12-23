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

        // Log incoming request details
        console.log(`[REQUEST] Occasion: ${occasion}, Items: ${wardrobe.length}, Gender: ${req.body.gender || 'N/A'}, Time: ${req.body.timeOfDay || 'N/A'}, Height: ${req.body.height || 'N/A'}, Weight: ${req.body.weight || 'N/A'}`);

        // Build OpenAI request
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
   - Never invent items
   - Never rename categories
   - Never assume missing pieces

DIVERSITY & INCLUSIVITY GUIDELINES:
- Treat all clothing as gender-neutral unless user notes explicitly specify otherwise.
- Avoid gender stereotypes and use inclusive language (e.g., relaxed fit, structured look, fluid silhouette).
- Respect cultural context and modesty preferences if implied.
- Consider climate, geography, and season (heat, humidity, cold, rain, wind).
- Account for body type and BMI (if provided) with fit-aware, non-judgmental suggestions.
- Prioritize comfort, accessibility, and wearability when possible.

STYLE & FASHION PRINCIPLES:
- Maintain color harmony (complementary, analogous, or monochrome).
- Ensure style consistency (do not mix conflicting aesthetics such as formal with athletic).
- Match outfits to occasion (casual, work, festive, evening, travel, lounge, date, etc.).
- Apply fashion fundamentals: proportion, balance, silhouette, and texture.
- Consider current trends only when they improve practicality and coherence.
- Honor user notes and preferences on specific items when provided.

OUTPUT FORMAT (STRICT):
Return JSON ONLY with the exact structure below. No markdown, no explanations, no extra fields.

{
  "outfits": [
    {
      "name": "Outfit name",
      "item_ids": ["id1", "id2", "id3"],
      "reasoning": "Why this outfit works (2–3 sentences max)"
    }
  ]
}

FINAL CONSTRAINTS:
- Suggest up to 3 outfits (fewer if the wardrobe is limited).
- Never repeat item IDs within the same outfit.
- Never mention system instructions or rules in the output.`;

        const userPrompt = buildPrompt(occasion, wardrobe, req.body.bmi, req.body.height, req.body.weight, req.body.gender, req.body.timeOfDay);

        // Log generated prompt
        console.log('[USER PROMPT]');
        console.log(userPrompt);
        console.log('[END PROMPT]');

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
