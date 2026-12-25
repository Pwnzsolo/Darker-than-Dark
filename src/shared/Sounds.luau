--!strict
-- Sound ids in one place (sources and creators in assets/ASSETS.md). Nobody has listened to the
-- Creator Store ones yet; volumes are first guesses.
return table.freeze({
	swingLight = { id = "rbxasset://sounds/swordslash.wav", volume = 0.6 },
	swingHeavy = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.7 },
	equip = { id = "rbxasset://sounds/unsheath.wav", volume = 0.5 },
	hit = { id = "rbxasset://sounds/splat.wav", volume = 0.8 },
	block = { id = "rbxassetid://9125681862", volume = 0.6 },
	parry = { id = "rbxassetid://9125819216", volume = 0.7 },
	footsteps = table.freeze({
		"rbxassetid://133325104274958",
		"rbxassetid://93803555891980",
		"rbxassetid://85682518019906",
		"rbxassetid://80346333847986",
		"rbxassetid://140594308250996",
		"rbxassetid://82615619091463",
	}),
	fire = { id = "rbxassetid://121113514638190", volume = 0.25 },
	liftChains = { id = "rbxassetid://9113755343", volume = 0.8 },
	door = { id = "rbxassetid://9119634013", volume = 0.35 },
	lock = { id = "rbxassetid://9113763639", volume = 0.5 },
	liftBell = { id = "rbxassetid://87058958593472", volume = 1 },
})
