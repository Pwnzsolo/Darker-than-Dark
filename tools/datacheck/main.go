// Command datacheck validates /Data and optionally writes the loot balance report.
//
//	go run ./cmd/datacheck -data ../Data                      # validate
//	go run ./cmd/datacheck -data ../Data -report ../docs/balance/LOOT_REPORT.md
package main

import (
	"flag"
	"fmt"
	"os"

	"github.com/Pwnzsolo/Lewter/tools/datacheck/gamedata"
)

func main() {
	dir := flag.String("data", "../Data", "path to the Data folder")
	report := flag.String("report", "", "write markdown balance report to this path")
	runs := flag.Int("runs", 5000, "simulated clears per layer for the report")
	luauOut := flag.String("luau", "", "generate Luau data modules into this directory")
	luauCheck := flag.Bool("luau-check", false, "with -luau: fail if generated modules are out of date instead of writing")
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
	layout, err := gamedata.LoadLayout(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := layout.Validate(); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	darkness, err := gamedata.LoadDarkness(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	moves, err := gamedata.LoadBossMoves(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := append(gamedata.ValidateDarkness(darkness), d.ValidateBosses(moves)...); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	pressure, err := gamedata.LoadPressure(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	dungeons, err := gamedata.LoadDungeonRows(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := gamedata.ValidatePressure(pressure, dungeons); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	perils, err := gamedata.LoadPerils(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := perils.Validate(); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	trophies, err := gamedata.LoadTrophies(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := trophies.Validate(); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	unlocks, err := gamedata.LoadUnlocks(*dir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if errs := unlocks.Validate(); len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintln(os.Stderr, "ERROR:", e)
		}
		os.Exit(1)
	}
	fmt.Println("data OK")
	if *luauOut != "" {
		stale, err := gamedata.WriteLuau(*dir, *luauOut, *luauCheck)
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		if *luauCheck && len(stale) > 0 {
			for _, f := range stale {
				fmt.Fprintln(os.Stderr, "STALE:", f)
			}
			fmt.Fprintln(os.Stderr, "run: cd tools/datacheck && go run . -data ../../Data -luau ../../src/shared/Data/Generated")
			os.Exit(1)
		}
		fmt.Printf("luau modules: %d updated\n", len(stale))
	}
	if *report != "" {
		if err := os.WriteFile(*report, []byte(d.Report(*runs)), 0o644); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		fmt.Println("wrote", *report)
	}
}
