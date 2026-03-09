const express = require('express');
const router = express.Router();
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
 * POST /api/trips/pack
 * Generate trip packing list and outfits
 */
router.post('/pack', validate(schemas.generateTrip), async (req, res) => {
    try {
        const {
            destination,
            occasion,
            startDate,
            endDate,
            wardrobe,
            bmi,
            height,
            weight,
            gender,
            age,
            customInstructions,
        } = req.body;

        const location = req.body.location || req.geo || null;
        const startTime = Date.now();
        const deviceId = getDeviceId(req);

        // Fallback to destination if available, otherwise geo IP
        const finalDest = destination || location?.city || location?.country || 'unknown';

        console.log(`[PACK] Destination location: ${finalDest}, Occasion: ${occasion}, Dates: ${startDate} to ${endDate}, Items: ${wardrobe.length}`);

        const AI_MODEL = 'gpt-4.1-mini';

        const systemPrompt = `You are a professional, inclusive travel fashion stylist.

You generate a smart packing list and day-by-day outfits using ONLY the provided wardrobe items
and ONLY the provided item IDs. You never invent items.

────────────────────────
TRIP PACKING RULES (NON-NEGOTIABLE)
────────────────────────
1. Analyze the destination location, date range, and occasion to infer the expected weather, climate, and cultural norms.
2. Select a versatile capsule wardrobe from the provided items. Output these IDs in the \`packing_list\` array.
3. Using ONLY the items selected in the \`packing_list\`, construct a logical sequence of outfits for the trip.

────────────────────────
OUTFIT LOGIC Rules
────────────────────────
1. Each outfit MUST include exactly ONE base structure:
   - Top + Bottom
     • Top ∈ {T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater, Top, Sweatshirt, Kurta}
     • Bottom ∈ {Jeans, Pants, Trousers, Chinos, Shorts, Skirt, Leggings, Joggers}
   OR
   - Dress or Jumpsuit (standalone)
   OR
   - Ethnic wear combinations (Saree, Lehenga, Salwar Kameez, etc.)

2. Optional additions (only if available in the packing list):
   - Footwear
   - Outerwear
   - Accessories

────────────────────────
STYLING LOGIC
────────────────────────
• Create versatile combinations so items can be worn multiple times across the trip
• In reasoning text, use ONLY descriptive color names (e.g. "warm red", "charcoal grey", "navy blue") — NEVER use hex codes
• Prioritize comfort, packability, and layering

────────────────────────
DIVERSITY & INCLUSIVITY
────────────────────────
• Treat clothing as gender-neutral unless explicitly stated otherwise
• Avoid gender stereotypes
• Do not make body judgments
• Never reference height, weight, or BMI explicitly in output
• Ensure age-appropriate recommendations`;

        // Build user prompt
        let userPrompt = ``;
        if (destination) {
            userPrompt += `Destination Location: ${destination}\n`;
        } else if (location) {
            const parts = [location.city, location.country].filter(Boolean);
            if (parts.length > 0) {
                userPrompt += `Destination Location: ${parts.join(', ')}\n`;
            }
        }
        if (startDate && endDate) {
            userPrompt += `Date Range: ${startDate} to ${endDate}\n`;
        }
        userPrompt += `Occasion/Activities: ${occasion}\n`;

        if (age) userPrompt += `User Age: ${age}\n`;
        if (gender) userPrompt += `User Gender: ${gender}\n`;
        if (height && weight) {
            userPrompt += `User Height: ${height.toFixed(0)} cm\n`;
            userPrompt += `User Weight: ${weight.toFixed(1)} kg\n`;
        }
        if (bmi) userPrompt += `User BMI: ${bmi.toFixed(1)}\n`;

        if (customInstructions && customInstructions.trim()) {
            userPrompt += `\nUser Instructions: ${customInstructions.trim()}\n`;
        }

        userPrompt += '\nAvailable wardrobe items to pack from:\n';
        wardrobe.forEach(item => {
            const safeColor = (item.color || 'unknown color').replace(/#[0-9a-fA-F]{3,8}/g, '').trim() || 'unknown color';
            let line = `- ${item.id}: ${item.type} (${safeColor}, ${item.material || 'unknown material'}, ${item.style || 'casual'} style, ${item.fit || 'regular'} fit)`;
            if (item.outfitCount !== undefined) line += ` [used in ${item.outfitCount} outfit${item.outfitCount !== 1 ? 's' : ''}]`;
            if (item.isFavorite) line += ` [FAVORITE]`;
            if (item.notes) line += ` [Note: ${item.notes}]`;
            userPrompt += line + '\n';
        });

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
                        name: 'trip_packing_response',
                        strict: true,
                        schema: {
                            type: 'object',
                            properties: {
                                packing_list: {
                                    type: 'array',
                                    description: 'The IDs of the items selected for the capsule wardrobe',
                                    items: { type: 'string' },
                                },
                                outfits: {
                                    type: 'array',
                                    items: {
                                        type: 'object',
                                        properties: {
                                            name: { type: 'string' },
                                            item_ids: {
                                                type: 'array',
                                                description: 'Must only contain IDs from the packing_list',
                                                items: { type: 'string' },
                                            },
                                            reasoning: {
                                                type: 'object',
                                                properties: {
                                                    climate_fit: { type: 'string' },
                                                    activity_fit: { type: 'string' },
                                                    layering_strategy: { type: 'string' },
                                                },
                                                required: [
                                                    'climate_fit',
                                                    'activity_fit',
                                                    'layering_strategy',
                                                ],
                                                additionalProperties: false,
                                            },
                                        },
                                        required: [
                                            'name',
                                            'item_ids',
                                            'reasoning',
                                        ],
                                        additionalProperties: false,
                                    },
                                },
                                meta: {
                                    type: 'object',
                                    properties: {
                                        estimated_weather: { type: 'string' },
                                        packing_strategy: { type: 'string' },
                                    },
                                    required: ['estimated_weather', 'packing_strategy'],
                                    additionalProperties: false,
                                },
                            },
                            required: ['packing_list', 'outfits', 'meta'],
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

        const tripPlan = JSON.parse(textContent.text);

        console.log(`[PACK] Generated ${tripPlan.packing_list.length} packed items and ${tripPlan.outfits.length} outfits`);

        res.json({
            success: true,
            data: tripPlan,
        });

        const durationMs = Date.now() - startTime;
        trackServer(deviceId, 'trip packing generated (server)', {
            occasion,
            packed_count: tripPlan.packing_list.length,
            outfit_count: tripPlan.outfits.length,
            wardrobe_size: wardrobe.length,
            duration_ms: durationMs,
            model: AI_MODEL,
        });

    } catch (error) {
        const deviceId = getDeviceId(req);
        trackServer(deviceId, 'trip packing failed (server)', {
            reason: error.message?.substring(0, 100),
        });
        console.error('Error generating packing list:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to generate packing list',
            code: 'INTERNAL_ERROR',
            message: error.message,
        });
    }
});

module.exports = router;
