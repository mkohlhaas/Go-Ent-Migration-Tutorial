# Step 4: Custom Migrations

This step demonstrates editing a migration file for complex changes — specifically, adding a column with a default value and **backfilling** existing data.

---

## What `run.sh` Does

1. **Copies database** from step 3 (preserves seeded data)
2. **Shows current migrations**
3. **Regenerates Ent code** (schema now has `published` field)
4. **Plans migration with Atlas** (generates standard migration)
5. **Customizes migration** — replaces table rebuild with `ALTER + UPDATE` (backfill)
6. **Updates hash** and **applies** custom migration
7. **Runs Go app** to verify

---

## What Is "Backfill"?

**Backfill** = updating **existing rows** to populate a new column with meaningful values.

### In This Step's Migration

```sql
-- 1. Add column with DEFAULT for FUTURE inserts
ALTER TABLE `blogs` ADD COLUMN `published` boolean NOT NULL DEFAULT 1;

-- 2. BACKFILL: Update EXISTING rows
UPDATE `blogs` SET `published` = 1 WHERE `published` IS NULL;
```

### Why It's Needed

| Situation | Problem | Backfill Solves It |
|-----------|---------|-------------------|
| Add `published` column to table with existing blogs | New `NOT NULL` column needs a value for *every row* | Sets `published = 1` (true) for all existing blogs |
| `DEFAULT 1` only applies to **new inserts** | Existing rows would have `NULL` → violates `NOT NULL` | Explicit `UPDATE` fills the gap |

---

## Default Recommendation: Backfill in the Migration

> **For typical web apps with tables < 50K rows: backfill in the migration.**  
> It's simpler, atomic, and the migration tells the full story.

### Why

| Benefit | Explanation |
|---------|-------------|
| **Atomic** | Schema + data change together — no intermediate state visible to app |
| **Simple** | One file, one apply, one rollback |
| **Consistent** | App never sees `NULL` in `NOT NULL` column |
| **Audit trail** | Migration history shows *what* and *why* in one place |

### Example (Single Transaction)

```sql
BEGIN;

ALTER TABLE blogs ADD COLUMN published boolean NOT NULL DEFAULT 1;
UPDATE blogs SET published = 1 WHERE published IS NULL;

COMMIT;
```

---

## When to Separate Backfill from Migration

| Scenario | Approach |
|----------|----------|
| **Large table** (>100K rows, long UPDATE) | 1. Add nullable column → 2. Backfill in batches (separate job) → 3. Add `NOT NULL` + `DEFAULT` |
| **Complex logic** (needs external API, multi-table) | Do backfill in app code / background job, then add constraint |
| **Zero-downtime required** | Expand/contract pattern: add nullable → backfill → add constraint → drop old |
| **Reversible migration needed** | Backfill makes `down` migration hard (data loss) |

### Decision Flowchart

```
Add column with data?
│
├─ Table small (<10K rows)? ──Yes──► Backfill in migration ✅
│
├─ Simple UPDATE (no external deps)? ──Yes──► Backfill in migration ✅
│
├─ Can tolerate brief lock? ──Yes──► Backfill in migration ✅
│
└─ Otherwise ──► Separate: migration adds column → app job backfills → second migration adds constraints
```

### The "Expand/Contract" Pattern (Zero-Downtime)

For large tables where you can't lock:

```sql
-- Migration 1: Expand
ALTER TABLE blogs ADD COLUMN published_new boolean DEFAULT true;

-- App code: write to BOTH published_new AND published (if exists)
-- Background job: UPDATE blogs SET published_new = true WHERE published_new IS NULL;
-- (batched, with pauses)

-- Migration 2: Contract (after backfill verified)
ALTER TABLE blogs DROP COLUMN published;
ALTER TABLE blogs RENAME COLUMN published_new TO published;
ALTER TABLE blogs ALTER COLUMN published SET NOT NULL;
```

---

## The Tutorial's Key Point

> **Atlas generates a standard migration** (table rebuild for SQLite).  
> **You customize it** to add backfill — because only *you* know the business logic for existing data.

```bash
# Atlas generates: complex table rebuild (SQLite limitation)
# You replace with: simple ALTER + UPDATE (backfill)
```

This is why **custom migrations exist** — generated diffs don't know your data semantics.

---

## Run It

```bash
cd step4-custom
./run.sh
```