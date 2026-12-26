# Interface 3.6.0

- Mapa ocupa o canvas todo. A câmera preserva as coordenadas 100 × 75; começa preenchendo a tela, pode afastar para ver o mapa inteiro, aproximar por pinça/roda e arrastar. O botão Mapa restaura a câmera. Toques só acionam alvos ao soltar, sem arrastar.
- HUD no topo, elenco em faixa horizontal recolhível e controles do herói sem painel ao lado. Retrato contextual usa transparência na composição, preservando os oito arquivos aprovados; a ficha ainda pausa o jogo. Apenas básico e manobras aprendidas aparecem. 
- Cartas de evolução 222 × 345 unidades lógicas, sem botão separado: toque em qualquer ponto da carta. Os filhos visuais não capturam cliques.
- O shell oferece uma ação direta de tela cheia e um manifesto de instalação como PWA em paisagem; navegadores que não oferecem fullscreen podem remover a barra ao instalar/adicionar à tela inicial. Sem cache de versões do jogo ou dados DRAGO no service worker.

## Regras
Todos começam com apenas ataque básico de 1 estrela. As demais manobras, inclusive Ritual e Fôlego, aparecem nas ofertas de evolução. Batedores têm 1 PV e cada entrada nas ondas vira três batedores em sequência na mesma rota, com intervalo de 1,1 s (9 entradas → 27 batedores; 53 → 71 inimigos esperados nas cinco ondas). A esquiva de 3% dos batedores permanece. Nenhum outro inimigo mudou.

Parâmetros editáveis na planilha: INITIAL_MANUAL_MOVES (0), SCOUT_GROUP_SIZE (3), SCOUT_GROUP_GAP (1,1 s), PV de scout (1). TOTAL_THREAT é derivado: soma dos custos dos inimigos após expansão (132). O cálculo da ameaça remanescente considera os grupos nas ondas futuras. Protocolo DRAGO e políticas v7 preservados para comparação.
