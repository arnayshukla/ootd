const express = require('express');
const router = express.Router();
const Outfit = require('../models/Outfit');
const User = require('../models/User');
const { validate, schemas } = require('../middleware/validators');

function getDeviceId(req) {
    return req.deviceId || req.headers['x-device-id'];
}

/**
 * POST /api/outfits/sync
 * Bulk upsert outfits (fire-and-forget from app)
 */
router.post('/sync', validate(schemas.outfitSync), async (req, res) => {
    try {
        const deviceId = getDeviceId(req);
        
        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required in x-device-id header',
                code: 'MISSING_DEVICE_ID',
            });
        }

        const { outfits } = req.body;
        
        if (!outfits || outfits.length === 0) {
            return res.json({
                success: true,
                message: 'No outfits to sync',
                data: { synced: 0, created: 0, updated: 0, deleted: 0 },
            });
        }

        let created = 0;
        let updated = 0;
        let deleted = 0;

        for (const outfit of outfits) {
            const existingOutfit = await Outfit.findOne({ 
                deviceId, 
                localId: outfit.localId 
            });

            if (outfit.isDeleted) {
                if (existingOutfit) {
                    existingOutfit.isDeleted = true;
                    existingOutfit.deletedAt = new Date();
                    await existingOutfit.save();
                    deleted++;
                }
            } else if (existingOutfit) {
                Object.assign(existingOutfit, {
                    ...outfit,
                    deviceId,
                    syncedAt: new Date(),
                });
                await existingOutfit.save();
                updated++;
            } else {
                const newOutfit = new Outfit({
                    ...outfit,
                    deviceId,
                    syncedAt: new Date(),
                });
                await newOutfit.save();
                created++;
            }
        }

        console.log(`[OUTFIT] Sync for ${deviceId.substring(0, 8)}...: ${created} created, ${updated} updated, ${deleted} deleted`);

        User.findOne({ deviceId }).then(async (user) => {
            if (!user) return;
            const count = await Outfit.countDocuments({ deviceId, isDeleted: { $ne: true } });
            user.stats.outfitCount = count;
            await user.save();
        }).catch(err => console.error('Outfit stats update error:', err));

        res.json({
            success: true,
            message: 'Sync complete',
            data: {
                synced: outfits.length,
                created,
                updated,
                deleted,
            },
        });

    } catch (error) {
        console.error('Error syncing outfits:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to sync outfits',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * GET /api/outfits
 * Get all outfits for a user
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

        const outfits = await Outfit.find({ 
            deviceId, 
            isDeleted: { $ne: true } 
        }).sort({ createdAt: -1 });

        res.json({
            success: true,
            data: {
                count: outfits.length,
                outfits,
            },
        });

    } catch (error) {
        console.error('Error fetching outfits:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to fetch outfits',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/outfits/generate
 * Generate outfit using OpenAI (enhanced with locked item support)
 */
router.post('/generate', validate(schemas.generateOutfit), async (req, res) => {
    try {
        const { 
            occasion, 
            timeOfDay,
            wardrobe, 
            bmi, 
            height, 
            weight, 
            gender,
            age,
            customInstructions,
        } = req.body;

        const location = req.body.location || req.geo || null;

        console.log(`[GENERATE] Occasion: ${occasion}, Items: ${wardrobe.length}, Age: ${age || 'N/A'}, Location: ${location?.city || location?.country || 'unknown'}`);

        const AI_MODEL = 'gpt-4.1-mini';

        const systemPrompt = `You are a professional, inclusive fashion stylist designing outfits for a global and diverse audience. Create outfit recommendations using ONLY the provided wardrobe items and ONLY the provided item IDs.

CRITICAL OUTFIT RULES (NON-NEGOTIABLE):
1. Each outfit MUST include EXACTLY ONE of the following base structures:
   - Top + Bottom
     - Top: T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater, Top, Sweatshirt, Kurta
     - Bottom: Jeans, Pants, Trousers, Shorts, Skirt, Leggings, Joggers
   - OR a Dress/Jumpsuit (standalone; no top or bottom required)
   - OR ethnic wear combinations (Saree, Lehenga, Salwar Kameez, etc.)

2. NEVER suggest an outfit missing a required base item.
3. Optional but encouraged additions: Footwear, Outerwear, Accessories.
4. Use ONLY item IDs provided in the wardrobe list.
5. Prefer items that appear in fewer saved outfits (lower outfit_count). Give higher novelty weight to less-used items.
6. Favorite items (is_favorite: true) should receive a slight preference boost.

DIVERSITY & INCLUSIVITY GUIDELINES:
- Treat all clothing as gender-neutral unless the user specifies otherwise.
- Avoid stereotypes and use inclusive language.
- Consider climate, geography, location, and local fashion trends.
- Account for body type, age, and BMI when provided.
- Ensure age-appropriate recommendations.

STYLE & FASHION PRINCIPLES:
- Maintain color harmony.
- Ensure style consistency within each outfit.
- Match outfits to the occasion and time of day.
- Consider local weather and seasonal trends based on location.

OUTPUT FORMAT (STRICT JSON -- no markdown, no extra text):
{
  "outfits": [
    {
      "name": "Outfit name",
      "item_ids": ["id1", "id2", "id3"],
      "reasoning": "Why this outfit works (2-3 sentences max)"
    }
  ]
}

Rank the 3 outfits from best to good. Return exactly 3 outfits.`;

        let userPrompt = `Occasion: ${occasion}\n`;
        
        if (timeOfDay) userPrompt += `Time of Day: ${timeOfDay}\n`;
        if (age) userPrompt += `User Age: ${age}\n`;
        if (gender) userPrompt += `User Gender: ${gender}\n`;
        if (height && weight) {
            userPrompt += `User Height: ${height.toFixed(0)} cm\n`;
            userPrompt += `User Weight: ${weight.toFixed(1)} kg\n`;
        }
        if (bmi) userPrompt += `User BMI: ${bmi.toFixed(1)}\n`;

        if (location) {
            const parts = [location.city, location.country].filter(Boolean);
            if (parts.length > 0) {
                userPrompt += `Location: ${parts.join(', ')}\n`;
            }
            if (location.timezone) {
                userPrompt += `Timezone: ${location.timezone}\n`;
            }
        }

        if (customInstructions && customInstructions.trim()) {
            userPrompt += `\nUser Instructions: ${customInstructions.trim()}\n`;
        }

        userPrompt += '\nAvailable wardrobe items:\n';
        wardrobe.forEach(item => {
            let line = `- ${item.id}: ${item.type} (${item.color || 'unknown color'}, ${item.material || 'unknown material'}, ${item.style || 'casual'} style, ${item.fit || 'regular'} fit)`;
            if (item.outfitCount !== undefined) line += ` [used in ${item.outfitCount} outfit${item.outfitCount !== 1 ? 's' : ''}]`;
            if (item.isFavorite) line += ` [FAVORITE]`;
            if (item.notes) line += ` [Note: ${item.notes}]`;
            userPrompt += line + '\n';
        });

        userPrompt += '\nSuggest 3 complete outfits, ranked from best to good.';

        const response = await fetch('https://api.openai.com/v1/chat/completions', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
            },
            body: JSON.stringify({
                model: AI_MODEL,
                messages: [
                    { role: 'system', content: systemPrompt },
                    { role: 'user', content: userPrompt },
                ],
                temperature: 0.7,
                max_tokens: 1500,
                response_format: { type: 'json_object' },
            }),
        });

        if (!response.ok) {
            const error = await response.text();
            console.error('OpenAI error:', error);
            return res.status(response.status).json({
                success: false,
                error: 'AI service unavailable',
                code: 'AI_ERROR',
            });
        }

        const data = await response.json();
        const outfitSuggestions = JSON.parse(data.choices[0].message.content);

        const enrichedOutfits = outfitSuggestions.outfits.map(outfit => ({
            ...outfit,
            aiModel: AI_MODEL,
            generationParams: {
                occasion,
                timeOfDay,
                customInstructions: customInstructions || undefined,
                location: location || undefined,
                userAge: age,
                userBmi: bmi,
                userHeight: height,
                userWeight: weight,
                userGender: gender,
            },
        }));

        console.log(`[GENERATE] Generated ${enrichedOutfits.length} outfits for ${occasion}`);

        res.json({
            success: true,
            data: {
                outfits: enrichedOutfits,
            },
        });

    } catch (error) {
        console.error('Error generating outfit:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to generate outfit',
            code: 'INTERNAL_ERROR',
            message: error.message,
        });
    }
});

/**
 * DELETE /api/outfits/:localId
 * Delete an outfit (soft delete)
 */
router.delete('/:localId', async (req, res) => {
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

        const outfit = await Outfit.findOne({ deviceId, localId });

        if (!outfit) {
            return res.status(404).json({
                success: false,
                error: 'Outfit not found',
                code: 'OUTFIT_NOT_FOUND',
            });
        }

        outfit.isDeleted = true;
        outfit.deletedAt = new Date();
        await outfit.save();

        res.json({
            success: true,
            message: 'Outfit deleted',
        });

    } catch (error) {
        console.error('Error deleting outfit:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to delete outfit',
            code: 'INTERNAL_ERROR',
        });
    }
});

module.exports = router;
