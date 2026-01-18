const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
    // Primary identifier - device-generated UUID
    deviceId: {
        type: String,
        required: true,
        unique: true,
        index: true,
    },

    // Optional email for recovery
    email: {
        type: String,
        lowercase: true,
        trim: true,
        sparse: true, // Allows null/undefined, but unique when present
        // Note: Index defined at schema level below (not here to avoid duplicate)
    },

    // User profile (synced from app)
    profile: {
        name: { type: String, default: '' },
        age: { type: Number },
        height: { type: Number }, // in cm
        weight: { type: Number }, // in kg
        gender: { type: String, enum: ['male', 'female', 'nonBinary', 'preferNotToSay', null] },
        heightUnit: { type: String, enum: ['cm', 'feetInches'], default: 'cm' },
    },

    // User preferences
    preferences: {
        cloudSyncEnabled: { type: Boolean, default: true },
        imageBackupEnabled: { type: Boolean, default: false },
        laundryThreshold: { type: Number, default: 5 },
        outfitRepeatCount: { type: Number, default: 3 },
    },

    // App metadata
    metadata: {
        appVersion: { type: String },
        platform: { type: String, enum: ['ios', 'android', 'unknown'], default: 'unknown' },
        lastSyncedAt: { type: Date },
        // Cloudflare headers (for analytics/debugging)
        cfHeaders: {
            country: String,
            city: String,
            timezone: String,
            ip: String, // Consider privacy implications
        },
    },

    // Timestamps
    createdAt: { type: Date, default: Date.now },
    updatedAt: { type: Date, default: Date.now },
});

// Update `updatedAt` on save
userSchema.pre('save', function(next) {
    this.updatedAt = new Date();
    next();
});

// Index for email recovery lookup
userSchema.index({ email: 1 }, { sparse: true });

// Virtual for BMI calculation
userSchema.virtual('bmi').get(function() {
    if (this.profile.height && this.profile.weight) {
        const heightInMeters = this.profile.height / 100;
        return this.profile.weight / (heightInMeters * heightInMeters);
    }
    return null;
});

// Ensure virtuals are included in JSON output
userSchema.set('toJSON', { virtuals: true });

const User = mongoose.model('User', userSchema);

module.exports = User;
