extends RefCounted
## Crediti e licenze di terzi: assets/CREDITS.txt piu i testi generati dal motore (Engine.get_license_text,
## get_copyright_info, get_license_info), l'eccezione LLVM di libc++ e la OFL dei font. Una Label per paragrafo:
## con un testo cosi lungo il telefono disegna solo quelli in vista.

const AUTHOR_URL := "https://www.mdsc.it"
const AUTHOR_LINE := "Author's website: www.mdsc.it"
const TRIAL_LINE := "This is a trial game, provided without any support."
const LICENCE_LINE := "(c) 2026 Quirino Scaramastra. Code: MIT License. Original game content: CC BY 4.0 - free to share and adapt with credit to the author (www.mdsc.it). Third-party components keep their own licenses."

## sito dell'autore, avviso e licenza: fissi SOPRA la lista, fuori dallo ScrollContainer, cosi restano sempre
## in vista e il tocco sul link non interferisce col trascinamento. Il link apre il browser (intent, nessun permesso).
static func header() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "AuthorHeader"
	v.add_theme_constant_override("separation", 4)
	var link := LinkButton.new()
	link.name = "AuthorLink"
	link.text = AUTHOR_LINE
	link.uri = AUTHOR_URL
	link.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	link.custom_minimum_size = Vector2(0, 56)      # area di tocco
	link.add_theme_font_size_override("font_size", 34)
	link.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	v.add_child(link)
	for row in [["TrialNotice", TRIAL_LINE, 28, Color(1.0, 0.95, 0.85)], ["LicenceNotice", LICENCE_LINE, 20, Color(0.75, 0.75, 0.7)]]:
		var l := Label.new()
		l.name = row[0]
		l.text = row[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", row[2])
		l.add_theme_color_override("font_color", row[3])
		v.add_child(l)
	return v

static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""

static func text() -> String:
	var s := _read("res://assets/CREDITS.txt")
	s += "\n== GODOT ENGINE LICENSE (MIT) ==\n\n" + Engine.get_license_text()
	s += "\n\n== THIRD-PARTY COMPONENTS OF THE ENGINE ==\n\n"
	for c in Engine.get_copyright_info():
		s += String(c["name"]) + "\n"
		for p in c["parts"]:
			for line in p["copyright"]:
				s += "Copyright (c) " + String(line) + "\n"
			s += "Licence: " + String(p["license"]) + "\n"
		s += "\n"
	s += "== LICENCE TEXTS ==\n\n"
	var lic := Engine.get_license_info()
	for k in lic:
		s += "---- " + String(k) + " ----\n\n" + String(lic[k]).strip_edges() + "\n\n"
	s += _read("res://assets/LLVM_EXCEPTION.txt") + "\n"
	s += "---- SIL Open Font License 1.1 (game fonts) ----\n\n" + _read("res://assets/fonts/OFL.txt")
	return s

## lista scorrevole (trascinamento col dito); head = righe da mettere prima dei crediti
static func scroll(head := "", size := 22) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", size)
	sc.add_child(v)
	for block in (head + text()).split("\n\n", false):
		var l := Label.new()
		l.text = block.strip_edges()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
		v.add_child(l)
	return sc
