# DRAGO no FrostGuard TD

Instrumentação da tese DRAGO (capítulo 7, revisão consultada em 24/12/2026): 16 dimensões, não o antigo conjunto de 11. Indicação transparente e discreta de coleta, com opção de não transmitir. Nenhum identificador de jogador estável é gerado. O identificador aleatório é exclusivo da run, usado para deduplicação de checkpoints, não para identificar pessoas. A API não guarda IP, nome, conta, hardware, localização nem user-agent; o provedor de hospedagem pode manter logs operacionais próprios. Não há mecanismo de autenticação de jogador; registros observacionais de cliente público podem ser manipulados. Não usar agregados como resultados científicos validados sem verificar qualidade, amostragem e protocolo de pesquisa.

## Persistência e versão

O jogo continua compatível com GitHub Pages; o endpoint central é uma função Vercel ligada ao Git, com Vercel Blob privado. O navegador usa localStorage como fila persistente e contingência. A coleta ocorre em todos os ticks do motor, mesmo no avanço em lote. A cada primeira onda, troca de onda, 60 ticks, término e periodicamente a cada 15 segundos, envia snapshot versionado. Cada checkpoint possui chave imutavelmente ordenada por run e revisão; o painel agrega somente o maior número de revisão de cada run. Reset explícito durante a run é abandono; o último checkpoint sem informação terminal permanece incompleto, inclusive quando há fechamento do navegador. Não confundir com derrota. Não há resgate da partida em andamento (apenas da telemetria). Registros locais pendentes sincronizam ao reconectar. Se a persistência local do navegador for bloqueada ou exceder a quota, o envio global ainda pode funcionar enquanto a página estiver aberta; a interface informa a limitação.

lib/drago-version.js é um registro append-only. A nota de alteração fica em cada snapshot e na tela. O hash do motor é verificado pelo cliente; se divergir, não se grava uma partida com versão incorreta. Testes no Git verificam versão, hash e duplicatas. Não havia dados históricos retroativos antes da instrumentação. Para futuras alterações, seguir AGENTS.md.

## Protocolo drago-frost-1

Unidade: run; granularidade: tick de combate; menus, espera de jogador e tempo de máquina excluídos. Observações de t=0 a t=T, inclusive. O vetor por tick é [tick, vidas, disponibilidade, ameaça, a]. Vantagem experimental observável (não probabilidade): a=(vidas/20)*disponibilidade−ameaça. Disponibilidade = soma de HP atual dos heróis vivos posicionados / soma do HP máximo dos heróis comprometidos (posicionados desde o início ou posteriormente); herói retirado/morto não entrega disponibilidade até retornar. Ameaça = soma do custo de fuga ponderado pela fração de HP dos invasores vivos e custo integral de todos os ainda agendados, dividida pelo custo de fuga total inicial da campanha. A saída por abate ou fuga reduz a ameaça; fugas também penalizam vidas. Essa função privilegia progresso acumulado e é experimental; não confundir com previsão ou validar automaticamente como constructo. Parâmetros declarados antes da coleta: ε=0,05 (sensibilidade 0,025/0,05/0,10), θD=0,25, VD α=5%, n mínimo=20, grade 0,05..1,00. Reversão = liderança válida oposta em tick posterior; VD separado para defensor e desafio. Correção e Resiliência na perspectiva dos defensores. Drama usa apenas vitórias dos defensores. Incerteza omite neutros da sequência de líderes e usa transições elegíveis; Permanência usa intervalos [t,t+1) e neutro interrompe sequência; Momentum é ponderado pela variação absoluta; MD é primeiro tick de liderança do vencedor sem liderança oposta posterior. Duração é mediana e quartis (interpolação linear), apenas finais regulares. Trajetórias incompletas/abandono não entram nas medidas de trajetória para evitar censura; são preservadas na Conclusividade. Traço acima de 6000 amostras permanece com marca explícita de truncamento, fora dos cálculos de trajetória.

Estratégia operacional: composição inicial (conjunto ordenado de heróis colocados), inferida da configuração escolhida/aceita, não equivale a política integral; captura também slots, prioridades/alvos por onda, mudanças de posicionamento, escolhas e ofertas de cartas. Equilíbrio compara DP amostral de taxas regulares por composição, mostra denominadores; Adoção usa exposições por composição em todas as runs. Não há atribuição experimental nem controle por habilidade/seed. Entropia usa correlação ponto-bisserial absoluta entre número de novas habilidades na **primeira oferta** e sucesso regular; sem variabilidade/pares válidos, N/A. Não usar seed como variável aleatória causal. Intransitividade (não há matchup entre estratégias), Vantagem Inicial (não há alternância de iniciador) e Efeito do Jogador (sem identidade estável) são N/A. Timeout e empate não existem nas regras atuais: componentes N/A. O painel expõe suporte, distribuição de resultados, comparação de versões e export JSON de resumos.

## Operação

A API pública aceita jogos anônimos oriundos dos domínios do jogo; CORS e validação estrutural não são autenticação forte. As trajetórias brutas ficam em armazenamento privado. O painel/GET disponibiliza apenas agregados. Por segurança operacional, a consulta síncrona não tenta agregar mais de 2.000 runs: acima disso retorna erro explícito sem excluir os registros; migrar para agregação incremental/banco relacional antes desse crescimento. A persistência Blob e a consulta dependem das cotas do plano de hospedagem; os registros não expiram automaticamente. Não confundir dados locais com globais.


## Laboratório sintético (desde 1.1.0)

O build executa o próprio GameEngine Python com oito agentes: formação parcial de referência, aleatório, ocupação total, foco em dano explosivo, dano sustentado, controle, heurística e lookahead. Cada política usa exatamente as mesmas sementes do motor (1 a 100). O aleatório tem gerador separado do motor. Limite computacional de 2.500 ticks: se atingido, censura como incompleto, nunca derrota/timeout. O painel separa Reais, Simulações e Neste navegador; QA técnica também é excluída das reais. Adoção humana não se aplica a políticas atribuídas.

A Vercel Blob privada conserva resumo e trajetórias completas gzip por versão em drago/lab/frost-bench-v1/, com hashes do motor, da suíte e dos registros. O histórico não é sobrescrito se já foi validado. O build falha se uma release anterior de motor diferente não estiver arquivada. O GitHub Actions gera backup do mesmo protocolo na atualização de main. Cada relatório tem resultados por política, matriz emparelhada de sementes e dimensões; é possível baixar o bruto pelo painel. Não inferir representatividade humana de simulações.

A fila local preserva checkpoints até confirmação de revisão e fonte; falhas em um registro não impedem envio dos demais. O painel exibe pendências e mensagens de erro. Não há controle de envio dentro da partida. O registro automático é descrito no próprio painel Balanceamento.


## Gakko Chikara TD (2.0.0)

O motor foi substituído, com implantação escalonada (30 ticks, um tick por segundo), reposição após morte, oito personagens e manobras manuais. O protocolo drago-gakko-2 preserva as equações experimentais anteriores e registra também os usos de manobra (tick, personagem, manobra e alvo); não se deve tratar as duas versões como um experimento que alterou só um parâmetro. A suíte gakko-bench-v2 executa 800 partidas (oito políticas e 100 sementes fixas) do novo motor, com pausa lógica resolvida pela política ao escolher cartas. Os resultados das duas suítes permanecem separados, incluindo o histórico bruto de FrostGuard. A diferença de dificuldade não isola o efeito de qualquer mecânica. Consulte GAME-DESIGN.md para as regras e os atributos propostos.

## Gakko 2.1.0
A escala de PV/atributos e níveis, dano tipado, passivas, heróis, inimigos e coordenadas foram modificados; as equações e proxies do protocolo drago-gakko-2 e a suíte gakko-bench-v2 permanecem fixos. As mesmas sementes/políticas avaliam as regras efetivamente publicadas. Ataques básicos automáticos não contam como casts manuais. Shuriken pode ser manual (Tenma); o validador admite esta nova manobra na nova versão sem alterar o histórico anterior. Não interpretar a diferença entre duas releases como efeito causal isolado de um parâmetro.

## Gakko 2.2.0

Sem alteração do protocolo drago-gakko-2, da função experimental de vantagem/traço ou da suíte gakko-bench-v2. Alterações nas regras: tipo independente da categoria de dano; 500 pontos base por herói, níveis 5–12 sem crescimento permanente dos atributos; estrelas independentes de manobras; oito passivas e novas técnicas adaptadas do RPG. A disponibilidade usa PV máximos efetivos da mesma forma que o motor, inclusive bônus temporário de Proteção. A whitelist de manobras aceita voodoo, cannon e drake na 2.2.0, não nas versões anteriores. O build exige histórico e arquiva bruto e resumo do novo torneio antes da publicação.

Resultado local da suíte completa (sementes 1–100): 668 vitórias, 132 derrotas, 0 censuradas (83,5%). Vitórias por agente: básico 0/100, aleatório 98/100, dano direto 73/100, proteção/recuperação 100/100, controle 100/100, mobilidade 99/100, equilíbrio tático 98/100, antecipação 100/100. Dados sintéticos, não inferência sobre habilidade de jogadores humanos.

## Gakko 2.2.1

Correção de texto do Elenco, sem alteração de regras ou função DRAGO. O motor e as políticas são idênticos aos da 2.2.0; as simulações são executadas novamente e arquivadas como release própria, sem combinar as duas amostras.

## Godot 3.0.0

A fonte de combate é GDScript em godot/core, compartilhada com o laboratório headless. O protocolo drago-gakko-2 e a suíte gakko-bench-v2 continuam os mesmos; o hash identifica o novo motor. A portabilidade foi verificada com as mesmas 8 políticas × 100 sementes das versões Python 2.2.1 e Godot 3.0.0, comparando resultado, composição de combate, ticks, trajetória por tick, ações, ondas, ofertas/escolhas de cartas e usos de manobra (tolerância absoluta de 1e-8 em valores numéricos). As 800 partidas coincidiram: 668 sucessos e 132 falhas. Consulte godot-parity-3.0.0.json. Esta é verificação de equivalência computacional da amostra, não validação científica das dimensões ou equivalência de experiência visual.

A Web usa WASM/PCK produzidos pelo Godot, sem Python no jogo novo. A ponte JavaScript encaminha os snapshots ao cliente DRAGO, preservando a fila local e a API/Blob existentes. O manifesto de exportação associa versão, hash do motor e SHA-256 do PCK verificado pelo navegador. O jogo antigo é servido em /legacy-2.2.1/ com registro de versão congelado. O painel continua separando resultados reais, sintéticos e QA, com comparações por versão. Exportações nativas de desktop/Android não foram publicadas e a telemetria central desta versão é Web.

## Tempo real (3.1.0)

O relógio de combate avança pelo delta de quadro, em segundos. A integração física determinística usa resolução de 200 ms; o desenho interpola os inimigos em cada quadro. Recargas são base × 100 / Velocidade, mínimo de 1 s, sem arredondamento para segundos inteiros. A defesa, dano, deslocamento, controle, sangramento, implantação e retorno usam tempo decorrido. O dano periódico e o teste de Autocontrole conservam cadência de uma vez por segundo. Fichas e cartas suspendem o relógio; não se recupera tempo de pausa.

As métricas do protocolo drago-gakko-2 continuam com amostragem uniforme a cada segundo de combate (tick é apenas índice da amostra); o final fracionário utiliza a amostra terminal seguinte. O campo adicional elapsedSeconds mantém a duração real da execução. Eventos DRAGO existentes continuam indexados pelo segundo corrente. As mesmas oito políticas e sementes são aplicadas em uma nova suíte gakko-realtime-v3, separada de gakko-bench-v2 porque a alteração do relógio e da resolução de recarga muda o comportamento do combate. Não recalcular nem reclassificar arquivos históricos. Animações e projéteis são visuais: não acrescentam atraso artificial de dano ao motor.

## Política de simulações a partir de 3.1.4

Por decisão do autor, alterações exclusivamente visuais não executam novos testes de jogo nem 800 partidas sintéticas. O manifesto mantém uma versão exclusiva e define `benchmarkReference` para uma versão anterior realmente simulada, com mesmo motor, protocolo e suíte. A referência não é uma nova amostra, não duplica partidas e não é reatribuída à versão visual. O painel informa essa distinção; os registros observacionais continuam separados por versão. Nas mudanças relevantes de regras, motor, protocolo ou políticas, a versão não declara essa referência e executa a suíte de testes e o novo lote de 800 partidas, com arquivos brutos e resumo persistidos antes da publicação. O backup local passa a arquivar apenas o lote da release atual quando aplicável. Os arquivos antigos permanecem imutáveis.


## Iniciativa (3.2.0)

A suíte **gakko-initiative-v4** usa o motor Godot e as mesmas sementes 1–100, oito políticas fixas, decisões a cada 0,4 s. Comparar dentro da suíte: básicos sem poupança, aleatório, gasto imediato, proteção reativa, interrupção/fluxo, rotação/resgate, reserva e antecipação. Gasto imediato e antecipação usam a mesma ordem inicial de heróis; posicionamento, cartas e escolhas ainda diferem, portanto a comparação não isola uma única variável. Suítes anteriores preservadas byte a byte; seu resultado não é diretamente pareado para inferência causal com v4.

O protocolo drago-gakko-2 e suas fórmulas de vantagem permanecem; a derrota por elenco esgotado pode ocorrer com vidas positivas. O registro novo contém motivo de derrota (base ou roster), contadores de Iniciativa efetivamente gerada, parte proveniente das Posturas, gastos em básicos, manobras, implantação e retirada, interrupções causadas por combate de heróis e inimigos, perda de alvos, mortes, retiradas e ativação de armadilhas. Tentativas manuais contam no início da preparação, inclusive se falharem. O painel sintético exibe médias por agente e os dados brutos permanecem arquivados. Não há identificação pessoal. O limite de duração de 2500 s é censura do laboratório, não regra de timeout do jogo.

## Recursos específicos (3.3.0)

Nova suíte **gakko-resources-v5**, 8 políticas × 100 sementes, com decisões a cada 0,4 s e gestão dos recursos individuais, Ritual e recuperação de espada. As suítes anteriores e o cálculo das 11 dimensões permanecem sem alteração. Resultados anteriores não são reatribuídos; a comparação entre versões não isola o efeito de uma mudança, pois as políticas também foram adaptadas.

Campos complementares: `initiativeTrace` contém [segundo de amostra, Iniciativa com uma casa decimal, número de heróis ativos]; contadores de munição/Shin/Magia gastos, Magia restaurada, cliques em Ritual, dano por sobrecarga e retorno de barreira, espadas perdidas e recuperadas, estados aplicados e Iniciativa desperdiçada no teto. As curvas resumem observações em intervalos de 30 s, até 1200 s; partidas já encerradas não entram nas médias/medianas posteriores. Isso gera possível viés de sobrevivência; o número de observações deve acompanhar a curva. A telemetria anterior é aceita sem esses campos quando corresponde a versões anteriores. Não há mudança de identificação dos participantes.

## Estrelas, estresse e Fôlego (3.4.0)

A suíte `gakko-stress-v6` mantém as oito estratégias e sementes; adapta escolhas e ações à recuperação fixa de Shin, estresse cumulativo e custo por estrela. Sem alteração das 11 dimensões. Adiciona contadores `breath_taps`, `breath_shin` (Shin efetivamente restaurado por Fôlego), `strain_events` (repetições que causam dano) e `max_stress` (máximo atingido por Cory ou Yuina na run). Os resultados de v5 permanecem separados. As comparações entre suítes são descritivas, pois políticas e regras mudaram.

## Defesas e dano contínuo (3.5.0)

Suíte `gakko-defense-v7`, oito políticas × 100 sementes. Registra as esquivas/bloqueios dos heróis e inimigos, os PV evitados por bloqueios, o pico de defesas consecutivas, aplicações e dano de Queimadura e Veneno em cada lado. As políticas táticas passam a valorizar alvos ainda não envenenados e com tempo de percurso, purificação de estados e manobras que ignoram as defesas. Protocolo DRAGO inalterado. Comparações entre suítes não isolam o efeito das regras.
