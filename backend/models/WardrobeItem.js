const mongoose = require('mongoose');

const wardrobeItemSchema = new mongoose.Schema({
    // Link to user
    deviceId: {
        type: String,
        required: true,
        index: true,
    },

    // App's local UUID for this item
    localId: {
        type: String,
        required: true,
    },

    // Category and classification
    category: {
        type: String,
        required: true,
        // Matches ClothingCategory enum in app
    },

    // Visual attributes
    dominantColor: { type: String }, // Hex color
    colors: [{ type: String }], // Additional colors

    // Material and style
    material: { type: String },
    customMaterial: { type: String }, // When material is 'other'
    pattern: { type: String },
    fit: { type: String },
    style: { type: String },

    // Seasons (can have multiple)
    seasons: [{ type: String }],

    // Sizes (context-dependent)
    size: { type: String }, // Letter size (XS, S, M, L, etc.)
    numericSize: { type: String }, // For bottoms (28, 30, 32, etc.)
    footwearSize: { type: String }, // For shoes

    // Optional details
    brand: { type: String },
    notes: { type: String },

    // Ethnic wear specific
    occasion: { type: String }, // For ethnic wear
    drapingStyle: { type: String }, // For sarees

    // Wear tracking
    wearCount: { type: Number, default: 0 },
    laundryThreshold: { type: Number, default: 5 },
    inLaundry: { type: Boolean, default: false },
    isFavorite: { type: Boolean, default: false },
    lastWornAt: { type: Date },

    // Image (optional cloud backup)
    imageUrl: { type: String }, // Cloudflare R2 URL
    imageBackedUp: { type: Boolean, default: false },

    // Sync metadata
    syncedAt: { type: Date, default: Date.now },
    createdAt: { type: Date, default: Date.now },
    updatedAt: { type: Date, default: Date.now },

    // Soft delete
    isDeleted: { type: Boolean, default: false },
    deletedAt: { type: Date },
});

// Compound index for efficient queries
wardrobeItemSchema.index({ deviceId: 1, localId: 1 }, { unique: true });
wardrobeItemSchema.index({ deviceId: 1, isDeleted: 1 });
wardrobeItemSchema.index({ deviceId: 1, category: 1 });

// Update timestamps on save
wardrobeItemSchema.pre('save', function (next) {
    this.updatedAt = new Date();
    this.syncedAt = new Date();
    next();
});

const WardrobeItem = mongoose.model('WardrobeItem', wardrobeItemSchema);

module.exports = WardrobeItem;
