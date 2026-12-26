# Interface de combate em paisagem — 3.5.1

Pesquisa de convenções (capturas de interface e páginas dos jogos consultadas em 25/12/2026; nenhuma arte, código ou áudio de referência foi reutilizado):

| Jogo | Padrão observado | Aplicação em Gakko |
|---|---|---|
| [Kingdom Rush Alliance](https://www.ironhidegames.com/Games/kingdom-rush-alliance) | Campo dominante; indicadores pequenos em cima; heróis e habilidades em atalhos inferiores. | HUD compacto, seleção contextual do herói. |
| [Arknights](https://games.lol/blog/arknights-beginners-guide-basic-tips/) | Informação de combate, unidades no campo, seleção por retrato e indicação espacial do destino. | Elenco recolhível, realce de plataforma e círculo de alcance. |
| [Bloons TD 6](https://kickmygeek.com/image-jeu/android/bloons-td-6) | Construção e evolução em painel contextual; custos e estados visíveis. | Ações do herói agrupadas, custos e recarga no botão. |
| [Iron Marines](https://www.ironmarines.com/) | Indicadores superiores, poderes nas extremidades inferiores, campo central sem rolagem de página. | Grupos de controles perto dos polegares. |
| [Infinitode 2](https://infinitode.prineside.com/?m=press_kit_en) | Muitas unidades; contexto de torre e seleção separados do centro do mapa. | Ficha completa em camada separada e três colunas de manobras. |
| [Defense Zone 3](https://steamcommunity.com/app/324520/allnews/) | Vida, onda e verba no HUD; ícones de ação compactos no perímetro; efeitos distintos. | Vida, onda, relógio e Iniciativa sempre visíveis; áudio por evento. |
| [Dungeon Warfare 2](https://dungeon-warfare-2.en.softonic.com/android) | Grande quantidade de inimigos e armadilhas com barra de ações inferior; pouca obstrução do centro. | Mapa não fica dentro de uma página de rolagem. |
| [Plants vs. Zombies 2](https://www.jeremietessier.com/reviews/2014/6/15/ilook-at-plants-vs-zombies-2) | Recursos legíveis e poderes periféricos com disponibilidade/custo. | Separação economia, implantação e ações contextuais. |
| [2112TD](https://kotaku.com/games/2112td-tower-defense-survival-1) | Efeitos de várias armas visualmente diferenciados sobre a rota. | Perfis visuais existentes preservados e sons de ataques específicos. |

A imagem original e suas coordenadas 100 × 75 são preservadas, sem estirar o mapa para telas ultrawide. A extensão decorativa escurecida atrás do mapa ocupa o resto da tela. O canvas Godot usa base 960 × 540 com expansão proporcional; o navegador solicita tela cheia e orientação paisagem mediante toque no botão, com rotação CSS do iframe em retrato quando o navegador não gira automaticamente. O centro do campo e os oito pontos de seleção permanecem livres na largura de referência 16:9.

A implantação recolhe a grade depois da escolha e mantém atalhos para heróis em campo. O painel contextual não recria botões a cada atualização de recarga; as manobras bloqueadas por não terem sido desbloqueadas ainda aparecem na ficha, e as disponíveis/indisponíveis de uma manobra aprendida têm recarga circular e estado. Ficha e escolha de carta continuam sendo as pausas do combate; Config/Elenco não adicionam pausa.

Áudio gerado originalmente para o jogo: trilha instrumental de 48 s, editada para loop Ogg, 9 efeitos MP3 separados (disparo, shuriken, arco, fogo, vento, bloqueio, esquiva, implantação e onda), além dos quatro efeitos já existentes. Os canais de música, vozes e efeitos têm controles independentes e configuração local; a música inicia após interação, de acordo com restrições dos navegadores. O áudio e a interface não fazem parte do estado de simulação.

Consulta à planilha online: todas as 10 abas de parâmetros conferem com o snapshot 3.5.0. Não há alteração numérica ou de protocolo. Referência DRAGO 3.5.0, sem novos benchmarks.
