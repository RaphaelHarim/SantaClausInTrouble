# Arquitetura

Princípios: módulos desacoplados, dados separados da lógica, ordem de execução
determinística (testável) e custo de desempenho previsível desde o início.

## Fluxo de execução

```
Main (game/main.tscn)
 └─ GameSession            ← uma partida em uma fase
     ├─ Level              ← a fase (geometria, spawn, kill_height, checkpoints)
     ├─ Santa              ← jogador
     ├─ CameraRig          ← câmera de terceira pessoa
     ├─ Snowfall           ← neve que acompanha a câmera
     ├─ PauseMenu / DebugOverlay / ControlsHint
```

A **GameSession** recebe qualquer cena cuja raiz seja `Level`. A campanha e o
modo "Testar" do editor de fases usarão exatamente a mesma sessão — não haverá
"duas versões" das mecânicas.

## Autoloads (serviços globais)

| Nome | Arquivo | Papel |
|---|---|---|
| `Events` | `systems/core/events.gd` | Barramento de sinais (jogador, fase, pausa, configurações). |
| `GameSettings` | `systems/settings/game_settings.gd` | Configurações persistentes em `user://settings.cfg` (gravação atômica, validação de tipos/faixas). |
| `InputConfig` | `systems/input/input_config.gd` | Define todas as ações (teclado + controle), remapeamento e persistência em `user://input.cfg`. |
| `ScreenFader` | `ui/transitions/screen_fader.gd` | Transições de tela (`await ScreenFader.fade_out()`). |

> Observação: autoloads não ficam disponíveis com `godot -s script.gd`; por
> isso o executor de testes é uma cena (`tests/run_tests.tscn`).

## Personagem (`characters/santa/`)

- **`santa.gd` (Santa : CharacterBody3D)** — toda a física em um só lugar.
  Ordem de cada tick: ler intenção → timers (coyote/buffer) → estado →
  `move_and_slide` → detecção de pouso → orientação/animação.
- **`PlayerIntent`** — o controlador nunca lê `Input` diretamente; lê uma
  intenção. Testes, cutscenes e replays injetam intenções via `scripted_intent`.
- **Estados** (`states/`): `Idle`, `Move`, `Jump`, `Fall`. Convenção: verificar
  transições primeiro e retornar; a `StateMachine` executa o novo estado no
  mesmo tick (sem "quadro morto").
- **`MovementProfile`** (`santa_movement.tres`) — todos os números de
  ajuste do controle. O pulo é definido por *altura* e *tempo até o ápice*;
  gravidade e velocidade são derivadas.
- **`SantaVisual`** — modelo provisório + animação procedural. Contrato:
  `animate(...)`, `play_jump(is_double)`, `play_land(strength)`. Um modelo
  definitivo (glTF do Blender + `AnimationTree`) só precisa implementar esses
  três métodos e substituir o nó `Visual` em `santa.tscn`.

### Valores de referência para design de fases (perfil padrão)

| Medida | Andando | Correndo |
|---|---|---|
| Velocidade | 5,0 m/s | 8,5 m/s |
| Altura do pulo (segurando) | 2,4 m (~2,3 m na prática) | 2,4 m |
| Alcance horizontal (mesma altura) | ~3,3 m | ~5,7 m |
| Subir 1,2 m com vão de | até ~3 m | até ~5 m |

Rampas: até ~45° são caminháveis. Degraus de escada precisam de rampa
invisível de colisão (a ser fornecida pelo objeto "escada" no editor).

## Câmera (`systems/camera/`)

`CameraRig` segue a posição **interpolada** do alvo com a interpolação de física
desligada no próprio rig (física a 60 Hz, render em qualquer taxa, sem tremor).
`SpringArm3D` evita atravessar paredes. No ar, a altura da câmera segura no
último chão (zona morta vertical) — padrão em plataformas 3D.

## Cenário (`assets/`)

- **`surface.gdshader`** — um único shader procedural para pedras, tijolos,
  telhas, madeira, reboco, neve e gelo. Projeção por eixo dominante em
  coordenadas de mundo (texturas não esticam ao redimensionar), relevo por
  derivadas, neve automática em superfícies voltadas para cima e brilhos.
- **`MaterialLibrary`** — fábrica de materiais compartilhados/cacheados.
- **Objetos `@tool`** (`assets/props/`): `SnowBlock`, `SnowFence`, `LampPost`,
  `SnowHouse`, `ChristmasTree`, `PresentModel`. Cada um é reconstruído a partir
  das suas propriedades exportadas; nós gerados não são gravados no `.tscn`.
  Isso os torna serializáveis por propriedades — base do formato de fase do
  editor (Etapa 5).
- **Convenção de origem**: `SnowBlock` tem origem no **centro do topo** (pisar
  em y = 0 ⇒ bloco em y = 0). Casas, postes, árvores e cercas: centro da base.
- Peças repetidas (balaústres, janelas, enfeites) usam `MultiMesh`.

## Camadas de física

| Camada | Uso |
|---|---|
| 1 `world` | Cenário sólido |
| 2 `player` | Papai Noel |
| 3 `enemies` | Inimigos |
| 4 `collectibles` | Presentes, moedas, estrelas |
| 5 `hazards` | Espinhos, armadilhas |
| 6 `triggers` | Gatilhos, checkpoints, portais |

## Testes (`tests/`)

Framework próprio e sem dependências (`TestCase`). Cada teste recebe um nó
`world` limpo. Os testes de integração rodam o motor real com
`--fixed-fps 60` (determinístico e rápido). O teste
`test_prototype_level` faz um *bot* completar a fase usando só entradas de
controle — toda fase da campanha deve ganhar um teste assim.
