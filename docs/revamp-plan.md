# OOTD Revamp -- Implementation Plan

Reconciled from raw notes, code analysis, and the Antigravity plan. All decisions confirmed.

---

## Confirmed Decisions

- **Auth:** Per-device JWT for all endpoints (shared API key only for initial registration)
- **AI Model:** GPT-4.1-mini (~$4.80/month at 100 gen/day, best value)
- **Email Provider:** Resend (100/day free, permanent free tier, great DX)
- **GeoIP:** `geoip-lite` Node.js library for AI prompt location context; PostHog GeoIP for analytics
- **Sync Default:** Cloud sync WITH cropped wardrobe images enabled by default + one-time opt-out prompt
- **Outfit Display:** Show all 3 ranked outfits in horizontal carousel with individual save buttons
- **Favorites:** Add `isFavorite` field to ClothingItem, prioritized in AI prompt
- **Custom Instructions:** Replace locked categories with free-text input
- **Release Crash:** Include as P0 -- investigate and fix

---

## Phase 0: Infrastructure Setup [DONE - PR #3]

**Branch:** `infra/jwt-otp-geoip`

### Backend

- JWT auth system (`middleware/jwt.js`) with 30-day expiry and 7-day refresh window
- GeoIP middleware (`middleware/geoip.js`) using `geoip-lite` for location resolution
- OTP model and routes (`models/Otp.js`, `routes/otp.js`) with Resend email, SHA-256 hashing, 5-min TTL, rate limiting
- User model: replaced `cfHeaders` with `lastGeo`, added `stats` and `lastActiveAt` fields
- Route auth: register uses API key (bootstrap), all other routes require JWT
- Recovery endpoint now requires prior OTP verification
- Outfit generation: accepts `age`, `customInstructions`, `location`; model upgraded to `gpt-4.1-mini`; sends `outfit_count` and `isFavorite` per item; removed locked categories
- Wardrobe/outfit sync updates user stats (itemCount, outfitCount, categoryBreakdown)
- Removed legacy `/api/generate-outfit` endpoint

### Flutter

- `AuthService` (`lib/services/auth_service.dart`) using `flutter_secure_storage` for JWT management
- `ApiConfig`: removed hardcoded OpenAI constants, added OTP and refresh-token endpoints
- `SyncService`: uses JWT auth headers, saves token on registration, added OTP send/verify
- `LLMOutfitService`: uses JWT auth, sends age/customInstructions/outfitCount/isFavorite; removed dead direct-OpenAI code path
- `outfit_screen`: passes user age to generation, removed `lockedCategories` param

### New Environment Variables (Railway)

| Variable | Value |
|---|---|
| `JWT_SECRET` | Random 64-char hex string for signing JWTs |
| `RESEND_API_KEY` | From Resend dashboard (Settings > API Keys) |
| `OTP_FROM_EMAIL` | `OOTD <noreply@ootd.arnayshukla.com>` |

---

## Phase 1: Critical Bug Fixes + BugBot Issues

**Branch:** `fix/camera-release-bugbot`

### P0 Fixes

**iOS Camera Crash (B1):**

- Verify `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` in `Info.plist`
- Add runtime permission requests before opening camera/gallery
- Update `camera` plugin if needed (test with `^0.11.x`)
- Test on physical iPhone

**Release Build Crash:**

- Compare debug vs release build configurations in Xcode
- Check TFLite model loading in release mode (common source of release-only crashes)
- Review native dependencies: `camera`, `image_picker`, `tflite_flutter`, `crop_your_image`
- Check for missing assets in release bundle
- Add crash reporting for release builds

### BugBot Fixes (from PR #1 and PR #2)

**`ClothingItem.copyWith` missing custom fields:**

- Add `customFitName`, `customStyleName`, `customPatternName` to `copyWith` method
- Regenerate Hive adapter with `flutter pub run build_runner build`

**Custom values lost when re-editing grid items:**

- Update `ItemReviewScreen` to accept `custom*` field parameters
- Pass custom values from `ItemGridReviewScreen._editItem()` to `ItemReviewScreen`

**Missing `mounted` checks:**

- Add `mounted` guard before `setState` at lines 710-713 and 771-774 in `outfit_screen.dart`

### Other Bug Fixes

**Snackbar sticky + non-functional action (B2):**

- Fix context issue: use parent navigator context, not bottom sheet context
- Auto-dismiss snackbar after duration

**AI Reasoning not showing on iOS (B3):**

- Add debug logging to trace `aiReasoning` through: LLM response -> parsing -> Hive save -> Hive read -> UI render
- Check Hive serialization of `aiReasoning` field on iOS
- Test with newly generated outfits vs existing saved outfits

---

## Phase 2: Security + Auth Migration

**Branch:** `feature/jwt-otp-auth`
**Dependencies:** Phase 0

### Backend

- Wire up JWT middleware to all `/api/*` routes (except `/register`)
- Update `/api/user/recover` to require OTP verification before returning `deviceId`
- Add stricter rate limit to recovery: 3-5 req/15min/IP

### Flutter

- Create OTP verification UI: 6-digit input field, resend button with countdown, error/success states
- Update Settings recovery email flow: send OTP -> verify OTP -> save email
- Update account restore flow: enter email -> receive OTP -> verify -> restore data
- Update centralized HTTP service to use JWT `Authorization: Bearer` header
- On first app launch: call `/register` with shared key -> receive JWT -> store in `flutter_secure_storage` -> use JWT for all subsequent calls
- Handle token expiry: auto-refresh on 401 response

---

## Phase 3: Enhanced Outfit Generation + AI Prompt v2

**Branch:** `feature/ai-generation-v2`
**Dependencies:** Phase 0 (GeoIP), Phase 2 (JWT auth)

### Data Model Changes

**Add `isFavorite` to ClothingItem:**

- Add `@HiveField(28) bool isFavorite = false` to `ClothingItem`
- Regenerate Hive adapter
- Update `sync_service.dart` to include `isFavorite` in JSON
- Update backend `WardrobeItem` schema

**Add `outfitCount` tracking:**

- Count outfits each item appears in when building wardrobe data for AI
- Compute dynamically from `DatabaseService.getAllOutfits()`

### Backend: Upgrade `/api/outfits/generate`

- Use v2 prompt from `docs/openai_prompt_schema_v2.md` as base
- Add: ethnic wear combinations, location-aware fashion, custom instructions, outfit frequency data, favorite prioritization, user age
- Remove: locked categories constraint
- Switch to `json_schema` response format with strict schema
- Switch model to `gpt-4.1-mini`, temperature 0.6, request 3 ranked outfits

### Flutter: Update LLM Service + UI

- Update `_buildWardrobeData()` to include `outfit_count` and `is_favorite` per item
- Add `customInstructions`, `location`, and `age` parameters
- Parse new structured response format

**Outfit generation UI (replaces bottom sheet with full screen):**

- Replace `DraggableScrollableSheet` with a new full-screen `GenerateOutfitScreen`
- Sections: Occasion (chips), Time of Day (chips), Special Instructions (text field)
- Remove all locked categories / Must Include code
- Results: horizontal carousel showing all 3 ranked outfits with individual save buttons

**Update `Outfit` model:**

- Add fields for structured reasoning: `occasionFit`, `silhouetteLogic`, `colorLogic`, `comfortPracticality`, `formula`
- Update Hive adapter

### Favorites UI

- Add heart icon to `ItemDetailScreen` (toggle `isFavorite`)
- Add heart overlay on wardrobe grid items
- Optional: "Favorites" filter chip in wardrobe screen

---

## Phase 4: Sync Defaults + UX Improvements

**Branch:** `feature/sync-ux-improvements`
**Dependencies:** Phase 2 (JWT auth for sync calls)

### Auto-Backup with Cropped Images

- Set `cloudSyncEnabled` and `imageBackupEnabled` defaults to `true`
- On first launch, show one-time dialog explaining auto-backup (with opt-out)
- Only upload cropped images AFTER item is saved to wardrobe

### Full Body Photo Instructions

- Move `isRecommended: true` to the Full Body option (keep it preselected)
- Update instruction text: "Use a photo with full background and you standing in the middle"

### Outfit Thumbnail Fix

- Adaptive layout: 1 item = full, 2 = side-by-side, 3 = 1 large + 2 small, 4+ = 2x2
- Fill remaining cells with accent gradient (no black empty space)

### Vision AI -- Cropped Item Images

- Update backend to accept optional `itemImages` array
- If images provided, switch to GPT-4.1 (vision) model; otherwise use GPT-4.1-mini (text)
- Make opt-in in Settings: "Send wardrobe photos to AI for better outfit suggestions"
- Update privacy policy

---

## Phase 5: Analytics

**Branch:** `feature/posthog-analytics`
**Dependencies:** Phase 0

### PostHog Integration

- Add `posthog_flutter` to Flutter app
- Track key events: `user_registered`, `item_added`, `outfit_generated`, `outfit_saved`, `outfit_worn`, `outfit_deleted`, `settings_changed`, `cloud_sync_toggled`
- Set user properties: total items, items per category, total outfits, last location
- PostHog GeoIP handles location-based analytics automatically

### Per-User Stats

- Update backend sync endpoints to compute and store `stats` on User document
- Stats: `{ itemCount, outfitCount, categoryBreakdown, lastGeneratedAt }`

---

## Phase 6: Code Refactoring + Quality

**Branch:** `refactor/code-quality`
**Dependencies:** All previous phases complete

### Centralized HTTP Service

- Create `lib/services/api_service.dart`
- Centralize all HTTP calls from `sync_service.dart` and `llm_outfit_service.dart`
- Auto-inject JWT `Authorization` header
- Add retry logic, timeout handling, proper error responses

### Flutter Analyze Fixes

- Replace `withOpacity` with `withValues()` (50+ instances)
- Replace deprecated `activeColor` with `activeThumbColor`
- Replace deprecated `value` with `initialValue` in form fields
- Fix `use_build_context_synchronously` warnings
- Remove unused imports
- Remove `print()` statements (40+ instances) -- replace with logger

### Logging Service

- Add `logger` package
- Configure for debug vs release builds
- Replace all `print()` statements

### Target: `flutter analyze` with 0 issues

---

## Effort Summary

| Phase | Focus | Effort | Cumulative |
|-------|-------|--------|------------|
| Phase 0 | Infrastructure (JWT, OTP, GeoIP, schemas) | 3-4 days | 3-4 days |
| Phase 1 | Bug Fixes + BugBot (parallel to Phase 0) | 3-4 days | 3-4 days |
| Phase 2 | Security + Auth Migration | 2-3 days | 6-8 days |
| Phase 3 | AI Generation v2 + Favorites + UI | 4-5 days | 10-13 days |
| Phase 4 | Sync Defaults + UX Improvements + Vision | 3-4 days | 13-17 days |
| Phase 5 | Analytics (PostHog + Stats) | 1-2 days | 14-19 days |
| Phase 6 | Code Refactoring + Quality | 3-4 days | 17-23 days |

**Total: 17-23 days (~3.5-5 weeks)**

Phases 0 and 1 can run in parallel.

---

## Branch Strategy

Each phase creates a PR merged to `main`:

- `infra/jwt-otp-geoip` -> `main` (PR #3 -- done)
- `fix/camera-release-bugbot` -> `main`
- `feature/jwt-otp-auth` -> `main`
- `feature/ai-generation-v2` -> `main`
- `feature/sync-ux-improvements` -> `main`
- `feature/posthog-analytics` -> `main`
- `refactor/code-quality` -> `main`

---

## Post-Launch Backlog

- AI virtual try-on for outfit thumbnails (research Kolors, IDM-VTON, TryOn.ai)
- App Attestation: iOS App Attest + Android Play Integrity for hardened API security
- Stronger time-of-day constraints if v2 prompt doesn't fully resolve
