# Gakko Chikara TD — 3.5.0

Os valores numéricos são adaptações para TD, não a transcrição das fichas do RPG.

## Fontes e interpretação

- [Ideias PCs.docx](https://docs.google.com/document/d/1F0uvONfRPtj80pWfaL1G2IOdYwkA7Sij/edit): técnicas, equipamentos, conceitos de evolução.
- [Manobras Vikki.docx](https://docs.google.com/document/d/1fsTEKAtnpvsnl96X3zwPy1vW-jtZ8R6P/edit): técnicas de luta livre (Giant Swing, Scorpion Deathlock), fogo.
- [Espadas do Matt2.docx](https://docs.google.com/document/d/1759r3Q4JHCsSoMzDBP-9-CfDmWaS8NEc/edit): katanas e espadas de repulsão e absorção de vida.
- [Resumo das fichas.docx](https://docs.google.com/document/d/126V_9MwN7Wb37xsh_xSt_X5Q_Vs-5lUF/edit), [Heroes MZ](https://docs.google.com/document/d/1rZnNhg32Uf-5daHc52x_O8qm2ys_XHDsBVdWehpZymg/edit) e [Liz 2.docx](https://docs.google.com/document/d/1IgKshO-d5bvvUw78haaM-N48GaGuDJQI/edit): arco, rituais, poderes, técnicas e adaptação dos jogos anteriores.
- Aventuras Gakko Chikara.docx, Resumo Gakko Aventuras.docx e Personagens.docx: Zangões humanos armados, chicote, armadura, voo e a organização Colmeia. As artes são interpretações visuais originais.

As categorias não classificam a natureza sobrenatural: a pistola e a flecha do Arco Solar são Físico/Poder (projéteis; a flecha é impulsionada por ritual), as lâminas místicas de Matt são Místico/Impacto e a rajada de Tenma é Energia/Impacto. Os efeitos de cura, teletransporte, barreiras, controle, a distribuição de atributos, potências e recargas são propostas de adaptação para o TD.

## Regras

Combate em tempo real (integração de 200 ms). Implantação por Iniciativa, sem cooldown, até quatro heróis simultâneos; máximo de quatro inimigos melee bloqueados por herói. Ataques básicos automáticos; manobras manuais com alvos. Ao clicar no sprite, retrato e habilidades aparecem no canto inferior direito; abrir ficha pausa o combate. Cartas também pausam. O mesmo ID de manobra pode ser básico ou manual de personagens diferentes, com níveis individuais.

Dano (núcleo Pokémon adaptado):
    
    A/D = Impacto/Armadura se Categoria Impacto; Poder/Escudo se Categoria Poder
    base = floor(floor((floor(2*L/5)+2)*P*A/D)/50)+2
    dano = max(1, floor(base*área*crítico*aleatório*afinidade*eficácia*passiva))

Tipo independente: Físico > Místico > Energia > Físico; eficácia ×1,5 ou ×0,5; ×1 se igual. Afinidade ×1,25 se o tipo da manobra coincide com o atacante. Área ×0,75 se mais de um alvo; crítico base ×1,5 e chance 1/24; aleatório inteiro 85–100 dividido por 100. Status, passivas e redução de defesa podem afetar o dano. Barreiras temporárias não são o atributo Escudo. Potência de suporte é valor fixo de cura/barreira/bônus, não dano; barreira acumulada limitada a 60% dos PV máximos. Recarga real = max(1, recarga base × 100 / Velocidade efetiva) ao executar a manobra.

Nível 5–12; cada nível obtido por Postura fornece uma carta, nunca pontos de atributos. Duas manobras manuais começam desbloqueadas em 1★, com o básico também 1★. A carta desbloqueia 1★ ou aumenta até 5★ (inclusive o ataque básico). As cinco estrelas têm valores próprios. Não há cartas de aumento de atributos. O jogador não maximiza todas as manobras na mesma partida. Os seis atributos base somam 500; buffs e Proteção são modificadores temporários, não crescimento permanente. EXP não sobe no nível máximo.

## Fichas
| Herói | Tipo | PV | Impacto | Armadura | Poder | Escudo | Velocidade | Total | Postura |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| Krystal | Físico | 110 | 45 | 55 | 115 | 65 | 110 | 500 | Precisão |
| Liz | Místico | 85 | 35 | 45 | 150 | 95 | 90 | 500 | Ritual |
| Vikki | Energia | 145 | 95 | 75 | 65 | 45 | 75 | 500 | Proteção |
| Yuina | Energia | 90 | 65 | 55 | 65 | 85 | 140 | 500 | Presságio |
| Tenma | Energia | 100 | 65 | 60 | 105 | 70 | 100 | 500 | Controle |
| Cory | Energia | 95 | 100 | 45 | 75 | 40 | 145 | 500 | Mobilidade |
| Matt | Físico | 120 | 135 | 75 | 40 | 45 | 85 | 500 | Disciplina |
| James | Energia | 125 | 80 | 65 | 80 | 55 | 95 | 500 | Heroísmo |

## Aprimoramentos e Posturas

**Krystal — Headshot.** +1 ponto percentual de chance crítica e +2% de dano crítico por nível. Postura Precisão: EXP por acertos e dispositivos.

**Liz — Autocontrole.** A cada segundo, 1% de chance por nível de remover cada status mental. Postura Ritual: EXP por acertos e rituais.

**Vikki — Proteção.** +1% de PV máximos, Impacto, Armadura, Poder, Escudo e Velocidade por nível, para cada outro aliado em campo com status negativo. Postura Proteção: EXP por dano recebido e inimigos contidos.

**Yuina — Premonição.** 2% de chance por nível de Yuina em campo de qualquer herói evitar completamente um golpe que o mataria. Postura Presságio: EXP por previsão de entradas, prevenção e retardamento.

**Tenma — O Cubo.** +2% de dano por nível; cada manobra manual ofensiva consome 1% dos PV máximos. Postura Controle: EXP por dano e controle do avanço.

**Cory — Teletransporte.** 2% de chance por nível de evitar completamente um ataque recebido. Postura Mobilidade: EXP por chutes, deslocamentos e resgates.

**Matt — Fanático.** Cada Místico abatido por Matt concede +1% de dano contra Místicos por nível de Matt no momento do abate, até o fim da partida. Postura Disciplina: EXP por acertos e bônus por abates.

**James — Herói.** +1% de dano por nível contra inimigos de nível superior ao próprio. Postura Heroísmo: EXP por bloqueio, dano e recuperação.

A Premonição cancela o golpe letal integralmente, com popup na vítima e na Yuina; se ela for a vítima aparece apenas uma vez. Precisa de Yuina em campo. O Cubo aplica o aumento também ao básico; o custo só nas manobras manuais ofensivas com potência positiva. Fanático acumula o bônus por abate durante a partida, inclusive se Matt cair; não há inimigos Místicos na campanha Zangões atual (testado separadamente). Vikki conta apenas outros aliados em campo e preserva a proporção de PV ao mudar sua capacidade. Paralisia e Confusão impedem execução de manobras, e Autocontrole afeta estados mentais.

## Manobras e cinco estrelas

Potências, recargas base em segundos e alcance nas unidades do mapa. Na ficha do jogo também são exibidos recarga real, alvo, estrelas atuais, efeito e raio.

### Krystal

**Disparo de pistola** — Ataque Básico; Físico / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 55 | 3 s | 28 | Causa dano ao inimigo. |
| 2 | 65 | 3 s | 28 | Causa dano ao inimigo. |
| 3 | 75 | 3 s | 30 | Causa dano ao inimigo. |
| 4 | 85 | 2 s | 30 | Causa dano ao inimigo. |
| 5 | 100 | 2 s | 32 | Causa dano ao inimigo. |

**Inferner** — Manual inicial; Físico / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 85 | 15 s | 30 | Dano; ignora 0% da defesa da categoria. |
| 2 | 100 | 15 s | 31 | Dano; ignora 10% da defesa da categoria. |
| 3 | 115 | 14 s | 32 | Dano; ignora 15% da defesa da categoria. |
| 4 | 130 | 14 s | 33 | Dano; ignora 20% da defesa da categoria. |
| 5 | 150 | 13 s | 35 | Dano; ignora 30% da defesa da categoria. |

**Armadilha tática** — Manual inicial; Físico / Poder; alvo: area.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 35 | 22 s | 30 | Dano e lentidão por 4 s. Raio 10. |
| 2 | 45 | 22 s | 30 | Dano e lentidão por 5 s. Raio 11. |
| 3 | 55 | 20 s | 32 | Dano e lentidão por 5 s. Raio 12. |
| 4 | 65 | 20 s | 32 | Dano e lentidão por 6 s. Raio 13. |
| 5 | 80 | 18 s | 34 | Dano e lentidão por 7 s. Raio 14. |

**Preparo** — Manual a desbloquear; Físico / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 24 | 24 s | 30 | Concede barreira de 24 PV. |
| 2 | 32 | 23 s | 30 | Concede barreira de 32 PV. |
| 3 | 40 | 22 s | 30 | Concede barreira de 40 PV. |
| 4 | 50 | 21 s | 30 | Concede barreira de 50 PV. |
| 5 | 65 | 20 s | 30 | Concede barreira de 65 PV. |


### Liz

**Flecha do Arco Solar** — Ataque Básico; Físico / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 55 | 3 s | 34 | Causa dano ao inimigo. |
| 2 | 65 | 3 s | 34 | Causa dano ao inimigo. |
| 3 | 80 | 3 s | 35 | Causa dano ao inimigo. |
| 4 | 95 | 3 s | 36 | Causa dano ao inimigo. |
| 5 | 110 | 2 s | 38 | Causa dano ao inimigo. |

**Disparo Solar** — Manual inicial; Físico / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 105 | 14 s | 37 | Dano; ignora 0% da defesa da categoria. |
| 2 | 125 | 14 s | 37 | Dano; ignora 0% da defesa da categoria. |
| 3 | 145 | 13 s | 38 | Dano; ignora 10% da defesa da categoria. |
| 4 | 165 | 12 s | 40 | Dano; ignora 15% da defesa da categoria. |
| 5 | 190 | 11 s | 42 | Dano; ignora 25% da defesa da categoria. |

**Paralisia** — Manual inicial; Místico / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 0 | 22 s | 35 | atordoamento por 4 s. |
| 2 | 0 | 21 s | 35 | atordoamento por 5 s. |
| 3 | 0 | 20 s | 35 | atordoamento por 6 s. |
| 4 | 0 | 19 s | 35 | atordoamento por 7 s. |
| 5 | 0 | 18 s | 35 | atordoamento por 8 s. |

**Força de Hércules** — Manual a desbloquear; Místico / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 10 | 24 s | 32 | +10 Impacto temporário por 10 s. |
| 2 | 14 | 24 s | 32 | +14 Impacto temporário por 11 s. |
| 3 | 18 | 23 s | 32 | +18 Impacto temporário por 12 s. |
| 4 | 22 | 22 s | 32 | +22 Impacto temporário por 13 s. |
| 5 | 28 | 21 s | 32 | +28 Impacto temporário por 15 s. |

**Boneco Voodoo** — Manual a desbloquear; Místico / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 70 | 18 s | 32 | Dano místico; fragiliza o ataque do alvo em 10% por 4 s. |
| 2 | 85 | 18 s | 32 | Dano místico; fragiliza o ataque do alvo em 15% por 5 s. |
| 3 | 100 | 17 s | 34 | Dano místico; fragiliza o ataque do alvo em 20% por 6 s. |
| 4 | 115 | 16 s | 34 | Dano místico; fragiliza o ataque do alvo em 25% por 7 s. |
| 5 | 130 | 15 s | 36 | Dano místico; fragiliza o ataque do alvo em 30% por 8 s. |


### Vikki

**Soco de wrestling** — Ataque Básico; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 65 | 3 s | 12 | Causa dano ao inimigo. |
| 2 | 75 | 3 s | 12 | Causa dano ao inimigo. |
| 3 | 90 | 3 s | 12 | Causa dano ao inimigo. |
| 4 | 105 | 2 s | 12 | Causa dano ao inimigo. |
| 5 | 120 | 2 s | 12 | Causa dano ao inimigo. |

**Giant Swing** — Manual inicial; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 65 | 17 s | 13 | Dano, recuo de 5 unidades e atordoamento por 2 s. |
| 2 | 80 | 16 s | 13 | Dano, recuo de 6 unidades e atordoamento por 3 s. |
| 3 | 95 | 16 s | 13 | Dano, recuo de 8 unidades e atordoamento por 3 s. |
| 4 | 110 | 15 s | 13 | Dano, recuo de 10 unidades e atordoamento por 4 s. |
| 5 | 125 | 14 s | 13 | Dano, recuo de 12 unidades e atordoamento por 4 s. |

**Cúpula de Fogo** — Manual inicial; Energia / Poder; alvo: self.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 55 | 28 s | 0 | Dano em área, recuo 4, atordoamento 2 s e barreira de 18 PV. Raio 10. |
| 2 | 65 | 27 s | 0 | Dano em área, recuo 5, atordoamento 2 s e barreira de 24 PV. Raio 11. |
| 3 | 75 | 26 s | 0 | Dano em área, recuo 6, atordoamento 3 s e barreira de 30 PV. Raio 12. |
| 4 | 90 | 25 s | 0 | Dano em área, recuo 7, atordoamento 3 s e barreira de 36 PV. Raio 13. |
| 5 | 105 | 24 s | 0 | Dano em área, recuo 8, atordoamento 4 s e barreira de 45 PV. Raio 14. |

**Scorpion Deathlock** — Manual a desbloquear; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 75 | 22 s | 13 | Dano e atordoamento por 5 s. |
| 2 | 90 | 22 s | 13 | Dano e atordoamento por 6 s. |
| 3 | 105 | 21 s | 13 | Dano e atordoamento por 7 s. |
| 4 | 120 | 20 s | 13 | Dano e atordoamento por 8 s. |
| 5 | 140 | 18 s | 13 | Dano e atordoamento por 9 s. |

**Vikki's Cannon** — Manual a desbloquear; Energia / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 95 | 28 s | 17 | Dano de fogo concentrado; consome 2% dos PV máximos. |
| 2 | 115 | 27 s | 18 | Dano de fogo concentrado; consome 2% dos PV máximos. |
| 3 | 135 | 26 s | 19 | Dano de fogo concentrado; consome 2% dos PV máximos. |
| 4 | 155 | 25 s | 20 | Dano de fogo concentrado; consome 2% dos PV máximos. |
| 5 | 180 | 24 s | 22 | Dano de fogo concentrado; consome 2% dos PV máximos. |


### Yuina

**Arremessar Shuriken** — Ataque Básico; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 50 | 3 s | 30 | Projétil ninja. |
| 2 | 60 | 3 s | 30 | Projétil ninja. 15% de chance de Ferido (1 PV/s por 3 s). |
| 3 | 70 | 3 s | 31 | Projétil ninja. 25% de chance de Ferido (2 PV/s por 3 s). |
| 4 | 85 | 3 s | 32 | Projétil ninja. 35% de chance de Ferido (2 PV/s por 4 s). |
| 5 | 100 | 2 s | 34 | Projétil ninja. 50% de chance de Ferido (3 PV/s por 4 s). |

**Sentido de Perigo** — Manual inicial; Energia / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 25 | 16 s | 33 | Concede barreira de 25 PV. |
| 2 | 32 | 16 s | 33 | Concede barreira de 32 PV. |
| 3 | 40 | 15 s | 33 | Concede barreira de 40 PV. |
| 4 | 50 | 14 s | 33 | Concede barreira de 50 PV. |
| 5 | 65 | 13 s | 33 | Concede barreira de 65 PV. |

**Precognição** — Manual inicial; Energia / Poder; alvo: area.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 0 | 25 s | 34 | lentidão por 5 s. Raio 12. |
| 2 | 0 | 24 s | 34 | lentidão por 6 s. Raio 13. |
| 3 | 0 | 23 s | 34 | lentidão por 7 s. Raio 14. |
| 4 | 0 | 22 s | 34 | lentidão por 8 s. Raio 15. |
| 5 | 0 | 20 s | 34 | lentidão por 9 s. Raio 16. |

**Retorno Temporal** — Manual a desbloquear; Energia / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 24 | 32 s | 34 | Recupera 24 PV. |
| 2 | 32 | 30 s | 34 | Recupera 32 PV. |
| 3 | 40 | 28 s | 34 | Recupera 40 PV. Remove estados negativos. |
| 4 | 50 | 26 s | 34 | Recupera 50 PV. Remove estados negativos. |
| 5 | 65 | 24 s | 34 | Recupera 65 PV. Remove estados negativos. |


### Tenma

**Impulso telecinético** — Ataque Básico; Energia / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 55 | 3 s | 25 | Causa dano ao inimigo. |
| 2 | 65 | 3 s | 25 | Causa dano ao inimigo. |
| 3 | 75 | 3 s | 26 | Causa dano ao inimigo. |
| 4 | 90 | 2 s | 27 | Causa dano ao inimigo. |
| 5 | 105 | 2 s | 28 | Causa dano ao inimigo. |

**Arremessar Shuriken** — Manual inicial; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 50 | 3 s | 30 | Projétil ninja. |
| 2 | 60 | 3 s | 30 | Projétil ninja. 15% de chance de Ferido (1 PV/s por 3 s). |
| 3 | 70 | 3 s | 31 | Projétil ninja. 25% de chance de Ferido (2 PV/s por 3 s). |
| 4 | 85 | 3 s | 32 | Projétil ninja. 35% de chance de Ferido (2 PV/s por 4 s). |
| 5 | 100 | 2 s | 34 | Projétil ninja. 50% de chance de Ferido (3 PV/s por 4 s). |

**Campo de Força** — Manual inicial; Energia / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 35 | 22 s | 28 | Concede barreira de 35 PV. |
| 2 | 45 | 21 s | 28 | Concede barreira de 45 PV. |
| 3 | 55 | 20 s | 28 | Concede barreira de 55 PV. |
| 4 | 65 | 19 s | 28 | Concede barreira de 65 PV. |
| 5 | 80 | 18 s | 28 | Concede barreira de 80 PV. |

**Telecinese** — Manual a desbloquear; Energia / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 70 | 17 s | 30 | Dano, recuo de 5 unidades e atordoamento por 2 s. |
| 2 | 85 | 16 s | 30 | Dano, recuo de 6 unidades e atordoamento por 2 s. |
| 3 | 100 | 15 s | 30 | Dano, recuo de 8 unidades e atordoamento por 3 s. |
| 4 | 115 | 14 s | 30 | Dano, recuo de 10 unidades e atordoamento por 3 s. |
| 5 | 135 | 13 s | 30 | Dano, recuo de 12 unidades e atordoamento por 4 s. |

**Rajada de Impacto** — Manual a desbloquear; Energia / Impacto; alvo: area.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 80 | 25 s | 30 | Dano em área (raio 9). |
| 2 | 95 | 24 s | 30 | Dano em área (raio 10). |
| 3 | 110 | 23 s | 30 | Dano em área (raio 11). |
| 4 | 130 | 22 s | 30 | Dano em área (raio 12). |
| 5 | 150 | 21 s | 30 | Dano em área (raio 14). |


### Cory

**Chute Taekwondo** — Ataque Básico; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 60 | 3 s | 13 | Causa dano ao inimigo. |
| 2 | 70 | 3 s | 13 | Causa dano ao inimigo. |
| 3 | 85 | 3 s | 13 | Causa dano ao inimigo. |
| 4 | 100 | 2 s | 13 | Causa dano ao inimigo. |
| 5 | 115 | 2 s | 13 | Causa dano ao inimigo. |

**Fuzilar** — Manual inicial; Energia / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 85 | 12 s | 23 | Causa dano ao inimigo. |
| 2 | 100 | 12 s | 23 | Causa dano ao inimigo. |
| 3 | 115 | 11 s | 24 | Causa dano ao inimigo. |
| 4 | 135 | 10 s | 25 | Causa dano ao inimigo. |
| 5 | 155 | 9 s | 27 | Causa dano ao inimigo. |

**Teletransporte Remoto** — Manual inicial; Energia / Poder; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 0 | 22 s | 24 | recuo 9 e atordoamento por 1 s. |
| 2 | 0 | 21 s | 24 | recuo 11 e atordoamento por 2 s. |
| 3 | 10 | 20 s | 24 | Dano e recuo 13 e atordoamento por 2 s. |
| 4 | 20 | 19 s | 24 | Dano e recuo 15 e atordoamento por 3 s. |
| 5 | 30 | 18 s | 24 | Dano e recuo 18 e atordoamento por 3 s. |

**Resgate por Teletransporte** — Manual a desbloquear; Energia / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 20 | 25 s | 25 | Concede barreira de 20 PV. |
| 2 | 28 | 24 s | 25 | Concede barreira de 28 PV. Remove estados negativos. |
| 3 | 36 | 23 s | 25 | Concede barreira de 36 PV. Remove estados negativos. |
| 4 | 44 | 22 s | 25 | Concede barreira de 44 PV. Remove estados negativos. |
| 5 | 55 | 20 s | 25 | Concede barreira de 55 PV. Remove estados negativos. |


### Matt

**Corte de espada** — Ataque Básico; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 65 | 3 s | 13 | Causa dano ao inimigo. |
| 2 | 75 | 3 s | 13 | Causa dano ao inimigo. |
| 3 | 90 | 3 s | 13 | Causa dano ao inimigo. |
| 4 | 105 | 2 s | 13 | Causa dano ao inimigo. |
| 5 | 120 | 2 s | 13 | Causa dano ao inimigo. |

**Katana do Tio** — Manual inicial; Físico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 100 | 15 s | 14 | Corte preciso; +5 pontos percentuais de chance crítica. |
| 2 | 115 | 14 s | 14 | Corte preciso; +8 pontos percentuais de chance crítica. |
| 3 | 130 | 14 s | 14 | Corte preciso; +10 pontos percentuais de chance crítica. |
| 4 | 150 | 13 s | 14 | Corte preciso; +12 pontos percentuais de chance crítica. |
| 5 | 175 | 12 s | 14 | Corte preciso; +15 pontos percentuais de chance crítica. |

**Aniquiladora de Trevas** — Manual inicial; Místico / Impacto; alvo: area.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 55 | 24 s | 18 | Dano e lentidão por 3 s. Reduz o dano do alvo em 10%. Raio 8. |
| 2 | 65 | 23 s | 18 | Dano e lentidão por 4 s. Reduz o dano do alvo em 15%. Raio 9. |
| 3 | 80 | 22 s | 18 | Dano e lentidão por 5 s. Reduz o dano do alvo em 20%. Raio 10. |
| 4 | 95 | 21 s | 18 | Dano e lentidão por 6 s. Reduz o dano do alvo em 25%. Raio 11. |
| 5 | 110 | 20 s | 18 | Dano e lentidão por 7 s. Reduz o dano do alvo em 30%. Raio 12. |

**Devoradora de Vida** — Manual a desbloquear; Místico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 90 | 25 s | 14 | Cura 25% do dano efetivamente causado. |
| 2 | 105 | 24 s | 14 | Cura 30% do dano efetivamente causado. |
| 3 | 120 | 23 s | 14 | Cura 35% do dano efetivamente causado. |
| 4 | 140 | 22 s | 14 | Cura 40% do dano efetivamente causado. |
| 5 | 160 | 20 s | 14 | Cura 50% do dano efetivamente causado. |

**Katana do Drake** — Manual a desbloquear; Místico / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 90 | 22 s | 14 | Dano; ignora 15% da defesa da categoria. |
| 2 | 105 | 21 s | 14 | Dano; ignora 20% da defesa da categoria. |
| 3 | 120 | 20 s | 14 | Dano; ignora 25% da defesa da categoria. |
| 4 | 140 | 19 s | 14 | Dano; ignora 30% da defesa da categoria. |
| 5 | 165 | 18 s | 14 | Dano; ignora 40% da defesa da categoria. |


### James

**Palma do vento** — Ataque Básico; Energia / Impacto; alvo: enemy.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 60 | 3 s | 17 | Causa dano ao inimigo. |
| 2 | 70 | 3 s | 17 | Causa dano ao inimigo. |
| 3 | 80 | 3 s | 18 | Causa dano ao inimigo. |
| 4 | 95 | 2 s | 19 | Causa dano ao inimigo. |
| 5 | 110 | 2 s | 20 | Causa dano ao inimigo. |

**Cisalhamento do Ar** — Manual inicial; Energia / Poder; alvo: area.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 75 | 19 s | 30 | Dano em área (raio 9). |
| 2 | 90 | 18 s | 30 | Dano em área (raio 10). |
| 3 | 105 | 17 s | 30 | Dano em área (raio 11). |
| 4 | 125 | 16 s | 30 | Dano em área (raio 12). |
| 5 | 145 | 15 s | 30 | Dano em área (raio 14). |

**Cura Yin-Yang** — Manual inicial; Energia / Poder; alvo: ally.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 26 | 24 s | 29 | Recupera 26 PV. |
| 2 | 34 | 23 s | 29 | Recupera 34 PV. |
| 3 | 42 | 22 s | 29 | Recupera 42 PV. |
| 4 | 52 | 21 s | 29 | Recupera 52 PV. |
| 5 | 65 | 20 s | 29 | Recupera 65 PV. |

**Aura Furacão** — Manual a desbloquear; Energia / Poder; alvo: self.

| ★ | Potência | Recarga | Alcance | Efeito |
|---:|---:|---:|---:|---|
| 1 | 60 | 28 s | 0 | Dano em área, recuo 4, atordoamento 2 s e barreira de 20 PV. Raio 12. |
| 2 | 70 | 27 s | 0 | Dano em área, recuo 5, atordoamento 2 s e barreira de 26 PV. Raio 13. |
| 3 | 80 | 26 s | 0 | Dano em área, recuo 6, atordoamento 3 s e barreira de 32 PV. Raio 14. |
| 4 | 95 | 25 s | 0 | Dano em área, recuo 7, atordoamento 3 s e barreira de 40 PV. Raio 15. |
| 5 | 110 | 24 s | 0 | Dano em área, recuo 8, atordoamento 4 s e barreira de 50 PV. Raio 17. |

## Zangões e DRAGO

A campanha preserva cinco ondas, rotas e limite de bloqueio. Zangões de níveis 2–12 com valores de atributos menores que os heróis salvo elites/chefe. Chicote: 30% de Paralisia por 3 s; canhão do suit: 25% de Confusão por 5 s, quando há dano de PV. Elite tem blindagem adaptativa; chefe mantém autorreparo e resistência ao controle. Não são classificações canônicas de todos os Zangões.

Protocolo drago-gakko-2 e suíte gakko-bench-v2 inalterados. Cada release é arquivada separadamente com 800 partidas (8 políticas × 100 sementes). A observação 2.2.0 é adicionada ao manifesto; dados reais, sintéticos e QA separados. Valores-base das políticas do laboratório fixos: os agentes continuam usando as tabelas de 1★ para estimar prioridades, mas a execução valida e usa a estrela atual no motor.

Regenerar index.html e frost.html com python game/build_html.py, executar npm test, node tests/version-guard.js e npm run benchmark.

## Migração 3.0.0

Regras e dados de 2.2.1 portados para Godot com a mesma lógica de combate e políticas sintéticas; veja `godot/core/data.gd`, `godot/core/engine.gd` e `godot/tools/benchmark.gd`. A interface de combate é construída por controles, cena, desenhos e animações nativos do Godot. O painel Balanceamento continua Web. O relatório de paridade não implica igualdade visual.

## Tempo real (3.1.0)

O Godot recebe delta de quadro e integra o combate a cada 200 ms, com interpolação visual independente. A recarga base × 100 / Velocidade tem mínimo 1 s e não é arredondada ao segundo inteiro; a disponibilidade é verificada na integração. Implantação e retorno continuam em 30 s, quatro bloqueios por defensor. Processos por segundo conservam sua cadência. As cartas de evolução ficam sobre o mapa em uma linha com retrato do dono e efeito/atributos. Retratos indisponíveis por implantação/recarga são escurecidos. Cada manobra define perfil animado próprio (tiros, flechas, shuriken, cortes, golpes, fogo, ondas, teletransporte, escudos, cura etc.). Projéteis são feedback visual, não modificam a resolução do dano.

3.1.1: o atlas dos oito Zangões foi substituído após aprovação visual. O índice de cada classe continua o mesmo. A arte dos heróis permanece a anterior, aguardando revisão.

3.1.2: retratos aprovados de Matt e James passam a ser usados na implantação, elenco, ficha, painel de combate e cartas de evolução. As outras seis artes, os sprites e o motor de combate permanecem inalterados.

3.1.3: retratos aprovados de Tenma e Cory passam a ser usados em todos os componentes da interface; os de Matt e James continuam ativos. As quatro heroínas, os sprites de combate e as regras permanecem inalterados.

3.1.4: retratos aprovados de Krystal, Liz e Vikki em toda a interface. Mantidos os demais retratos e sprites, incluindo o de Yuina até aprovação. Mudança exclusivamente visual: nenhuma nova simulação é realizada; a versão 3.1.3 é a referência sintética, e as partidas humanas continuam registradas por versão.

3.1.5: retrato fornecido pelo autor para Yuina, recortado para o mesmo formato dos outros sete retratos. Nenhuma alteração nas regras ou sprites de combate. Benchmark de referência 3.1.3.


## Iniciativa e decisões situacionais (3.2.0)

- Iniciativa compartilhada 0–100; 20 inicial, geração contínua de 1/s durante o combate, bônus por eventos de Posturas (ver catálogo POSTURE_BONUS; eventos frequentes 0,25–0,4, específicos 1–4). Os bônus são independentes de EXP e não param no nível máximo. A experiência e os atributos mantêm as regras existentes.
- Implantar: 20; retirar: 10. Máximo quatro heróis vivos em campo; nenhuma espera artificial. Retirar não cura, não zera recargas, não ressuscita. Os oito mortos resultam em derrota mesmo com vidas na base. Escudos e estados continuam expirando na reserva. O botão Poupar básicos suspende os ataques automáticos pagos, mas não os gratuitos.
- Cada manobra tem custo 0–3 e preparação de 0,2–1,8 s no catálogo, inclusive básicos (Soco e Chute gratuitos por exigirem contato; demais básicos 1). O custo e a recarga começam ao preparar; interrupção ou perda de alvo não reembolsa. Uma manual pode substituir um básico em preparação, com o gasto original mantido. A preparação é distinta da recarga e não é acelerada pela Velocidade.
- Zangões exibem intenções com ícone, barra, animação circular, pop-up para especiais e linha de alvo nas especiais direcionadas. Atiradores e chefes priorizam heróis em preparação ou feridos; chicote interrompe preparações, pesados investem e se blindam, elite se blinda, batedores podem acelerar grupos, chefe anuncia autorreparo. Blindagem de 5 s reduz dano recebido pela metade. Autorreparo recupera 12% do PV máximo depois de preparar. Ataques carregados/investidas têm potência ×1,5 e investida/chicote aplicam paralisia se atingem PV. O dano básico inimigo foi recalibrado: potência anterior ×0,8 arredondada. Os atributos base e fórmulas de dano dos heróis não mudam.
- Armadilha de Krystal permanece armada até 18 s e dispara uma vez, incluindo contra inimigo deslocado para o raio; Preparo e Campo de Força duram 5 s. Sentido de Perigo dura 3 s. Cúpula e Aura duram 4 s; as barreiras cessam no tempo ou ao consumir PV. Paralisia, telecinese, cúpula, furacão e outras manobras com controle duro interrompem preparações (chefes mantêm imunidade temporária após controle). Deathlock prende o alvo enquanto Vikki canaliza, impedindo-a de combar; interrupção solta o alvo. Retorno Temporal recupera somente dano dos últimos 4 s até o limite de potência. Resgate de Cory exige escolher o aliado e uma plataforma vazia, sem pagar implantação.
- Dano e controle são resolvidos somente ao final da preparação; o alcance é revalidado. Ataques básicos permanecem automáticos e cartas/fichas pausam a partida. O custo e o tempo de preparação aparecem nas fichas e cartas.

## Economia de recursos (3.3.0; substitui as regras de Iniciativa anteriores)

Iniciativa compartilhada: 0–100, começa com 20, entrada passiva de 0,5/s, implantação 20, retirada 10. Todas as manobras dos heróis consomem 1–3 pontos, por ID/estrela, independentemente de serem básicas ou manuais. Sem pontos suficientes não ocorre ataque; não há dívida de Iniciativa. A taxa passiva é uma reserva contra bloqueio total, não o principal motor econômico: Posturas frequentes geram 1–1,4 e as menos frequentes 2–6, conforme o gatilho. Só ações qualificadas geram bônus (bloqueio novo, barreira absorvendo dano, cura útil, proteção de aliado ameaçado, restauração útil de Magia, etc.). Recargas base das manobras anteriores multiplicadas por 0,72, arredondadas, mínimo de 2 s; a Velocidade continua modificando a recarga efetiva. Valores iniciais e custos são hipóteses de balanceamento, não garantia de equivalência entre manobras.

- Krystal: 40 balas por partida, sem recarga; Pistola e Inferner gastam uma por execução. Sem munição não pode iniciar essas manobras.
- Vikki e James: Shin de 0–30, inicia cheio e recupera 1/s inclusive na reserva; manobras específicas gastam Shin além de Iniciativa.
- Cory: teletransporte, inclusive sua esquiva passiva, gera sobrecarga se repetido dentro de 8 s; 8% dos PV máximos arredondados para cima, em dano direto. Yuina: mesma regra para vidência, incluindo Premonição; cura temporal não é vidência.
- Tenma: barreiras atribuídas ao criador, absorção por camadas; o dano excedente quando uma camada dele é destruída por golpe em aliado também atinge Tenma. Em si mesmo o dano não é duplicado.
- Matt: crítico que causa dano pode derrubar a espada da última manobra de espada usada, desabilitando a manobra associada. Selecione Matt, depois a espada no mapa: ele caminha até ela e volta (durante a busca não combate; controle pode atrasar ou interromper). A arma só volta a estar disponível ao concluir a volta. Não é recolhida automaticamente.
- Liz: 40 de Magia máxima e inicial, consumida por feitiços. Ritual é desbloqueado desde o início; canaliza por 6 s, restaura 2,5–4,5 Magia/s de acordo com as estrelas e pode ser acelerado por cliques (+2–3, intervalo mínimo 0,4 s). Não inicia com Magia cheia. Se houver interrupção, conserva as cargas já restauradas. O bônus de Postura exige restauração útil.

Estados: paralisia e pânico param e interrompem ações; pânico aumenta dano recebido em 25%; confusão reduz dano infligido em 35%; medo impede manobras ofensivas manuais, sem impedir básicos ou suporte. Inimigos têm janela de proteção contra controle repetido (1,5 s comuns, 3 s elites/construtos, 5 s chefes); deslocamento é reduzido em pesados, armadilhas terrestres não atingem voadores, sangramento reduz a recuperação do chefe. Inimigos também aplicam estados. Indicadores e descrições de custos mostram os recursos e a reação aos estados.

A suíte gakko-resources-v5 testa oito políticas com recursos, incluindo acionamento de Ritual e recuperação de espadas. A curva por segundo registra Iniciativa e heróis ativos. Não combinar amostras com v4 para inferência causal.

## Custo por estrela, estresse e Fôlego (3.4.0)

Custo de Iniciativa por uso = custo original de 1★ + 0,5 × (estrelas − 1). Aplica-se igualmente a ataques automáticos, manobras manuais e compartilhadas, sem modificar o custo de implantação ou retirada e sem vincular ao nível do herói. Cartas e fichas mostram o custo fracionário. A atualização conserva os efeitos de status da 3.3.0 até revisão específica.

Cory e Yuina: uso seguro inicia Estresse 1 por 8 s. Repetir antes do prazo passa a Estresse 2, causa 2% dos PV máximos (arredondamento para cima) e reinicia o prazo com 9 s. Novas repetições dobram o dano (4%, 8%, 16%, 32%, 64%...) e acrescentam 1 s. Após completar o descanso, o estresse volta a 0. Afeta usos manuais e passivos efetivamente resolvidos, incluindo Premonição; não impede deliberadamente o uso antes do prazo. O temporal de cura não é vidência. Indicador no mapa e na ficha mostra estresse/tempo e risco do próximo uso.

James: Fôlego (Energia/Poder, alvo próprio, canalizável, inicial 1★). Recupera 2/2,5/3/3,5/4 de Shin por segundo de progresso, durante 6 s, total 12/15/18/21/24, limitado ao Shin faltante. Recarga base 14/13/12/11/10 s e preparo de 0,4 s. Cada clique durante Fôlego adianta 0,6 s de progresso, com intervalo mínimo de 0,4 s; não existe bônus adicional de Shin por clique. A recuperação natural de Shin é suspensa apenas durante Fôlego para manter o total da técnica independente do tempo real de canalização. O restante dos recursos mantém as regras de 3.3.0.

## Esquiva, Bloqueio e dano contínuo (3.5.0)

Retenção continua limitando cada herói a quatro inimigos melee. Esquiva evita golpe e seus efeitos; se falhar, Bloqueio reduz o dano a um terço, sem diminuir a intensidade, duração ou chance de efeitos de um golpe que causar dano. Manobras podem ignorar cada teste separadamente. Barreira absorve dano depois dos testes. A cada sucesso de qualquer das duas defesas, ambas as chances são multiplicadas por 0,5, cumulativamente; restauram-se após 1 s sem sucesso. As fichas mostram chance atual e base. Não são adicionadas aos seis atributos base de 500 pontos.

| Herói | Esquiva | Bloqueio |
|---|---:|---:|
| Krystal | 15% | 10% |
| Liz | 10% | 5% |
| Vikki | 5% | 35% |
| Yuina | 30% | 8% |
| Tenma | 18% | 15% |
| Cory | 20% (+2 pontos percentuais por nível pelo Teletransporte) | 8% |
| Matt | 12% | 28% |
| James | 18% | 25% |

Zangões: batedor 3/0%, combate 2/5%, chicote 5/3%, atirador 5/0%, pesado 0/15%, jato 8/0%, elite 10/20%, chefe 3/25%.

Queimadura: 5% dos PV máximos por segundo; Impacto ×0,75; duração por manobra/estrela. Cúpula de Fogo: 3/3/4/4/5 s; Vikki's Cannon: 3/4/5/6/7 s. Canhão inimigo: 20% de chance, 3 s. Veneno: 1%, 1,5%, 2%, ... dos PV máximos a cada segundo; dura até purificação; reaplicações não restauram nem duplicam a progressão. Ambos continuam na reserva, não são ataques novos e não acionam defesas ou barreiras. Shuriken Envenenada (Yuina e Tenma) envenena ao conectar; Lâmina de elite tem 12% de chance. Cura Yin-Yang purifica ambos; outras manobras de purificação também. Danos fracionários são mantidos no motor.
