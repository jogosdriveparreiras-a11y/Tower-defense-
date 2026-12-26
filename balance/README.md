# Balanceamento editável

[Planilha Google Sheets](https://docs.google.com/spreadsheets/d/19O_Ded-KnzzjLXNEeaqnyU36GbuDaZZhLTjkRPMOwtA/edit), na conta Jogos e RPG. São 43 manobras × cinco estrelas, 460 efeitos específicos, oito heróis, oito Zangões, Posturas, Aprimoramentos, estados, 75 regras, ondas e coordenadas. Os números reproduzem a 3.5.0.

A planilha é a entrada de design, o snapshot no Git é a cópia auditável usada em cada release. Nenhum acesso do navegador dos jogadores ao Drive é necessário.

## Nova implementação

1. Sempre consulte a planilha por conexão autenticada (metadados e todas as abas de dados); use os intervalos da cópia congelada com margem para detectar linhas novas. Salve os valores sem formatação em JSON com as chaves dos nomes das abas ou em resposta Sheets API `valueRanges`.
2. `npm run balance:sync -- --input /tmp/planilha.json` mostra quais grupos mudaram, sem escrever. A mesma chamada com `--apply` valida e atualiza `godot/core/data.gd`, os parâmetros selecionados do motor e o snapshot.
3. Opcionalmente, com OAuth Google Sheets read-only configurado em `GAKKO_SHEETS_TOKEN`, `npm run balance:pull` faz a mesma leitura diretamente da API; adicione `-- --apply` para aplicar. Token nunca deve aparecer em arquivos ou no Git. Não é necessário no fluxo via conector.
4. Revise as mudanças, descrições numéricas, teste, anexe nova versão ao manifesto DRAGO se houve qualquer mudança no jogo, compare as 800 simulações e publique. A versão 3.5.0 continua intacta até que os valores sejam efetivamente alterados.
5. Implementações que criem novos registros/campos atualizam o esquema, a planilha e o snapshot, sem substituir valores existentes que o autor editou. O importador rejeita IDs ausentes, repetidos ou desconhecidos; mover linhas preserva o vínculo pelo ID. A planilha não executa código.

`npm run balance:check` valida que todos os valores cobertos correspondem ao snapshot de release. Se `GAKKO_SHEETS_TOKEN` existir no build, checa também o online e falha em caso de divergência. Isso evita que o deploy importe valores silenciosamente e invalide o engineHash/histórico. O conector é o meio atualmente verificado de leitura online; não foi configurado um token permanente na Vercel.

A aba Regras expõe os valores do catálogo e seletores numéricos de regras ainda embutidas no motor, inclusive Confusão, Pânico, controle, Bloqueio e passivas. Fórmulas, estruturas, IDs e outras lógicas de comportamento continuam no código; modificar estrutura exige implementação. Descrições em texto devem ser reconciliadas ao mudar valores. 
