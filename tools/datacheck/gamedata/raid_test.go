package gamedata

import "testing"

func TestRaidDataValidates(t *testing.T) {
	r, err := LoadRaid("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range r.Validate() {
		t.Error(e)
	}
}

func TestRaidValidatorCatchesShortWarning(t *testing.T) {
	r, _ := LoadRaid("../../../Data")
	for _, e := range r.Timeline.Rows {
		if e["event"] == "murk_warning" && e["layer"] == "2" {
			e["time_s"] = "1200"
		}
	}
	if len(r.Validate()) == 0 {
		t.Fatal("validator accepted a short Murk warning")
	}
}

func TestRaidValidatorWantsEachNamedEventOnce(t *testing.T) {
	r, _ := LoadRaid("../../../Data")
	for _, e := range r.Timeline.Rows {
		if e["event"] == "last_light" {
			e["event"] = "last_lite"
		}
	}
	if len(r.Validate()) == 0 {
		t.Fatal("validator accepted a timeline without last_light")
	}
}

func TestDungeonValidatorCatchesMistakes(t *testing.T) {
	for col, v := range map[string]string{"first_floor": "5", "parties": "5", "cells": "3", "enemy_damage": "0", "level_max": "0"} {
		r, err := LoadRaid("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		r.Dungeons.Rows[1][col] = v
		if len(r.Validate()) == 0 {
			t.Errorf("validator accepted %s = %s", col, v)
		}
	}
}
