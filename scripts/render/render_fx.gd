class_name RenderFx
extends RefCounted
## Pista F: effetti di rendering legati al livello di qualita' (compatibili con il renderer Mobile).
## Bassa: niente AA, niente bloom. Media: FXAA. Alta: MSAA 2x + FXAA leggero, bloom, ombre morbide.
## Ombre delle lampade vicine (light_director.gd: Bassa 0, Media 1, Alta 4); ombre di contatto (contact_ao.gd: solo Alta).
## Non tocca luci ne' colori del bunker (resta buio).

static var _last := -1
static var current := 2      # ultimo livello applicato (0 bassa, 1 media, 2 alta): letto da Mirror

## tier: 0 bassa, 1 media, 2 alta
static func apply(vp: Viewport, tier: int) -> void:
	if OS.has_environment("DAXFX"):      # prova: forza il livello
		tier = int(OS.get_environment("DAXFX"))
	if tier == _last:
		return
	_last = tier
	current = tier
	match tier:
		0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		1:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		_:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if tier >= 2 else RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if tier >= 2 else RenderingServer.SHADOW_QUALITY_HARD)
	print("DAXRENDERFX tier ", tier)

## Livello solo PC: SSAO, SSR e TAA esistono solo nel renderer Forward+. Si attivano in Alta se il gioco e' avviato sul desktop con
## --rendering-method forward_plus (il progetto resta Mobile). Sul telefono e nel renderer Mobile non fa nulla.
static func apply_pc(vp: Viewport, env: Environment) -> void:
	if OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var on := current >= 2
	env.ssao_enabled = on
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.0
	env.ssr_enabled = on
	env.ssr_max_steps = 32
	vp.use_taa = on

## Riflessi di ambiente per una stanza: una riga per stanza dal dev del livello. Sonda interna con box projection, aggiornata una volta sola.
## center in coordinate GLOBALI della stanza, size = dimensioni interne.: cattura la scena com'e' (buia), non aggiunge luce.
static func probe(parent: Node, center: Vector3, size: Vector3, intensity := 0.5) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.name = "RenderProbe"
	p.size = size
	p.interior = true
	p.box_projection = true
	p.intensity = intensity
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	parent.add_child(p)
	p.global_position = center
	return p
