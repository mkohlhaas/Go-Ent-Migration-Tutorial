#!/bin/bash
set -e

echo "=== Step 5: Verifying Migration Safety ==="
echo ""
echo "This step runs 'atlas migrate lint' to check for:"
echo "  - Destructive changes (DROP TABLE, DROP COLUMN)"
echo "  - Missing down migrations"
echo "  - Other unsafe patterns"
echo ""
echo "⚠️  Note: 'migrate lint' requires Atlas Pro (free tier available)"
echo "    Run 'atlas login' to authenticate, or review manually below."
echo ""

# Check if atlas is logged in
if atlas migrate lint \
  --dir "file://ent/migrate/migrations" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1" 2>/dev/null; then
  echo ""
  echo "✅ Lint passed - migrations are safe!"
else
  echo ""
  echo "ℹ️  Lint requires Atlas Pro. To use it:"
  echo "    atlas login"
  echo "    # Then re-run this step"
  echo ""
  echo "Alternative: Manual review of migration files:"
  echo ""
  for f in ent/migrate/migrations/*.sql; do
    echo "--- $f ---"
    cat "$f"
    echo ""
  done
fi

# Apply all migrations to a fresh DB to show final state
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
echo "  6. Verify safety:             atlas migrate lint ... (Pro)"