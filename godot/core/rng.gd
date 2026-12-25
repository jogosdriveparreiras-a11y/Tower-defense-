extends RefCounted
## MT19937 e seleção sem reposição compatíveis com Python random.Random(int).
const MASK = 0xffffffff
var mt = []
var index = 624

func _init(value = 42):
	reset(value)

func reset(value):
	var number = absi(int(value))
	var keys = [number & MASK]
	if number >> 32:
		keys.append((number >> 32) & MASK)
	mt.resize(624)
	mt[0] = 19650218
	for i in range(1,624):
		mt[i] = (1812433253 * (mt[i-1] ^ (mt[i-1] >> 30)) + i) & MASK
	var i = 1
	var j = 0
	for _k in range(max(624,keys.size())):
		mt[i] = ((mt[i] ^ ((mt[i-1] ^ (mt[i-1] >> 30)) * 1664525)) + keys[j] + j) & MASK
		i += 1
		j += 1
		if i >= 624:
			mt[0] = mt[623]
			i = 1
		if j >= keys.size():
			j = 0
	for _k in range(623):
		mt[i] = ((mt[i] ^ ((mt[i-1] ^ (mt[i-1] >> 30)) * 1566083941)) - i) & MASK
		i += 1
		if i >= 624:
			mt[0] = mt[623]
			i = 1
	mt[0] = 0x80000000
	index = 624

func word():
	if index >= 624:
		for i in range(624):
			var y = (mt[i] & 0x80000000) | (mt[(i+1)%624] & 0x7fffffff)
			mt[i] = mt[(i+397)%624] ^ (y >> 1) ^ (0x9908b0df if y & 1 else 0)
		index = 0
	var y = mt[index]
	index += 1
	y ^= y >> 11
	y ^= (y << 7) & 0x9d2c5680
	y ^= (y << 15) & 0xefc60000
	y ^= y >> 18
	return y & MASK

func random():
	var a = word() >> 5
	var b = word() >> 6
	return (a * 67108864.0 + b) / 9007199254740992.0

func randrange(n):
	assert(n > 0)
	var bits = 0
	var value = n
	while value > 0:
		bits += 1
		value >>= 1
	var r = word() >> (32-bits)
	while r >= n:
		r = word() >> (32-bits)
	return r

func randint(a,b):
	return a + randrange(b-a+1)

func choice(values):
	return values[randrange(values.size())]

func sample(values,k):
	var pool = values.duplicate()
	var result = []
	for i in range(k):
		var j = randrange(values.size()-i)
		result.append(pool[j])
		pool[j] = pool[values.size()-i-1]
	return result
