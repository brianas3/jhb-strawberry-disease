# Frontend integration: Strawberry Disease Advisor

Date: 2026-12-05. The frontend of the pest team's app (`JHB-Strawberry-20261204version/app`, Flutter web) was
adapted for our disease backend. The reference repository was only read, never modified. Its pest backend, labels,
datasets and the RAG/LLM layer were not used.

## A. Implementation summary

### Migrated from the reference (`app/`)

| Reused as is | Reused and modified | Removed (pest-specific) |
|---|---|---|
| `theme.dart` (field-scanner tokens, Archivo + Atkinson fonts), `widgets/ui.dart` (PhoneFrame, Sheet, PhotoHeader, Tag, FieldCheck, ExpertRow, InfoRow, RowGroup, BottomActions, SectionTitle, TabHeader), `camera/` and `camera_screen.dart` (laptop webcam), `web/` shell, Scan and History tab structure, share sheet | `main.dart` (title), `scan_tab.dart` (no county, no sample photos; copy for diseases), `photo_flow.dart` (new **preview step**: replace, remove, validate, then submit), `result_screen.dart` (rewritten body: top-3, disease info, treatments), `history.dart` / `history_tab.dart` (confidence instead of pest status, no county; storage key `disease_history`), `settings.dart` (no county; API base), `sheets.dart` (share only), `api/client.dart` and `api/models.dart` (our contract) | IPM ladder, regional-risk row, county picker, UC IPM source sheets, replay/booth build, example photos, the RAG proxy `server/site.py`, pest tests |

New: `widgets/treatment.dart` (top-3 list, disease info, treatment cards, California notice), `test/app_test.dart`
(24 tests), `scripts/serve.sh`.

### Backend changes (`src/api.py`, additive only)

- Serves the built web app (`app/build/web`) at `/` when it exists, so the browser is same-origin with `/api/*`
  (as in the reference, which also talks to the site it was loaded from). Mounted last: `/api/*` and `/docs` win.
- Optional `CORS_ALLOW_ORIGINS` (comma-separated). Default: no CORS. Needed only for a phone build or a dev server.
- Model loading, preprocessing, 4-view TTA, calibration, `treatments.py`, Supabase queries and all response fields
  are unchanged.

### How the frontend reaches the backend

`POST /api/predict`, multipart field `file`. The app validates the file first (JPEG/PNG/WebP by magic bytes, at
most 10 MB, same limit as the API), then maps `413`, `422`, `503`, timeouts and network failures to plain
messages. A 200 with no usable predictions is treated as an error, never shown as a result.

### Supabase

Supabase belongs to our project only; the pest team's project does not use it (their repo only mentions it in two
docs, with no code). The integration therefore keeps our existing setup unchanged: backend only, through
`src/treatments.py` with the publishable key. The browser never sees any Supabase key.

## B. Architecture

```
app/ (Flutter web, built to app/build/web)
  main.dart -> HomeShell [Scan | History]
  ScanTab -> pickPhoto -> PreviewScreen (validate / replace / remove) -> ResultScreen
  ResultScreen -> AdvisorClient.predict -> POST /api/predict
  History: shared_preferences on the device (20 scans, thumbnail + full response)

src/api.py (FastAPI :8000)
  POST /api/predict  -> inference.predict_top_three (DINOv2-S probe, 4-view TTA, temperature scaling)
                     -> treatments.lookup_treatments -> Supabase REST (diseases, disease_treatments, products)
  POST /api/treatment/multi, /docs (unchanged)
  /  -> static app/build/web
```

Data flow: photo → validation → `/api/predict` → top-3 `{rank, model_label, probability, disease, treatments,
issues}` → UI. Disease info and treatments come only from the Supabase rows in that response; nothing is
hardcoded in the app. The only constants are display labels for known status codes (unknown codes are shown as
they are) and `confidentAbove = 0.58`, the documented validation threshold for 95% accuracy
(`reports/model_results_2026-12-03.md`).

Honesty rules in the UI: "AI photo guess, not confirmed"; below 0.58 the app says "Not sure what this is" and
shows treatments only after the farmer picks a possibility; every treatment shows its verification status and
"Local registration not verified" as stored; the California notice (label, DPR registration, PCA) is always shown.

## C. Configuration

| Item | Value |
|---|---|
| `.env` (git-ignored) in the repo root | `SUPABASE_URL=https://keboporvyptymosnrcdv.supabase.co`, `SUPABASE_KEY=<publishable or anon key>`; never a service-role key (`treatments.py` rejects it) |
| Optional | `CORS_ALLOW_ORIGINS=https://example.com`, `HOST`, `PORT` |
| Backend setup | `python3.11 -m venv .venv && .venv/bin/python -m pip install -r requirements.txt` |
| Frontend build | install Flutter (`brew install --cask flutter`), then `cd app && flutter pub get && flutter build web --release` |
| Start | `scripts/serve.sh`, then open http://127.0.0.1:8000/ (API docs at `/docs`) |
| Phone build later | `flutter build apk --dart-define=API_BASE=https://<server>/` plus `CORS_ALLOW_ORIGINS` if served from another origin |
| Tests | `cd app && flutter test`; `python -m unittest discover -s tests` |

The first prediction after the server starts downloads/loads `facebook/dinov2-small` (about 30 s measured); the UI says so.

## D. Testing report

**Fully implemented and verified**
- Backend starts; model runs on real photos; Supabase read works (live run, 5 disease classes, no `issues`).
- Browser end to end (Chrome, real backend): upload → preview → check → top-3 with confidences sorted high to low,
  top row highlighted → disease info → treatment cards → History entry persisted across reload.
- Invalid file (text renamed `.jpg`) blocked in the preview with a reason; send button disabled.
- Error mapping (413, 422, 503 ×2, 500, network, empty/malformed 200), retry after failure, failed check not saved.
- Low-confidence behavior, missing treatments ("No treatment information available"), missing disease record.
- Layout at 320 and 360 px: no overflow (widget tests). On wide screens: 480 px phone column (reference behavior).
- `flutter test`: 24 passed. Backend `unittest`: 2 passed.

**Implemented but not verified**
- Real camera capture on a phone; webcam screen on a laptop (code reused from the reference, not exercised here).
- Share via email/WhatsApp links (URI encoding is unit-tested; the apps were not opened).
- Real-device mobile browser; real oversized (>10 MB) upload against the API (limit checked in client tests only).
- Browser viewport below 480 px (the browser tool could not shrink the viewport; covered by widget tests).

**Not implemented (missing resources, by design)**
- Supabase Storage upload and server-side prediction history: no bucket and no table exist, and you chose
  on-device history. No migration SQL was written because none is needed. If you later want server history, it
  needs a new table, a Storage bucket and RLS policies, plus a backend endpoint; ask before that is built.

## E. Outstanding issues

1. **`diseases.symptoms` is NULL for all 15 diseases.** The app shows "Not available yet". There is no description
   column. Needs expert-written text in Supabase.
2. **No prevention or field-management data exists.** The app says so and links UC IPM's strawberry guidelines.
3. **All 30 `disease_treatments` rows are `local_registration_status = not_verified`**, and most are
   `unverified` or `manufacturer_general`. Only Fosphite for Phytophthora is `us_strawberry_reference`. No
   product has been checked against California registration for strawberries. The app labels all as reference only.
   The same few products (Kyto 7 for every disease) are linked to many diseases; some rows are generic and say
   so (for example Mildew Cure for Gray Mold has no verified rate). A domain expert should review these links.
4. `application_method` is null for several rows; `image_url`, `tds_pdf_url`, `label_pdf_url`, `source_url` are
   empty, so no label links appear yet.
5. The model has no strawberry/non-strawberry gate (`image_suitability_status: not_evaluated`), and weak classes
   (Fusarium, Macrophomina) are unreliable (see README). The UI warns, but cannot prevent a wrong high-confidence
   answer on a non-strawberry photo.
6. No Storage bucket is visible to the anon key (the listing was empty). Storage was not testable.
7. Flutter 3.50 flags `package:flutter/material.dart` as deprecated (info only; the reference has the same
   imports and built under 3.47). `flutter analyze` therefore returns infos, no errors or warnings.
8. Photos are resized by the picker to at most 2048 px at JPEG quality 90 before upload (as in the reference).
   The backend's own preprocessing is untouched (resize 256, center crop 224). Predictions on the original files
   were not compared with predictions on the resized ones.
9. Two local copies of this repository exist (`~/Desktop/2027_Fall/GenAI/jhb-strawberry-disease` and the one in
   `~/Desktop/brian-agent/`). The work is in the latter; nothing is committed yet.
