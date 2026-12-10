class_name RallyData
extends RefCounted
## Les 4 rallyes du championnat et leurs spéciales.
## surface : "gravel" (terre), "tarmac" (asphalte), "snow" (neige)
## time : "day", "dusk", "night"     weather : "clear", "cloudy", "rain", "fog", "snow"

const RALLIES: Array = [
	{
		"id": "pins",
		"name": "Rallye des Pins",
		"subtitle": "Terre et gravier",
		"difficulty": 0.15,
		"ai_skill": 0.0,
		"color": Color(0.80, 0.55, 0.30),
		"stages": [
			{"id": "pins1", "name": "Col de la Résine", "surface": "gravel", "time": "day", "weather": "clear", "length": 2600.0, "seed": 1101},
			{"id": "pins2", "name": "Bois des Écureuils", "surface": "gravel", "time": "day", "weather": "cloudy", "length": 3000.0, "seed": 1207},
			{"id": "pins3", "name": "Crête du Loup", "surface": "gravel", "time": "dusk", "weather": "clear", "length": 3200.0, "seed": 1319},
		],
	},
	{
		"id": "corniches",
		"name": "Rallye des Corniches",
		"subtitle": "Asphalte de montagne",
		"difficulty": 0.35,
		"ai_skill": 0.25,
		"color": Color(0.55, 0.60, 0.68),
		"stages": [
			{"id": "corn1", "name": "Les Lacets", "surface": "tarmac", "time": "day", "weather": "clear", "length": 3000.0, "seed": 2113},
			{"id": "corn2", "name": "Pont du Diable", "surface": "tarmac", "time": "day", "weather": "rain", "length": 3300.0, "seed": 2221},
			{"id": "corn3", "name": "Corniche de Nuit", "surface": "tarmac", "time": "night", "weather": "clear", "length": 3200.0, "seed": 2333},
		],
	},
	{
		"id": "boreal",
		"name": "Rallye Boréal",
		"subtitle": "Neige et glace",
		"difficulty": 0.5,
		"ai_skill": 0.5,
		"color": Color(0.70, 0.85, 1.0),
		"stages": [
			{"id": "bor1", "name": "Lac Gelé", "surface": "snow", "time": "day", "weather": "clear", "length": 3000.0, "seed": 3109, "ice": true},
			{"id": "bor2", "name": "Sapins Blancs", "surface": "snow", "time": "day", "weather": "snow", "length": 3400.0, "seed": 3217},
			{"id": "bor3", "name": "Aurore", "surface": "snow", "time": "night", "weather": "snow", "length": 3500.0, "seed": 3331, "ice": true},
		],
	},
	{
		"id": "volcans",
		"name": "Rallye des Volcans",
		"subtitle": "Mixte : terre, asphalte, neige",
		"difficulty": 0.7,
		"ai_skill": 0.75,
		"color": Color(0.85, 0.25, 0.15),
		"stages": [
			{"id": "vol1", "name": "Cendres", "surface": "gravel", "time": "day", "weather": "fog", "length": 3400.0, "seed": 4111},
			{"id": "vol2", "name": "Coulée Noire", "surface": "tarmac", "time": "night", "weather": "rain", "length": 3600.0, "seed": 4229},
			{"id": "vol3", "name": "Le Sommet", "surface": "snow", "time": "dusk", "weather": "cloudy", "length": 3800.0, "seed": 4337, "ice": true},
		],
	},
]

## Pilotes IA fictifs : nom, niveau (0..1), voiture affichée.
const DRIVERS: Array = [
	{"name": "Lars Oksanen", "skill": 0.97, "car": "Vortex R5"},
	{"name": "Mateo Ferrandi", "skill": 0.93, "car": "Vortex R5"},
	{"name": "Élodie Ravel", "skill": 0.90, "car": "Twaizzy Proto"},
	{"name": "Kenji Arata", "skill": 0.84, "car": "Comète 2000"},
	{"name": "Ingrid Holmvik", "skill": 0.78, "car": "Vortex R5"},
	{"name": "Tomás Villeda", "skill": 0.70, "car": "Fenix R2"},
	{"name": "Paul Duverger", "skill": 0.60, "car": "Fenix R2"},
]


static func surface_label(s: String) -> String:
	match s:
		"gravel":
			return "Terre"
		"tarmac":
			return "Asphalte"
		"snow":
			return "Neige"
	return s


static func conditions_label(stage: Dictionary) -> String:
	var t := ""
	match String(stage["time"]):
		"day":
			t = "Jour"
		"dusk":
			t = "Crépuscule"
		"night":
			t = "Nuit"
	var w := ""
	match String(stage["weather"]):
		"clear":
			w = "Dégagé"
		"cloudy":
			w = "Nuageux"
		"rain":
			w = "Pluie"
		"fog":
			w = "Brouillard"
		"snow":
			w = "Chute de neige"
	var s := "%s · %s · %s" % [surface_label(stage["surface"]), t, w]
	if stage.get("ice", false):
		s += " · Verglas"
	return s
