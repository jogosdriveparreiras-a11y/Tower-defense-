# Gakko Chikara TD 2.0.0

Adaptação dos personagens do RPG autoral. Atributos e valores são propostas para a escala do TD, não transcrições das fichas. Referências consultadas: fichas de Liz, Vikki, Yuina, Tenma, Cory, Matt e James, rituais de Liz, manobras de Vikki, espadas de Matt e histórico dos personagens (Krystal: adaptação tecnológica).

| Herói | Vida | ATQ | DEF | Alcance | Intervalo básico | Postura | Manobras iniciais | Desbloqueável |
|---|---:|---:|---:|---:|---:|---|---|---|
| Krystal | 190 | 15 | 4 | 26 | 2s | Precisão: acertos e dispositivos | Inferner; Armadilha tática | Cobertura de emergência |
| Liz | 145 | 21 | 2 | 32 | 3s | Ritual: acertos e rituais | Disparo Solar; Paralisia | Força de Hércules |
| Vikki | 325 | 25 | 9 | 12 | 2s | Proteção: dano recebido e contenção | Giant Swing; Cúpula de Fogo | Scorpion Deathlock |
| Yuina | 165 | 11 | 3 | 19 | 2s | Presságio: previsão de entradas e prevenção | Sentido de Perigo; Precognição | Retorno Temporal |
| Tenma | 210 | 17 | 5 | 25 | 2s | Controle: dano e controle | Telecinese; Campo de Força | Colapso Telecinético |
| Cory | 205 | 19 | 5 | 13 | 1s | Mobilidade: chutes e deslocamento | Fuzilar; Teletransporte Remoto | Resgate por Teletransporte |
| Matt | 245 | 32 | 6 | 13 | 2s | Disciplina: acertos e abates | Katana do Tio; Aniquiladora de Trevas | Devoradora de Vida |
| James | 275 | 23 | 7 | 17 | 2s | Heroísmo: bloqueio, dano e cura | Cisalhamento do Ar; Cura Yin-Yang | Aura Furacão |

Nível 1–5. A EXP individual é gerada pela Postura. As cartas oferecem melhoria de manobra, desbloqueio ou atributos, com limiares de 32, 50, 68 e 86 pontos. A ficha durante o jogo contém efeitos e alvos. Ataques básicos são automáticos; manobras exigem escolha de alvo pelo jogador. Cada implantação abre espera global de 30s, e cada herói morto tem retorno individual de 30s. Máximo de quatro inimigos corpo a corpo bloqueados por herói; excedentes prosseguem pela rota. Relógio avança durante a batalha e para nas cartas ou ficha. Sprites e retratos são interpretações visuais provisórias; seis personagens têm duas falas próprias em inglês com subtítulos em português, Yuina e Matt têm falas em texto.

Motor: game/engine.py. Interface: game/template.html e game/ui.js. Regenerar com python game/build_html.py. Testar com npm test e node tests/version-guard.js. Simulação: scripts/simulate-gakko.py; histórico anterior preservado.
