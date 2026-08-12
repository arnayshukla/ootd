const mongoose = require('mongoose');

const outfitSchema = new mongoose.Schema({
    // Link to user
    deviceId: {
        type: String,
        required: true,
        index: true,
    },

    // App's local UUID for this outfit
    localId: {
        type: String,
        required: true,
    },

    // Outfit composition
    itemLocalIds: [{
        type: String,
        required: true,
    }],

    // Outfit metadata
    name: { type: String },
    occasion: { type: String },
    timeOfDay: { type: String },

    // Wear tracking
    wearCount: { type: Number, default: 0 },
    repeatAfterCount: { type: Number, default: 3 },
    lastWornAt: { type: Date },
    isFavorite: { type: Boolean, default: false },

    // AI generation details
    aiGenerated: { type: Boolean, default: false },
    creationMode: {
        type: String,
        enum: ['manual', 'assisted', 'generated'],
    },
    anchorItemLocalId: { type: String },
    aiInteractionCount: { type: Number, default: 0 },
    acceptedSuggestionCount: { type: Number, default: 0 },
    aiReasoning: { type: String },
    aiModel: { type: String }, // e.g., 'gpt-4o-mini'
    
    // Generation parameters (for reference/debugging)
    generationParams: {
        occasion: { type: String },
        timeOfDay: { type: String },
        customInstructions: { type: String },
        location: {
            country: String,
            city: String,
            timezone: String,
        },
        userAge: { type: Number },
        userBmi: { type: Number },
        userHeight: { type: Number },
        userWeight: { type: Number },
        userGender: { type: String },
    },

    // Sync metadata
    syncedAt: { type: Date, default: Date.now },
    createdAt: { type: Date, default: Date.now },
    updatedAt: { type: Date, default: Date.now },

    // Soft delete
    isDeleted: { type: Boolean, default: false },
    deletedAt: { type: Date },
});

// Compound index for efficient queries
outfitSchema.index({ deviceId: 1, localId: 1 }, { unique: true });
outfitSchema.index({ deviceId: 1, isDeleted: 1 });
outfitSchema.index({ deviceId: 1, occasion: 1 });
outfitSchema.index({ deviceId: 1, isFavorite: 1 });

// Update timestamps on save
outfitSchema.pre('save', function(next) {
    this.updatedAt = new Date();
    this.syncedAt = new Date();
    next();
});

const Outfit = mongoose.model('Outfit', outfitSchema);

module.exports = Outfit;
