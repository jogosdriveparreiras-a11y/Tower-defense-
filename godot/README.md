# Gakko Chikara TD: Godot 4.8
Abra project.godot no editor Godot 4.8 stable e execute a cena principal (F6/F5). Use GL Compatibility para manter compatibilidade com Web. Os assets necessários estão dentro de assets/ deste projeto; as cópias na raiz são das versões históricas. O script prepare-godot-assets.py foi usado uma vez na migração, não é etapa do build.

- `core/data.gd`: elenco, manobras, adversários, ondas e regras declarativas.
- `core/engine.gd` e `core/rng.gd`: estado e simulação do combate.
- `ui/`: mapa, combate, ficha, cartas, áudio e interação.
- `tools/benchmark.gd`: oito estratégias testadas no próprio motor.
- `tools/test_engine.gd`: testes do motor.

Na raiz do repositório, `npm run test:godot` testa motor e cena. `GAKKO_LOCAL_BUILD=1 npm run build:godot` instala/usa editor e template Web oficial, testa e exporta para public/. Sirva public/ por HTTP (não file://). Na Vercel o mesmo build arquiva benchmark no Blob antes de publicar; não é necessário abrir o editor nem exportar manualmente. Desktop/Android podem ser configurados posteriormente, mas o preset atual é Web e a coleta central DRAGO depende da ponte Web.

Em 3.1.0 o jogo usa tempo de quadro, integração determinística de 200 ms e interpolação de renderização. O índice tick permanece apenas para compatibilidade do protocolo DRAGO. O laboratório atual usa tools/benchmark_realtime.gd; tools/benchmark.gd é fonte histórica da 3.0.0.
