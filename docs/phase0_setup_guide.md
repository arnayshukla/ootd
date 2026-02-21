# Phase 0: Infrastructure Setup Guide

## Your Actionables (Step by Step)

---

## Step 1: Resend Setup (Email OTP)
**Time: ~5 mins**

1. Go to [resend.com](https://resend.com/) and sign up
2. Click **"API Keys"** → **"Create API Key"**
3. Name it: `ootd-production`
4. Copy the API key (starts with `re_`)

**Give me:**
```
RESEND_API_KEY=re_xxxxxxxxxx
```

5. Go to **"Domains"** → Add your domain OR use free `onboarding@resend.dev` for testing

**Give me:** Your sender email (e.g., `noreply@yourdomain.com` or `onboarding@resend.dev`)

---

## Step 2: PostHog Setup (Analytics)
**Time: ~5 mins**

1. Go to [posthog.com](https://posthog.com/) and sign up
2. Create new project: `OOTD`
3. Select **Cloud (US)** or **Cloud (EU)**
4. Go to **Project Settings** → Copy:
   - **Project API Key** (starts with `phc_`)
   - **Host** (e.g., `https://us.i.posthog.com`)

**Give me:**
```
POSTHOG_API_KEY=phc_xxxxxxxxxx
POSTHOG_HOST=https://us.i.posthog.com
```

---

## Step 3: Railway Environment Variables
**Time: ~2 mins**

Add these to Railway → Your backend service → **Variables**:

```
RESEND_API_KEY=re_xxxxxxxxxx
RESEND_FROM_EMAIL=noreply@yourdomain.com
POSTHOG_API_KEY=phc_xxxxxxxxxx
POSTHOG_HOST=https://us.i.posthog.com
```

Click **Deploy** to apply changes.

---

## No Cloudflare Needed! ✅

We're using **ip-api.com** for geo-location instead of Cloudflare:
- Free tier: Unlimited for non-commercial use
- No setup required — I'll implement this in the backend code
- Caches IP lookups to reduce API calls

---

## Summary Checklist

| Step | Service | Status |
|------|---------|--------|
| 1 | Resend API Key | ⬜ |
| 2 | PostHog API Key + Host | ⬜ |
| 3 | Railway env vars updated | ⬜ |

---

**Once complete, share the keys and I'll implement the backend!**
