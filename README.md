# Ent Versioned Migrations Tutorial (SQLite)

A step-by-step tutorial for migrating from automatic to versioned migrations using **Ent** and **Atlas**, with SQLite.

## Overview

This tutorial demonstrates the complete workflow for versioned schema migrations:

| Step | Directory | Description |
|------|-----------|-------------|
| 1 | `step1-initial/` | Create schema, generate Ent code, plan initial migration |
| 2 | `step2-apply/` | Apply migration to DB, run Go app with versioned migrations |
| 3 | `step3-add-field/` | Add a field (`age`), plan & apply incremental migration |
| 4 | `step4-custom/` | Custom migration SQL (add `published` with default + backfill) |
| 5 | `step5-lint/` | Verify migration safety (manual review + Atlas Pro lint) |

## Prerequisites

- **Go 1.22+** (Go 1.24+ requires Ent main branch)
- **Atlas CLI** v0.36+ — [Install](https://atlasgo.io/getting-started#installation)
- **SQLite3** — `sqlite3` command for inspection

```bash
# Install Atlas
curl -sSf https://atlasgo.sh | sh

# Verify
atlas version
```

## Quick Start

### Option A: Step-by-Step Learning (Clean Each Step)

```bash
cd step1-initial && ./run.sh
cd ../step2-apply && ./run.sh
cd ../step3-add-field && ./run.sh
cd ../step4-custom && ./run.sh
cd ../step5-lint && ./run.sh
```

Or run all at once:

```bash
./run-all.sh
```

### Option B: Production Workflow (Persistent Database) ✨

Simulates real production: same database survives all migrations, data persists, seed added once.

```bash
./run-production-workflow.sh
```

| Step | Action | Data |
|------|--------|------|
| 1 | Plan initial migration | — |
| 2 | Create DB + apply + **seed 3 users + 3 blogs** | ✅ Added |
| 3 | Add `age` column (NULL for existing) | ✅ Preserved |
| 4 | Add `published` + **backfill to TRUE** | ✅ Preserved + backfilled |
| 5 | Verify full history | ✅ 3 migrations tracked |

## Step Details

### Step 1: Initial Migration Planning

```bash
cd step1-initial
./run.sh
```

**What it does:**
1. Generates Ent client code from schema (`ent generate ./ent/schema`)
2. Plans initial migration using Atlas (`atlas migrate diff initial ...`)

**Output:** `ent/migrate/migrations/YYYYMMDDHHMMSS_initial.sql`

---

### Step 2: Apply Migration & Run App

```bash
cd step2-apply
./run.sh
```

**What it does:**
1. Generates Ent client code
2. Applies migration to SQLite database (`atlas migrate apply ...`)
3. Runs Go app that uses versioned migrations

**Key Go code pattern:**
```go
dir, _ := migrate.NewLocalDir("ent/migrate/migrations")
client.Schema.Create(ctx,
    schema.WithDir(dir),
    schema.WithMigrationMode(schema.ModeReplay),
)
```

---

### Step 3: Add Field (Incremental Migration)

```bash
cd step3-add-field
./run.sh
```

**What it does:**
1. Schema already has `field.Int("age").Optional()` added to User
2. Regenerates Ent code
3. Plans incremental migration (`atlas migrate diff add_age ...`)
4. Applies it to database

---

### Step 4: Custom Migration

```bash
cd step4-custom
./run.sh
```

**What it does:**
1. Schema has `field.Bool("published").Default(true)` added to Blog
2. Runs Atlas to generate standard migration
3. **Customizes** the SQL to add backfill logic
4. Applies custom migration

**Custom SQL example:**
```sql
ALTER TABLE `blogs` ADD COLUMN `published` boolean NOT NULL DEFAULT 1;
UPDATE `blogs` SET `published` = 1 WHERE `published` IS NULL;
```

---

### Step 5: Verify Safety

```bash
cd step5-lint
./run.sh
```

**What it does:**
- Shows manual review of all migration files
- Attempts `atlas migrate lint` (requires Atlas Pro)
- Applies all migrations to fresh DB
- Shows final schema and migration history

---

## Project Structure

```
ent-tutorial/
├── README.md
├── .gitignore
├── run-all.sh                    # Runs Option A (step-by-step)
├── run-production-workflow.sh    # Runs Option B (persistent DB) ✨
├── step1-initial/
│   ├── ent/schema/user.go
│   ├── ent/schema/blog.go
│   ├── go.mod
│   └── run.sh
├── step2-apply/
│   ├── ent/migrate/migrations/20261215193310_initial.sql
│   ├── main.go
│   ├── go.mod
│   └── run.sh
├── step3-add-field/
│   ├── ent/schema/user.go        # has age field
│   ├── ent/migrate/migrations/   # initial.sql + add_age.sql
│   ├── main.go
│   ├── go.mod
│   └── run.sh
├── step4-custom/
│   ├── ent/schema/blog.go        # has published field
│   ├── ent/migrate/migrations/   # initial.sql + custom.sql
│   ├── main.go
│   ├── go.mod
│   └── run.sh
└── step5-lint/
    ├── ent/migrate/migrations/   # initial.sql + custom.sql
    ├── main.go
    ├── go.mod
    └── run.sh
```

**Runtime artifacts (created by workflows, ignored by .gitignore):**
```
shared-migrations/        # Migration files copied between steps (Option B)
shared-ent.db             # Persistent database (Option B)
*.db                      # Per-step databases (Option A)
```

## Key Commands Reference

| Task | Command |
|------|---------|
| Generate Ent code | `ent generate ./ent/schema` |
| Plan initial migration | `atlas migrate diff initial --dir "file://ent/migrate/migrations" --to "ent://ent/schema" --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"` |
| Plan incremental migration | `atlas migrate diff <name> --dir "file://ent/migrate/migrations" --to "ent://ent/schema" --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"` |
| Apply migrations | `atlas migrate apply --dir "file://ent/migrate/migrations" --url "sqlite://ent.db?cache=shared&_fk=1"` |
| Update checksums | `atlas migrate hash --dir "file://ent/migrate/migrations"` |
| Lint migrations (Pro) | `atlas migrate lint --dir "file://ent/migrate/migrations" --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"` |
| Inspect DB | `sqlite3 ent.db ".schema"` |
| View history | `sqlite3 ent.db "SELECT version, description FROM atlas_schema_revisions;"` |

## Go Version Note

| Go Version | Ent Version |
|------------|-------------|
| 1.22–1.23 | `entgo.io/ent@v0.14.6` |
| 1.24+ | `entgo.io/ent@main` (v0.14.7-...) |

```bash
# For Go 1.24+
go get entgo.io/ent@main
go install entgo.io/ent/cmd/ent@main
ent generate ./ent/schema
```

## Resources

- [Ent Versioned Migrations Tutorial](https://entgo.io/docs/versioned/intro/)
- [Atlas Documentation](https://atlasgo.io/)
- [Ent Schema Guide](https://entgo.io/docs/schema-def)
- [SQLite with Ent](https://entgo.io/docs/sql-integration#sqlite)

## Additional Documentation

- [`docs/ent-atlas-migrationpilot-workflow.md`](docs/ent-atlas-migrationpilot-workflow.md) — Free, local-first migration pipeline: Ent schema → Atlas Community (generate) → MigrationPilot (lint) → Apply
- [`docs/siebel-vs-modern-migrations.md`](docs/siebel-vs-modern-migrations.md) — Historical comparison: why Siebel schema changes were legendarily more painful than modern tooling

## License

MIT — Based on Ent's official tutorial.