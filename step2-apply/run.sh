#!/bin/bash
set -e

# Clean up any existing database
rm -f ent.db

echo "=== Step 2: Apply Migration & Use Versioned Migrations ==="
echo ""
echo "This step:"
echo "  1. Generates Ent client code"
echo "  2. Applies the migration to a real SQLite database"
echo "  3. Runs the Go app using versioned migrations"
echo ""

# Generate Ent client code
echo "📦 Generating Ent client code..."
ent generate ./ent/schema

# Apply migration to database
echo "🗄️  Applying migration to ent.db..."
atlas migrate apply \
  --dir "file://ent/migrate/migrations" \
  --url "sqlite://ent.db?cache=shared&_fk=1"

echo ""
echo "📊 Database schema:"
sqlite3 ent.db ".schema"

echo ""
echo "🏃 Running Go app..."
go run main.go

echo ""
echo "✅ Step 2 complete!"
echo ""
echo "Migration history:"
sqlite3 ent.db "SELECT version, description FROM atlas_schema_revisions;"
echo ""
echo "Next: cd ../step3-add-field && ./run.sh"