class_name CarData
extends RefCounted
## Définition des voitures (toutes fictives).

const CARS: Array = [
	{
		"id": "fenix",
		"name": "Fenix R2",
		"category": "Traction 1.6",
		"description": "Petite traction légère et vive. Facile à placer, idéale pour débuter.",
		"drive": "FWD",
		"mass": 1080.0,
		"power_hp": 175,
		"torque": 215.0,
		"redline": 7800.0,
		"gears": [3.45, 2.35, 1.75, 1.38, 1.13, 0.95],
		"final": 4.4,
		"wheel_radius": 0.31,
		"tire_grip": 1.0,
		"steer_lock": 0.58,
		"brake_force": 15000.0,
		"front_split": 1.0,
		"turbo": false,
		"wheelbase": 2.48,
		"track": 1.52,
		"style": "hatch",
		"color_main": Color(0.98, 0.80, 0.10),
		"color_accent": Color(0.10, 0.25, 0.75),
		"number": "12",
		"unlock": "",
		"stats": {"puissance": 0.40, "adherence": 0.70, "maniabilite": 0.90, "freinage": 0.70},
	},
	{
		"id": "vortex",
		"name": "Vortex R5",
		"category": "4x4 Turbo",
		"description": "Quatre roues motrices et turbo. Efficace partout, très stable sur la terre et la neige.",
		"drive": "AWD",
		"mass": 1240.0,
		"power_hp": 290,
		"torque": 420.0,
		"redline": 7000.0,
		"gears": [3.1, 2.15, 1.65, 1.32, 1.09],
		"final": 4.7,
		"wheel_radius": 0.32,
		"tire_grip": 1.04,
		"steer_lock": 0.55,
		"brake_force": 17000.0,
		"front_split": 0.45,
		"turbo": true,
		"wheelbase": 2.55,
		"track": 1.60,
		"style": "sedan",
		"color_main": Color(0.95, 0.95, 0.97),
		"color_accent": Color(0.85, 0.08, 0.10),
		"number": "4",
		"unlock": "",
		"stats": {"puissance": 0.72, "adherence": 0.88, "maniabilite": 0.70, "freinage": 0.80},
	},
	{
		"id": "comete",
		"name": "Comète 2000",
		"category": "Propulsion historique",
		"description": "Coupé à propulsion des années 80. Il glisse beaucoup : réservé aux amateurs de dérapages.",
		"drive": "RWD",
		"mass": 1120.0,
		"power_hp": 245,
		"torque": 265.0,
		"redline": 8200.0,
		"gears": [3.2, 2.2, 1.62, 1.28, 1.04],
		"final": 4.5,
		"wheel_radius": 0.31,
		"tire_grip": 0.96,
		"steer_lock": 0.62,
		"brake_force": 14500.0,
		"front_split": 0.0,
		"turbo": false,
		"wheelbase": 2.42,
		"track": 1.50,
		"style": "coupe",
		"color_main": Color(0.95, 0.42, 0.08),
		"color_accent": Color(0.08, 0.08, 0.08),
		"number": "27",
		"unlock": "win_rally",
		"stats": {"puissance": 0.60, "adherence": 0.55, "maniabilite": 0.80, "freinage": 0.60},
	},
	{
		"id": "proto",
		"name": "Twaizzy Proto",
		"category": "Prototype 4x4",
		"description": "Le prototype maison : 380 ch, aileron géant. Le plus rapide, mais il faut le dompter.",
		"drive": "AWD",
		"mass": 1210.0,
		"power_hp": 380,
		"torque": 520.0,
		"redline": 7600.0,
		"gears": [3.0, 2.1, 1.62, 1.31, 1.09, 0.93],
		"final": 4.6,
		"wheel_radius": 0.33,
		"tire_grip": 1.09,
		"steer_lock": 0.55,
		"brake_force": 19000.0,
		"front_split": 0.42,
		"turbo": true,
		"wheelbase": 2.6,
		"track": 1.66,
		"style": "proto",
		"color_main": Color(0.08, 0.09, 0.10),
		"color_accent": Color(0.20, 0.95, 0.45),
		"number": "1",
		"unlock": "all_podiums",
		"stats": {"puissance": 1.0, "adherence": 0.95, "maniabilite": 0.65, "freinage": 0.95},
	},
]


static func get_car(id: String) -> Dictionary:
	for c in CARS:
		if c["id"] == id:
			return c
	return CARS[0]


static func unlock_text(code: String) -> String:
	match code:
		"win_rally":
			return "Gagne un rallye pour la débloquer"
		"all_podiums":
			return "Monte sur le podium des 4 rallyes pour la débloquer"
	return ""
