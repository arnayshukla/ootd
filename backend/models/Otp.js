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
    createdAt: {
        type: Date,
        default: Date.now,
        expires: 300, // TTL index: auto-delete after 5 minutes
    },
});

otpSchema.index({ email: 1, purpose: 1 });

otpSchema.statics.generateOtp = function () {
    return crypto.randomInt(100000, 999999).toString();
};

otpSchema.statics.hashOtp = function (otp) {
    return crypto.createHash('sha256').update(otp).digest('hex');
};

otpSchema.methods.verifyOtp = function (otp) {
    const hash = crypto.createHash('sha256').update(otp).digest('hex');
    return hash === this.otpHash;
};

const Otp = mongoose.model('Otp', otpSchema);

module.exports = Otp;
