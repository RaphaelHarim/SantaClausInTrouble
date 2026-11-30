class_name AniFile
extends RefCounted
## Leitor do formato de animação .ani dos jogos da Joymania.
## Formato descoberto por engenharia reversa neste projeto (sem documentação
## pública) e validado byte a byte em todos os .ani do SC1:
##
##   u32 quantidade_de_animações
##   repete: u32 versão (5) · "ANIM\0" · u32 nós
##           repete por nó: u32 chaves · chaves × { u32 tempo; f32 matriz[16]; f32 escala[3] }
##
## - tempo em ticks do 3ds Max (4800 por segundo);
## - matriz 4×4 LOCAL (relativa ao pai), no mesmo formato do FrameTransformMatrix
##   do .x (vetor-linha, translação na última linha); já inclui a escala;
## - a ordem dos nós é a INVERSA das entradas do AnimationSet do .x
##   correspondente (cada entrada referencia um Frame pelo nome).

const TICKS_PER_SECOND := 4800.0
const KEY_SIZE := 80

class AniKey:
	var time := 0.0          ## segundos
	var transform: Transform3D  ## já convertida para o Godot

## animations[a][nó] = Array[AniKey]
var animations: Array = []
static var last_error := ""


static func parse(bytes: PackedByteArray) -> AniFile:
	last_error = ""
	if bytes.size() < 8:
		last_error = "arquivo curto demais"
		return null
	var ani := AniFile.new()
	var count := bytes.decode_u32(0)
	var p := 4
	for a in count:
		if p + 13 > bytes.size() or bytes.slice(p + 4, p + 8).get_string_from_ascii() != "ANIM":
			last_error = "bloco ANIM %d não encontrado (pos %d)" % [a, p]
			return null
		p += 9
		var nodes := bytes.decode_u32(p)
		p += 4
		var anim: Array = []
		for n in nodes:
			if p + 4 > bytes.size():
				last_error = "dados truncados"
				return null
			var nk := bytes.decode_u32(p)
			p += 4
			if p + nk * KEY_SIZE > bytes.size():
				last_error = "chaves truncadas"
				return null
			var keys: Array[AniKey] = []
			for k in nk:
				var key := AniKey.new()
				key.time = bytes.decode_u32(p) / TICKS_PER_SECOND
				key.transform = XFile._dx_matrix(bytes.slice(p + 4, p + 68).to_float32_array())
				keys.append(key)
				p += KEY_SIZE
			anim.append(keys)
		ani.animations.append(anim)
	return ani


func get_length(index: int) -> float:
	var length := 0.0
	for keys: Array in animations[index]:
		if not keys.is_empty():
			length = maxf(length, (keys[keys.size() - 1] as AniKey).time)
	return length
