class_name Inflate
extends RefCounted
## Decodificador DEFLATE bruto (RFC 1951) em GDScript.
##
## Necessário porque o descompressor do Godot só aceita fluxos zlib/gzip
## independentes, e o MSZIP (usado nas malhas .x dos jogos originais) encadeia
## vários blocos deflate que se referem ao histórico dos blocos anteriores.
## Aqui a saída é contínua: cada chamada de feed() continua o mesmo histórico.
##
## Decodificação por tabelas de consulta (um acesso por símbolo).

const LEN_BASE := [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
const LEN_EXTRA := [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
const DIST_BASE := [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
const DIST_EXTRA := [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
const CL_ORDER := [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

static var _fixed_lit: Array
static var _fixed_dist: Array

var _src: PackedByteArray
var _pos := 0
var _bitbuf := 0
var _bitcnt := 0
var _out := PackedByteArray()
var _out_len := 0
var error_message := ""


## Descomprime um fluxo deflate bruto isolado.
static func inflate(data: PackedByteArray) -> PackedByteArray:
	var inf := Inflate.new()
	if inf.feed(data) != OK:
		return PackedByteArray()
	return inf.get_output()


func get_output() -> PackedByteArray:
	return _out.slice(0, _out_len)


## Decodifica mais um fluxo deflate, anexando à saída (mantém o histórico).
func feed(data: PackedByteArray) -> Error:
	_src = data
	_pos = 0
	_bitbuf = 0
	_bitcnt = 0
	while true:
		if _pos > _src.size() + 4:
			return _fail("dados terminaram antes do fim do bloco")
		var final := _bits(1)
		var type := _bits(2)
		var err := OK
		match type:
			0:
				err = _stored_block()
			1:
				if _fixed_lit.is_empty():
					_build_fixed()
				err = _huffman_block(_fixed_lit, _fixed_dist)
			2:
				err = _dynamic_block()
			_:
				return _fail("tipo de bloco inválido")
		if err != OK:
			return err
		if final == 1:
			return OK
	return OK


func _fail(msg: String) -> Error:
	error_message = msg
	return ERR_FILE_CORRUPT


func _bits(n: int) -> int:
	while _bitcnt < n:
		_bitbuf |= (_src[_pos] if _pos < _src.size() else 0) << _bitcnt
		_pos += 1
		_bitcnt += 8
	var v := _bitbuf & ((1 << n) - 1)
	_bitbuf >>= n
	_bitcnt -= n
	return v


func _decode(table: PackedInt32Array, maxlen: int) -> int:
	while _bitcnt < maxlen:
		_bitbuf |= (_src[_pos] if _pos < _src.size() else 0) << _bitcnt
		_pos += 1
		_bitcnt += 8
	var e := table[_bitbuf & ((1 << maxlen) - 1)]
	var l := e & 15
	if l == 0:
		return -1
	_bitbuf >>= l
	_bitcnt -= l
	return e >> 4


func _ensure(extra: int) -> void:
	if _out_len + extra > _out.size():
		_out.resize(maxi(_out.size() * 2, _out_len + extra + 65536))


func _stored_block() -> Error:
	_bitbuf >>= _bitcnt & 7
	_bitcnt -= _bitcnt & 7
	var length := _bits(16)
	var nlength := _bits(16)
	if length != (~nlength & 0xFFFF):
		return _fail("bloco sem compressão corrompido")
	_ensure(length)
	for i in length:
		_out[_out_len] = _bits(8)
		_out_len += 1
	return OK


func _dynamic_block() -> Error:
	var hlit := _bits(5) + 257
	var hdist := _bits(5) + 1
	var hclen := _bits(4) + 4
	var cl_lengths := PackedInt32Array()
	cl_lengths.resize(19)
	for i in hclen:
		cl_lengths[CL_ORDER[i]] = _bits(3)
	var cl := build_table(cl_lengths)
	var lengths := PackedInt32Array()
	lengths.resize(hlit + hdist)
	var i := 0
	while i < hlit + hdist:
		var sym := _decode(cl[0], cl[1])
		if sym < 0:
			return _fail("código de comprimento inválido")
		if sym < 16:
			lengths[i] = sym
			i += 1
			continue
		var prev := 0
		var rep := 0
		if sym == 16:
			if i == 0:
				return _fail("repetição sem valor anterior")
			prev = lengths[i - 1]
			rep = 3 + _bits(2)
		elif sym == 17:
			rep = 3 + _bits(3)
		else:
			rep = 11 + _bits(7)
		if i + rep > hlit + hdist:
			return _fail("repetição além do limite")
		for k in rep:
			lengths[i] = prev
			i += 1
	var lit := build_table(lengths.slice(0, hlit))
	var dist := build_table(lengths.slice(hlit))
	return _huffman_block(lit, dist)


func _huffman_block(lit: Array, dist: Array) -> Error:
	var lit_t: PackedInt32Array = lit[0]
	var lit_n: int = lit[1]
	var dist_t: PackedInt32Array = dist[0]
	var dist_n: int = dist[1]
	var limit := _src.size() + 8
	while true:
		if _pos > limit:
			return _fail("dados terminaram antes do fim do bloco")
		var sym := _decode(lit_t, lit_n)
		if sym < 0:
			return _fail("símbolo inválido")
		if sym < 256:
			if _out_len >= _out.size():
				_ensure(1)
			_out[_out_len] = sym
			_out_len += 1
		elif sym == 256:
			return OK
		else:
			sym -= 257
			if sym >= 29:
				return _fail("comprimento inválido")
			var length: int = LEN_BASE[sym] + _bits(LEN_EXTRA[sym])
			var dsym := _decode(dist_t, dist_n)
			if dsym < 0 or dsym >= 30:
				return _fail("distância inválida")
			var d: int = DIST_BASE[dsym] + _bits(DIST_EXTRA[dsym])
			if d > _out_len:
				return _fail("referência antes do início")
			_ensure(length)
			var from := _out_len - d
			for k in length:
				_out[_out_len] = _out[from + k]
				_out_len += 1
	return OK


## Tabela de consulta canônica: índice = próximos maxlen bits (LSB primeiro),
## valor = (símbolo << 4) | comprimento. Retorna [tabela, maxlen].
static func build_table(lengths: PackedInt32Array) -> Array:
	var maxlen := 0
	for l in lengths:
		maxlen = maxi(maxlen, l)
	if maxlen == 0:
		return [PackedInt32Array([0, 0]), 1]
	var bl_count := PackedInt32Array()
	bl_count.resize(16)
	for l in lengths:
		if l > 0:
			bl_count[l] += 1
	var next_code := PackedInt32Array()
	next_code.resize(16)
	var code := 0
	for bits in range(1, 16):
		code = (code + bl_count[bits - 1]) << 1
		next_code[bits] = code
	var table := PackedInt32Array()
	table.resize(1 << maxlen)
	for sym in lengths.size():
		var l := lengths[sym]
		if l == 0:
			continue
		var c := next_code[l]
		next_code[l] += 1
		var rev := 0
		for b in l:
			rev = (rev << 1) | ((c >> b) & 1)
		var step := 1 << l
		var idx := rev
		var entry := (sym << 4) | l
		while idx < table.size():
			table[idx] = entry
			idx += step
	return [table, maxlen]


static func _build_fixed() -> void:
	var l := PackedInt32Array()
	l.resize(288)
	for i in 288:
		l[i] = 8 if i < 144 else (9 if i < 256 else (7 if i < 280 else 8))
	_fixed_lit = build_table(l)
	var d := PackedInt32Array()
	d.resize(30)
	d.fill(5)
	_fixed_dist = build_table(d)
