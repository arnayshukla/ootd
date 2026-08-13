const Joi = require('joi');

/**
 * Request validation middleware factory
 */
const validate = (schema, property = 'body') => {
    return (req, res, next) => {
        const { error, value } = schema.validate(req[property], {
            abortEarly: false,
            stripUnknown: true,
        });

        if (error) {
            const errors = error.details.map(detail => ({
                field: detail.path.join('.'),
                message: detail.message,
            }));

            return res.status(400).json({
                success: false,
                error: 'Validation failed',
                code: 'VALIDATION_ERROR',
                details: errors,
            });
        }

        // Replace request data with validated/sanitized data
        req[property] = value;
        next();
    };
};

// ==================== User Schemas ====================

const registerSchema = Joi.object({
    deviceId: Joi.string().uuid().required(),
    email: Joi.string().email().optional().allow('', null),
    profile: Joi.object({
        name: Joi.string().max(100).optional().allow('', null),
        age: Joi.number().integer().min(13).max(120).optional().allow(null),
        height: Joi.number().min(50).max(300).optional().allow(null), // cm
        weight: Joi.number().min(20).max(500).optional().allow(null), // kg
        gender: Joi.string().valid('male', 'female', 'nonBinary', 'preferNotToSay').optional().allow(null),
        heightUnit: Joi.string().valid('cm', 'feetInches').optional().allow(null),
    }).optional(),
    preferences: Joi.object({
        cloudSyncEnabled: Joi.boolean().optional(),
        imageBackupEnabled: Joi.boolean().optional(),
        laundryThreshold: Joi.number().integer().min(1).max(100).optional(),
        outfitRepeatCount: Joi.number().integer().min(1).max(100).optional(),
    }).optional(),
    metadata: Joi.object({
        appVersion: Joi.string().max(20).optional(),
        platform: Joi.string().valid('ios', 'android', 'unknown').optional(),
    }).optional(),
});

const updateUserSchema = Joi.object({
    email: Joi.string().email().optional().allow('', null),
    profile: Joi.object({
        name: Joi.string().max(100).optional(),
        age: Joi.number().integer().min(13).max(120).optional(),
        height: Joi.number().min(50).max(300).optional(),
        weight: Joi.number().min(20).max(500).optional(),
        gender: Joi.string().valid('male', 'female', 'nonBinary', 'preferNotToSay').optional().allow(null),
        heightUnit: Joi.string().valid('cm', 'feetInches').optional(),
    }).optional(),
    preferences: Joi.object({
        cloudSyncEnabled: Joi.boolean().optional(),
        imageBackupEnabled: Joi.boolean().optional(),
        laundryThreshold: Joi.number().integer().min(1).max(100).optional(),
        outfitRepeatCount: Joi.number().integer().min(1).max(100).optional(),
    }).optional(),
    metadata: Joi.object({
        appVersion: Joi.string().max(20).optional(),
        platform: Joi.string().valid('ios', 'android', 'unknown').optional(),
    }).optional(),
});

const recoverSchema = Joi.object({
    email: Joi.string().email().required(),
});

// ==================== Wardrobe Schemas ====================

const wardrobeItemSchema = Joi.object({
    localId: Joi.string().uuid().required(),
    category: Joi.string().required(),
    dominantColor: Joi.string().optional().allow('', null),
    colors: Joi.array().items(Joi.string()).optional(),
    material: Joi.string().optional().allow('', null),
    customMaterial: Joi.string().optional().allow('', null),
    pattern: Joi.string().optional().allow('', null),
    fit: Joi.string().optional().allow('', null),
    style: Joi.string().optional().allow('', null),
    seasons: Joi.array().items(Joi.string()).optional(),
    size: Joi.string().optional().allow('', null),
    numericSize: Joi.string().optional().allow('', null),
    footwearSize: Joi.string().optional().allow('', null),
    brand: Joi.string().max(100).optional().allow('', null),
    notes: Joi.string().max(500).optional().allow('', null),
    occasion: Joi.string().optional().allow('', null),
    drapingStyle: Joi.string().optional().allow('', null),
    wearCount: Joi.number().integer().min(0).optional(),
    laundryThreshold: Joi.number().integer().min(1).max(100).optional(),
    inLaundry: Joi.boolean().optional(),
    lastWornAt: Joi.date().iso().optional().allow(null),
    createdAt: Joi.date().iso().optional(),
    updatedAt: Joi.date().iso().optional(),
    isDeleted: Joi.boolean().optional(),
});

const wardrobeSyncSchema = Joi.object({
    items: Joi.array().items(wardrobeItemSchema).required(),
});

// ==================== Outfit Schemas ====================

const outfitSchema = Joi.object({
    localId: Joi.string().uuid().required(),
    itemLocalIds: Joi.array().items(Joi.string()).min(1).required(),
    name: Joi.string().max(100).optional().allow('', null),
    occasion: Joi.string().optional().allow('', null),
    timeOfDay: Joi.string().optional().allow('', null),
    wearCount: Joi.number().integer().min(0).optional(),
    repeatAfterCount: Joi.number().integer().min(1).max(100).optional(),
    lastWornAt: Joi.date().iso().optional().allow(null),
    isFavorite: Joi.boolean().optional(),
    aiGenerated: Joi.boolean().optional(),
    creationMode: Joi.string().valid('manual', 'assisted', 'generated').optional(),
    anchorItemLocalId: Joi.string().uuid().optional().allow(null),
    aiInteractionCount: Joi.number().integer().min(0).optional(),
    acceptedSuggestionCount: Joi.number().integer().min(0).optional(),
    aiReasoning: Joi.string().max(1000).optional().allow('', null),
    aiModel: Joi.string().optional().allow('', null),
    generationParams: Joi.object({
        occasion: Joi.string().optional(),
        timeOfDay: Joi.string().optional(),
        customInstructions: Joi.string().optional().allow(''),
        location: Joi.object({
            country: Joi.string().optional(),
            city: Joi.string().optional(),
            timezone: Joi.string().optional(),
        }).optional(),
        userAge: Joi.number().optional(),
        userBmi: Joi.number().optional(),
        userHeight: Joi.number().optional(),
        userWeight: Joi.number().optional(),
        userGender: Joi.string().optional(),
    }).optional(),
    createdAt: Joi.date().iso().optional(),
    updatedAt: Joi.date().iso().optional(),
    isDeleted: Joi.boolean().optional(),
});

const outfitSyncSchema = Joi.object({
    outfits: Joi.array().items(outfitSchema).required(),
});

// ==================== Outfit Generation Schema ====================

const generateOutfitSchema = Joi.object({
    occasion: Joi.string().required(),
    timeOfDay: Joi.string().optional(),
    wardrobe: Joi.array().items(Joi.object({
        id: Joi.string().required(),
        type: Joi.string().required(),
        color: Joi.string().optional().allow(''),
        material: Joi.string().optional().allow(''),
        style: Joi.string().optional().allow(''),
        fit: Joi.string().optional().allow(''),
        notes: Joi.string().optional().allow(''),
        brand: Joi.string().optional().allow(''),
        outfitCount: Joi.number().integer().min(0).optional(),
        isFavorite: Joi.boolean().optional(),
    })).min(2).required(),
    customInstructions: Joi.string().max(500).optional().allow(''),
    location: Joi.object({
        country: Joi.string().optional(),
        city: Joi.string().optional(),
        timezone: Joi.string().optional(),
    }).optional(),
});

const studioSlots = [
    'upperBody', 'lowerBody', 'onePiece', 'outerwear', 'footwear', 'accessory',
];

const assistItemSchema = Joi.object({
    slot: Joi.string().valid(...studioSlots).required(),
    itemId: Joi.string().uuid().required(),
    type: Joi.string().max(100).required(),
    color: Joi.string().max(60).required(),
    material: Joi.string().max(100).required(),
    style: Joi.string().max(100).required(),
    fit: Joi.string().max(100).required(),
    pinned: Joi.boolean().optional(),
    outfitCount: Joi.number().integer().min(0).optional(),
    isFavorite: Joi.boolean().optional(),
});

const assistOutfitSchema = Joi.object({
    action: Joi.string().valid('suggest_next', 'swap', 'complete', 'explain').required(),
    targetSlot: Joi.string().valid(...studioSlots).allow(null).required(),
    occasion: Joi.string().max(100).required(),
    timeOfDay: Joi.string().max(100).required(),
    instruction: Joi.string().max(300).optional().allow(''),
    canvas: Joi.array().items(assistItemSchema).max(6).required(),
    candidates: Joi.array().items(assistItemSchema).max(32).required(),
}).custom((value, helpers) => {
    if (['suggest_next', 'swap'].includes(value.action) && !value.targetSlot) {
        return helpers.error('any.invalid');
    }
    if (['complete', 'explain'].includes(value.action) && value.targetSlot !== null) {
        return helpers.error('any.invalid');
    }
    if (value.action !== 'explain' && value.candidates.length === 0) {
        return helpers.error('array.min');
    }
    return value;
}, 'assist action contract');

const generateTripSchema = Joi.object({
    destination: Joi.string().optional().allow(''),
    occasion: Joi.string().required(),
    startDate: Joi.string().required(),
    endDate: Joi.string().required(),
    wardrobe: Joi.array().items(Joi.object({
        id: Joi.string().required(),
        type: Joi.string().required(),
        color: Joi.string().optional().allow(''),
        material: Joi.string().optional().allow(''),
        style: Joi.string().optional().allow(''),
        fit: Joi.string().optional().allow(''),
        notes: Joi.string().optional().allow(''),
        brand: Joi.string().optional().allow(''),
        outfitCount: Joi.number().integer().min(0).optional(),
        isFavorite: Joi.boolean().optional(),
    })).min(2).required(),
    customInstructions: Joi.string().max(500).optional().allow(''),
    location: Joi.object({
        country: Joi.string().optional(),
        city: Joi.string().optional(),
        timezone: Joi.string().optional(),
    }).optional(),
});

module.exports = {
    validate,
    schemas: {
        register: registerSchema,
        updateUser: updateUserSchema,
        recover: recoverSchema,
        wardrobeItem: wardrobeItemSchema,
        wardrobeSync: wardrobeSyncSchema,
        outfit: outfitSchema,
        outfitSync: outfitSyncSchema,
        generateOutfit: generateOutfitSchema,
        assistOutfit: assistOutfitSchema,
        generateTrip: generateTripSchema,
    },
};
