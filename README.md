# Santa Claus in Trouble — Reimagined

Jogo de plataforma 3D natalino inspirado na experiência de *Santa Claus in Trouble*:
o Papai Noel atravessando plataformas suspensas sobre uma vila nevada, coletando
presentes e evitando cair no vazio. Uma releitura moderna, com identidade própria,
campanha em seis mundos e um **editor de fases 3D** (no estilo Super Mario Maker).

> Todo o conteúdo (modelos, texturas, shaders, música e sons) é original ou de
> licença compatível. Nenhum recurso do jogo original é usado. Veja
> [`assets/imported/README.md`](assets/imported/README.md) para importar arquivos
> próprios que você tenha autorização para usar.

## Estado atual — Etapa H (menu unificado e finalização)

- **Menu principal** animado com a cena de menu do SC1 ao fundo (quando os
  arquivos do jogo estão configurados): Campanha original, Segunda aventura,
  Fases personalizadas, Editor de fases, Recordes, Configurações, Arquivos dos
  jogos, Créditos e Sair.
- **SC1 completo** a partir da sua cópia: 13 fases, modelos e animações
  originais, inimigos, efeitos, sons e música, 4 dificuldades.
- **Editor de fases 3D** com biblioteca unificada, teste instantâneo (F5) e
  arquivos `.sclvl` para compartilhar.
- Configurações de áudio, vídeo (resolução e qualidade), câmera e controles;
  recordes por campanha.
- 119 testes automatizados.
- **SC2**: suportado com a demo oficial gratuita (fases 000 e 001 + editor);
  formatos `.lvl`, física e peças novas decifrados. O jogo completo deve
  funcionar do mesmo jeito, mas não foi testado.

Detalhes no [relatório técnico](docs/RELATORIO_TECNICO.md), no
[roteiro](docs/ROADMAP.md) e na [arquitetura](docs/ARQUITETURA.md).

## Arquivos dos jogos originais

Nenhum arquivo dos jogos originais vem com o projeto. Há dois jeitos de
apontar a sua cópia:

- **Automático (mais simples):** copie o `SantaClausInTrouble.exe` para dentro
  da pasta do jogo original, ao lado do `xmas.xpk`, e abra. O jogo também
  procura nas subpastas (ex.: `SC2\xmas.xpk` ou a pasta da demo com
  `...\Run\xmas.xpk`) e identifica sozinho qual é o SC1 e qual é o SC2.
- **Manual:** no menu principal, abra **Arquivos dos jogos** →
  **Selecionar xmas.xpk…** e escolha o `xmas.xpk` da pasta de instalação. A
  escolha manual tem prioridade sobre a automática.

Os arquivos são lidos direto da sua cópia, sem copiar nada.

**Executável pessoal com tudo dentro:** `tools/build_personal.sh` gera um
único `.exe` com o `xmas.xpk` e a música da sua cópia embutidos. **É só para
uso pessoal**: não publique em Releases, não envie ao repositório e não
compartilhe. A pasta `gamedata/` usada nele é ignorada pelo git, excluída do
preset público e bloqueada no workflow de release.

Para o SC2 sem o jogo completo, use a **demo oficial gratuita** (Internet
Archive: `santa-claus-in-trouble-again-demo`). Instale-a e escolha o
`xmas.xpk` da pasta `Run` da instalação. Para ter música, deixe a pasta
`music` ao lado do `xmas.xpk`, como o instalador já faz.

## Editor de fases

No menu principal, use **Editor de fases** (fase nova) ou **Fases
personalizadas** → **Nova fase** / **Copiar fase original para editar**. Monte
a fase com a biblioteca à esquerda, ajuste as propriedades à direita e aperte
**F5** para testar. Exporte e importe arquivos `.sclvl` para compartilhar.
Entre os objetos do projeto há um **bloco de borracha** que faz o Papai Noel
quicar (elasticidade ajustável).

## Baixar para jogar (Windows)

Baixe o `SantaClausInTrouble.exe` da versão mais recente em
[Releases](https://github.com/RaphaelHarim/SantaClausInTrouble/releases) e
siga as instruções da página da release.

## Publicar uma versão nova

O workflow **Release Windows** (`.github/workflows/release-windows.yml`) roda
os testes, gera o `.exe` e publica a release:

- **Manual:** aba *Actions* → *Release Windows* → *Run workflow*. Sem tag
  informada, usa a versão do `project.godot` (ex.: `v0.8.0`).
- **Por tag:** envie uma tag `vX.Y.Z`. A versão do executável segue a tag.

Rodar de novo para uma release que já existe substitui o executável dela. O
texto da release vem de `docs/RELEASE_NOTES.md`.

## Build para Windows (local)

Com o Godot 4.5.1 e os modelos de exportação instalados:

```bash
godot --headless --export-release "Windows Desktop" builds/windows/SantaClausInTrouble.exe
```

Isso gera um único `.exe` com tudo embutido.

## Como abrir e jogar

1. Baixe o **Godot 4.5.1** (versão padrão, não a .NET): <https://godotengine.org/download/archive/4.5.1-stable/>
2. Abra o Godot, clique em **Importar** e selecione o arquivo `project.godot`.
3. Pressione **F5** (ou o botão ▶) para jogar.

## Controles

| Ação | Teclado / mouse | Controle (Xbox) |
|---|---|---|
| Mover | WASD / setas | Analógico esquerdo / D-pad |
| Pular (segure para ir mais alto) | Espaço | A |
| Correr | Shift | X / RT |
| Girar câmera | Mouse / Q, E | Analógico direito |
| Zoom | Roda do mouse | LB / RB |
| Recentralizar câmera | C / botão do meio | R3 |
| Pausa | Esc / P | Start |
| Painel de depuração | F3 | — |

**Fases dos jogos originais — controle clássico** (padrão, como no jogo de
2002): W/S andam para a frente e para trás, A/D (ou o mouse) giram o Papai
Noel, e a câmera fica atrás dele, inclinando quando ele pula. A física
(gravidade, pulo, velocidade, giro) e a velocidade das animações vêm do
executável original. Para usar o controle moderno nessas fases, desligue
**Configurações → Câmera → Controles e câmera clássicos**.

## Testes

Os testes rodam o motor de verdade (sem janela), simulando a física quadro a quadro.

```bash
GODOT=/caminho/para/godot ./scripts/run_tests.sh
```

No Windows (PowerShell), usando o executável *console* do Godot:

```powershell
$env:GODOT = "C:\Godot\Godot_v4.5.1-stable_win64_console.exe"; .\scripts\run_tests.ps1
```

Também rodam automaticamente no GitHub Actions a cada *push*.

## Estrutura

```
characters/   Papai Noel (controlador, estados, visual, perfil de movimento)
enemies/      Inimigos e IA (Etapa 2)
levels/       Classe Level e fases
worlds/       Ambientação de cada mundo (céu, luz, neblina)
editor/       Editor de fases (Etapa 5)
ui/           Tema, HUD, pausa, transições, depuração
systems/      Núcleo: eventos, entrada, configurações, câmera, máquina de estados
audio/        Barramentos, músicas e efeitos
animations/   Animações (modelos definitivos — Etapa 3)
assets/       Shaders, materiais, objetos de cenário, efeitos, importados
data/         Dados de jogo (mundos, progresso — Etapa 4)
scripts/      Ferramentas de desenvolvimento e scripts de teste
tests/        Framework de testes e suítes
game/         Cena principal e sessão de jogo
docs/         Documentação técnica
```
