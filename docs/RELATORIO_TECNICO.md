# Relatório técnico — Fusão de Santa Claus in Trouble 1 + 2 com editor de fases

Data da investigação: 27/11/2026. Tudo o que está aqui foi verificado diretamente:
repositórios clonados e lidos, arquivos de jogo analisados byte a byte com
ferramentas escritas para isso. Onde algo **não** pôde ser verificado, está dito.

---

## 1. Repositórios encontrados

| Repositório | O que é | Último código | Licença |
|---|---|---|---|
| [igor725/ReverseSanta](https://github.com/igor725/ReverseSanta) | Reimplementação do SC1 em C++/DirectX 9 | out/2022 (2023 só troca build) | **MIT** |
| [AstralKitsune/Joymania](https://github.com/AstralKitsune/Joymania) | Documentação, padrão hex do XPK, tabelas de cheat, JDToolbox (DLL de cheats), mod "Secret Demo Level" e **cópias dos jogos** | out/2026 | **Nenhuma** (todos os direitos reservados) |
| [The-Meth0d/XPKTool-SantaClausInTrouble](https://github.com/The-Meth0d/XPKTool-SantaClausInTrouble) | Desempacotador/empacotador XPK em C# (.NET 4.7.1) | out/2022 | **Nenhuma** |
| [ermaccer/SCIT.XPKTool](https://github.com/ermaccer/SCIT.XPKTool) | Extrator XPK em C++ (SC1 e SC2) | jun/2019 | **Nenhuma** |
| [helo1223/santa-workshop](https://github.com/helo1223/santa-workshop) | Editor de mapas para a versão **HD (2020, Steam)** — formatos LVLX/CRF, raylib | set/2026 | **Nenhuma** |
| [jeysym/scit-hd-pak-tool](https://github.com/jeysym/scit-hd-pak-tool) | Extrator de `.pak` da versão HD | nov/2023 | MIT |
| [ermaccer/SantaClausInTroubleHD.PAKTool](https://github.com/ermaccer/SantaClausInTroubleHD.PAKTool) | Extrator de `.pak` da versão HD | jul/2024 | Nenhuma |
| [0go04/Santa-Claus-In-Trouble](https://github.com/0go04/Santa-Claus-In-Trouble) | Repositório vazio | — | — |

**Não existe nenhuma reconstrução do SC2** (“...again!”, 2004) em lugar nenhum
que eu tenha encontrado. Também não existe nenhuma reconstrução completa do SC1.

## 2. Código-fonte disponível — análise do ReverseSanta

Lido integralmente (~2.500 linhas, 30 arquivos). O próprio autor diz no README que
a implementação é *“completamente imprecisa em relação ao jogo original”* e que
*“nunca testou se dá para terminar”*. Comprovado no código:

| Sistema | Estado no ReverseSanta |
|---|---|
| **Leitura de XPK** (`xpk.cc`, `virtfs.cc`) | ✅ Completo e correto. Também lê arquivos soltos (sobrepõe o XPK). |
| **Carregamento de fases** (`level.cc`) | ✅ Formato entendido: `uint32 n` + n × `{char nome[32]; vec3 pos[2]; uint32 rot}` (60 bytes). `pos[1]` é o destino de elevadores. Rotação em passos de 90°. |
| **Definição de elementos** (`elems.cc`) | ✅ Lê `data\elements.txt` (TYPE, FILE, SCALING, RADIUS, SPEED, JUMPHEIGHT, FRICTION, ROTATION, VERTICALOFFSET, WALKANIM). `EFFECT` é ignorado. |
| **Modelos/texturas** (`mesh.cc`) | ⚠️ Usa `D3DXLoadMeshFromXInMemory` (biblioteca D3DX9, descontinuada). Desenha só a pose de repouso. |
| **Animações** | ❌ Inexistente (`TODO("Animations ???")`; troca `.ani` por `.x`). |
| **Física/colisão** (`dobject.cc`, `player.cc`) | ⚠️ Rudimentar: caixas alinhadas aos eixos (AABB) do modelo **sem considerar rotação**; ao tocar algo o jogador é “teletransportado” para o topo. **Não há colisão com paredes.** Gravidade 2×9,81; pulo 11,5; velocidade fixa 6; pulo duplo; trampolim 17,5; atrito por elemento. |
| **Movimento** | ⚠️ Controle “tanque”: A/D giram, W/S andam. Sem controle analógico/joystick. |
| **Elevadores/movers** | ✅ Movimento senoidal entre `pos[0]` e `pos[1]`; elevador parte ao ser pisado. |
| **Inimigos** (`level.cc`) | ⚠️ Só o **Troll** patrulha. **Corvo e Boneco de neve: funções vazias.** Fogo sem IA. **Encostar num inimigo não faz nada** (sem dano). Bolas de neve só existem como opção de menu. |
| **Regras da partida** (`walkthrough.cc`) | ✅ Vidas, tempo (420 s), presentes, savepoints, vida extra, saída, pontuação (10/presente + 2×segundos restantes), 4 dificuldades. |
| **Áudio** | ❌ Nenhum código de som (o menu tem sliders que não fazem nada). |
| **Editor** (`runners/editor*`) | ⚠️ Apenas **inspetor**: câmera livre, clicar num objeto, mudar posição e girar 90°. **Não cria, não apaga e não salva fases.** Lista de fases fixa no código. |
| **Menus** | ⚠️ ImGui de depuração. “Load game” = “Work in progress”; resolução e dispositivo de áudio são campos falsos. |
| **Plataforma** | Só Windows; exige o DirectX SDK de junho/2010 (D3DX9). Não foi possível compilar/rodar aqui (ambiente Linux, sem o SDK); a avaliação é por leitura completa do código. |

**Conclusão:** o valor do ReverseSanta está no **conhecimento dos formatos e das
regras** (todo reaproveitável, MIT), não no motor — que tem menos recursos que o
nosso projeto atual (sem paredes, sem animação, sem som, sem editor real).

## 3. Licenças identificadas

| Item | Situação |
|---|---|
| Código do ReverseSanta | MIT — pode ser portado/reutilizado com atribuição. |
| jeysym/scit-hd-pak-tool | MIT (só versão HD). |
| Joymania, XPKTool (Meth0d), SCIT.XPKTool, santa-workshop | **Sem licença** → não podemos copiar código. Usamos apenas os **fatos** sobre o formato (formato de arquivo não é protegido); implementação própria. |
| **Assets dos jogos** (modelos, texturas, sons, fases, textos) | © Joymania Development / CDV. **Nenhuma licença de redistribuição encontrada.** O SC1 foi distribuído gratuitamente em 2002, mas a Joymania ainda vende a versão HD (Steam), ou seja, os direitos estão ativos. O SC2 completo “não pode mais ser comprado”. |
| Cópias de jogo no repositório Joymania (`santasetup.exe`, SC2 completo em `.zip`, Rosso Rabbit `.iso`) | Sem autorização aparente para redistribuição. **Não usei o SC2 completo nem o Rosso Rabbit.** |

**Consequência de arquitetura (obrigatória):** o nosso repositório **nunca** pode
conter arquivos dos jogos. O jogo deve **ler os arquivos da sua própria cópia em
tempo de execução** (modelo usado por OpenMW, OpenRCT2 e pelo próprio ReverseSanta).
Você aponta a pasta/arquivo `xmas.xpk` de cada jogo; nada é copiado para o Git.

## 4. Ferramentas disponíveis

- **Formato XPK** (SC1, SC2 e Rosso Rabbit, segundo o padrão hex do Joymania):
  `uint32 n` · n offsets de nome · tamanho da tabela de nomes · nomes (C-strings,
  `\` como separador) · tamanho total · n tamanhos · n datas Unix · n offsets
  absolutos · dados. **Sem compressão e sem criptografia.** Implementei um leitor
  próprio e validei contra um arquivo real: offsets batem exatamente com o fim do arquivo.
- **Malhas `.x`**: DirectX “binário comprimido” (`xof 0303bzip0032` = MSZIP: blocos
  deflate encadeados com dicionário de 32 KB). Decodifiquei **88 de 88** malhas.
- **Texturas**: DDS (DXT), TGA, JPG — **o Godot 4.5 carrega DDS direto da memória**
  (testado com uma textura do jogo).
- **Sons**: WAV PCM — **o Godot 4.5 carrega WAV direto da memória** (testado).
- **Animações `.ani`**: formato próprio. Cabeçalho entendido (nº de animações,
  versão 5, blocos `ANIM` com nº de ossos e matrizes). **Precisa de engenharia
  reversa** para os quadros-chave.
- **JDToolbox / tabelas de cheat**: endereços de memória do executável original
  (vida, pulo, posição). Úteis para medir a física **do jogo original** rodando,
  se você tiver como executá-lo.

## 5. Recursos do primeiro jogo (SC1, 2002)

Analisado o `xmas.xpk` completo do SC1 que acompanha o mod *Secret Demo Level*
(Joymania). **176 arquivos, 15,5 MB.** Inventário (sem os arquivos em si):

| Categoria | Qtde | Conteúdo |
|---|---|---|
| Fases (`levels\*.dat`) | 12 | `000`–`010` = **11 fases jogáveis**; `100` = cenário do menu. De 43 a 849 objetos cada. Todas validadas. |
| Elementos (`data\elements.txt`) | 101 definições (97 nomes únicos; 4 definidos duas vezes) | 50 RECTFORM (plataformas retangulares, inclusive de **gelo**), 13 PLATTFORM (plataformas com neve), 17 DECO (casas, chaminé, torre, árvores, placas, colinas), 5 ENEMY, 5 ELEVATORENEMY, 4 ELEVATOR, 2 MOVER, JUMPER, PRESENT, EXTRA LIFE, SAVEPOINT, EXIT. 93 tipos usados nas fases. |
| Malhas (`gfx\*.x`) | 88 | Papai Noel (`weihnachtsman`, malha com esqueleto), **Troll de inverno, Corvo (rabe), Boneco de neve (schneemann)**, presente, vida extra, waypoint/savepoint, céu (`himmel`), casas, telhados, colinas, pinheiro, ~40 peças de plataforma, ~15 de muro, placas. |
| Animações (`gfx\*.ani`) | 5 | Papai Noel (9 animações), Troll (4), Boneco de neve (4), Corvo (1), waypoint (1). |
| Texturas (`maps\`) | 30 | DDS/TGA/JPG: personagens, objetos, céu, telhados, fontes, GUI, logotipos, 4 capturas de tela. |
| Efeitos (`effects\*.txt`) | 9 | Fogo, fumaça de vulcão/branca, dano, ar do trampolim, estrelas, vida extra, waypoint. |
| Sons (`sfx\*.wav`) | 15 | Pulo, trampolim, presente, vida extra, morte, neve, corvo ×3, goblin/troll ×3, waypoint, clique, pontuação. |
| Música | **0** | **Não há música no `xmas.xpk`.** (Provavelmente era faixa separada; não localizada.) |
| Textos (`text*.lib`) | 10 | Formato próprio `mtys` (provavelmente textos das fases/idiomas). |
| GUI | 4 | Definições de fonte e estilo. |

O instalador `santasetup.exe` do Joymania (instalador Wise) **não contém** o
`xmas.xpk` — só launcher, DLLs, sons do instalador e manuais em PDF.

## 6. Recursos do segundo jogo (SC2, 2004)

**Não inventariado.** A única cópia acessível é a versão completa redistribuída sem
autorização no repositório Joymania, que decidi não usar. Fatos confirmados por
fontes independentes: usa o mesmo formato XPK (`xmas.xpk`), executável
`SantaClaus2.exe`. Existe uma demo oficial com uma fase
([GameWatcher](https://www.gamewatcher.com/games/santa-claus-2-in-trouble-again/downloads)).

**Não verificado:** se as fases, `elements.txt`, malhas e animações do SC2 usam os
mesmos formatos do SC1 (é provável, mesmo motor, mas pode haver versão nova).

➡️ **Preciso que você forneça o `xmas.xpk` do SC2 da sua cópia** (ou rode a
ferramenta de inventário que vou incluir no jogo, que gera o relatório na sua
máquina sem copiar nada para o Git).

## 7. Possibilidade de integrar os dois

**Alta para o SC1**, com dados reais em mãos e todos os formatos principais já
decodificados. **Provável para o SC2**, condicionada à sua cópia e à confirmação
dos formatos. Integrar os dois num só jogo é natural porque compartilham motor e
formatos: o mesmo carregador de elementos atende às duas campanhas; cada
campanha usa o próprio `xmas.xpk`.

## 8. Estado do projeto atual (Etapa 1, Godot 4.5)

Funcional e testado (41 testes): controlador 3D moderno (coyote time, buffer,
analógico, paredes, rampas), câmera com colisão, controle Xbox, pausa,
configurações persistentes, máquina de estados, framework de testes + CI, cenário
procedural. **Nada disso existe no ReverseSanta.** O que ele *não* tem: os
conteúdos e a sensação do jogo original.

## 9. Sistemas que podem ser reaproveitados

| De onde | O quê | Como |
|---|---|---|
| ReverseSanta (MIT) | Formatos de fase e de elementos, semântica dos 12 tipos de elemento, física de elevadores/trampolim, IA do Troll, regras de vidas/tempo/pontuação/dificuldade | **Portado** para GDScript com atribuição |
| Joymania (fatos) | Estrutura do XPK, executáveis e endereços de memória | Implementação própria |
| Projeto atual | Controlador, câmera, entrada, configurações, máquina de estados, GameSession, testes, CI, UI, objetos procedurais | **Mantido.** Objetos procedurais viram o *fallback* quando o jogo original não está instalado |
| Jogos originais (sua cópia) | Fases, modelos, texturas, sons, animações | **Carregados em tempo de execução**, nunca versionados |

## 10. Sistemas que precisarão ser desenvolvidos

1. Localizador de dados (escolher `xmas.xpk` do SC1/SC2) + leitor XPK + inventário.
2. Decodificador MSZIP em GDScript (o descompressor do Godot não aceita dicionário pré-definido) e parser de `.x` binário → `ArrayMesh` com materiais/texturas; cache em `user://`.
3. Parser de `.ani` + esqueleto (`Skeleton3D`) — **requer engenharia reversa**.
4. Carregador de fases `.dat` + `elements.txt` → cena Godot (colisão por malha real, não AABB).
5. Comportamentos dos 12 tipos de elemento; IA de Corvo e Boneco de neve (inexistentes no ReverseSanta) e dano por contato.
6. Perfil de física “clássico” ajustado ao original (exige comparação com o jogo rodando — ver riscos).
7. Efeitos de partícula a partir de `effects\*.txt`; textos `.lib`.
8. Formato próprio de fase personalizada (JSON versionado), referenciando elementos como `jogo:nome` (ex.: `sc1:TROLL`), com importação de `.dat` originais.
9. Editor 3D completo (biblioteca unificada SC1+SC2+objetos próprios, gizmos, grade, grupos, desfazer/refazer, testar/voltar).
10. Menu: Campanha 1 · Campanha 2 · Fases personalizadas · Editor.

## 11. Arquitetura recomendada

**Manter o Godot 4.5. Não migrar para o ReverseSanta/DirectX 9.** Justificativa:

- O ReverseSanta tem ~2.500 linhas e menos sistemas do que o projeto atual; o que ele
  tem de valioso (formatos e regras) é portável em poucos arquivos.
- D3DX9 é descontinuado e só Windows; não há áudio, animação, colisão lateral nem
  editor real — tudo teria que ser escrito do zero em C++/DX9.
- Os formatos dos jogos já foram decodificados e o Godot carrega DDS/WAV nativamente.
- Um editor 3D completo é muito mais viável sobre a interface e o editor do Godot.

```
Dados do usuário (xmas.xpk SC1, xmas.xpk SC2)  ──►  GameDataLocator
                                                     │
                       XpkArchive ─► Formatos (mszip, x_mesh, ani, dat, elements, dds, wav)
                                                     │  cache em user://cache
                              ElementLibrary (sc1:*, sc2:*, custom:*)  ◄── objetos próprios (fallback)
                                                     │
            LevelBuilder (.dat original | .sclvl personalizado) ─► Level  ─► GameSession (atual)
                                                     │
                                Editor de fases ─► PLAY = mesma GameSession
```

## 12. Plano de execução

| Etapa | Entrega | Depende de |
|---|---|---|
| **A. Camada de dados** | Localizador, leitor XPK, inventário dentro do jogo, testes com XPK sintético | — |
| **B. Mundo do SC1 visível** | MSZIP + `.x` → malhas, texturas, céu; carregar as 12 fases fielmente | A |
| **C. Jogabilidade do SC1** | Elementos, elevadores, trampolim, presentes, savepoints, saída, vidas/tempo/pontuação/dificuldade, inimigos + dano, sons | B |
| **D. Animações** | `.ani` → `Skeleton3D`/`AnimationPlayer` para Papai Noel e inimigos | B (pesquisa) |
| **E. Campanha 1 completa** | 11 fases em sequência, menu com fase 100, recordes, testes com bot | C, D |
| **F. SC2** ✅ (demo) | Inventário da sua cópia, adaptação de formatos, Campanha 2 | **sua cópia do SC2** (feita com a demo oficial) |
| **G. Editor de fases** | Biblioteca unificada, ferramentas, propriedades de IA, PLAY/voltar, salvar/importar/exportar | C |
| **H. Menu unificado e finalização** ✅ | 4 entradas do menu, configurações, build Windows | E, F, G |

### Riscos e limitações honestas

- **Fidelidade da física:** nenhuma fonte tem as constantes reais do original (as do
  ReverseSanta são estimadas). Para ficar idêntico, precisaremos comparar com o
  jogo original rodando (você jogando, ou medições com os endereços do JDToolbox).
- **`.ani`:** formato não documentado; pode levar tempo.
- **SC2:** bloqueado até você fornecer a sua cópia.
- **Música:** não encontrada no SC1; ficará como trilha própria ou arquivo seu.
- **Distribuição:** o jogo final só funciona com os arquivos originais de quem
  joga; sem eles, campanhas indisponíveis, mas editor/fases personalizadas
  funcionam com os objetos próprios.

### Backup

O estado da Etapa 1 está preservado no commit `c8cd965` do branch
`claude/amazing-goodall-lmqdlq`. Nada do projeto atual será apagado: o cenário
procedural passa a ser o conjunto de objetos “próprios” da biblioteca.

---

### Fontes externas consultadas
- [MobyGames — Santa Claus in Trouble](https://www.mobygames.com/game/22713/santa-claus-in-trouble/)
- [MobyGames — Santa Claus in Trouble... Again!](https://www.mobygames.com/game/windows/santa-claus-in-trouble-again)
- [GameWatcher — demo do SC2](https://www.gamewatcher.com/games/santa-claus-2-in-trouble-again/downloads)
- [Lutris — versão freeware do SC1](https://lutris.net/games/install/38085/view)
- [MyAbandonware — SC1 (indica que voltou a ser vendido)](https://www.myabandonware.com/game/santa-claus-in-trouble-coy)
- [Steam — Santa Claus in Trouble (HD)](https://store.steampowered.com/app/1431350)

---

## Progresso — Etapa A (camada de dados) ✅

- `systems/gamedata/xpk_archive.gd` — leitor XPK próprio (também gera XPK, para testes e futuros mods).
- `systems/gamedata/formats/element_definitions.gd` — `elements.txt` (portado do ReverseSanta, MIT).
- `systems/gamedata/formats/original_level.gd` — fases `.dat` + conversão de eixos DirectX → Godot.
- `systems/gamedata/game_data.gd` (autoload `GameData`) — o jogador indica o `xmas.xpk`
  de cada jogo; caminho salvo em `user://gamedata.cfg`; gera o relatório de inventário.
- 8 testes novos com dados **sintéticos** (o repositório não contém nada dos jogos).
- Validado localmente com o `xmas.xpk` real do SC1: 176 arquivos, 97 elementos sem
  avisos, 12 fases lidas, **nenhum elemento ausente** em nenhuma fase.

Próximo: Etapa B — descompressão MSZIP e malhas `.x` → `ArrayMesh`, texturas e
montagem visual das fases do SC1.

## Progresso — Etapa B (mundo do SC1 visível e caminhável) ✅

- `formats/inflate.gd` — decodificador DEFLATE próprio (o do Godot não suporta o
  histórico encadeado do MSZIP).
- `formats/x_file.gd` — DirectX `.x` binário (comprimido ou não): frames,
  matrizes, malhas, normais, UVs, materiais; conversão mão esquerda → direita.
- `formats/dds_fallback.gd` — DDS sem compressão (16/32 bits por máscaras e
  **paletizado de 8 bits**, usado no céu do SC1 e não suportado pelo Godot).
- `gamedata/original_assets.gd` — malhas, colisão por triângulos, texturas,
  materiais e sons do jogo original, com cache.
- `levels/original/original_level_builder.gd` — monta qualquer fase `.dat` como
  `Level` jogável pela mesma `GameSession`.
- `ui/launcher/launcher.gd` — tela inicial: escolher o `xmas.xpk` de cada jogo,
  inventário (com botão Copiar), jogar qualquer fase, fase protótipo.
- 11 testes novos (60 no total) com arquivos `.x`, MSZIP, DDS e XPK sintéticos.

Validado com o `xmas.xpk` real do SC1: 88/88 malhas, 22/22 texturas DDS, **as 12
fases montam sem nenhum aviso e o Papai Noel pousa em todas**. Primeira fase
carrega em ~1,5 s (decodificação das texturas); as demais em ~0,2 s.

Ainda **não** implementado (Etapa C/D): comportamento de inimigos, presentes,
savepoints, vidas extras, elevadores/movers (hoje são plataformas fixas),
trampolim, saída da fase, sons e o modelo/animações originais do Papai Noel
(o personagem atual é o provisório da Etapa 1). `VERTICALOFFSET` e `EFFECT` dos
elementos ainda são ignorados, como no ReverseSanta.

## Progresso — Etapa C (jogabilidade do SC1) ✅

**Fiel ao ReverseSanta (MIT), que é uma estimativa do original:**
- Perfil de física "SC1 clássico" (`santa_movement_sc1.tres`): gravidade 2×9,81,
  impulso 11,5 (≈3,37 m), velocidade 6, controle total no ar, pulo no ar com
  impulso decrescente (Normal: 100% + 50%; Fácil: pulo triplo 100/67/33%).
- Elevadores (laço contínuo) e *movers* (ida e volta ao serem pisados), fórmula
  senoidal original, velocidade média = `SPEED` do `elements.txt`.
- Trampolim (≈7,8 m), saída da fase, presentes, vidas extras, savepoints.
- Regras: 4 dificuldades (vidas, tempo, savepoints, bolas de neve, todos os
  presentes, pulo no ar custa 5 s), pontuação = 10/presente + 2/segundo restante.
- Troll: patrulha com checagem de chão/obstáculo à frente.

**Implementações próprias (o ReverseSanta não tem; comportamento aproximado):**
- Gelo (`FRICTION 1.0`): controle reduzido e deslizamento.
- Dano por contato com inimigos e fogo (o ReverseSanta não tem dano).
- Boneco de neve: pula em direção ao jogador sem sair da plataforma; arremessa
  bolas de neve no Difícil/Muito difícil.
- Corvo: circula no ar; "RABE ELEVATOR" (87 no SC1) patrulha entre A e B.
- Chamas das plataformas de fogo com as cores/gravidade de `effects\fire.txt`.
- Sons originais: pulo, trampolim, presente, vida extra, savepoint, morte,
  pontuação; troll (goblin) e corvo emitem sons ambientes 3D.
- Campanha = fases **com saída** (SC1: 000–009). A `010` é a cena final
  (vilões num anel de fogo, sem saída nem presentes) e a `100` é o menu.
- HUD, tela de resultado, fim de jogo, campanha concluída, seleção de dificuldade.

**Validado com o `xmas.xpk` real:** todos os tipos de elemento das 12 fases
montados sem avisos; com o Papai Noel: presente coletado, trampolim, *mover*
carregando o jogador, perda de vida ao tocar inimigo, saída concluindo a fase;
fluxo campanha → resultado → próxima fase → fim de jogo → menu.

**Ainda falta:** modelo/animações originais (Etapa D); efeitos de partícula
originais (exceto fogo); textos `.lib`; recordes. **Física não comparada com o
jogo original rodando** — precisa da sua avaliação jogando.

## Progresso — Etapa D (modelos e animações originais) ✅

### Formato `.ani` decifrado (engenharia reversa própria, sem documentação pública)
```
u32 quantidade_de_animações
repete: u32 versão (=5) · "ANIM\0" · u32 nós
        repete por nó: u32 chaves · chaves × { u32 tempo; f32 matriz[16]; f32 escala[3] }
```
- Tempo em ticks do 3ds Max (4.800/s). Matriz 4×4 **local**, mesmo formato do
  `FrameTransformMatrix` do `.x`; já inclui a escala (o vetor é redundante).
- **Ordem dos nós = ordem INVERSA das entradas do `AnimationSet` do `.x`**
  (cada entrada referencia um `Frame` pelo nome). Validado pelo invariante do
  comprimento dos ossos: waypoint 44/44, Papai Noel 67/71, troll 39/41,
  corvo 39/40 — as divergências são só ossos com translação animada (raiz,
  `Footsteps`, coxas).
- Todos os `.ani` do SC1 são lidos até o último byte.

### Implementação
- `formats/ani_file.gd`, `formats/x_model.gd` (esqueleto, pesos de pele com até
  4 influências, peças rígidas presas a ossos), `original_model.gd`
  (`Skeleton3D` + `Skin` + `AnimationPlayer`).
- **Papai Noel original** (`OriginalSantaVisual`) no lugar do provisório nas
  fases originais. Animações identificadas visualmente: 0 passada, 1 parado,
  2 impulso do pulo, 3 ápice, 4 aterrissagem, 5 parado olhando em volta,
  6 queda, 7 comemoração (usada ao concluir a fase), 8 pulo duplo.
- **Inimigos animados**: `WALKANIM` do `elements.txt` = animação de andar;
  "parado" = animação com no máximo 2 chaves por osso. Modelos originais olham
  para +Z (corrigida a orientação, que antes estava invertida).
- **Música**: o SC1 guarda a trilha fora do `.xpk` (`music\m02B.wav`, 4 min 53 s,
  Microsoft ADPCM — formato que o Godot não lê). Decodificador próprio
  (`formats/wav_decoder.gd`, ~2 s em segundo plano), toca em loop no barramento
  Música.

### Jogo oficial fornecido pelo usuário (SC1)
- 177 arquivos: idêntico ao arquivo do mod usado antes, **exceto** a fase `000`
  (o mod a substituía pelo nível de demonstração) e um `levels\demo.dat` extra.
- Fase 000 oficial: 80 presentes. Campanha = fases numeradas com saída
  (000–009); `demo.dat` fica como fase avulsa.
- `config.txt` original indica neblina ativada (`UseFog 1`) — ainda não aplicada.

Ainda falta: animação do savepoint (usa pose fixa), efeitos de partícula
originais (exceto fogo), neblina original, textos `.lib`, recordes.

## Progresso — Etapa G (editor de fases 3D) ✅

**Formato próprio `.sclvl`** (JSON versionado, legível): nome, descrição,
dificuldade, cenário, música, tempo limite, condição de vitória, ponto
inicial e objetos (uid, tipo `custom:*`/`sc1:*`/`sc2:*`, posição, rotação,
escala, propriedades, grupo). Validação na leitura (formato, versão, tipos,
limites); arquivos de versão futura são recusados. Elementos originais
são referenciados pelo nome: o arquivo nunca contém assets do jogo.

**Biblioteca unificada** (115 entradas com o SC1 configurado): 19 objetos do
projeto (sempre disponíveis) + 96 elementos do SC1, nas categorias
Plataformas, Chão, Paredes, Pontes, Rampas, Obstáculos, Armadilhas, Inimigos
(SC1), Inimigos (SC2), Colecionáveis, Presentes, Checkpoints, Objetos
interativos e Decorações.

**Editor**: câmera livre, grade com encaixe e altura ajustável, colocação por
clique sobre o objeto sob o cursor, seleção (Shift soma), arrastar para mover,
girar, escalar, duplicar, copiar/colar, agrupar/desagrupar, excluir,
desfazer/refazer (100 passos), painel de propriedades por objeto e da fase.
Inimigos: comportamento (padrão, patrulha, perseguir, voar, vai-e-volta),
velocidade, área de detecção, ponto de patrulha (linha azul), bolas de neve,
dificuldade mínima. Plataformas móveis: destino, velocidade, contínua/ao pisar.

**Testar (F5)**: a fase é montada com o mesmo construtor das campanhas
(`OriginalLevelBuilder.make_element`) e jogada na mesma `GameSession`; ao
sair, o editor volta com a mesma câmera, seleção, fase e histórico.

**Fases personalizadas**: nova, editar, jogar, duplicar, renomear, excluir,
exportar, importar (nunca sobrescreve) e **copiar fase original para editar**
(as 13 fases do SC1 viram fases editáveis, ex.: 001 = 849 objetos).

**Correções feitas durante a etapa**
- Câmera automática fazia o Papai Noel andar em círculos ao segurar para o
  lado (agora só alinha com movimento quase para a frente).
- Bonecos de neve nunca arremessavam bolas de neve: a regra de dificuldade
  não estava ligada (Etapa C).

**Limitações**: sem gizmos de arrastar eixos (posição vertical por
PgUp/PgDn ou painel); sem miniaturas na biblioteca; o SC2 aparece só quando
houver os arquivos dele.

## Progresso — Etapa H (menu unificado e finalização) ✅ (exceto SC2)

**Menu principal** (`ui/menu/main_menu.gd`), novo ponto de entrada. Ao fundo
roda a **cena de menu do próprio SC1** (`levels\100.dat`) com o Papai Noel
original e a câmera balançando em 77,5° ± 22,5°, como no original (valores do
ReverseSanta), mais neve e a música do jogo. Sem os arquivos, usa a fase
protótipo e o Papai Noel do projeto. Entradas:

| Entrada | O que faz |
|---|---|
| Santa Claus in Trouble — Campanha original | escolhe a dificuldade e começa o SC1 |
| Santa Claus in Trouble 2 — Segunda aventura | igual para o SC2; sem os arquivos, explica o que falta |
| Fases personalizadas | lista de fases do jogador (jogar, editar, importar…) |
| Editor de fases | abre o editor com uma fase nova |
| Recordes | top 10 por campanha |
| Configurações | áudio, vídeo, câmera e controles |
| Arquivos dos jogos | a antiga tela inicial: escolher `xmas.xpk`, inventário, fases avulsas |
| Créditos | créditos e aviso legal |
| Sair | — |

Tudo que sai de uma partida, das fases personalizadas ou dos arquivos dos jogos
volta ao menu principal (uma fase avulsa aberta em "Arquivos dos jogos" volta
para lá).

**Configurações** (`ui/settings/settings_screen.gd`, também no menu de pausa):
volumes; tela cheia, VSync, resolução da janela (720p a 1440p) e qualidade
gráfica (baixa: sem MSAA, escala 3D de 75%, sombras de 1024 px, sem brilho/SSAO;
média; alta: MSAA 4×, sombras de 4096 px, SSAO); sensibilidade e inversão da
câmera, câmera automática; troca de teclas e botões do controle. Tudo é salvo
em `user://settings.cfg`, e a qualidade é aplicada na hora à fase em andamento.

**Recordes** (`systems/scores/highscores.gd`): top 10 por campanha em
`user://highscores.cfg`, com nome, pontos, dificuldade e data. Quando a
campanha termina (vencida ou em fim de jogo) com pontuação que entra no top 10,
a própria tela de resultado pede o nome.

**Efeitos originais** (`levels/original/behaviors/original_effect.gd`): os
`effects\*.txt` dos jogos (brilho dos presentes, savepoint, trampolim, dano…)
viram partículas com os quadros da folha `maps\effects.dds` (8×8). Campos
usados: intervalo de emissão, vida, cores ARGB com fade, tamanho inicial/final,
gravidade e quadros. O fogo continua com as chamas próprias da Etapa C.
As fases originais também ganharam névoa de profundidade.

**Créditos**: Joymania/CDV (jogos originais e seus assets, lidos da cópia do
jogador), ReverseSanta (igor725, MIT), documentação do XPK (Joymania,
XPK Tool, SCIT.XPKTool), Godot (MIT).

**Build para Windows**: `export_presets.cfg` com o preset "Windows Desktop"
(x86_64, PCK embutido, testes e documentação fora do pacote). O modelo de
exportação 4.5.1 só para Windows foi baixado por partes, sem baixar o pacote
inteiro de 1,35 GB. Exportação headless: `SantaClausInTrouble.exe` de 97 MB.
Os dados do projeto ocupam só cerca de 340 KB dele: **nenhum arquivo dos jogos
originais vai no executável**. O PCK foi verificado com o binário Linux do Godot
(`--main-pack`), que abriu o menu principal. **Não foi testado em uma máquina
Windows de verdade.** O ícone do `.exe` é o do projeto
(`assets/icons/app_icon.ico`, gerado do `icon.svg` em 16 a 256 px). O
Godot 4.5 grava o ícone e as informações de versão no executável sem
precisar do `rcedit`. Conferido lendo os recursos do PE: o ícone de 256 px e
os campos de nome e versão estão lá. O mesmo ícone aparece na janela
(`config/windows_native_icon`). Os builds ficam em `builds/`,
pasta ignorada pelo git.

**Testes**: 112 (antes 105). Novos testes: recordes (ordem, limite, nome,
arquivo corrompido), resolução e qualidade (persistência e limites), leitura de
efeitos, menu principal (sobreposições, aviso sem arquivos, ida e volta de
"Arquivos dos jogos") e nome digitado na tela de resultado.

**Pendente**: Etapa F (SC2), que ainda depende do `xmas.xpk` do SC2.

## Progresso — Etapa F (SC2, com a demo oficial gratuita) ✅ parcial

O jogador não tem o SC2 completo. A Etapa F foi feita com a **demo
gratuita oficial** de *Santa Claus in Trouble... again!* (2004), distribuída
pela CDV/Joymania e preservada no Internet Archive
(`archive.org/download/santa-claus-in-trouble-again-demo`). A demo foi baixada
e extraída só no ambiente de desenvolvimento, para estudar os formatos e
testar. **Nenhum arquivo dela está no repositório nem no executável.**

**Extração.** O instalador é Wise. Os arquivos vêm em fluxos deflate crus, e
os nomes estão no script do instalador. Um script próprio encontrou o
`xmas.xpk` (21,8 MB, 408 arquivos) e as músicas `music\Main.wav` (estéreo,
~7 min) e `music\Menu.wav`. Nosso leitor XPK abriu o arquivo sem nenhuma mudança.

**O que muda do SC1 para o SC2** (engenharia reversa própria, sem documentação pública):

| | SC1 | SC2 |
|---|---|---|
| Motor de física | colisão própria | NovodeX/PhysX (`NxPhysics.dll`) |
| Fases | `levels\NNN.dat`, registros de 60 bytes com o nome do elemento | `levels\NNN.lvl`, registros de 36 bytes com o **índice** do elemento + trajetos |
| `elements.txt` | ELEMENT/TYPE/FILE/SCALING… | + blocos `PHYSIC_BODY` (formas BOX/SPHERE/CAPSULE com material, posição e rotação; juntas REVOLUTE/PRISMATIC com eixo e limites), `PHYSIC`, TYPE com parâmetros, `RADIUS` com 2 valores, `MISC`, `CHILD`, `SOUND`, `RANGE`, marcadores |
| Materiais | `FRICTION` | `data\materials.txt` (atrito estático/dinâmico, massa, elasticidade) |
| Sons | nomes fixos | `sfx.txt` (id → arquivo), referenciado por `SOUND evento id valor` |

Formato `.lvl`: `u32 n` + n × `{u32 índice; vec3 A; vec3 B; u32 rot; i32 trajeto}`
+ `u32 m` + m × `{u32 id; u16 k; k × vec3}`. O índice conta **todos** os
`ELEMENT` do arquivo, inclusive separadores repetidos (`" "`, `"-----"`).
Validado: os 5 arquivos da demo são lidos até o último byte.

**Peças novas e como foram implementadas**

| Tipo do SC2 | Implementação | Fidelidade |
|---|---|---|
| WALL, PILLAR, DECO com PHYSIC | sólidos (colisão pela malha) | igual |
| Materiais Ice/Slide/Ramp | "escorregamento" do chão = 1 − atrito/1,1 | aproximado |
| SELFROTATING (49 na fase 001) | `OriginalRotator`: modo 0 gira (eixo×k °/s), 1 vira a cada p6 s, 2 pêndulo | leitura dos parâmetros deduzida; original é motor do PhysX |
| SELFMOVING (empurradores, "Buffer") | `OriginalPusher`: avança, espera e volta a cada intervalo | aproximado (original: impulso numa junta PRISMATIC) |
| DYNAMIC (rampas basculantes) | `OriginalSeesaw`: inclina com o peso do Papai Noel, até o limite da junta | aproximado (1 grau de liberdade) |
| ENEMY_WL com trajeto | `PATH`: segue o trajeto da fase em laço (pinguins, corvos, ursos, jetis) | trajeto igual; velocidade = SPEED |
| ENEMY_WL sem trajeto | patrulha / pulo (JUMPHEIGHT) / voo (Raven) | como no SC1 |
| ENEMY_SHOOT | `SHOOTER`: vira para o jogador ao alcance (RANGE) e arremessa a cada MISC 0 s | aproximado |
| ENEMY_HEDGEHOG | `CHASER`: persegue dentro de RANGE sem sair do chão | aproximado |
| ENEMY (espinhos) | `STATIC`: fere ao tocar | igual |
| ELEVATORENEMY, MOVER, JUMPER, EXIT, BONUS, EXTRALIFE, SAVEPOINT | os mesmos do SC1 | igual |

**Ponto inicial**: os arquivos não marcam o início. Nas 5 fases da demo há
chão em (0, 15, 0), então o Papai Noel começa 1 m acima do chão mais alto
sobre a origem, como o (0, 1, 0) do SC1. A direção escolhida é a que tem mais
chão à frente (heurística).

**Integração**: "Santa Claus in Trouble 2 — Segunda aventura" no menu
principal funciona com a demo. A campanha tem as fases 000 e 001, as únicas
com saída (100 presentes cada). A 099 é um nível de testes dos
desenvolvedores, sem saída, e fica como fase avulsa; a 100 é a cena de menu.
No menu principal, a cena do SC2 aparece ao fundo quando o SC1 não está
configurado. O editor ganhou ~355 peças do SC2 nas categorias (Chão,
Paredes, Plataformas, Rampas, Armadilhas, Inimigos (SC2), Objetos
interativos…), e "copiar fase original para editar" funciona com `.lvl`
(fase 000 = 1.668 objetos).

**Validação**: 117 testes (5 novos com um SC2 sintético: sintaxe do
`elements.txt`, `.lvl` com trajetos e truncamento, montagem com todas as peças
novas, movimento de troncos, empurradores e pinguins, e rampa basculante). Na
demo real, nas fases 000 e 001: início no chão, inimigos andando pelos
trajetos, coleta de presentes e conclusão pela saída.

**Limitações**
- Só o conteúdo da demo foi testado. O jogo completo deve usar os mesmos
  formatos, mas pode ter tipos ou parâmetros que a demo não usa.
- Rotativas, empurradores, rampas e inimigos atiradores/perseguidores
  imitam o PhysX e a IA original; não são cópias exatas.
- Material "Gummi" (elástico): **quica** (ver abaixo), mas nenhum elemento
  da demo usa esse material; só o jogo completo deve ter peças de borracha.
- Os trajetos dos inimigos se perdem ao copiar uma fase do SC2 para o
  editor: os inimigos viram patrulha.

### Material elástico ("Gummi")

A última coluna de `data\materials.txt` é a elasticidade (restituição do
PhysX). Só o "Gummi" tem valor (2,5). Implementação: um chão com material
elástico recebe a meta `bounce`, e o Papai Noel que cai nele com mais de
2,5 m/s volta para cima (restituição r = elasticidade × 0,5, limitada a
0,9; altura de volta = r² × altura da queda). O 0,5 imita a combinação por
média do PhysX com o material do Papai Noel (0), e o limite abaixo de 1 faz o
quique ir morrendo. A conversão é pela altura, não pela velocidade, porque o
Papai Noel cai com gravidade maior que a da subida: pela velocidade, ele
subiria mais alto que a queda. Os pulos no ar se renovam a cada quique, como no trampolim.
Teste: uma queda de 6 m na borracha volta a subir mais de 3 m; no chão comum
não quica.

**Atenção:** na demo, o "Gummi" só aparece no corpo
`Large_Rubber_Platform`, que nenhum `ELEMENT` usa. O quique não aparece nas
fases da demo e foi validado com dados sintéticos.

**Bloco de borracha no editor** ("Objetos interativos" → "Bloco de
borracha", objeto do projeto, sempre disponível): tamanho e elasticidade
(0,3–0,95, padrão 0,9) editáveis, salvos no `.sclvl`. Usa o mesmo quique.
Teste: queda de 6 m com elasticidade 0,8 volta entre 2,5 e 6 m.

## Localização automática e build pessoal

**Localização automática** (`GameData.auto_detect`). Ordem de prioridade:
1. o `xmas.xpk` escolhido em "Arquivos dos jogos";
2. dados embutidos num build pessoal (`res://gamedata/sc1|sc2/xmas.xpk`);
3. um `xmas.xpk` na pasta do executável, nas subpastas dela ou em
   `subpasta\Run` (estrutura da demo do SC2).

O jogo de cada arquivo é identificado pelo conteúdo: fases `.lvl` ou
`PHYSIC_BODY` indicam SC2. Se o arquivo escolhido manualmente sumir, vale o
encontrado automaticamente. A tela "Arquivos dos jogos" mostra a origem de
cada um, e "Remover" só desfaz uma escolha manual. A busca ao lado do
executável só acontece num executável exportado. Validado com um build Linux
exportado e uma pasta pessoal vazia: o menu abriu direto na cena original,
com o `xmas.xpk` do SC1 ao lado do executável.

Corrigido junto: a tela "Arquivos dos jogos" só listava fases `.dat`, e as
fases `.lvl` do SC2 não apareciam.

**Build pessoal** (`tools/build_personal.sh`). Gera, numa cópia temporária do
projeto, um `.exe` com `gamedata/sc1` e/ou `gamedata/sc2` embutidos. O
`xmas.xpk` vai no PCK pelo `include_filter`. As músicas vão com o importador
"keep", que exporta o WAV como está, porque o jogo decodifica o ADPCM sozinho.
Com o SC1 oficial e a demo do SC2, o resultado tem 149,5 MB. Conferido: as 13
fases do SC1, as 5 da demo e a música, tudo lido de dentro do executável.

Proteções contra publicar esses dados por engano:
- `gamedata/` no `.gitignore`;
- `gamedata/*` excluído do preset público;
- o workflow de release falha se a pasta existir.

## Física, câmera e animações do executável original (SC1)

Depois do retorno do jogador ("está muito rápido e a câmera está estranha"),
os valores foram lidos do próprio `SantaClausInTrouble.exe` (x86, 2002) por
desmontagem. Nenhuma das constantes que usávamos do ReverseSanta (9,81 / 19,62
/ 11,5 / 17,5) existe no executável: eram estimativas da reimplementação.

**Jogador** (classe criada em `0x40c7fa`, construtor `0x403d70`, física
`0x404320`, controle `0x404a10`):

| | Original | Antes (ReverseSanta) |
|---|---|---|
| Gravidade | 12,5 m/s² (`0x404424`) | 19,62 |
| Pulo | +7,5 m/s → 2,25 m, ápice 0,6 s | 11,5 → 3,37 m |
| Pulo no ar | zera a vertical, +5,5 m/s (1,21 m), 1 vez | 50% do pulo |
| Velocidade máxima | 5 m/s (campo `+0x40`) | 6 |
| Andar | força 150 na direção do Papai Noel, limitada a 5 | — |
| Frear | 5 m/s² sem tecla + atrito do chão (10; gelo 1) | 45 |
| Giro | ±3000°/s² até 110°/s; solta: 2000°/s² | relativo à câmera |
| Mouse | gira o Papai Noel | gira a câmera |
| Escala do modelo | 0,015 | 0,014 |

**Animações** (`0x404850`): andar, pular, ápice, queda e "olhar em volta" a
**0,5×**; parado a 1,0×; transições de 0,1–0,3 s. Os inimigos animados
também tocam a 0,5× (`0x4095d7`). O tempo é convertido em ticks com 4800/s,
o mesmo valor que usávamos.

**Câmera** (`0x4033a0`, modo escolhido pelo estado do jogo em `0x40caa0`):
- **jogando (modo 0)**: ponto de mira 1 m acima do Papai Noel. A câmera fica
  no deslocamento (0; 3; −6,5) girado pela direção dele, e sua direção segue
  a dele com taxa 5/s. Enquanto ele está no ar, inclina mais 25° (40°/s).
  Campo de visão vertical de 0,9 rad (≈ 52°);
- modos 1/2: câmera diagonal (±1, 1, ±1) × distância (3–200, padrão 6), do
  editor interno dos desenvolvedores;
- modo 3: cena com campo de visão de 1,4 rad;
- modo 4: órbita da cena final (fase 010).

**Implementação.** Novo modo "Controles e câmera clássicos" (Configurações →
Câmera; ligado por padrão nas fases originais e nas fases personalizadas com o
cenário original):
- perfil `santa_movement_sc1.tres` com os valores acima;
- controle "tanque" (`Santa.uses_tank_controls`);
- `CameraRig.set_classic`;
- animações a 0,5×.

Desligando a opção, voltam o controle relativo à câmera e a câmera livre, já
com a física do original. Também foi corrigido `OriginalModel.play`: a
velocidade ia para `custom_speed` na primeira vez e para `speed_scale` nas
seguintes, e as duas se multiplicavam.

**Em aberto.** No modo 0, depois de 20 s seguidos jogando, o código troca para
uma segunda câmera, mais próxima: deslocamento (0; 2,2; −3) girado pela
direção + 90°, com aproximação a 4 m/s. Do jeito que a desmontagem está
lida, isso daria uma vista lateral, o que não parece certo. Por isso só a
primeira câmera foi implementada, até confirmar no jogo original.

**Testes**: 124. O teste do perfil confere os valores do executável. O teste
do modo clássico confere:
- o giro de 110°/s;
- o andar para a frente a 5 m/s;
- a câmera atrás do Papai Noel;
- o pulo de 2,25 m;
- a inclinação da câmera no ar.

## Visual e sons do original, a partir do vídeo da campanha

O jogador mandou um vídeo da campanha completa do SC1 (45 min, 720p). Ele foi
baixado só no ambiente de desenvolvimento para tirar quadros e medir. A
comparação de quadros com o nosso jogo, no mesmo ponto e na mesma resolução,
confirmou e ajustou:

- **Câmera**: no original o Papai Noel ocupa 0,23 da altura da tela, no
  nosso 0,26, na mesma posição. Quando ele pula, o original inclina os 25°
  previstos no código. A "segunda câmera" do código não aparece no vídeo e
  não foi implementada.
- **Pontuação**: presente = 10 × número da fase, segundo restante = 2 ×
  número da fase. Exemplos do vídeo: fase 1, 80×10 + 235×2 = 1270; fase 2,
  ×20 e ×4; fase 3, ×30 e ×6. O total no HUD só muda ao concluir a fase.
- **HUD**:
  - alto à esquerda, o Papai Noel dourado (de `maps\joymania.dds`) e as vidas;
  - centro, o tempo;
  - alto à direita, os presentes e um presente dourado;
  - embaixo, "FASE N" à esquerda e os pontos à direita;
  - tudo na **fonte dourada do original** (`gui\big_font.txt` +
    `maps\big_font0N.dds`, convertida em `FontFile`; `OriginalFont`).
- **Início da fase**: "FASE N" grande, que some depois de ~2 s.
- **Fase concluída** (`OriginalResultScreen`): moldura dourada de
  `maps\gui2.tga`; presentes, tempo, pontos e total contados um a um com
  `score.wav`, na ordem do original; um clique pula a contagem.
- **Menu principal**: faixa "CDV FunLine" e logo do jogo (`maps\sc.dds`),
  opções na fonte dourada (laranja ao passar o mouse), logo da Joymania e o
  cursor de mão do original (`maps\mouse.tga`).
- **Iluminação**: topos neutros e laterais azuis. A luz ambiente vem de um
  "céu" azul no horizonte e escuro no alto, com luz branca vinda de cima e
  mapeamento de tons linear.
- **Sons**: os eventos usam o id da tabela `sfx.txt`, que é o mesmo no SC1 e
  no SC2: clique 0, presente 1, trampolim 2, pulo 3, morte 5, pontos 6,
  savepoint 13, vida extra 14. Todos os botões tocam o `klick.wav` do
  original (autoload `UiSfx`).

Tudo isso só aparece quando os arquivos do jogo estão disponíveis. Sem eles,
o jogo usa o visual próprio do projeto. Nenhum arquivo original foi
adicionado ao repositório.

O formato da fonte (engenharia reversa própria) é
`Char página código u0 v0 u1 v1 a b c`: UV na página e, em frações da
altura da célula, o espaço à esquerda, a largura e o espaço à direita. A fonte
não tem "ã" nem "õ", que caem na fonte de reserva. Por isso os textos no
estilo original evitam essas letras (ex.: "AJUSTES" no menu).

### Recordes, Ajustes e ícone do jogo

- **Recordes** e **Ajustes** usam o painel do original quando os arquivos do
  jogo estão disponíveis (`OriginalUi`):
  - moldura dourada de `gui2.tga`;
  - título na fonte dourada, com o **ícone do jogo** ao lado;
  - nos Recordes, a lista numerada com o nome entre asteriscos e os pontos
    em verde, como no painel "HIGHSCORES" de 2002.

  Nos Ajustes, as abas e os controles por dentro continuam os mesmos.
- **Ícone do jogo**: `Game.ico` da pasta do jogo original (ao lado do
  `xmas.xpk`), lido com um leitor próprio de `.ico` (`IcoFile`: BMP de
  4/8/24/32 bits com máscara AND, ou PNG embutido). Ele aparece nos títulos
  e como ícone da janela. No executável pessoal (`tools/build_personal.sh`)
  vira também o ícone do `.exe`. Não entra no repositório nem no build
  público.

### Animações de pulo e queda e o grito no vazio (executável original)

A tabela de estados da animação do jogador (`0x404908`, usada por
`0x404850`) define:

| Estado | Animação |
|---|---|
| parado | 1 (1,0×), com variações 5 e 7 (0,5×) |
| andando para a frente ou para trás | 0 (0,5×) |
| girando no lugar | 1 (1,0×) |
| subindo (vy > 0) | 2 (0,5×) |
| descendo (vy < 0) | 3 (0,5×) |
| caindo no vazio | 8 (0,5×) |

As animações 4 e 6 não são usadas, e o pulo duplo não tem animação própria.
A identificação anterior, feita só olhando as animações, usava a 6 para
"queda" e a 8 para "pulo duplo". Isso foi corrigido com base no código.

**Queda no vazio** (`0x404320`): quando o Papai Noel passa de y < −1 (1 m
abaixo do chão da fase), o original toca o som 5 (`dying01.wav`, o grito),
troca para a animação 8 e tira a vida 1,5 s depois. O nosso jogo faz o
mesmo: `Level.void_height` = chão mais baixo − 1 m, e `VOID_FALL_TIME` =
1,5 s na `GameSession`.

## Inimigos e NPCs como no original (corvos, trolls, bonecos de neve)

Comportamento e sons conferidos no executável do SC1 (rotinas de inimigo em
0x409940–0x4099f3, tabela `sfx.txt`) e no vídeo da campanha:

| Personagem | Movimento | Som (regra do original) | Alcance 3D (sfx.txt) |
|---|---|---|---|
| Troll | anda de bloco em bloco | a cada bloco andado, 3 em 8 de chance de `goblin01–03` | 55 |
| Boneco de neve | **salta** de bloco em bloco, arco de `JUMPHEIGHT` (4 m), reiniciando a animação de pulo | `snow01` em **todo** salto | 80 |
| Corvo (RABE ELEVATOR) | vai e volta no trajeto | `crow01–03` (1 em 2) nas pontas do trajeto | 70 |
| Corvo andando (RABE) | anda de bloco em bloco, 1 m acima do chão (`VERTICALOFFSET`) | `crow01–03`, 3 em 8 por bloco (desvio documentado: o original usa o grunhido para todo andador) | 70 |

- Os sons deixaram de ser de um relógio aleatório: são ligados aos eventos
  (passo, salto, ponta do trajeto). O SC2 continua com sons de ambiente em
  intervalos, como nas suas fichas `SOUND`.
- O salto procura a próxima peça **na mesma altura** a 3 m (depois 2 e 4 m), nas
  quatro direções, como o original ("plataforma na mesma altura a até 4 m").
- `OriginalModel.restart()` reinicia a animação em cada salto;
  `OriginalAssets.get_sound_range*()` lê o alcance (4º campo de `Add3DSFX`).
- Conferido em todas as fases reais do SC1: 83 trolls, 20 bonecos de neve, 96 corvos de
  trajeto e 2 corvos andando; em 20 s de simulação todos os bonecos de neve
  saltaram (≈15 saltos cada) e os trolls grunhiram.

### No editor

"Comportamento" dos inimigos (índices fixos, fases salvas continuam valendo):
Padrão do elemento (as regras acima) · Patrulha · Perseguir o jogador ·
Voar em círculos · Vai e volta (A↔B) · **Pular de bloco em bloco** · **Parado**.
Novo campo **Altura do salto (m)**. Os sons e animações valem também no teste
da fase. "Perseguir o jogador" agora usa o perseguidor real (antes era o salto
aproximado) e arremessa bolas de neve quando marcado.

## As duas aventuras numa campanha só + presentes A/B/C do SC2

### Campanha unificada
Nova opção no menu: **AS DUAS AVENTURAS**. É uma partida só (vidas, tempo e
pontos contínuos) com todas as fases jogáveis do SC1 e depois todas as do SC2;
precisa dos arquivos dos dois jogos. A numeração das fases continua (a 1ª do SC2
é a fase 11 com o SC1 completo), e com ela os multiplicadores de pontos. Ao trocar de
jogo, a tela de resultado avisa ("Primeira aventura concluída!"). Recordes em
tabela própria ("AS DUAS"). Com o SC1 completo e a demo do SC2: 10 + 2 = 12 fases.

O editor já juntava os objetos dos dois jogos numa mesma fase (catálogo com SC1
e SC2 lado a lado; cada objeto é montado com os arquivos do seu jogo).

### Presentes por tipo (executável da demo do SC2)
- Ao pegar um presente (0x405c34), o jogo lê o valor de `MISC 0 n` do elemento
  (0 = PRESENT A, 1 = B, 2 = C), toca `present_01/02/03.wav` (ids 1/16/17 do
  `sfx.txt`) e soma num contador por tipo (`+0x125600 + 4·n`; totais da fase
  em `+0x1255f4`).
- Tela de resultado (0x401030), com n = número da fase:
  A = **10·n**, B = **40·n**, C = **90·n** por presente; segundo restante = **2·n**
  (igual ao SC1).
- As fases da demo têm 60 A + 30 B + 10 C; o SC1 só tem o tipo A, então nada muda
  nele.
- HUD: contadores empilhados no canto direito, como no HD ("4/60 roxos",
  "30/30 amarelos" com ✓, "1/10 coloridos"); a tela de resultado tem uma linha
  por tipo com a conta.

### O vídeo de referência (Santa Claus in Trouble HD)
O vídeo indicado é o **Santa Claus in Trouble HD** ("100% Complete", 2h13),
remasterização do SC2. Primeiro só as miniaturas do YouTube estavam disponíveis;
depois o usuário mandou o vídeo inteiro (720p) pelo Drive, analisado quadro a
quadro (um a cada 30 s, com ampliação das telas de ajuda e de resultado).

O que o vídeo confirma:
- **Os tipos de presente são os do SC2**: a ajuda do HD fala em 60 presentes
  roxos (A), 30 amarelos (B) e 10 coloridos (C) por fase. A tela de resultado
  do Prólogo fase 1 mostra 60 + 30 + 6 = **2.340 pontos** = 60·10 + 30·40 + 6·90,
  a mesma fórmula do executável do SC2.
- **Regra nova do HD** (não está no executável da demo de 2004): pegar todos de
  um tipo na fase dá **uma vida extra** (até 3 por fase). Implementada só nas
  fases com os três tipos; o SC1 não muda.
- **Melhor tempo por fase** ("Best Time" ao lado do resultado): implementado
  (`BestTimes`, user://best_times.cfg, por fase e dificuldade).
- **Tempo de cada fase**: o HUD do HD começa com 9 a 12 min. O executável do SC2
  tem a tabela por fase (0x4a2080, minutos: 12, 16, 14, 15, 15, 16, 15, 15, 15,
  15, 25, 25, 15). As fases do SC2 usam esse tempo no Normal, e as outras
  dificuldades escalam na proporção dos presets.
- Outros elementos do HD: placa "DANGER" de aviso e o pulo duplo, que o jogo já
  tem. Os mundos que aparecem são Prologue, Nasty Woods, Frosty Heights, Modern
  Times e um mundo de castelo. Não foram recriados: as fases e modelos do HD não
  estão nos arquivos do jogador, e reconstruí-los a partir do vídeo seria copiar
  outro jogo.

## Fases de exemplo do editor

Quatro fases de desenho próprio, inspiradas nos **tipos** de mundo do HD, sem
copiar nenhuma fase dele: floresta de tocos, lago congelado com buracos,
telhados da vila e fortaleza. Cada uma tem 60 presentes roxos, 30 amarelos e
10 coloridos, uma saída e inimigos do SC1 (trolls, bonecos de neve, corvos).

| Fase | Destaques |
|---|---|
| Exemplo 1 — Bosque dos Tocos | escada de tocos, pontes, desvio com amarelos, trampolim até a torre dos coloridos |
| Exemplo 2 — Lago Congelado | placas de gelo escorregadias com buracos, bonecos de neve saltando, corvos cruzando, ilhas laterais |
| Exemplo 3 — Telhados da Vila | telhados em escada, chaminé, praça com trolls, plataforma móvel até a torre |
| Exemplo 4 — Fortaleza de Pedra | corredor com fogueiras, muralha em degraus, elevador "ao pisar", passarela e torre |

- Geradas por `tools/make_example_levels.py` em `levels/examples/*.sclvl`, com
  degraus de até 0,8 m e vãos de até 2 m no caminho principal. Medidas: pulo
  ~2,2 m, pulo duplo ~3,4 m, trampolim ~7,8 m.
- Vão no executável (`include_filter`) e são copiadas uma vez para "Fases
  personalizadas" (`LevelStore.install_examples`). As que o jogador apagar não
  voltam (registro em user://examples_installed.cfg).
- O presente próprio do editor ganhou o campo **Tipo** (roxo, amarelo,
  colorido), então as regras do HD valem também em fases feitas só com peças
  do projeto.
- Conferido no motor do jogo: todos os presentes, a saída, os trampolins e os
  inimigos de chão ficam sobre chão firme. Os únicos objetos sem chão embaixo
  são os corvos, que voam. Teste: `tests/integration/test_example_levels.gd`.

## Editor: plataformas prontas das fases originais e miniaturas 3D

- **Plataformas prontas** (primeira categoria da biblioteca): ao abrir o editor,
  `PlatformPrefabs` lê as fases da campanha de cada jogo disponível e recorta
  cada plataforma montada. Uma plataforma é um grupo de peças de chão, plataforma
  ou parede encostadas (folga de 0,35 m, por união-busca das caixas). Grupos de
  2 ou mais peças viram um item, por exemplo "Fase 3 — plataforma 2 (14 peças,
  18×12 m)". Repetidos são descartados.
  - Com o SC1 completo: **168** plataformas; com a demo do SC2: 39.
  - A leitura leva ~2 s na primeira abertura e fica em cache.
- Colocar uma plataforma pronta cria todas as peças originais (`sc1:Rectform …`),
  já **agrupadas** e selecionadas, com o topo na altura do cursor. Dá para
  mover, girar, desagrupar e editar peça por peça.
- **Miniaturas 3D** na biblioteca (`EditorThumbnails`): um SubViewport escondido
  desenha cada item uma vez, sob demanda (só a categoria aberta), com câmera
  isométrica. Funciona para peças originais, plataformas prontas, inimigos e
  blocos do projeto. Nada é gravado em disco, e no modo sem GPU (testes) não
  desenha nada.
- Nada das fases é copiado para o projeto: tudo é lido da cópia do jogo do
  jogador quando o editor abre.
- Testes: `tests/integration/test_platform_prefabs.gd`.

## Campanha "SC2 da comunidade"

Sem cópia legítima do "...again!" completo, a segunda aventura cresce com fases
**novas, de desenho próprio**, feitas só com as peças da **demo oficial e
gratuita** do SC2. Os 357 elementos do SC2 (inimigos, ladrilhos, cogumelos,
árvores, engrenagens, casas…) têm o modelo dentro da demo; só faltam as fases.

| Fase | Mundo | Destaques |
|---|---|---|
| 1 — Bosque Encantado | floresta | clareiras de grama, pontes de tronco, copas de árvore, trampolim até a copa gigante |
| 2 — Trilha dos Troncos | floresta alta | copas em escada, plataforma móvel, ursos-polares |
| 3 — Lago de Gelo | gelo | placas de gelo em zigue-zague, estalactites, pinguins, yeti |
| 4 — Cogumelos Gelados | cogumelos | cogumelos de gelo como escada, bonecos de neve, cogumelo gigante |
| 5 — Vila Nevada | vila | praças calçadas, casas, lampiões, elevador até o telhado |
| 6 — Fábrica de Brinquedos | máquinas | engrenagens e hélice girando, plataformas móveis sobre o vazio |

- **Auto-encaixe dos ladrilhos** (`tools/sc2tiles.py`): o chão do SC2 é feito de
  ladrilhos de 3 × 3 m com variações de borda (meio, borda, canto, reta, curva,
  T, cruz, ponta, isolado). As tabelas de rotação foram levantadas **das
  próprias fases da demo**: para cada peça e rotação, quais vizinhos estão
  ocupados. Existem para neve, grama, calçamento e troncos. O gerador desenha
  áreas e caminhos em grade e escolhe a peça e a rotação certas.
- **Verificador de alcance** no gerador: a partir do início, simula pulo (≤ 1,6 m),
  vãos, quedas, trampolins (≤ 7 m) e plataformas móveis. A saída e os 100
  presentes de cada fase precisam ser alcançáveis, senão o gerador falha.
- **Conferido no motor**, com os arquivos reais da demo: todos os presentes, as
  saídas e os savepoints têm chão de verdade embaixo. Os presentes dos
  cogumelos grandes ficam no miolo do chapéu, que é abaulado.
- **Campanha**: depois das fases da demo vêm as 6 da comunidade, na "Segunda
  aventura" (2 + 6 = 8 fases) e em "As duas aventuras" (10 + 2 + 6 = 18). O
  tempo de cada fase vale como o do Normal e escala com a dificuldade.
- **Editor**: as 6 fases são copiadas para "Fases personalizadas" (substituem os
  4 exemplos de blocos simples). O cenário novo "SC2 (céu, sons e música)" está
  disponível para qualquer fase.
- Os `.sclvl` guardam só nomes de elementos e posições; os modelos vêm da demo
  do jogador.
