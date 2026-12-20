// Command datacheck validates /Data and optionally writes the loot balance report.
//
//	go run ./cmd/datacheck -data ../Data                      # validate
//	go run ./cmd/datacheck -data ../Data -report ../docs/balance/LOOT_REPORT.md
package main

import (
	"flag"
	"fmt"
	"os"

	"github.com/Pwnzsolo/Lewter/backend/gamedata"
)

func main() {
	dir := flag.String("data", "../Data", "path to the Data folder")
	report := flag.String("report", "", "write markdown balance report to this path")
	runs := flag.Int("runs", 5000, "simulated clears per layer for the report")
	flag.Parse()

	d, err := gamedata.Load(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := d.Validate(); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	raid, err := gamedata.LoadRaid(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := raid.Validate(); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	fmt.Println("data OK")
	if *report != "" {
		if err := os.WriteFile(*report, []byte(d.Report(*runs)), 0o644); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		fmt.Println("wrote", *report)
	}
}
