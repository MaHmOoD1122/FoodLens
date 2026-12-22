# FoodLens Backend & AI Model Gateway

Node.js + Express + SQLite backend for the **FoodLens** application, with role-based endpoints (**Client/Patient**, **Doctor/Clinician**, **Admin**), interactive **Swagger UI** docs, and live integration with the **FastAPI AI Model Service** in `../Food_Lens_Model`.

## Quick Start

1. Start the FastAPI AI model service (port `8001`):
   ```powershell
   cd Food_Lens_Model
   uvicorn main:app --host 0.0.0.0 --port 8001
   ```
2. Start the Node.js backend (port `5000`):
   ```powershell
   cd backend
   npm install
   npm start
   ```

- **API Base URL:** `http://localhost:5000`
- **Swagger Docs:** `http://localhost:5000/api-docs`
- **OpenAPI JSON:** `http://localhost:5000/api-docs.json`
- **Health Check:** `http://localhost:5000/health`

## Default Seeded Accounts

| Role | Email | Password | Notes |
| :--- | :--- | :--- | :--- |
| Patient | `alex@example.com` | `NutriLover2024!` | Allergies: Peanuts, Tree Nuts · Linked to `DOC-8849` |
| Doctor (Approved) | `doctor@foodlens.com` | `Doctor123!` | Clinic code: `DOC-8849` |
| Doctor (Pending) | `pending.doc@foodlens.com` | `Doctor123!` | Awaiting admin approval |
| Admin | `admin@foodlens.com` | `Admin123!` | Full clinician approval & user oversight |

---

## FastAPI AI Model Integration (`src/services/aiService.js`)

Configured via `backend/.env`:

```env
AI_SERVICE_URL=http://localhost:8001
AI_TIMEOUT_MS=30000
```

- `POST /api/ai/analyze-meal` forwards the uploaded photo to `POST {AI_SERVICE_URL}/predict` using `multipart/form-data` with field `"file"` and a 30-second timeout.
- If the FastAPI service is down or times out, the backend returns **HTTP `503`** (it never falls back to mock data).
- The backend enriches all **3 predictions** returned by the AI service with nutrition and typical allergen data from all 101 Food-101 classes in [dishNutritionCatalog.js](src/data/dishNutritionCatalog.js) so the user can confirm the dish.
- Because the vision model only recognizes the dish name (not its exact ingredients), allergen messages always use **"may contain"** wording and never claim a dish is safe or allergen-free.
- Added Food-101 nutrition rows missing from the original 17-item seed catalog are marked `isEstimate: true` (`is_estimate = 1`).
