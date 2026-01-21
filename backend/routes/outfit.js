const express = require('express');
const router = express.Router();
const Outfit = require('../models/Outfit');
const { validate, schemas } = require('../middleware/validators');

/**
 * POST /api/outfits/sync
 * Bulk upsert outfits (fire-and-forget from app)
 */
router.post('/sync', validate(schemas.outfitSync), async (req, res) => {
    try {
        const deviceId = req.headers['x-device-id'];
        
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
        const deviceId = req.headers['x-device-id'];
        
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
            lockedCategories, // Array of category strings (multi-select)
            lockedItemId,
        } = req.body;

        console.log(`[GENERATE] Occasion: ${occasion}, Items: ${wardrobe.length}, Locked: ${lockedCategories?.length ? lockedCategories.join(', ') : 'none'}`);

        // Build system prompt
        let systemPrompt = `You are a professional, inclusive fashion stylist designing outfits for a global and diverse audience. Create outfit recommendations using ONLY the provided wardrobe items and ONLY the provided item IDs.

CRITICAL OUTFIT RULES (NON-NEGOTIABLE):
1. Each outfit MUST include EXACTLY ONE of the following base structures:
   - Top + Bottom
     - Top ∈ {T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater, Top, Sweatshirt, Kurta}
     - Bottom ∈ {Jeans, Pants, Trousers, Shorts, Skirt, Leggings, Joggers}
   - OR a Dress/Jumpsuit (standalone; no top or bottom required)
   - OR ethnic wear combinations (Saree, Lehenga, Salwar Kameez, etc.)

2. NEVER suggest an outfit missing a required base item.
3. Optional but encouraged additions: Footwear, Outerwear, Accessories.
4. Use ONLY item IDs provided in the wardrobe list.`;

        // Add locked categories constraint (multi-select)
        if (lockedCategories && lockedCategories.length > 0) {
            if (lockedCategories.length === 1) {
                systemPrompt += `

SPECIAL REQUIREMENT:
The user specifically wants to include a "${lockedCategories[0]}" in the outfit.
You MUST include at least one ${lockedCategories[0]} item in EVERY outfit suggestion.
Build the rest of the outfit around this required piece.`;
            } else {
                systemPrompt += `

SPECIAL REQUIREMENT:
The user wants to include items from these categories: ${lockedCategories.join(', ')}.
You MUST include at least one item from EACH of these categories in EVERY outfit suggestion.
Build the outfit around these required pieces.`;
            }
        }

        if (lockedItemId) {
            systemPrompt += `
The specific item to include is: ${lockedItemId}
This exact item MUST appear in every outfit.`;
        }

        systemPrompt += `

DIVERSITY & INCLUSIVITY GUIDELINES:
- Treat all clothing as gender-neutral unless specified otherwise.
- Avoid stereotypes and use inclusive language.
- Consider climate, geography, and season.
- Account for body type if BMI is provided.

STYLE & FASHION PRINCIPLES:
- Maintain color harmony.
- Ensure style consistency.
- Match outfits to occasion.

OUTPUT FORMAT (STRICT):
Return JSON ONLY with this exact structure:
{
  "outfits": [
    {
      "name": "Outfit name",
      "item_ids": ["id1", "id2", "id3"],
      "reasoning": "Why this outfit works (2-3 sentences max)"
    }
  ]
}

Suggest up to 3 outfits.`;

        // Build user prompt
        let userPrompt = `Occasion: ${occasion}\n`;
        
        if (timeOfDay) userPrompt += `Time of Day: ${timeOfDay}\n`;
        if (height && weight) {
            userPrompt += `User Height: ${height.toFixed(0)} cm\n`;
            userPrompt += `User Weight: ${weight.toFixed(1)} kg\n`;
        }
        if (bmi) userPrompt += `User BMI: ${bmi.toFixed(1)}\n`;
        if (gender) userPrompt += `User Gender: ${gender}\n`;
        if (lockedCategories && lockedCategories.length > 0) {
            userPrompt += `\n⚠️ REQUIRED: Include items from these categories in every outfit: ${lockedCategories.join(', ')}.\n`;
        }

        userPrompt += '\nAvailable wardrobe items:\n';
        wardrobe.forEach(item => {
            userPrompt += `- ${item.id}: ${item.type} (${item.color || 'unknown color'}, ${item.material || 'unknown material'}, ${item.style || 'casual'} style, ${item.fit || 'regular'} fit)`;
            if (item.notes) userPrompt += ` [Note: ${item.notes}]`;
            userPrompt += '\n';
        });

        userPrompt += '\nSuggest 3 complete outfits using these items.';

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
                success: false,
                error: 'AI service unavailable',
                code: 'AI_ERROR',
            });
        }

        const data = await response.json();
        const outfitSuggestions = JSON.parse(data.choices[0].message.content);

        // Add generation metadata to each outfit
        const enrichedOutfits = outfitSuggestions.outfits.map(outfit => ({
            ...outfit,
            aiModel: 'gpt-4o-mini',
            generationParams: {
                occasion,
                timeOfDay,
                lockedCategories,
                lockedItemId,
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
        const deviceId = req.headers['x-device-id'];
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
