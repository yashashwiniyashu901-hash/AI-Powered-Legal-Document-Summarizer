# LegalBrief AI — API Documentation

Base URL: `http://localhost:4000/api` (dev) · All responses are JSON.

## Authentication

All endpoints except `/auth/register`, `/auth/login`, `/auth/google` and `/health`
require a Bearer token:

```
Authorization: Bearer <jwt>
```

Tokens are returned by the login/register endpoints, expire in **7 days**
(configurable via `JWT_EXPIRES_IN`), and are signed HS256.

---

## Health

### `GET /health`

```json
{ "status": "ok", "service": "legalbrief-ai", "time": "2026-08-22T10:00:00.000Z" }
```

---

## Auth

### `POST /api/auth/register`

| Field    | Type   | Rules                       |
| -------- | ------ | --------------------------- |
| `name`   | string | required, trimmed           |
| `email`  | string | required, valid email       |
| `password` | string | required, min 8 chars     |

**201**

```json
{
  "token": "eyJhbGciOiJIUzI1NiIs...",
  "user": {
    "id": "9f1c…", "email": "jane@firm.com", "name": "Jane Attorney",
    "avatarUrl": null, "provider": "EMAIL",
    "createdAt": "2026-08-22T10:00:00.000Z"
  }
}
```

Errors: `400` validation · `409` email already exists

### `POST /api/auth/login`

| Field      | Type   |
| ---------- | ------ |
| `email`    | string |
| `password` | string |

**200** — same shape as register.
Errors: `401 invalid credentials`

### `POST /api/auth/google`

Sign in / sign up with Google (Google Identity Services ID token).

| Field        | Type   | Description                          |
| ------------ | ------ | ------------------------------------ |
| `credential` | string | ID token from the GIS button         |

**200** — same shape as register.
Errors: `400` missing credential · `401` invalid token · `501` server has no `GOOGLE_CLIENT_ID`

### `GET /api/auth/me`

**200** `{ "user": { … } }`

### `PATCH /api/auth/me`

Update profile and/or password.

| Field             | Type   | Notes                                  |
| ----------------- | ------ | -------------------------------------- |
| `name`            | string | optional                               |
| `currentPassword` | string | required when changing password (email accounts) |
| `newPassword`     | string | optional, min 8 chars                  |

**200** `{ "user": { … } }`

### `DELETE /api/auth/me`  *(GDPR erasure)*

Permanently deletes the account, all documents (files + DB rows),
summaries, clauses, chunks and chat history.

**200** `{ "message": "Account and all associated data permanently deleted." }`

---

## Documents

### `POST /api/documents`

Upload a legal document for analysis. `multipart/form-data`:

| Field     | Type   | Required | Notes                                   |
| --------- | ------ | -------- | --------------------------------------- |
| `file`    | file   | ✔        | PDF, DOCX, TXT/MD, or image (PNG/JPG/WEBP/BMP — OCR'd with tesseract.js), ≤ `MAX_FILE_SIZE_MB` (default 15 MB) |
| `title`   | string |          | Defaults to the filename                |
| `mode`    | string |          | `abstractive` (default) or `extractive` |
| `language`| string |          | Summary language, ISO code (default `en`). Supported: en hi bn ta te mr gu kn ml pa ur or as fr es de |

**Analysis models**

| Mode           | What it does                                                                 |
| -------------- | ---------------------------------------------------------------------------- |
| `abstractive`  | LLM rewrites a fluent plain-language brief + deep clause analysis (falls back to heuristics in demo mode) |
| `extractive`   | Fully local TF-ranking algorithm; the abstract is built from verbatim key sentences (`modelUsed: extractive-tf (local)`) |

Rate limit: 40 uploads/hour/user.

**202 Accepted** — processing starts asynchronously; poll status:

```json
{
  "document": {
    "id": "b7e4…", "title": "MSA – Acme", "fileName": "msa-acme.pdf",
    "fileType": "PDF", "fileSize": 184320,
    "status": "PROCESSING", "pageCount": null, "wordCount": null,
    "errorMessage": null,
    "uploadedAt": "2026-08-22T10:01:00.000Z", "processedAt": null,
    "summary": null
  }
}
```

Errors: `400` no/empty file · `413` too large · `415` unsupported type

Statuses: `PROCESSING` → `READY` | `FAILED` (`errorMessage` explains failures such as
scanned/image-only PDFs with no extractable text).

### `GET /api/documents`

List the user's documents, newest first. Same document shape as above
(with `summary.documentType`, `summary.abstract`, `summary.modelUsed` when ready).

```json
{ "documents": [ { … }, { … } ] }
```

### `GET /api/documents/:id`

Full detail incl. summary + clauses.

**200**

```json
{
  "document": {
    "id": "b7e4…", "title": "MSA – Acme", "status": "READY",
    "pageCount": 12, "wordCount": 5230, "charCount": 31844,
    "uploadedAt": "…", "processedAt": "…",
    "summary": {
      "documentType": "Services Agreement",
      "abstract": "This Master Services Agreement governs…",
      "keyPoints": ["90-day termination for convenience", "Net-30 payment terms"],
      "risks": [
        { "title": "Automatic renewal", "description": "Auto-renews yearly…", "severity": "MODERATE" }
      ],
      "entities": [
        { "type": "PARTY", "value": "Acme Analytics Inc.", "context": "First named party" },
        { "type": "MONEY", "value": "$50,000", "context": "Retainer" },
        { "type": "DATE", "value": "January 15, 2026", "context": "Effective date" },
        { "type": "JURISDICTION", "value": "Texas", "context": "Governing law" }
      ],
      "modelUsed": "gpt-4o-mini",
      "processingMs": 8420,
      "language": "en",
      "structure": {
        "documentCategory": "JUDGMENT",
        "caseOverview": { "caseName": "X v. Union of India", "court": "Supreme Court of India", "date": "15 March 2024", "caseNumber": "Writ Petition (C) No. 100/2023" },
        "parties": [{ "role": "Petitioner", "name": "X" }, { "role": "Respondent", "name": "Union of India" }],
        "legalIssues": ["Whether the impugned rule violates Article 21…"],
        "relevantLaws": [{ "citation": "Article 21", "type": "CONSTITUTIONAL_PROVISION", "description": "…" }, { "citation": "Section 420 IPC", "type": "STATUTE", "description": "" }],
        "facts": "…",
        "arguments": { "petitioner": ["…"], "respondent": ["…"] },
        "reasoning": "…",
        "judgment": "…",
        "precedents": [{ "name": "Maneka Gandhi v. Union of India", "citation": "AIR 1978 SC 597" }],
        "keyTakeaway": "…"
      }
    },
    "clauses": [
      {
        "id": "c11…", "category": "TERMINATION", "title": "Termination for Convenience",
        "excerpt": "Either party may terminate this Agreement upon ninety (90) days…",
        "explanation": "Either side can exit without cause by giving 90 days notice.",
        "severity": "STANDARD",
        "charStart": 1023, "charEnd": 1125
      }
    ]
  }
}
```

Clause `severity`: `STANDARD` (green) · `MODERATE` (yellow) · `HIGH_RISK` (red).
`charStart`/`charEnd` locate the excerpt in `GET /documents/:id/text` for highlighting.

**Structured summary** — `summary.structure` holds the judgment-style breakdown
(Case Overview, Parties, Legal Issues, Relevant Laws, Facts, Arguments,
Court's Reasoning, Final Judgment, Precedents Cited, Key Takeaway). It is
generated by the LLM in abstractive mode and by a local parser otherwise.
Citations are detected with regex (`citations.js`) and enriched into
`relevantLaws`/`precedents` regardless of model; each links to Indian Kanoon.

### `POST /api/documents/:id/reanalyze`

Re-run the analysis with another model and/or language, replacing the previous summary + clauses.

| Field     | Type   | Required | Values                              |
| --------- | ------ | -------- | ----------------------------------- |
| `mode`    | string | ✔        | `abstractive` \| `extractive`       |
| `language`| string |          | ISO code (defaults to the document's current language) |

**202**

```json
{ "message": "Re-analyzing with extractive model in Hindi…", "mode": "extractive", "language": "hi" }
```

Errors: `400` invalid mode · `404` unknown document · `409` already processing

### `GET /api/documents/:id/text`

Extracted plain text of the document (for the split-view reader).

**200** `{ "title": "MSA – Acme", "text": "MASTER SERVICES AGREEMENT\n\n…" }`

### `GET /api/documents/:id/download`

Streams the original file, decrypted on the fly.

### `GET /api/documents/:id/export/:format`

Download the structured summary. `format`:

| Format | Response                                                        |
| ------ | --------------------------------------------------------------- |
| `docx` | Word document (`application/vnd.openxmlformats-officedocument.wordprocessingml.document`, attachment) |
| `txt`  | Plain text (UTF-8, attachment)                                  |
| `html` | Print-ready standalone page — open in a browser and use Print → Save as PDF (renders Indic scripts correctly) |

Errors: `400` invalid format · `404` unknown document · `409` summary not ready

**200** binary (`Content-Disposition: attachment`)

### `DELETE /api/documents/:id`

Deletes the encrypted file + all related rows (cascade).

**200** `{ "message": "Document deleted" }`

---

## Chat (Q&A grounded in a document)

### `GET /api/chat/:documentId`

Chat history for a document, oldest first (max 200).

```json
{
  "messages": [
    { "id": "m1", "role": "USER", "content": "What is the termination notice period?", "createdAt": "…" },
    {
      "id": "m2", "role": "ASSISTANT",
      "content": "Ninety (90) days' prior written notice is required [1].",
      "citations": [{ "ref": 1, "chunkIdx": 3, "score": 0.61, "snippet": "Either party may terminate…" }],
      "createdAt": "…"
    }
  ]
}
```

### `POST /api/chat/:documentId`

Ask a question. RAG pipeline: embed question → cosine-rank document chunks → top-5
passages → LLM answer with inline citations (demo mode returns extractive passages).

| Field      | Type   | Rules                    |
| ---------- | ------ | ------------------------ |
| `question` | string | required, ≤ 1000 chars   |

Rate limit: 12/min/user.

**201**

```json
{ "message": { "id": "m3", "role": "ASSISTANT", "content": "…", "citations": [ … ] } }
```

Errors: `404` unknown document · `409` document not READY yet

### `DELETE /api/chat/:documentId`

Clears chat history for the document.

**200** `{ "message": "Chat history cleared" }`

---

## Error format

All errors return a consistent body:

```json
{ "error": "Human-readable message" }
```

| Status | Meaning                              |
| ------ | ------------------------------------ |
| 400    | Validation error                     |
| 401    | Missing/invalid/expired token        |
| 404    | Resource not found                   |
| 409    | Conflict (duplicate email, doc not ready) |
| 413    | File too large                       |
| 415    | Unsupported media type               |
| 429    | Rate limited                         |
| 500    | Internal server error                |

---

## Demo mode

When `OPENAI_API_KEY` is unset, analysis falls back to a deterministic heuristic
analyzer (`modelUsed: "heuristic-fallback (demo mode)"`) and chat returns the most
relevant passages extractively — so the full pipeline works without external services.
