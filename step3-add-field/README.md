# Step 3: Add Field & Plan Incremental Migration

This step adds an `age` field to the User schema, generates an incremental migration, and applies it to the existing database (preserving data).

---

## What `run.sh` Does

1. **Regenerates Ent code** (schema now has `age` field)
2. **Plans incremental migration** with Atlas (`add_age`)
3. **Updates migration hash** (critical step)
4. **Applies migration** to existing `ent.db`
5. **Runs Go app** to verify data persists

---

## The Atlas Hash Command

```bash
atlas migrate hash --dir "file://ent/migrate/migrations"
```

### What It Does

**Calculates and stores checksums** of all migration files in `atlas.sum` (in the migrations directory).

### Why It's Required

| Scenario | Without Hash | With Hash |
|----------|--------------|-----------|
| **You edit an existing migration file** | Atlas applies silently (dangerous!) | Atlas **detects mismatch** and blocks apply |
| **File corrupted / truncated** | Silent corruption | Detected on apply |
| **Team member force-pushes changed migration** | Inconsistent state across environments | CI fails with hash mismatch |

### How It Works

1. **Atlas reads** all `.sql` files in `ent/migrate/migrations/`
2. **Computes SHA256** of each file's content
3. **Writes** `atlas.sum` file:
   ```text
   # atlas:sum
   20241216120000_initial.sql sha256:abc123...
   20241216120001_add_age.sql sha256:def456...
   ```
4. **On `migrate apply`**: Atlas verifies each file's hash matches `atlas.sum` before executing

---

## When You Must Run It

| Action | Run `migrate hash`? |
|--------|---------------------|
| **Add new migration file** (`migrate diff`) | ✅ **Yes** (updates `atlas.sum` with new entry) |
| **Edit existing migration file** | ✅ **Yes** (updates hash to match new content) |
| **Delete migration file** | ✅ **Yes** (removes entry from `atlas.sum`) |
| **Just apply existing migrations** | ❌ No (hash already exists) |

---

## The `atlas.sum` File

```text
# atlas:sum
20241216120000_initial.sql sha256:a1b2c3d4e5f6...
20241216120001_add_age.sql sha256:f6e5d4c3b2a1...
```

**Commit this file** to git — it's part of your migration history and ensures everyone applies the exact same SQL.

---

## Security Guarantee

```
┌─────────────────────────────────────────────────────────┐
│  If atlas.sum exists, migrate apply will FAIL if:       │
│  • Any migration file content differs from its hash    │
│  • A migration file is missing                          │
│  • An extra migration file exists                       │
└─────────────────────────────────────────────────────────┘
```

This prevents:
- Accidental edits to committed migrations
- Malicious changes in CI/CD
- "Works on my machine" drift

---

## In This Step's Flow

```bash
# 1. Schema changed (age field added)
# 2. Generate new migration
atlas migrate diff add_age --dir "file://ent/migrate/migrations" --to "ent://ent/schema" --dev-url "..."

# 3. NEW FILE CREATED → must update hash
atlas migrate hash --dir "file://ent/migrate/migrations"

# 4. Apply (verifies hash matches)
atlas migrate apply --dir "file://ent/migrate/migrations" --url "sqlite://ent.db?cache=shared&_fk=1"
```

---

## Run It

```bash
cd step3-add-field
./run.sh
```