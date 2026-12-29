class_name LaunchArgs
extends RefCounted
## Unico punto da cui il gioco legge gli argomenti di prova.
## Gli argomenti valgono SOLO in una build di sviluppo lanciata dal desktop: in un APK (Android) o in una build release
## vengono IGNORATI per intero; nessun menu, pulsante o cheat in gioco li attiva.
## --test attiva in blocco: eroe invulnerabile, torcia, luci del laboratorio, porte aperte.

static func allowed() -> bool:
	return OS.is_debug_build() and not OS.has_feature("android") and not OS.has_feature("release")

static func get_user() -> PackedStringArray:
	if not allowed():
		return PackedStringArray()
	var out := PackedStringArray(OS.get_cmdline_user_args())
	if out.has("--test"):
		for f in ["--god", "--torchon", "--labon", "--opendoors"]:
			if not out.has(f):
				out.append(f)
	return out

static func has(flag: String) -> bool:
	return get_user().has(flag)
