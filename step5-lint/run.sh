#!/bin/bash
set -e

echo "=== Step 5: Verifying Migration Safety ==="
echo ""
echo "This step performs structured migration safety review:"
echo "  - Destructive changes (DROP TABLE, DROP COLUMN)"
echo "  - Lock-heavy operations"
echo "  - Missing indexes, unsafe patterns"
echo ""
echo "Note: Automated linters (MigrationPilot, Squawk) are PostgreSQL-only."
echo "      For SQLite, we do a structured manual review."
echo ""

# Run structured manual review
echo "🔍 Reviewing migrations for safety patterns..."
echo ""

MIGRATIONS_DIR="ent/migrate/migrations"
ISSUES_FOUND=0

for f in "$MIGRATIONS_DIR"/*.sql; do
    echo "--- Reviewing: $(basename "$f") ---"
    cat "$f"
    echo ""

    # Check for dangerous patterns
    echo "🔎 Safety checks:"

    # Destructive operations
    if grep -qiE "(DROP TABLE|DROP COLUMN|DROP INDEX|TRUNCATE)" "$f"; then
        echo "  ⚠️  DESTRUCTIVE: Contains DROP/TRUNCATE - verify data backup"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    else
        echo "  ✅ No destructive operations"
    fi

    # Lock-heavy operations (SQLite: table rebuilds)
    if grep -qiE "(CREATE TABLE.*AS|ALTER TABLE.*RENAME|DROP TABLE.*IF EXISTS)" "$f"; then
        echo "  ⚠️  LOCK HEAVY: Table rebuild detected - locks table during migration"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    else
        echo "  ✅ No table rebuilds (simple ALTER TABLE)"
    fi

    # NOT NULL without default (on existing table)
    if grep -qiE "ADD COLUMN.*NOT NULL" "$f" && ! grep -qiE "ADD COLUMN.*NOT NULL.*DEFAULT" "$f"; then
        echo "  ⚠️  RISKY: NOT NULL column without DEFAULT - fails on existing rows"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    else
        echo "  ✅ NOT NULL columns have DEFAULT or are on new tables"
    fi

    # Backfill present for new NOT NULL columns
    if grep -qiE "ADD COLUMN.*NOT NULL.*DEFAULT" "$f"; then
        if grep -qiE "UPDATE.*SET.*WHERE.*IS NULL" "$f"; then
            echo "  ✅ Backfill present for new NOT NULL column"
        else
            echo "  ⚠️  NOT NULL with DEFAULT but no explicit backfill - verify default works"
        fi
    fi

    # Foreign key changes
    if grep -qiE "(ADD CONSTRAINT.*FOREIGN KEY|DROP CONSTRAINT.*FOREIGN KEY)" "$f"; then
        echo "  ⚠️  FK CHANGE: Foreign key modified - verify referential integrity"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    else
        echo "  ✅ No foreign key changes"
    fi

    # Unique constraint changes
    if grep -qiE "(CREATE UNIQUE INDEX|DROP.*UNIQUE|ADD.*UNIQUE)" "$f"; then
        echo "  ⚠️  UNIQUE CHANGE: Unique constraint modified - verify no duplicates"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    else
        echo "  ✅ No unique constraint changes"
    fi

    echo ""
done

if [ $ISSUES_FOUND -eq 0 ]; then
    echo "✅ All safety checks passed - no major issues found!"
else
    echo "⚠️  $ISSUES_FOUND potential issues found - review carefully before production"
fi

echo ""
true  # prevent set -e from exiting on non-zero ISSUES_FOUND

echo "🗄️  Applying all migrations to fresh database..."
rm -f ent.db
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"

echo ""
echo "📊 Final database schema:"
sqlite3 ent.db ".schema"

echo ""
echo "📋 Complete migration history:"
sqlite3 ent.db "SELECT version, description, applied FROM atlas_schema_revisions;"

echo ""
echo "✅ Tutorial complete!"
echo ""
echo "Summary of what you learned:"
echo "  1. Plan initial migration:    atlas migrate diff initial ..."
echo "  2. Apply to database:         atlas migrate apply ..."
echo "  3. Use in Go app:             schema.WithDir(), schema.WithMigrationMode()"
echo "  4. Add fields incrementally:  atlas migrate diff add_field ..."
echo "  5. Custom migrations:         Edit .sql files directly"
echo "  6. Verify safety:             structured review (or MigrationPilot/Squawk for Postgres)"