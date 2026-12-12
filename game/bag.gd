class_name Bag
extends RefCounted
## A weighted deck (docs/plan/01 §8). Weight is the number of copies. Drawing removes the
## card; the deck refills from its source when empty, or every `refill_every` draws. The
## same seed gives the same sequence on every machine.

var refill_at := 0          ## refill when no more than this many cards remain (0: when empty)
var refill_every := 0       ## >0: also refill after this many draws

var _source := {}           ## id -> copies
var _deck: Array = []
var _rng := RandomNumberGenerator.new()
var _drawn_since_refill := 0


func _init(source: Dictionary, seed_value: int, the_refill_at := 0, the_refill_every := 0) -> void:
	_source = source.duplicate()
	_rng.seed = seed_value
	refill_at = the_refill_at
	refill_every = the_refill_every
	_refill()


func draw() -> Variant:
	_maybe_refill()
	if _deck.is_empty():
		return null
	_drawn_since_refill += 1
	return _deck.pop_back()


## The first card from the top that `pred` accepts; the rest stay in order. Null if the
## source holds nothing acceptable.
func draw_where(pred: Callable) -> Variant:
	_maybe_refill()
	for attempt in 2:
		for i in range(_deck.size() - 1, -1, -1):
			if pred.call(_deck[i]):
				_drawn_since_refill += 1
				return _deck.pop_at(i)
		if attempt == 0:
			_refill()
	return null


## A unique thing was found somewhere else: take it out for good.
func remove_all(id: Variant) -> void:
	_source.erase(id)
	_deck = _deck.filter(func(c: Variant) -> bool: return c != id)


## Something went back into the world (sold, returned): shuffle it in.
func put_back(id: Variant, copies := 1) -> void:
	if not _source.has(id):
		_source[id] = copies
	for i in copies:
		_deck.insert(_rng.randi_range(0, _deck.size()), id)


func _maybe_refill() -> void:
	if _deck.size() <= refill_at or (refill_every > 0 and _drawn_since_refill >= refill_every):
		_refill()


func _refill() -> void:
	_deck.clear()
	for id: Variant in _source:
		for i in int(_source[id]):
			_deck.append(id)
	# Array.shuffle uses the global generator, which would break seeded runs
	for i in range(_deck.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: Variant = _deck[i]
		_deck[i] = _deck[j]
		_deck[j] = t
	_drawn_since_refill = 0
