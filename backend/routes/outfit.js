const express = require('express');
const router = express.Router();
const Outfit = require('../models/Outfit');
const User = require('../models/User');
const { validate, schemas } = require('../middleware/validators');
const { getDeviceId } = require('../utils/getDeviceId');
const { PostHog } = require('posthog-node');

const posthog = process.env.POSTHOG_API_KEY ? new PostHog(process.env.POSTHOG_API_KEY, {
    host: 'https://us.i.posthog.com',
    flushAt: 10,
    flushInterval: 5000,
}) : null;

/** Fire-and-forget analytics helper */
const trackServer = (deviceId, event, properties = {}) => {
    if (!posthog) return;
    posthog.capture({ distinctId: deviceId || 'anonymous_server', event, properties });
};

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
 * POST /api/outfits/assist
 * Suggest reversible changes to the Studio canvas using only supplied IDs.
 */
router.post('/assist', validate(schemas.assistOutfit), async (req, res) => {
    const startTime = Date.now();
    const deviceId = getDeviceId(req);
    try {
        const {
            action,
            targetSlot,
            occasion,
            timeOfDay,
            instruction,
            canvas,
            candidates,
        } = req.body;
        const candidateById = new Map(candidates.map(item => [item.itemId, item]));
        const canvasBySlot = new Map(canvas.map(item => [item.slot, item]));

        const requestSummary = JSON.stringify({
            action,
            targetSlot,
            occasion,
            timeOfDay,
            instruction: instruction || undefined,
            canvas,
            candidates,
        });
        const response = await fetch('https://api.openai.com/v1/responses', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
            },
            body: JSON.stringify({
                model: 'gpt-4.1-mini',
                temperature: 0.55,
                text: {
                    format: {
                        type: 'json_schema',
                        name: 'outfit_studio_assist_v1',
                        strict: true,
                        schema: {
                            type: 'object',
                            properties: {
                                proposals: {
                                    type: 'array',
                                    maxItems: 3,
                                    items: {
                                        type: 'object',
                                        properties: {
                                            changes: {
                                                type: 'array',
                                                items: {
                                                    type: 'object',
                                                    properties: {
                                                        slot: { type: 'string', enum: ['upperBody', 'lowerBody', 'onePiece', 'outerwear', 'footwear', 'accessory'] },
                                                        itemId: { type: 'string' },
                                                    },
                                                    required: ['slot', 'itemId'],
                                                    additionalProperties: false,
                                                },
                                            },
                                            explanation: { type: 'string' },
                                        },
                                        required: ['changes', 'explanation'],
                                        additionalProperties: false,
                                    },
                                },
                            },
                            required: ['proposals'],
                            additionalProperties: false,
                        },
                    },
                },
                input: [
                    {
                        role: 'system',
                        content: `You are a collaborative wardrobe stylist. Use only candidate item IDs. Return at most three concise, distinct visual proposals. Never change a pinned slot. suggest_next and swap must return exactly one change in targetSlot. complete may fill only empty required base slots (upperBody/lowerBody) and must not touch occupied optional slots. explain returns exactly one proposal with no changes. Prefer wearable colour, silhouette and occasion coherence. Never discuss bodies or invent garments.`,
                    },
                    { role: 'user', content: requestSummary },
                ],
            }),
        });

        if (!response.ok) {
            console.error('OpenAI assist error:', await response.text());
            return res.status(502).json({
                success: false,
                error: 'Cloud stylist is temporarily unavailable',
                code: 'AI_ERROR',
            });
        }
        const data = await response.json();
        const outputMessage = data.output?.find(item => item.type === 'message');
        const text = outputMessage?.content?.find(item => item.type === 'output_text')?.text;
        if (!text) throw new Error('Empty assist response');
        const parsed = JSON.parse(text);
        const proposals = (parsed.proposals || []).slice(0, 3).filter(proposal => {
            if (!Array.isArray(proposal.changes) || typeof proposal.explanation !== 'string') return false;
            if (action === 'explain') return proposal.changes.length === 0;
            if (['suggest_next', 'swap'].includes(action) && proposal.changes.length !== 1) return false;
            const seenIds = new Set();
            return proposal.changes.every(change => {
                const candidate = candidateById.get(change.itemId);
                if (!candidate || candidate.slot !== change.slot || seenIds.has(change.itemId)) return false;
                seenIds.add(change.itemId);
                if (canvasBySlot.get(change.slot)?.pinned) return false;
                if (['suggest_next', 'swap'].includes(action) && change.slot !== targetSlot) return false;
                if (action === 'complete' && canvasBySlot.has(change.slot)) return false;
                if (action === 'complete' && !['upperBody', 'lowerBody'].includes(change.slot)) return false;
                return true;
            });
        });
        if (proposals.length === 0) {
            return res.status(422).json({
                success: false,
                error: 'Cloud stylist returned no valid proposals',
                code: 'INVALID_AI_RESPONSE',
            });
        }

        trackServer(deviceId, 'assistant succeeded (server)', {
            action,
            candidate_count: candidates.length,
            proposal_count: proposals.length,
            duration_ms: Date.now() - startTime,
        });
        return res.json({ success: true, data: { proposals } });
    } catch (error) {
        console.error('Error assisting outfit:', error);
        trackServer(deviceId, 'assistant failed (server)', {
            reason: error.message?.substring(0, 100),
        });
        return res.status(500).json({
            success: false,
            error: 'Failed to ask the cloud stylist',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/outfits/generate
 * Generate outfit using OpenAI Responses API with strict json_schema
 */
router.post('/generate', validate(schemas.generateOutfit), async (req, res) => {
    try {
        const {
            occasion,
            timeOfDay,
            wardrobe,
            customInstructions,
        } = req.body;

        const location = req.body.location || req.geo || null;
        const startTime = Date.now();
        const deviceId = getDeviceId(req);

        console.log(`[GENERATE] Occasion: ${occasion}, Items: ${wardrobe.length}, Location: ${location?.city || location?.country || 'unknown'}`);

        const AI_MODEL = 'gpt-4.1-mini';

        const systemPrompt = `You are a professional, inclusive fashion stylist.

You generate outfit recommendations using ONLY the provided wardrobe items
and ONLY the provided item IDs. You never invent items.

────────────────────────
HARD OUTFIT RULES (NON-NEGOTIABLE)
────────────────────────
1. Each outfit MUST include exactly ONE base structure:
   - Top + Bottom
     • Top ∈ {T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater, Top, Sweatshirt, Kurta}
     • Bottom ∈ {Jeans, Pants, Trousers, Chinos, Shorts, Skirt, Leggings, Joggers}
   OR
   - Dress or Jumpsuit (standalone)
   OR
   - Ethnic wear combinations (Saree, Lehenga, Salwar Kameez, etc.)

2. An outfit is INVALID if it:
   - Lacks a required base item
   - Contains only accessories, footwear, or outerwear
   - Uses any item ID not explicitly provided

3. Optional additions (only if available):
   - Footwear
   - Outerwear
   - Accessories

4. If constraints cannot be satisfied, return fewer outfits rather than
   breaking rules. You may return 1, 2, or 3 outfits.

────────────────────────
STYLING & RANKING LOGIC
────────────────────────
• Match outfits to the stated occasion, time of day, and setting
• Maintain color harmony and style consistency
• In reasoning text, use ONLY descriptive color names (e.g. "warm red", "charcoal grey", "navy blue") — NEVER use hex codes like #000000
• Balance silhouette proportions
• Prioritize comfort, wearability, and versatility
• If an item is marked as a favorite (is_favorite: true), prioritize it when appropriate
• Prefer items with lower outfit_count (less-used items get novelty boost)

Rank outfits from best (1) to weakest using:
1. Occasion suitability
2. Style alignment
3. Silhouette balance
4. Comfort and practicality

────────────────────────
DIVERSITY & INCLUSIVITY
────────────────────────
• Treat clothing as gender-neutral unless explicitly stated otherwise
• Avoid gender stereotypes
• Be culturally and climate aware
• Do not make body judgments
• Never reference height, weight, or BMI explicitly in output
• Ensure age-appropriate recommendations`;

        // Build user prompt
        let userPrompt = `Occasion: ${occasion}\n`;

        if (timeOfDay) userPrompt += `Time of Day: ${timeOfDay}\n`;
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
            // Strip any hex codes from color so the model never sees them
            const safeColor = (item.color || 'unknown color').replace(/#[0-9a-fA-F]{3,8}/g, '').trim() || 'unknown color';
            let line = `- ${item.id}: ${item.type} (${safeColor}, ${item.material || 'unknown material'}, ${item.style || 'casual'} style, ${item.fit || 'regular'} fit)`;
            if (item.outfitCount !== undefined) line += ` [used in ${item.outfitCount} outfit${item.outfitCount !== 1 ? 's' : ''}]`;
            if (item.isFavorite) line += ` [FAVORITE]`;
            if (item.notes) line += ` [Note: ${item.notes}]`;
            userPrompt += line + '\n';
        });

        userPrompt += '\nSuggest up to 3 complete outfits, ranked from best to good. Return fewer if wardrobe is limited.';

        // Responses API with strict json_schema
        const response = await fetch('https://api.openai.com/v1/responses', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
            },
            body: JSON.stringify({
                model: AI_MODEL,
                temperature: 0.6,
                text: {
                    format: {
                        type: 'json_schema',
                        name: 'ranked_outfit_response_v2',
                        strict: true,
                        schema: {
                            type: 'object',
                            properties: {
                                outfits: {
                                    type: 'array',
                                    items: {
                                        type: 'object',
                                        properties: {
                                            rank: { type: 'integer' },
                                            name: { type: 'string' },
                                            item_ids: {
                                                type: 'array',
                                                items: { type: 'string' },
                                            },
                                            formula: { type: 'string' },
                                            reasoning: {
                                                type: 'object',
                                                properties: {
                                                    occasion_fit: { type: 'string' },
                                                    silhouette_logic: { type: 'string' },
                                                    color_logic: { type: 'string' },
                                                    comfort_practicality: { type: 'string' },
                                                },
                                                required: [
                                                    'occasion_fit',
                                                    'silhouette_logic',
                                                    'color_logic',
                                                    'comfort_practicality',
                                                ],
                                                additionalProperties: false,
                                            },
                                            legacy_reasoning: { type: 'string' },
                                        },
                                        required: [
                                            'rank',
                                            'name',
                                            'item_ids',
                                            'formula',
                                            'reasoning',
                                            'legacy_reasoning',
                                        ],
                                        additionalProperties: false,
                                    },
                                },
                                meta: {
                                    type: 'object',
                                    properties: {
                                        ranking_basis: {
                                            type: 'array',
                                            items: { type: 'string' },
                                        },
                                    },
                                    required: ['ranking_basis'],
                                    additionalProperties: false,
                                },
                            },
                            required: ['outfits', 'meta'],
                            additionalProperties: false,
                        },
                    },
                },
                input: [
                    { role: 'system', content: systemPrompt },
                    { role: 'user', content: userPrompt },
                ],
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

        // Responses API returns output array with message items
        const outputMessage = data.output?.find(o => o.type === 'message');
        const textContent = outputMessage?.content?.find(c => c.type === 'output_text');

        if (!textContent?.text) {
            console.error('OpenAI: no text in response', JSON.stringify(data.output));
            return res.status(500).json({
                success: false,
                error: 'AI returned empty response',
                code: 'AI_ERROR',
            });
        }

        const outfitSuggestions = JSON.parse(textContent.text);

        const enrichedOutfits = outfitSuggestions.outfits.map(outfit => ({
            ...outfit,
            aiModel: AI_MODEL,
            generationParams: {
                occasion,
                timeOfDay,
                customInstructions: customInstructions || undefined,
                location: location || undefined,
            },
        }));

        console.log(`[GENERATE] Generated ${enrichedOutfits.length} outfits for ${occasion}`);

        res.json({
            success: true,
            data: {
                outfits: enrichedOutfits,
            },
        });

        // Server-side analytics: latency + outcome
        const durationMs = Date.now() - startTime;
        trackServer(deviceId, 'outfit generation succeeded (server)', {
            occasion,
            outfit_count: enrichedOutfits.length,
            wardrobe_size: wardrobe.length,
            duration_ms: durationMs,
            model: AI_MODEL,
        });

    } catch (error) {
        const deviceId = getDeviceId(req);
        trackServer(deviceId, 'outfit generation failed (server)', {
            reason: error.message?.substring(0, 100),
        });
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
