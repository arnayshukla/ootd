# OOTD Backend v2.0

Backend service for the OOTD (Outfit of the Day) app. Provides user sync, wardrobe management, and AI-powered outfit generation.

## Architecture

```
backend/
├── config/
│   └── database.js      # MongoDB connection
├── middleware/
│   ├── apiKey.js        # API key validation
│   └── validators.js    # Request validation with Joi
├── models/
│   ├── User.js          # User schema (profile, preferences)
│   ├── WardrobeItem.js  # Wardrobe item schema
│   ├── Outfit.js        # Outfit schema
│   └── index.js         # Model exports
├── routes/
│   ├── user.js          # User registration, profile, recovery
│   ├── wardrobe.js      # Wardrobe sync and CRUD
│   └── outfit.js        # Outfit sync, CRUD, AI generation
├── index.js             # Express server entry point
├── package.json
└── railway.json
```

## API Endpoints

### User Management

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/user/register` | Register/update user with deviceId |
| GET | `/api/user/:deviceId` | Get user profile |
| PUT | `/api/user/:deviceId` | Update user profile |
| POST | `/api/user/recover` | Recover deviceId by email |
| DELETE | `/api/user/:deviceId` | Delete user and all data |

### Wardrobe

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/wardrobe/sync` | Bulk sync wardrobe items |
| GET | `/api/wardrobe` | Get all wardrobe items |
| POST | `/api/wardrobe/item` | Create single item |
| PUT | `/api/wardrobe/item/:localId` | Update single item |
| DELETE | `/api/wardrobe/item/:localId` | Delete item (soft) |
| GET | `/api/wardrobe/categories` | Get category counts |

### Outfits

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/outfits/sync` | Bulk sync outfits |
| GET | `/api/outfits` | Get all outfits |
| POST | `/api/outfits/generate` | Generate outfit with AI |
| DELETE | `/api/outfits/:localId` | Delete outfit (soft) |
| POST | `/api/generate-outfit` | Legacy endpoint (backward compat) |

## Authentication

All `/api/*` endpoints require:
- `x-api-key` header: API key for app authentication
- `x-device-id` header: User's device UUID (except `/register` and `/recover`)

## Environment Variables

```bash
# Server
PORT=3000
NODE_ENV=production

# MongoDB (Railway auto-provides MONGO_URL)
MONGO_URL=mongodb://...

# OpenAI
OPENAI_API_KEY=sk-...

# App Authentication
API_KEY=your-secure-api-key
```

## Deployment on Railway

1. MongoDB is auto-provisioned when you add a MongoDB service
2. Environment variables are automatically linked
3. Node.js buildpack auto-detects `package.json`

### Required Environment Variables on Railway:

- `OPENAI_API_KEY`: Your OpenAI API key
- `API_KEY`: A secure random string (generate with `openssl rand -hex 32`)
- `MONGO_URL`: Auto-provided by Railway MongoDB service

## Local Development

```bash
# Install dependencies
npm install

# Create .env file
cp .env.example .env
# Edit .env with your values

# Run with hot reload
npm run dev

# Run production
npm start
```

## Database Collections

### users
- `deviceId`: Primary identifier (UUID from app)
- `email`: Optional, for recovery
- `profile`: Name, age, height, weight, gender
- `preferences`: Sync settings, thresholds
- `metadata`: App version, platform, CF headers

### wardrobeItems
- `deviceId`: Owner reference
- `localId`: App's local UUID
- `category`: Clothing type
- Attributes: color, material, pattern, fit, style, seasons
- Sizes: letter, numeric, footwear
- Tracking: wearCount, inLaundry, lastWornAt

### outfits
- `deviceId`: Owner reference
- `localId`: App's local UUID
- `itemLocalIds`: Array of wardrobe item IDs
- AI data: reasoning, model, generation params
- Tracking: wearCount, isFavorite, lastWornAt

## Data Flow

```
App (Hive DB - primary) 
    │
    └── Fire & Forget ──▶ Backend (MongoDB - backup)
                              │
                              └── Optional: Cloudflare R2 (images)
```

The app is local-first. Backend sync is optional and non-blocking.
