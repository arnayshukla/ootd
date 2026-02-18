const express = require('express');
const router = express.Router();
const rateLimit = require('express-rate-limit');
const { Resend } = require('resend');
const Otp = require('../models/Otp');

const resend = process.env.RESEND_API_KEY
    ? new Resend(process.env.RESEND_API_KEY)
    : null;

const FROM_EMAIL = process.env.OTP_FROM_EMAIL || 'OOTD <noreply@ootd.app>';

const sendOtpLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    max: 3,
    message: { success: false, error: 'Too many OTP requests. Try again later.', code: 'OTP_RATE_LIMIT' },
    keyGenerator: (req) => req.ip,
    standardHeaders: true,
    legacyHeaders: false,
});

/**
 * POST /api/otp/send
 * Generate and send OTP to the given email
 * Body: { email, purpose: 'set_email' | 'recover' }
 */
router.post('/send', sendOtpLimiter, async (req, res) => {
    try {
        const { email, purpose } = req.body;
        const deviceId = req.deviceId || req.headers['x-device-id'];

        if (!email || !purpose) {
            return res.status(400).json({
                success: false,
                error: 'Email and purpose are required',
                code: 'VALIDATION_ERROR',
            });
        }

        if (!['set_email', 'recover'].includes(purpose)) {
            return res.status(400).json({
                success: false,
                error: 'Invalid purpose. Must be "set_email" or "recover"',
                code: 'VALIDATION_ERROR',
            });
        }

        if (!deviceId) {
            return res.status(400).json({
                success: false,
                error: 'Device ID required',
                code: 'MISSING_DEVICE_ID',
            });
        }

        await Otp.deleteMany({ email: email.toLowerCase(), purpose });

        const otpCode = Otp.generateOtp();
        const otpHash = Otp.hashOtp(otpCode);

        await Otp.create({
            email: email.toLowerCase(),
            otpHash,
            deviceId,
            purpose,
            expiresAt: new Date(Date.now() + 5 * 60 * 1000), // 5 min TTL
        });

        if (resend) {
            const subjectMap = {
                set_email: 'OOTD - Verify Your Email',
                recover: 'OOTD - Account Recovery Code',
            };

            await resend.emails.send({
                from: FROM_EMAIL,
                to: email,
                subject: subjectMap[purpose],
                html: buildOtpEmail(otpCode, purpose),
            });

            console.log(`[OTP] Sent ${purpose} OTP to ${email}`);
        } else {
            if (process.env.NODE_ENV === 'production') {
                console.error('[OTP] RESEND_API_KEY not configured in production — OTP not sent');
                return res.status(503).json({
                    success: false,
                    error: 'Email service not configured',
                    code: 'EMAIL_SERVICE_UNAVAILABLE',
                });
            }
            console.warn(`[OTP] Dev mode — OTP for ${email}: ${otpCode}`);
        }

        res.json({
            success: true,
            message: 'OTP sent to email',
        });
    } catch (error) {
        console.error('Error sending OTP:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to send OTP',
            code: 'INTERNAL_ERROR',
        });
    }
});

/**
 * POST /api/otp/verify
 * Verify OTP code
 * Body: { email, otp, purpose: 'set_email' | 'recover' }
 */
router.post('/verify', async (req, res) => {
    try {
        const { email, otp, purpose } = req.body;

        if (!email || !otp || !purpose) {
            return res.status(400).json({
                success: false,
                error: 'Email, OTP, and purpose are required',
                code: 'VALIDATION_ERROR',
            });
        }

        const otpRecord = await Otp.findOne({
            email: email.toLowerCase(),
            purpose,
            verified: false,
            expiresAt: { $gt: new Date() }, // Application-level check — TTL cleanup has ~60s lag
        }).sort({ createdAt: -1 });

        if (!otpRecord) {
            return res.status(400).json({
                success: false,
                error: 'OTP expired or not found. Please request a new one.',
                code: 'OTP_NOT_FOUND',
            });
        }

        if (otpRecord.attempts >= 5) {
            await otpRecord.deleteOne();
            return res.status(429).json({
                success: false,
                error: 'Too many failed attempts. Please request a new OTP.',
                code: 'OTP_MAX_ATTEMPTS',
            });
        }

        if (!otpRecord.verifyOtp(otp)) {
            otpRecord.attempts += 1;
            await otpRecord.save();
            return res.status(400).json({
                success: false,
                error: 'Invalid OTP',
                code: 'INVALID_OTP',
                attemptsRemaining: 5 - otpRecord.attempts,
            });
        }

        otpRecord.markVerified();
        await otpRecord.save();

        await Otp.deleteMany({
            email: email.toLowerCase(),
            purpose,
            _id: { $ne: otpRecord._id },
        });

        res.json({
            success: true,
            message: 'OTP verified successfully',
            data: {
                email: otpRecord.email,
                purpose: otpRecord.purpose,
                deviceId: otpRecord.deviceId,
            },
        });
    } catch (error) {
        console.error('Error verifying OTP:', error);
        res.status(500).json({
            success: false,
            error: 'Failed to verify OTP',
            code: 'INTERNAL_ERROR',
        });
    }
});

function buildOtpEmail(otpCode, purpose) {
    const purposeText = purpose === 'set_email'
        ? 'verify your email address for OOTD'
        : 'recover your OOTD account';

    return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 480px; margin: 0 auto; padding: 32px;">
        <h2 style="color: #8B5CF6; margin-bottom: 8px;">OOTD</h2>
        <p style="color: #555; margin-bottom: 24px;">Your verification code to ${purposeText}:</p>
        <div style="background: #F3F0FF; border-radius: 12px; padding: 24px; text-align: center; margin-bottom: 24px;">
            <span style="font-size: 36px; font-weight: bold; letter-spacing: 8px; color: #8B5CF6;">${otpCode}</span>
        </div>
        <p style="color: #888; font-size: 14px;">This code expires in 5 minutes. Do not share it with anyone.</p>
        <hr style="border: none; border-top: 1px solid #eee; margin: 24px 0;" />
        <p style="color: #aaa; font-size: 12px;">If you didn't request this code, you can safely ignore this email.</p>
    </div>`;
}

module.exports = router;
