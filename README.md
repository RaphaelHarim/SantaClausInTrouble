# Santa Claus in Trouble — Reimagined

Jogo de plataforma 3D natalino inspirado na experiência de *Santa Claus in Trouble*:
o Papai Noel atravessando plataformas suspensas sobre uma vila nevada, coletando
presentes e evitando cair no vazio. Uma releitura moderna, com identidade própria,
campanha em seis mundos e um **editor de fases 3D** (no estilo Super Mario Maker).

> Todo o conteúdo (modelos, texturas, shaders, música e sons) é original ou de
> licença compatível. Nenhum recurso do jogo original é usado. Veja
> [`assets/imported/README.md`](assets/imported/README.md) para importar arquivos
> próprios que você tenha autorização para usar.

## Estado atual — Etapa 1 (Fundação) concluída

- Projeto Godot 4.5 (GDScript, Forward+, física Jolt, interpolação de física).
- Papai Noel provisório totalmente animado (andar, correr, pular, cair, pousar,
  derrapar, respirar, pirueta no pulo duplo).
- Movimentação de plataforma: aceleração/desaceleração, corrida, derrapagem,
  pulo de altura variável, *coyote time*, *buffer* de pulo, controle no ar,
  rampas, colisões e pulo duplo opcional.
- Câmera de terceira pessoa (mouse e analógico), colisão com cenário, zoom,
  recentralizar e alinhamento automático.
- Controles completos para teclado/mouse e controle Xbox (e similares).
- Fase protótipo **"Vila Natalina — Telhados"** com cenário noturno, neve,
  postes iluminados, casas e árvore de Natal — completável de ponta a ponta.
- Queda no vazio com transição e reaparecimento; menu de pausa funcional.
- Configurações persistentes (volume, câmera, vídeo) e remapeamento de teclas.
- 41 testes automatizados (unidade + integração + bot que completa a fase).

Veja o [roteiro completo](docs/ROADMAP.md) e a [arquitetura](docs/ARQUITETURA.md).

## Jogar as fases originais (SC1)

Ao abrir o jogo aparece a tela inicial. Em **Santa Claus in Trouble (2002)**,
clique em **Selecionar xmas.xpk…**, escolha o `xmas.xpk` da pasta de instalação
da sua cópia, escolha a fase e clique em **Jogar fase**. Nada é copiado: os
arquivos são lidos direto da sua cópia. O mesmo vale para o SC2 (suporte em
investigação — veja [o relatório](docs/RELATORIO_TECNICO.md)).

## Editor de fases

Na tela inicial, **Fases personalizadas e editor** → **Nova fase** (ou
**Copiar fase original para editar**). Monte a fase com a biblioteca à
esquerda, ajuste as propriedades à direita e aperte **F5** para testar.
As fases ficam salvas e podem ser exportadas/importadas como arquivos
`.sclvl` para compartilhar.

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
