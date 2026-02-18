const mongoose = require('mongoose');
const crypto = require('crypto');

const otpSchema = new mongoose.Schema({
    email: {
        type: String,
        required: true,
        lowercase: true,
        trim: true,
        index: true,
    },
    otpHash: {
        type: String,
        required: true,
    },
    deviceId: {
        type: String,
        required: true,
    },
    purpose: {
        type: String,
        enum: ['set_email', 'recover'],
        required: true,
    },
    attempts: {
        type: Number,
        default: 0,
    },
    verified: {
        type: Boolean,
        default: false,
    },
    // TTL field: controls when MongoDB auto-deletes the document.
    // Initially set to createdAt (5 min from creation).
    // When OTP is verified, this is bumped to verifiedAt + 10 min
    // so the /recover endpoint has time to read the verified doc.
    expiresAt: {
        type: Date,
        required: true,
        index: { expireAfterSeconds: 0 }, // TTL index: delete when now >= expiresAt
    },
    createdAt: {
        type: Date,
        default: Date.now,
    },
});

otpSchema.index({ email: 1, purpose: 1 });

otpSchema.statics.generateOtp = function () {
    return crypto.randomInt(100000, 1000000).toString();
};

otpSchema.statics.hashOtp = function (otp) {
    return crypto.createHash('sha256').update(otp).digest('hex');
};

otpSchema.methods.verifyOtp = function (otp) {
    const hash = crypto.createHash('sha256').update(otp).digest('hex');
    return hash === this.otpHash;
};

/**
 * Mark OTP as verified and extend its TTL.
 * Gives the client 10 more minutes to call /recover after verification.
 */
otpSchema.methods.markVerified = function () {
    this.verified = true;
    this.expiresAt = new Date(Date.now() + 10 * 60 * 1000); // 10 min from now
};

const Otp = mongoose.model('Otp', otpSchema);

module.exports = Otp;
