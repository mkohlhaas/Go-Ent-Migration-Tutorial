# Step 2: Apply Migration & Use Versioned Migrations

This step applies the migration to a real SQLite database and runs a Go app that uses **versioned migrations** via Atlas.

---

## What `run.sh` Does

1. **Cleans up** any existing `ent.db`
2. **Generates Ent client code** from `ent/schema/*.go`
3. **Applies migration** to a real SQLite database (`ent.db`)
4. **Shows the database schema**
5. **Runs the Go app** (`main.go`) which uses versioned migrations

---

## The Atlas Apply Command

```bash
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"
```

### Part by Part

| Part | Meaning |
|------|---------|
| `atlas migrate apply` | Apply pending migrations to the target database |
| `--dir "file://ent/migrate/migrations"` | Read migration files from this directory |
| `--url "sqlite://ent.db?cache=shared&_fk=1"` | Target database: file-based SQLite (`ent.db`) |

### The `--url` Parameters

| Param | Purpose |
|-------|---------|
| `sqlite://ent.db` | File-based SQLite database (persists on disk) |
| `cache=shared` | Allows multiple connections to share cache |
| `_fk=1` | Enables foreign key enforcement |

---

## What Actually Happens

1. **Atlas reads** all `.sql` files in `ent/migrate/migrations/` (sorted by timestamp)
2. **Checks** `atlas_schema_revisions` table in `ent.db` to see which migrations already applied
3. **Applies** any pending migrations in order
4. **Records** each applied migration in `atlas_schema_revisions`

---

## The Go App (`main.go`) — Key Pattern

```go
// Open DB
db, err := sql.Open("sqlite3", "file:ent.db?cache=shared&_fk=1")

// Create Ent client with SQL driver
drv := entsql.OpenDB(dialect.SQLite, db)
client := ent.NewClient(ent.Driver(drv))

// Create migration directory reader
dir, err := migrate.NewLocalDir("ent/migrate/migrations")

// Run versioned migrations using Atlas
if err := client.Schema.Create(
    context.Background(),
    schema.WithDir(dir),
    schema.WithMigrationMode(schema.ModeReplay),
); err != nil {
    log.Fatalf("failed creating schema resources: %v", err)
}
```

### Critical Settings

| Setting | Purpose |
|---------|---------|
| `schema.WithDir(dir)` | Tells Ent to use the migration files in `ent/migrate/migrations/` |
| `schema.WithMigrationMode(schema.ModeReplay)` | **Replay mode**: applies migrations from files instead of auto-generating |

---

## Migration Modes Comparison

| Mode | Behavior |
|------|----------|
| `ModeReplay` | **Versioned** — reads SQL from migration files, applies in order (production) |
| `ModeAuto` | **Auto** — generates SQL from Ent schema on each run (development only) |

> **Rule**: Use `ModeReplay` in production/CI. Use `ModeAuto` only for local dev iteration.

---

## Output

After running, you'll see:

1. **Database schema** (from `sqlite3 ent.db ".schema"`):
   ```sql
   CREATE TABLE users (...);
   CREATE TABLE blogs (...);
   CREATE TABLE atlas_schema_revisions (...);
   ```

2. **App output** (seeds 3 users + blogs, queries them):
   ```
   "rotemtam's first post" by rotemtam
   "a8m's first post" by a8m
   "jcl's first post" by jcl
   ```

3. **Migration history** (from `atlas_schema_revisions`):
   ```
   20241216120000|initial
   ```

---

## Why This Matters

| Concept | Explanation |
|---------|-------------|
| **Versioned migrations** | SQL files are source of truth; same SQL runs everywhere |
| **Replay mode** | App applies exact same migrations in prod as in CI |
| **History table** | `atlas_schema_revisions` tracks what ran, when, checksum |
| **Idempotent** | Re-running applies only new migrations (safe for deploys) |

---

## Next Step

In `step3-add-field`, you'll:
1. Add a field (`age`) to the User schema
2. Generate an **incremental migration** with Atlas
3. Apply it to the same database (data persists)

---

## Why Migrations Run Twice (CLI + Go App)

You'll notice `run.sh` runs `atlas migrate apply` **and** `main.go` calls `client.Schema.Create()`. This runs migrations twice — but the **second run is a no-op**.

### What Happens

| Step | Command | What It Does |
|------|---------|--------------|
| 1 | `atlas migrate apply` (in `run.sh`) | Creates tables, inserts row in `atlas_schema_revisions` |
| 2 | `client.Schema.Create(...)` (in `main.go`) | Checks `atlas_schema_revisions`, sees migration already applied, **does nothing** |

### Why It's Safe (Idempotent)

The `atlas_schema_revisions` table tracks applied migrations:

```sql
SELECT version, description FROM atlas_schema_revisions;
-- 20241216120000|initial
```

When `client.Schema.Create()` runs with `ModeReplay`:
1. Reads migration files from `ent/migrate/migrations/`
2. Reads `atlas_schema_revisions` from DB
3. **Only applies migrations not yet recorded**
4. Since `initial` is already there → **zero SQL executed**

### Why the Tutorial Does Both

| Reason | Explanation |
|--------|-------------|
| **Demonstrates both paths** | CLI for CI/CD, Go code for app startup |
| **Shows idempotency** | Proves re-running is safe |
| **Real-world pattern** | Many apps run migrations on startup (Kubernetes init containers, etc.) |

### In Production You'd Pick **One**

| Approach | When |
|----------|------|
| **CLI only** (`atlas migrate apply` in CI/CD) | Most common — migrations run *before* app starts |
| **App only** (`client.Schema.Create` on startup) | Simple deploys, serverless, or when you want self-migrating apps |
| **Both** | Belt-and-suspenders (harmless but redundant) |

---

## Run It

```bash
cd step2-apply
./run.sh
```