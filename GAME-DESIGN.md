# Gakko Chikara TD — 2.1.0

Os atributos/valores abaixo são adaptações para TD, não cópias dos números das fichas do RPG. As referências do Drive são Aventuras Gakko Chikara.docx (Zangões humanos armados, armadura e voo; Zangão de Chicote; Cruise), Resumo Gakko Aventuras.docx (Colmeias e organização tecnológica), Personagens.docx, fichas, rituais, manobras e espadas consultados na 2.0.0. As artes são interpretações visuais originais.

## Regra de combate

Cada tick = 1 s. Implantação a cada 30 s, retorno individual 30 s, até quatro inimigos melee bloqueados por herói. Seis pontos são centrados nos círculos da imagem; S7 e S8 são plataformas adicionais marcadas. O portrait e as manobras ficam no canto inferior direito ao selecionar o sprite; clicar no retrato pausa para abrir a ficha. Não pausa em outras abas. Ataques básicos são a primeira manobra e executam automaticamente; manobras manuais são selecionadas e têm alvo. A mesma definição de manobra pode ser básica em um personagem e manual em outro. Shuriken é o exemplo. Alertas de manobra pronta consideram somente as manuais, nunca o ataque básico.

Fórmula baseada no núcleo de dano de Pokémon (https://bulbapedia.bulbagarden.net/wiki/Damage_calculation), adaptada aos tipos, escalas e multiplicadores especificados. Nível L, potência P, A/D = Impacto/Armadura para Físico ou Poder/Escudo para Energia/Místico:

    base = floor(floor((floor(2*L/5)+2)*P*A/D)/50)+2
    dano = max(1, floor(base*área*crítico*aleatório*afinidade*eficácia*passiva))

Área: 0,75 se mais de um alvo; crítico: 1,5, chance 1/24; aleatório: inteiro uniforme 85 a 100 dividido por 100. Afinidade 1,25 quando tipo da manobra = atacante; eficácia 1,5 na vantagem (Físico > Místico > Energia > Físico), 0,5 na desvantagem, 1 no mesmo tipo. Nenhum tipo imune. Barreiras temporárias absorvem dano após os modificadores, distintas do atributo Escudo. Dano e cura partem de valores inteiros. Efeitos de suporte têm valores fixos por grau de manobra, não usam fórmula de dano. Recarga = max(1, ceil(recarga base * 100 / Velocidade)). Tempo entre ataques básicos segue a mesma fórmula.

Níveis 5–9 (5 inicial); EXP individual via Postura. Cada nível +5 PV máximos com cura 5, +2 Impacto/Poder, +1 Armadura/Escudo, +3 Velocidade; escolher entre cartas de manobra (desbloqueio/aprimoramento), Vitalidade (+12 PV e +2 Armadura/Escudo) ou Potência (+5 Impacto/Poder). Grau 1–5 de manobras: +24% potência por grau adicional, +1 s de duração por grau. Básico pode ser aprimorado por carta, sem virar manual.

| Herói | Tipo | PV | Nv. | Impacto | Armadura | Poder | Escudo | Velocidade | Básico | Postura |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| Krystal | Físico | 66 | 5 | 33 | 25 | 18 | 22 | 110 | Disparo de pistola | Precisão |
| Liz | Místico | 54 | 5 | 15 | 18 | 42 | 32 | 90 | Flecha solar | Ritual |
| Vikki | Energia | 94 | 5 | 40 | 38 | 35 | 30 | 85 | Soco de luta livre | Proteção |
| Yuina | Energia | 58 | 5 | 24 | 20 | 29 | 32 | 125 | Arremessar Shuriken | Presságio |
| Tenma | Energia | 70 | 5 | 26 | 28 | 40 | 35 | 100 | Impulso telecinético | Controle |
| Cory | Energia | 68 | 5 | 34 | 25 | 33 | 26 | 145 | Chute Taekwondo | Mobilidade |
| Matt | Físico | 80 | 5 | 46 | 33 | 31 | 25 | 100 | Corte de espada | Disciplina |
| James | Energia | 88 | 5 | 37 | 34 | 37 | 33 | 105 | Palma do vento | Heroísmo |

Manobras completas, tipos, alvos, recargas/alcances e passivas são descritos pelas tabelas compartilhadas SKILLS, HEROES e PASSIVES em game/engine.py e apresentados no jogo (inclusive as bloqueadas). Não confundir aprimoramento (passiva) com carta de aprimoramento de manobra.

Zangões: batedor, combate, chicote, atirador, pesado, a jato, elite com blindagem adaptativa (metade do dano a cada 8s), chefe com suit autorreparável (5% PV a cada 10s, imune a recuo, atordoamento limitado a 3s com 5s de imunidade subsequente). O lore não classifica todos esses modelos exatos; são adaptações a partir das armaduras, equipamento e tecnologia da Colmeia. Sprites correspondentes são originais e não representações canônicas.

Assets: atlas de heróis existente; assets/zangoes.webp e 4 efeitos sonoros curtos (slash, impact, energy, mystic), gerados para o jogo. Os eventos de dano são gerados pelo motor e permitem animar o atacante, o efeito no alvo e o valor de dano. Efeitos e vozes desligáveis independentemente.

Regenerar index.html e frost.html com python game/build_html.py. Testar npm test e node tests/version-guard.js. Benchmark gakko-bench-v2 fixo, 8 estratégias × 100 sementes, grava versão e observação; versões anteriores permanecem imutáveis.
