class_name AnimalFactory
# AnimalFactory.create(kind, opts) -> Animal. kinds: fawn, fox, rabbit, owl.
# opts: scale (float, default 1), seed (int), injured (bool: bandage + injured mood), mood (String)
const KINDS := ["fawn", "fox", "rabbit", "owl"]

static func create(k: String, opts: Dictionary = {}) -> Animal:
	if not k in KINDS:
		push_warning("AnimalFactory: unknown kind '%s', using fawn" % k)
		k = "fawn"
	var a: Animal
	if k == "owl":
		a = load("res://scripts/wildlife/owl_animal.gd").new()
	else:
		a = Animal.new()
	a.kind = k
	a.name = k.capitalize()
	var sd: int = int(opts.get("seed", hash(k) % 10007))
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var builder = load("res://scripts/wildlife/species_%s.gd" % k)
	builder.build(a, rng, opts)
	var sc: float = float(opts.get("scale", 1.0))
	a.anim_scale = sc
	a.scale = Vector3.ONE * sc
	a.injured = bool(opts.get("injured", false))
	a.seed_rng(sd)
	if a.injured:
		a.mood = "injured"
	if opts.has("mood"):
		a.mood = opts.mood
	a.advance(0.05)
	# settle smoothed pose parameters instantly so the first frame shows the mood
	a.settle()
	return a
