#!/bin/bash
set -e

echo "=== Step 1: Initial Migration Planning ==="
echo ""
echo "This step:"
echo "  1. Generates Ent code from schema (using installed ent binary)"
echo "  2. Plans the initial migration using Atlas"
echo ""

# Install ent binary (one-time, or use your local install)
echo "📦 Installing ent binary..."
go install entgo.io/ent/cmd/ent@v0.14.7-0.20261215090208-f45beb87534d

# Generate Ent code
echo "📦 Generating Ent code..."
ent generate ./ent/schema

# Create migration directory
mkdir -p ent/migrate/migrations

# Plan initial migration
echo "📋 Planning initial migration with Atlas..."
atlas migrate diff initial \
  --dir "file://ent/migrate/migrations" \
  --to "ent://ent/schema" \
  --dev-url "sqlite://file?mode=memory&cache=shared&_fk=1"

echo ""
echo "✅ Step 1 complete!"
echo ""
echo "Created files:"
ls -la ent/migrate/migrations/
echo ""
echo "Migration SQL:"
cat ent/migrate/migrations/*_initial.sql
echo ""
echo "Next: cd ../step2-apply && ./run.sh"