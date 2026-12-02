#!/usr/bin/env bash
# Gera um executável PESSOAL do Windows com os arquivos dos jogos originais
# embutidos (um único .exe, sem precisar escolher o xmas.xpk).
#
#   USO PESSOAL APENAS. O resultado contém modelos, texturas, fases, sons e
#   música da CDV/Joymania tirados da SUA cópia: não publique em Releases,
#   não envie para o repositório e não compartilhe.
#
# Uso:
#   tools/build_personal.sh --godot /caminho/do/godot --out SantaClaus_pessoal.exe \
#       [--sc1 "pasta do SC1 (com xmas.xpk e music/)"] [--sc2 "pasta do SC2 (ex.: ...\Run)"]
#
# Requer o Godot 4.5.1 e o modelo de exportação do Windows instalados
# (tools/ci/fetch_export_templates.py 4.5.1 templates/windows_release_x86_64.exe).
# O build é feito numa cópia temporária do projeto: a pasta do repositório
# não é alterada.
set -euo pipefail

GODOT="" OUT="" SC1="" SC2=""
while [ $# -gt 0 ]; do
  case "$1" in
    --godot) GODOT="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --sc1) SC1="$2"; shift 2 ;;
    --sc2) SC2="$2"; shift 2 ;;
    *) echo "opção desconhecida: $1" >&2; exit 2 ;;
  esac
done
[ -n "$GODOT" ] && [ -n "$OUT" ] || { sed -n '2,20p' "$0"; exit 2; }
[ -n "$SC1" ] || [ -n "$SC2" ] || { echo "informe --sc1 e/ou --sc2" >&2; exit 2; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Cópia do projeto (só arquivos versionados + os não ignorados).
(cd "$ROOT" && git ls-files -co --exclude-standard -z | tar --null -cf - -T -) | (mkdir -p "$WORK/p" && tar -xf - -C "$WORK/p")
P="$WORK/p"

add_game() {  # $1 = sc1|sc2, $2 = pasta de origem
  local id="$1" src="$2"
  local xpk=""
  for c in xmas.xpk XMAS.XPK Xmas.xpk; do [ -f "$src/$c" ] && xpk="$src/$c" && break; done
  [ -n "$xpk" ] || { echo "xmas.xpk não encontrado em: $src" >&2; exit 1; }
  mkdir -p "$P/gamedata/$id"
  cp "$xpk" "$P/gamedata/$id/xmas.xpk"
  # Ícone do jogo (Game.ico): ícone da janela e do executável pessoal.
  for ic in Game.ico game.ico GAME.ICO; do
    [ -f "$src/$ic" ] && cp "$src/$ic" "$P/gamedata/$id/Game.ico" && break
  done
  if [ -d "$src/music" ]; then
    mkdir -p "$P/gamedata/$id/music"
    for w in "$src/music"/*.wav "$src/music"/*.WAV; do
      [ -f "$w" ] || continue
      cp "$w" "$P/gamedata/$id/music/"
      # "keep": o Godot exporta o arquivo como está (o jogo decodifica o ADPCM).
      printf '[remap]\n\nimporter="keep"\n' > "$P/gamedata/$id/music/$(basename "$w").import"
    done
  fi
  echo "embutindo $id: $(du -sh "$P/gamedata/$id" | cut -f1)"
}
[ -n "$SC1" ] && add_game sc1 "$SC1"
[ -n "$SC2" ] && add_game sc2 "$SC2"

# Preset só desta cópia: inclui gamedata/ (o preset público o exclui).
sed -i 's#^include_filter="\([^"]*\)"#include_filter="\1, gamedata/*"#; s#, gamedata/\*"$#, gamedata/*"#; s#exclude_filter="\(.*\), gamedata/\*#exclude_filter="\1#' "$P/export_presets.cfg"
sed -i 's#^application/product_name="\(.*\)"#application/product_name="\1 (cópia pessoal)"#' "$P/export_presets.cfg"
for id in sc1 sc2; do
  if [ -f "$P/gamedata/$id/Game.ico" ]; then
    sed -i "s#^application/icon=\".*\"#application/icon=\"res://gamedata/$id/Game.ico\"#" "$P/export_presets.cfg"
    break
  fi
done

"$GODOT" --headless --path "$P" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$P" --export-release "Windows Desktop" "$OUT"
ls -la "$OUT"
echo "Pronto. Lembrete: este executável é só para uso pessoal."
