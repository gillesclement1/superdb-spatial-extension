package docrunner

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/superdb/super/mdtest"
)

// Runs the mdtest examples of the Markdown files under $MDDIR.
func TestDocs(t *testing.T) {
	if err := os.Chdir(os.Getenv("MDDIR")); err != nil {
		t.Fatal(err)
	}
	files, err := mdtest.Load()
	if err != nil {
		t.Fatal(err)
	}
	if len(files) == 0 {
		t.Fatal("no tests")
	}
	for _, f := range files {
		t.Run(filepath.ToSlash(f.Path), func(t *testing.T) { f.Run(t) })
	}
}
