package main

import (
	"context"
	"database/sql"
	"log"

	"entgo.io/ent/dialect"
	"entgo.io/ent/dialect/sql/schema"
	entsql "entgo.io/ent/dialect/sql"
	"ariga.io/atlas/sql/migrate"
	_ "github.com/mattn/go-sqlite3"

	"ent-tutorial/ent"
	"ent-tutorial/ent/user"
)

func main() {
	// Open DB
	db, err := sql.Open("sqlite3", "file:ent.db?cache=shared&_fk=1")
	if err != nil {
		log.Fatal(err)
	}
	defer db.Close()

	// Create Ent client with SQL driver
	drv := entsql.OpenDB(dialect.SQLite, db)
	client := ent.NewClient(ent.Driver(drv))
	defer client.Close()

	// Create migration directory
	dir, err := migrate.NewLocalDir("ent/migrate/migrations")
	if err != nil {
		log.Fatalf("failed to create migration directory: %v", err)
	}

	// Run versioned migrations using Atlas
	if err := client.Schema.Create(
		context.Background(),
		schema.WithDir(dir),
		schema.WithMigrationMode(schema.ModeReplay),
	); err != nil {
		log.Fatalf("failed creating schema resources: %v", err)
	}

	// Seed & query
	if err := seed(context.Background(), client); err != nil {
		log.Fatalf("failed seeding db: %v", err)
	}
	for _, user := range client.User.Query().
		WithBlogPosts().
		AllX(context.Background()) {
		log.Printf("%q by %s", user.Edges.BlogPosts[0].Title, user.Name)
	}
}

func seed(ctx context.Context, client *ent.Client) error {
	for _, name := range []string{"rotemtam", "a8m", "jcl"} {
		// Check if user already exists (idempotent seed)
		exists, err := client.User.Query().
			Where(user.EmailEQ(name + "@gmail.com")).
			Exist(ctx)
		if err != nil {
			return err
		}
		if exists {
			log.Printf("User %s already exists, skipping seed", name)
			continue
		}

		client.User.Create().
			SetName(name).
			SetEmail(name + "@gmail.com").
			AddBlogPosts(
				client.Blog.Create().SetTitle(name + "'s first post").SetBody("content").SaveX(ctx),
			).
			SaveX(ctx)
	}
	return nil
}