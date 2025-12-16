# OOTD Backend

Express.js backend proxy for OOTD app - handles AI outfit generation securely.

## Features
- 🔐 Keeps OpenAI API key server-side
- 🚦 Rate limiting (100 req/15min per IP)
- 🎨 Outfit generation with GPT-4o-mini
- ☁️ Ready for Railway deployment

## Local Development

### 1. Install Dependencies
```bash
cd backend
npm install
```

### 2. Set Environment Variables
```bash
cp .env.example .env
# Edit .env and add your OPENAI_API_KEY
```

### 3. Run Server
```bash
npm run dev
```

Server runs on `http://localhost:3000`

## API Endpoints

### GET /
Health check
```bash
curl http://localhost:3000
```

### POST /api/generate-outfit
Generate outfit suggestions

**Request:**
```json
{
  "occasion": "Work/Office",
  "bmi": 23.5,
  "wardrobe": [
    {
      "id": "item_0",
      "type": "Top",
      "color": "#FFFFFF",
      "material": "Cotton",
      "style": "Formal",
      "fit": "Slim"
    }
  ]
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "outfits": [
      {
        "name": "Professional Office Look",
        "item_ids": ["item_0", "item_1", "item_2"],
        "reasoning": "This outfit combines..."
      }
    ]
  }
}
```

## Railway Deployment

### 1. Create New Project
- Go to Railway dashboard
- Click "New Project"
- Select "Deploy from GitHub repo"
- Choose this repo
- Set root directory to `/backend`

### 2. Set Environment Variables
In Railway dashboard:
- Add `OPENAI_API_KEY` = your OpenAI key
- `PORT` is auto-set by Railway

### 3. Deploy
Railway auto-deploys on push to main branch.

### 4. Get URL
Copy your Railway URL (e.g., `https://ootd-backend.up.railway.app`)

## Update Flutter App

After deployment, update Flutter to use your backend:

**In `lib/core/config/api_config.dart`:**
```dart
static const String backendUrl = 'https://your-app.up.railway.app';
```

**In `lib/services/llm_outfit_service.dart`:**
```dart
// Change from direct OpenAI call to backend call
final response = await http.post(
  Uri.parse('${ApiConfig.backendUrl}/api/generate-outfit'),
  headers: {'Content-Type': 'application/json'},
  body: jsonEncode({
    'occasion': occasion,
    'wardrobe': wardrobeData,
    'bmi': bmi,
  }),
);
```

## Cost Monitoring

Check Railway logs for request counts:
```bash
railway logs
```

Monitor OpenAI usage at: https://platform.openai.com/usage

## Security

- ✅ API key stored as Railway environment variable
- ✅ Rate limiting prevents abuse
- ✅ CORS enabled for your app domain only (update in production)
- ✅ No user data logged or stored

## Troubleshooting

**502 Bad Gateway:**
- Check Railway logs: `railway logs`
- Verify `OPENAI_API_KEY` is set

**Rate Limited:**
- Adjust limits in `index.js`
- Default: 100 requests per 15 minutes

**Slow Responses:**
- Normal for OpenAI API (2-5 seconds)
- Consider caching common requests
