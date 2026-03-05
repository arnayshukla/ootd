# OOTD — Outfit of the Day

A privacy-first, AI-powered wardrobe cataloging app for Android and iOS. Catalog your clothing, let on-device ML classify it, and get AI-generated outfit suggestions from your actual wardrobe.

## What it does

- **Wardrobe management** — add items via camera or gallery; on-device ML auto-detects category, dominant color, material, fit, style, pattern, and season
- **AI outfit generation** — GPT-4.1-mini suggests 3 ranked outfits from your wardrobe for any occasion, with structured styling reasoning (silhouette, color harmony, comfort)
- **Laundry tracker** — configurable wear-count threshold per item; auto-moves to laundry, reset manually
- **Cloud sync & backup** — optional sync to MongoDB + Cloudflare R2 image backup (opt-out available)
- **Account recovery** — email OTP via Resend
- **Favorites** — mark items as favorites; prioritized in AI suggestions
- **Ethnic wear support** — saree draping styles, kurta occasions, festival/wedding categories

## Tech stack

| Layer | Tech |
|---|---|
| App | Flutter (Dart), Riverpod |
| Local DB | Hive (offline-first) |
| On-device AI | TFLite — clothing classifier + segmentation |
| Cloud AI | GPT-4.1-mini via Node.js backend |
| Backend | Express.js on Railway |
| Database | MongoDB Atlas |
| Storage | Cloudflare R2 |
| Auth | Per-device JWT + email OTP (Resend) |
| Analytics | PostHog (behavioral) + [ootd-analytics](https://github.com/arnayshukla/ootd-analytics) (unified dashboard) |

## Project structure

```
lib/
├── core/           # Theme, config, constants, utilities
├── models/         # ClothingItem, Outfit, UserProfile (Hive)
├── features/
│   ├── wardrobe/   # Wardrobe grid, item detail, add flow
│   ├── outfit/     # Outfit generation + history
│   ├── onboarding/ # Welcome + profile setup screens
│   └── laundry/    # Laundry tracker
├── services/
│   ├── ml_service.dart          # On-device TFLite inference
│   ├── llm_outfit_service.dart  # GPT-4.1-mini outfit generation
│   ├── sync_service.dart        # Cloud sync + user preferences
│   ├── auth_service.dart        # JWT management (secure storage)
│   ├── database_service.dart    # Hive wrapper
│   ├── analytics_service.dart   # PostHog event tracking
│   └── tour_service.dart        # In-app guided tour
backend/                         # Express.js API (separate Railway service)
```

## Local development

```bash
flutter pub get
flutter run
```

The app works fully offline without any backend — local Hive DB + on-device ML runs without network access. Cloud sync and AI outfit generation require the backend to be reachable.

## Backend

See [`backend/README.md`](backend/README.md) for setup, environment variables, and Railway deployment.

## Analytics

A separate [ootd-analytics](https://github.com/arnayshukla/ootd-analytics) service provides a unified dashboard combining PostHog behavioral metrics and MongoDB product metrics.

## Privacy

- All ML inference runs on-device — no images are sent to any server unless the user explicitly enables image backup
- Cloud sync is opt-out (enabled by default with a one-time opt-out prompt on first launch)
- Analytics can be disabled in Settings → Privacy
