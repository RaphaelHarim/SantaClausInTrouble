# Roteiro de desenvolvimento

Cada etapa só avança sem erros críticos na anterior, com testes passando.

> **Mudança de direção:** o projeto passou a juntar os jogos originais (SC1 +
> SC2), lidos da cópia do jogador, com o editor de fases. O plano em vigor são
> as Etapas A–H do [relatório técnico](RELATORIO_TECNICO.md#12-plano-de-execução):
> todas concluídas. A F (SC2) foi feita com a demo oficial gratuita; o jogo completo não foi testado.
> As etapas abaixo são o plano original e ficam como histórico.

## ✅ Etapa 1 — Fundação
- [x] Projeto Godot 4.5, estrutura modular, autoloads
- [x] Cena principal e sessão de jogo
- [x] Controles (teclado/mouse + controle), remapeamento e persistência
- [x] Movimentação: aceleração, corrida, derrapagem, pulo variável, coyote time, buffer, controle aéreo, pulo duplo opcional
- [x] Câmera de terceira pessoa com colisão, zoom, recentralizar, alinhamento automático
- [x] Colisões, rampas, queda no vazio e reaparecimento
- [x] Personagem provisório animado (contrato pronto para o modelo definitivo)
- [x] Fase protótipo completável + ambientação noturna
- [x] Pausa, depuração (F3), configurações persistentes
- [x] Testes automatizados + CI

## Etapa 2 — Gameplay
- [ ] Colecionáveis: presentes, moedas, estrelas, chaves, segredos (animação, som, feedback)
- [ ] Plataformas: móveis (H/V), giratórias, que caem, que somem, quebradiças, de gelo, ativáveis
- [ ] Obstáculos: espinhos, bolas de neve, objetos caindo, vento, gelo quebradiço
- [ ] Vida/dano/morte, sistema de vidas, checkpoints, condição de vitória (chegada)
- [ ] IA reutilizável (percepção + comportamentos) e primeiros inimigos: duende (patrulha), boneco de neve (perseguição), pinguim (plataformas)
- [ ] HUD (vidas, presentes, moedas, pontuação, tempo, progresso)
- [ ] Interação/empurrar objetos

## Etapa 3 — Visual
- [ ] Modelo 3D definitivo do Papai Noel (Blender → glTF) com animações completas
- [ ] Modelos de inimigos e objetos
- [ ] Partículas (coleta, poeira de neve ao pousar, passos)
- [ ] Iluminação/pós-processamento por mundo; níveis de qualidade

## Etapa 4 — Campanha
- [ ] 6 mundos (Vila, Floresta, Fábrica, Montanhas, Castelo de Gelo, Oficina)
- [ ] Fases, progressão, desbloqueio, medalhas, ranking, segredos
- [ ] Seleção de mundos/fases
- [ ] Chefes e desafios especiais
- [ ] Salvamento de progresso

## Etapa 5 — Editor de fases
- [ ] Ambiente separado, câmera livre, biblioteca por categorias
- [ ] Posicionar/mover/rotacionar/escalar/duplicar/excluir, grade, grupos, copiar/colar
- [ ] Propriedades de objetos e inimigos
- [ ] Desfazer/refazer
- [ ] Testar (GameSession) e voltar exatamente ao ponto da edição
- [ ] Formato próprio de fase, salvar/carregar, duplicar, renomear, exportar/importar

## Etapa 6 — Finalização
- [ ] Menu principal animado, créditos, configurações completas (resolução, qualidade, teclas)
- [ ] Músicas e efeitos originais
- [ ] Polimento, otimização, testes completos
- [ ] Build para Windows
