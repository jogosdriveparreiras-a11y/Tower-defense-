# FrostGuard TD — versionamento DRAGO obrigatório

O jogo é mantido em index.html e frost.html (idênticos); preserve o motor e a interface em ambos. Toda alteração no jogo, regras, mapa, UI ou protocolo de telemetria deve acrescentar uma entrada a RELEASES em lib/drago-version.js **antes** de publicar/commit. Use versão exclusiva, data ISO, nota objetiva em português explicando o que mudou (valores anteriores/novos quando aplicáveis), protocolo e SHA-256 do texto Python entre as tags script type="text/python" id="game-engine". Não sobrescreva versões nem notas antigas. Execute node tests/version-guard.js para ver o hash esperado e npm test.

A nova versão deve ser isolada na telemetria, mesmo quando a mudança for apenas visual. O backend aceita registros atrasados de versões cadastradas; nunca reatribua registros antigos à nova versão. Se alterar a definição das métricas, implemente e preserve calculadores específicos por protocolo, sem recalcular versões antigas silenciosamente; documente a mudança. A versão inicial e o protocolo drago-frost-1 estão documentados em DRAGO.md.

Não introduza identificadores pessoais, IPs armazenados, rastreamento de dispositivos ou coleta fora do jogo; mantenha aviso e opção de não enviar. Não use dados sintéticos em produção ou misture com partidas reais. Não publique tokens no repositório.
