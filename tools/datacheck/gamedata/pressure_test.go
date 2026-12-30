package gamedata

import "testing"

func TestPressure(t *testing.T) {
	dungeons, err := LoadDungeonRows("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct{ col, value, want string }{
		{"notes", "", ""},
		{"floor", "2", "is there twice"},
		{"floor", "9", "floor 1 of mansion has no row"},
		{"attackers", "0", "lets nobody attack"},
		{"windup_mult", "0.5", "windup_mult from 1 to 2"},
		{"strike_speed", "0", "strike_speed above 0"},
		{"reach_mult", "0.4", "reach_mult from 0.65 to 1"},
		{"room_max", "-1", "bad room_max"},
	} {
		rows, err := LoadPressure("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		rows.Rows[0][c.col] = c.value
		wants(t, ValidatePressure(rows, dungeons), c.want)
	}
}
