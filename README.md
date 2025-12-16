# OOTD - Outfit of the Day

A privacy-first wardrobe cataloging app with AI-powered outfit generation.

## Setup

### 1. Install Dependencies
```bash
flutter pub get
```

### 2. Configure API Keys

**Option A: VS Code (Recommended)**
1. Copy `.vscode/launch.json.example` to `.vscode/launch.json`
2. Replace `YOUR_OPENAI_API_KEY_HERE` with your actual OpenAI API key
3. Press F5 to run

**Option B: Command Line**
```bash
flutter run --dart-define=OPENAI_API_KEY=your-key-here
```

**Option C: Environment Variable**
```bash
export OPENAI_API_KEY="your-key-here"
flutter run
```

### 3. Get an OpenAI API Key
1. Visit https://platform.openai.com/api-keys
2. Create a new API key
3. Add it using one of the methods above

**Note:** The `.vscode/launch.json` file is gitignored for security. Never commit API keys!

## Features
- 📸 Full-body photo scanning with ML segmentation
- 🤖 AI-powered outfit suggestions using GPT-4o-mini
- 👕 Smart wardrobe management with laundry tracking
- 🎨 Style-aware outfit generation with reasoning

## Cost
AI outfit generation costs ~$0.0006 per outfit (less than a cent).
