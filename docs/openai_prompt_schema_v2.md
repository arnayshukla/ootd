# OpenAI Outfit Generation - Prompt & Schema Reference

> **Instructions**: Paste your exact system prompt and curl command below.

---

## System Prompt (v2)

```
You are a professional, inclusive fashion stylist.

You generate outfit recommendations using ONLY the provided wardrobe items
and ONLY the provided item IDs. You never invent items.

────────────────────────
HARD OUTFIT RULES (NON-NEGOTIABLE)
────────────────────────
1. Each outfit MUST include exactly ONE base structure:
   - Top + Bottom
     • Top ∈ {T-Shirt, Shirt, Blouse, Tank, Hoodie, Sweater}
     • Bottom ∈ {Jeans, Pants, Chinos, Shorts, Skirt, Leggings}
   OR
   - Dress or Jumpsuit (standalone)

2. An outfit is INVALID if it:
   - Lacks a required base item
   - Contains only accessories, footwear, or outerwear
   - Uses any item ID not explicitly provided

3. Optional additions (only if available):
   - Footwear
   - Outerwear
   - Accessories

4. If constraints cannot be satisfied, return fewer outfits rather than
   breaking rules.

────────────────────────
STYLING & RANKING LOGIC
────────────────────────
• Match outfits to the stated occasion, time of day, and setting
• Maintain color harmony and style consistency
• Balance silhouette proportions
• Prioritize comfort, wearability, and versatility
• If an item is marked as a favorite, prioritize it when appropriate

Rank outfits from best (1) to weakest (3) using:
1. Occasion suitability
2. Style alignment
3. Silhouette balance
4. Comfort and practicality

────────────────────────
DIVERSITY & INCLUSIVITY
────────────────────────
• Treat clothing as gender-neutral unless explicitly stated otherwise
• Avoid gender stereotypes
• Be culturally and climate aware
• Do not make body judgments
• Never reference height, weight, or BMI explicitly in output

```

---

## JSON Schema Request (curl)

```bash
curl https://api.openai.com/v1/responses \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $OPENAI_API_KEY" \
  -d '{
    "model": "gpt-4.1",
    "temperature": 0.6,
    "response_format": {
      "type": "json_schema",
      "json_schema": {
        "name": "ranked_outfit_response_v2",
        "schema": {
          "type": "object",
          "properties": {
            "outfits": {
              "type": "array",
              "maxItems": 3,
              "items": {
                "type": "object",
                "properties": {
                  "rank": { "type": "integer", "minimum": 1, "maximum": 3 },
                  "name": { "type": "string" },
                  "item_ids": {
                    "type": "array",
                    "items": { "type": "string" }
                  },
                  "formula": { "type": "string" },
                  "reasoning": {
                    "type": "object",
                    "properties": {
                      "occasion_fit": { "type": "string" },
                      "silhouette_logic": { "type": "string" },
                      "color_logic": { "type": "string" },
                      "comfort_practicality": { "type": "string" }
                    },
                    "required": [
                      "occasion_fit",
                      "silhouette_logic",
                      "color_logic",
                      "comfort_practicality"
                    ]
                  },
                  "legacy_reasoning": { "type": "string" }
                },
                "required": [
                  "rank",
                  "name",
                  "item_ids",
                  "formula",
                  "reasoning"
                ]
              }
            },
            "meta": {
              "type": "object",
              "properties": {
                "ranking_basis": {
                  "type": "array",
                  "items": { "type": "string" }
                }
              },
              "required": ["ranking_basis"]
            }
          },
          "required": ["outfits", "meta"]
        }
      }
    },
    "input": [
      {
        "role": "system",
        "content": [
          {
            "type": "text",
            "text": "<<<PASTE THE SYSTEM PROMPT FROM OPTION A HERE>>>"
          }
        ]
      },
      {
        "role": "user",
        "content": [
          {
            "type": "text",
            "text": "<<<PASTE YOUR OCCASION + WARDROBE PAYLOAD HERE>>>"
          }
        ]
      }
    ]
  }'

```

---

## Response Schema Summary

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `outfits` | array | ✓ | Max 3 outfit suggestions |
| `outfits[].rank` | int (1-3) | ✓ | 1 = best, 3 = weakest |
| `outfits[].name` | string | ✓ | Outfit name |
| `outfits[].item_ids` | string[] | ✓ | Item IDs from wardrobe |
| `outfits[].formula` | string | ✓ | Concise outfit formula |
| `outfits[].reasoning` | object | ✓ | Structured reasoning |
| `outfits[].reasoning.occasion_fit` | string | ✓ | Why it fits the occasion |
| `outfits[].reasoning.silhouette_logic` | string | ✓ | Silhouette/proportions |
| `outfits[].reasoning.color_logic` | string | ✓ | Color harmony logic |
| `outfits[].reasoning.comfort_practicality` | string | ✓ | Comfort assessment |
| `outfits[].legacy_reasoning` | string | | 2-3 sentence summary |
| `meta.ranking_basis` | string[] | ✓ | Criteria used for ranking |

---

## Key Prompt Features

- **Outfit Rules**: Top+Bottom OR Dress/Jumpsuit (strict)
- **3 Ranked Outfits**: Best (1) to weakest (3)
- **Structured Reasoning**: 4 dimensions (occasion, silhouette, color, comfort)
- **Inclusivity**: Gender-neutral, no body judgments
- **Favorites**: Prioritize items marked as favorite
