# Ent + Atlas Community + MigrationPilot Workflow

**Free, local-first migration pipeline: Ent schema → Atlas (generate) → MigrationPilot (lint) → Apply**

---

## 1. Project Structure

```
.
├── ent/
│   └── schema/           # Your Ent schema (Go code)
├── migrations/           # Generated SQL migrations (versioned)
├── .github/workflows/
│   └── migration-lint.yml
└── atlas.hcl             # Atlas config (optional but recommended)
```

---

## 2. Atlas Config (`atlas.hcl`)

```hcl
// atlas.hcl
env "dev" {
  url = "postgres://user:pass@localhost:5432/dev?search_path=public"
}

env "prod" {
  url = "postgres://user:pass@prod:5432/prod?search_path=public"
}

// Ent schema as a data source
data "external_schema" "ent" {
  program = [
    "go", "run", "-mod=mod", "entgo.io/ent/cmd/ent", "sqlschema"
  ]
  // or if you have a generated client:
  // program = ["go", "run", "./ent/cmd/ent", "sqlschema"]
}
```

---

## 3. Generate Migration from Ent Schema (Atlas Community)

```bash
# Create a new migration file from Ent schema changes
atlas migrate diff add_feature_x \
  --dir file://migrations \
  --to "external_schema.ent" \
  --dev-url "postgres://user:pass@localhost:5432/dev?search_path=public"
```

**Output**: `migrations/20241216120000_add_feature_x.sql`

---

## 4. Lint the Generated Migration (MigrationPilot)

```bash
# Lint all migrations (runs in CI too)
migrationpilot lint ./migrations

# Or lint just the new one
migrationpilot lint ./migrations/20241216120000_add_feature_x.sql
```

**Exit code ≠ 0** if unsafe patterns found — blocks CI.

---

## 5. Apply Migration (Choose One Runner)

| Runner | Command |
|--------|---------|
| **Atlas Community** | `atlas migrate apply --dir file://migrations --url "postgres://..."` |
| **Goose** | `goose -dir migrations postgres "postgres://..." up` |
| **Ent built-in** | `go run -mod=mod entgo.io/ent/cmd/ent migrate --dir ./migrations` (re-runs all) |

---

## 6. CI Pipeline (GitHub Actions)

```yaml
# .github/workflows/migration.yml
name: Migration Check
on: [pull_request]

jobs:
  migrate-lint:
    runs-on: ubuntu-latest
    services:
      postgres:
        image: postgres:16
        env:
          POSTGRES_PASSWORD: pass
          POSTGRES_DB: dev
        ports: ["5432:5432"]
        options: >-
          --health-cmd "pg_isready -U postgres"
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
      - uses: actions/checkout@v4

      - name: Setup Go
        uses: actions/setup-go@v5
        with:
          go-version: '1.23'

      - name: Install Atlas
        run: curl -sSf https://atlasgo.sh | sh

      - name: Install MigrationPilot
        run: go install github.com/mickelsamuel/migrationpilot/cmd/migrationpilot@latest

      - name: Generate migration from Ent schema
        run: |
          atlas migrate diff pr_${{ github.event.number }} \
            --dir file://migrations \
            --to "external_schema.ent" \
            --dev-url "postgres://postgres:pass@localhost:5432/dev?search_path=public"

      - name: Lint generated migration
        run: migrationpilot lint ./migrations

      # Optional: upload SARIF for GitHub Security tab
      - name: Upload SARIF
        if: always()
        uses: github/codeql-action/upload-sarif@v3
        with:
          sarif_file: migrationpilot.sarif
          category: migration-lint
```

---

## 7. Local Dev Loop

```bash
# 1. Edit Ent schema (ent/schema/*.go)

# 2. Generate migration
atlas migrate diff my_change \
  --dir file://migrations \
  --to "external_schema.ent" \
  --dev-url "postgres://user:pass@localhost:5432/dev?search_path=public"

# 3. Lint it
migrationpilot lint ./migrations/$(ls -t migrations/*.sql | head -1)

# 4. Apply to local dev DB
atlas migrate apply --dir file://migrations --url "postgres://user:pass@localhost:5432/dev?search_path=public"

# 5. Commit migration file
git add migrations/
git commit -m "migrate: add feature X"
```

---

## Key Points

| Step | Tool | Why |
|------|------|-----|
| **Schema source** | Ent (Go) | Single source of truth |
| **Generate SQL** | Atlas Community | Understands `ent://` / `external_schema`, computes correct diff |
| **Lint SQL** | MigrationPilot | 112 rules, real PG parser, no Pro license needed |
| **Apply** | Atlas / Goose / Ent | Your choice; Atlas keeps history in `atlas_schema_revisions` table |

---

## What You **Don't** Get (vs. Atlas Pro)

- Schema registry / cloud history
- Visual PR diff (schema-level)
- Policy enforcement across org
- Drift detection (prod vs. migrations)
- Multi-env promotion gates

But for **generate → lint → apply** — this is a complete, free, local-first workflow.