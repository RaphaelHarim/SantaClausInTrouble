# Arquivos importados

Pasta para recursos externos que você tenha **autorização** para usar
(incluindo, se for o caso, arquivos do jogo original com permissão do detentor
dos direitos) e assets de terceiros com licença compatível.

## Regras
- Cada recurso deve vir acompanhado de sua licença/autorização em
  `assets/imported/LICENCAS.md` (autor, origem, licença, data).
- Não coloque aqui nada sem autorização: o projeto não depende de nenhum
  recurso protegido do jogo original.

## Formatos recomendados
- Modelos: **glTF 2.0 (.glb)** — exportados do Blender com animações nomeadas.
- Texturas: PNG (cores em sRGB, normal maps em OpenGL/Y+).
- Áudio: OGG Vorbis para música, WAV/OGG para efeitos.

## Substituir o Papai Noel provisório
1. Importe o `.glb` em `characters/santa/model/`.
2. Crie uma cena com o modelo e um script que implemente o contrato de
   `SantaVisual`: `animate(delta, horizontal_speed, max_speed, vertical_speed,
   grounded, skidding)`, `play_jump(is_double)` e `play_land(strength)`
   (normalmente alimentando um `AnimationTree`).
3. Em `characters/santa/santa.tscn`, troque o nó `Visual` por essa cena
   (mantendo o nome `Visual`). Nenhuma mudança no controlador é necessária.
