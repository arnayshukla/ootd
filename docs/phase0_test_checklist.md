# Phase 0 PR #3 — Test Checklist

**Base URL:** `https://ootd-production-0dd9.up.railway.app`
**API Key:** (from api_config.dart)

> Replace `YOUR_API_KEY` and `YOUR_ADMIN_SECRET` with actual values.

---

## 1. Health Check (No Auth)
```bash
curl https://ootd-production-0dd9.up.railway.app/health
```
- [ ] Returns `{"status":"healthy","timestamp":"..."}`

---

## 2. GeoIP Background Update (Check Railway Logs)
- [ ] On deploy, logs show:
  ```
  [GeoIP] 🔄 Starting background database update...
  [GeoIP] ✅ Database updated and reloaded successfully
  [GeoIP] 🧪 Verification: 8.8.8.8 → US, N/A
  ```

---

## 3. JWT Auth — Registration
```bash
curl -X POST https://ootd-production-0dd9.up.railway.app/api/user/register \
  -H "Content-Type: application/json" \
  -H "x-api-key: YOUR_API_KEY" \
  -d '{"deviceId": "test-device-001", "profile": {"name": "Arnay"}}'
```
- [ ] Returns `201` with `token` field (JWT string)
- [ ] Response includes `isNew: true`
- [ ] Railway logs show: `[USER] New user registered: test-dev... | Geo saved: {...}`
- [ ] Railway logs show: `[GeoIP] POST /api/user/register | IP: x.x.x.x → IN, ...`

**Save the token:** `export TOKEN=<paste_jwt_here>`

---

## 4. JWT Auth — Protected Route
```bash
# WITH token (should work)
curl https://ootd-production-0dd9.up.railway.app/api/user/test-device-001 \
  -H "Authorization: Bearer $TOKEN"
```
- [ ] Returns `200` with user data

```bash
# WITHOUT token (should fail)
curl https://ootd-production-0dd9.up.railway.app/api/user/test-device-001
```
- [ ] Returns `401` with `MISSING_TOKEN`

```bash
# WITH bad token (should fail)
curl https://ootd-production-0dd9.up.railway.app/api/user/test-device-001 \
  -H "Authorization: Bearer invalid_token_here"
```
- [ ] Returns `401` with `INVALID_TOKEN`

---

## 5. JWT — Token Refresh
```bash
curl -X POST https://ootd-production-0dd9.up.railway.app/api/user/refresh-token \
  -H "Authorization: Bearer $TOKEN"
```
- [ ] Returns `200` with new `token`

---

## 6. OTP — Send
```bash
curl -X POST https://ootd-production-0dd9.up.railway.app/api/otp/send \
  -H "Content-Type: application/json" \
  -H "x-api-key: YOUR_API_KEY" \
  -H "x-device-id: test-device-001" \
  -d '{"email": "your-email@gmail.com", "purpose": "set_email"}'
```
- [ ] Returns `200` with `"OTP sent to email"`
- [ ] Check inbox for OTP email (or Railway logs if Resend not configured: `[OTP] Resend not configured. OTP for...`)
- [ ] Email has OOTD branding with 6-digit code

---

## 7. OTP — Verify
```bash
curl -X POST https://ootd-production-0dd9.up.railway.app/api/otp/verify \
  -H "Content-Type: application/json" \
  -H "x-api-key: YOUR_API_KEY" \
  -d '{"email": "your-email@gmail.com", "otp": "123456", "purpose": "set_email"}'
```
- [ ] With correct OTP → `200` `"OTP verified successfully"`
- [ ] With wrong OTP → `400` `"Invalid OTP"` + `attemptsRemaining`
- [ ] After 5 wrong attempts → `429` `"Too many failed attempts"`

---

## 8. OTP — Rate Limiting
```bash
# Send 4 OTPs rapidly (4th should be blocked)
for i in 1 2 3 4; do
  curl -s -X POST https://ootd-production-0dd9.up.railway.app/api/otp/send \
    -H "Content-Type: application/json" \
    -H "x-api-key: YOUR_API_KEY" \
    -H "x-device-id: test-device-001" \
    -d '{"email": "test@test.com", "purpose": "set_email"}' | jq .
done
```
- [ ] First 3 succeed, 4th returns `429` `"Too many OTP requests"`

---

## 9. GeoIP — Verify Geo Data on User
```bash
curl https://ootd-production-0dd9.up.railway.app/api/user/test-device-001 \
  -H "Authorization: Bearer $TOKEN"
```
- [ ] Response includes `lastGeo` with country/city/timezone (if public IP resolved)

---

## 10. Admin — GeoIP DB Update
```bash
curl -X POST https://ootd-production-0dd9.up.railway.app/api/admin/update-geoip \
  -H "x-admin-secret: YOUR_ADMIN_SECRET"
```
- [ ] Returns `200` `"GeoIP database updated and reloaded"`

```bash
# Without secret (should fail)
curl -X POST https://ootd-production-0dd9.up.railway.app/api/admin/update-geoip
```
- [ ] Returns `403` `"Forbidden"`

---

## 11. User Update with Geo Logging
```bash
curl -X PUT https://ootd-production-0dd9.up.railway.app/api/user/test-device-001 \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"profile": {"name": "Arnay Updated"}}'
```
- [ ] Returns `200`
- [ ] Railway logs show: `[USER] Updated: test-dev... | Geo updated: IN, ...`

---

## 12. Flutter App E2E (on device)
- [ ] Fresh install → auto-registers → receives JWT → stores in secure storage
- [ ] Subsequent API calls use `Authorization: Bearer` header
- [ ] Wardrobe sync works with JWT auth
- [ ] Outfit generation works with JWT auth

---

## Cleanup
```bash
curl -X DELETE https://ootd-production-0dd9.up.railway.app/api/user/test-device-001 \
  -H "Authorization: Bearer $TOKEN"
```
- [ ] Test user deleted
