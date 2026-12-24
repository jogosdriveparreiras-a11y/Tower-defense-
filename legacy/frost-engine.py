
import json
import math
import random
import copy

MAP_W = 100.0
MAP_H = 75.0

TARGET_RULES_ENEMY = [
    ("MAIS_AVANCADO", "Inimigo mais avançado"),
    ("MENOS_AVANCADO", "Inimigo menos avançado"),
    ("MAIS_LONGE_HEROI", "Mais longe do herói (no alcance)"),
    ("MAIS_PERTO_HEROI", "Mais perto do herói"),
    ("MENOR_HP", "Inimigo com menor HP"),
    ("MAIOR_HP", "Inimigo com maior HP"),
    ("COM_STATUS", "Preferir com status ativo"),
]

TARGET_RULES_ALLY = [
    ("ALIADO_MENOR_HP_PCT", "Aliado com menor % de HP"),
    ("ALIADO_MENOR_HP", "Aliado com menor HP absoluto"),
    ("ALIADO_MAIS_FERIDO", "Aliado mais ferido (HP faltante)"),
    ("SI_MESMO", "Si mesmo"),
]

MAP1_DATA = {
    "id": "mapa1",
    "nome": "Clarefrio — Posto da Cabana",
    "largura": MAP_W,
    "altura": MAP_H,
    "entradas": {
        "oeste": [0.0, 40.5],
        "norte": [48.0, 75.0],
    },
    "saida": [100.0, 44.6],
    "slots": [
        {"id": "S1", "x": 19.5, "y": 32.3},
        {"id": "S2", "x": 34.5, "y": 34.5},
        {"id": "S3", "x": 36.0, "y": 49.9},
        {"id": "S4", "x": 62.5, "y": 26.6},
        {"id": "S5", "x": 85.5, "y": 38.3},
        {"id": "S6", "x": 82.5, "y": 25.1},
    ],
    "rotas": {
        "oeste": [
            [0.0, 40.5], [9.0, 36.8], [18.0, 38.5], [27.5, 38.3],
            [27.5, 30.8], [35.5, 27.8], [44.0, 29.3], [49.5, 21.8],
            [62.5, 19.5], [73.0, 24.8], [76.5, 36.0], [77.0, 44.6],
            [88.0, 45.0], [100.0, 44.6]
        ],
        "norte": [
            [48.0, 75.0], [43.5, 65.5], [38.0, 58.5], [44.0, 51.0],
            [48.0, 48.0], [53.5, 53.3], [62.5, 54.0], [72.0, 51.0],
            [77.0, 44.6], [88.0, 45.0], [100.0, 44.6]
        ],
    },
}

MANEUVER_TEMPLATES = {
    # --- Bastião (Tanque) ---
    "golpe_escudo": {
        "id": "golpe_escudo", "nome": "Golpe de Escudo", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_PERTO_HEROI",
        "alcance": 13.0, "aoe": 0.0, "dano": 15, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.0, "cd_max": 0, "custo_recurso": 0, "custo_hp": 0,
        "status": {"tipo": "LENTIDAO", "turnos": 2, "valor": 0.25},
        "desc": "Ataque curto que reduz velocidade do inimigo (25%, 2t)."
    },
    "egide_sagrada": {
        "id": "egide_sagrada", "nome": "Égide Sagrada", "tipo": "buff",
        "alvo_tipo": "aliado", "regra_alvo": "SI_MESMO",
        "alcance": 18.0, "aoe": 0.0, "dano": 0, "cura": 28, "escudo": 40,
        "ignora_armadura": 0.0, "cd_max": 8, "custo_recurso": 35, "custo_hp": 0,
        "provocar_turnos": 5,
        "desc": "Escudo +40, cura +28 e provoca inimigos no alcance 18."
    },
    "martelo_juizo": {
        "id": "martelo_juizo", "nome": "Martelo do Juízo", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIOR_HP",
        "alcance": 16.0, "aoe": 6.0, "dano": 28, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.25, "cd_max": 9, "custo_recurso": 45, "custo_hp": 0,
        "status": {"tipo": "ATORDOADO", "turnos": 2, "valor": 1.0},
        "desc": "Impacto em área que atordoa por 2 ticks."
    },
    "sacrificio_martir": {
        "id": "sacrificio_martir", "nome": "Sacrifício do Mártir", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_PERTO_HEROI",
        "alcance": 16.0, "aoe": 9.0, "dano": 38, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.5, "cd_max": 7, "custo_recurso": 0, "custo_hp": 18,
        "ganha_recurso": 25,
        "status": {"tipo": "ATORDOADO", "turnos": 1, "valor": 1.0},
        "desc": "Custa 18 HP! Dano alto em área, atordoa 1t e gera +25 Fúria."
    },

    # --- Líria (Healer) ---
    "prece_restauradora": {
        "id": "prece_restauradora", "nome": "Prece Restauradora", "tipo": "cura",
        "alvo_tipo": "aliado", "regra_alvo": "ALIADO_MENOR_HP_PCT",
        "alcance": 28.0, "aoe": 0.0, "dano": 0, "cura": 32, "escudo": 0,
        "ignora_armadura": 0.0, "cd_max": 1, "custo_recurso": 12, "custo_hp": 0,
        "desc": "Cura o aliado mais ferido no alcance cartesiano 28."
    },
    "luz_solar": {
        "id": "luz_solar", "nome": "Raio Solar", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 24.0, "aoe": 0.0, "dano": 11, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.2, "cd_max": 0, "custo_recurso": 0, "custo_hp": 0,
        "desc": "Ataque básico sagrado quando ninguém precisa de cura."
    },
    "bencao_vigor": {
        "id": "bencao_vigor", "nome": "Bênção de Vigor", "tipo": "cura",
        "alvo_tipo": "aliado", "regra_alvo": "ALIADO_MENOR_HP_PCT",
        "alcance": 30.0, "aoe": 18.0, "dano": 0, "cura": 26, "escudo": 22,
        "ignora_armadura": 0.0, "cd_max": 8, "custo_recurso": 36, "custo_hp": 0,
        "limpa_debuff": True,
        "desc": "Cura + Escudo em grupo (raio 18) e remove veneno/lentidão."
    },
    "purificacao_arcana": {
        "id": "purificacao_arcana", "nome": "Purificação Radiante", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "COM_STATUS",
        "alcance": 26.0, "aoe": 7.0, "dano": 24, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.4, "cd_max": 6, "custo_recurso": 28, "custo_hp": 0,
        "desc": "Explosão sagrada em área que ignora 40% da armadura."
    },

    # --- Kael (Arqueiro) ---
    "flecha_precisa": {
        "id": "flecha_precisa", "nome": "Flecha Precisa", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 28.0, "aoe": 0.0, "dano": 17, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.0, "cd_max": 0, "custo_recurso": 0, "custo_hp": 0,
        "desc": "Disparo rápido de longo alcance cartesiano (28)."
    },
    "tiro_perfurante": {
        "id": "tiro_perfurante", "nome": "Tiro Perfurante", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIOR_HP",
        "alcance": 32.0, "aoe": 0.0, "dano": 38, "cura": 0, "escudo": 0,
        "ignora_armadura": 1.0, "cd_max": 5, "custo_recurso": 28, "custo_hp": 0,
        "desc": "Ignora 100% da armadura inimiga. Ótimo vs Brutos/Chefe."
    },
    "chuva_flechas": {
        "id": "chuva_flechas", "nome": "Chuva de Flechas", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 30.0, "aoe": 9.0, "dano": 26, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.15, "cd_max": 8, "custo_recurso": 40, "custo_hp": 0,
        "desc": "Rajada em área (raio 9) no alvo selecionado."
    },
    "flecha_gelo": {
        "id": "flecha_gelo", "nome": "Flecha Imobilizadora", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_LONGE_HEROI",
        "alcance": 32.0, "aoe": 0.0, "dano": 20, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.0, "cd_max": 6, "custo_recurso": 22, "custo_hp": 0,
        "status": {"tipo": "LENTIDAO", "turnos": 4, "valor": 0.45},
        "desc": "Aplica Lentidão forte (45%, 4t) para segurar invasores."
    },

    # --- Ignis (Piromante) ---
    "centelha": {
        "id": "centelha", "nome": "Centelha Ígnea", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 24.0, "aoe": 0.0, "dano": 13, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.25, "cd_max": 0, "custo_recurso": 0, "custo_hp": 0,
        "status": {"tipo": "QUEIMADURA", "turnos": 3, "valor": 4.0},
        "desc": "Aplica Queimadura (4 dmg/t por 3t)."
    },
    "bola_de_fogo": {
        "id": "bola_de_fogo", "nome": "Bola de Fogo", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIOR_HP",
        "alcance": 26.0, "aoe": 8.0, "dano": 29, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.3, "cd_max": 7, "custo_recurso": 38, "custo_hp": 0,
        "status": {"tipo": "QUEIMADURA", "turnos": 4, "valor": 6.0},
        "desc": "Explosão de fogo (raio 8) com Queimadura (6/t por 4t)."
    },
    "muro_cinzas": {
        "id": "muro_cinzas", "nome": "Muro de Cinzas", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 25.0, "aoe": 10.0, "dano": 16, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.2, "cd_max": 6, "custo_recurso": 26, "custo_hp": 0,
        "status": {"tipo": "LENTIDAO", "turnos": 3, "valor": 0.35},
        "desc": "Área ampla (raio 10) que desacelera inimigos (35%, 3t)."
    },
    "erupcao_solar": {
        "id": "erupcao_solar", "nome": "Erupção Solar", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "COM_STATUS",
        "alcance": 28.0, "aoe": 7.5, "dano": 44, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.5, "cd_max": 9, "custo_recurso": 50, "custo_hp": 0,
        "status": {"tipo": "QUEIMADURA", "turnos": 5, "valor": 8.0},
        "desc": "Dano massivo + Queimadura severa (8/t por 5t)."
    },

    # --- Nyx (Ladina) ---
    "adaga_toxica": {
        "id": "adaga_toxica", "nome": "Adaga Tóxica", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_PERTO_HEROI",
        "alcance": 18.0, "aoe": 0.0, "dano": 12, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.15, "cd_max": 0, "custo_recurso": 0, "custo_hp": 0,
        "status": {"tipo": "VENENO", "turnos": 4, "valor": 5.0},
        "desc": "Lança adaga com Veneno (5 dmg/t por 4t)."
    },
    "execucao_sombria": {
        "id": "execucao_sombria", "nome": "Execução Sombria", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MENOR_HP",
        "alcance": 20.0, "aoe": 0.0, "dano": 42, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.5, "cd_max": 6, "custo_recurso": 40, "custo_hp": 0,
        "bonus_execucao": True,
        "desc": "+45% dano contra inimigos com menos de 50% de HP."
    },
    "dardo_paralisante": {
        "id": "dardo_paralisante", "nome": "Dardo Paralisante", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 22.0, "aoe": 0.0, "dano": 16, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.2, "cd_max": 7, "custo_recurso": 30, "custo_hp": 0,
        "status": {"tipo": "ATORDOADO", "turnos": 2, "valor": 1.0},
        "desc": "Paralisa o alvo por 2 ticks."
    },
    "bomba_fumaca": {
        "id": "bomba_fumaca", "nome": "Bomba de Fumaça", "tipo": "buff",
        "alvo_tipo": "aliado", "regra_alvo": "SI_MESMO",
        "alcance": 15.0, "aoe": 0.0, "dano": 0, "cura": 10, "escudo": 32,
        "ignora_armadura": 0.0, "cd_max": 7, "custo_recurso": 28, "custo_hp": 0,
        "desc": "Concede +32 escudo e +10 HP ao herói."
    },

    # --- Thorin (Artilheiro) ---
    "morteiro_leve": {
        "id": "morteiro_leve", "nome": "Morteiro Leve", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 30.0, "aoe": 6.0, "dano": 20, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.0, "cd_max": 0, "custo_recurso": 0, "custo_hp": 0,
        "desc": "Disparo em área (raio 6) de grande alcance."
    },
    "canhao_trovao": {
        "id": "canhao_trovao", "nome": "Canhão Trovão", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIOR_HP",
        "alcance": 32.0, "aoe": 8.0, "dano": 44, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.5, "cd_max": 8, "custo_recurso": 34, "custo_hp": 0,
        "status": {"tipo": "ATORDOADO", "turnos": 2, "valor": 1.0},
        "desc": "Bala pesada: ignora 50% armadura e atordoa em área."
    },
    "mina_criogenica": {
        "id": "mina_criogenica", "nome": "Mina Criogênica", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_AVANCADO",
        "alcance": 28.0, "aoe": 9.5, "dano": 18, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.2, "cd_max": 6, "custo_recurso": 22, "custo_hp": 0,
        "status": {"tipo": "LENTIDAO", "turnos": 4, "valor": 0.5},
        "desc": "Congela a área (raio 9.5): 50% Lentidão por 4t."
    },
    "salva_metralha": {
        "id": "salva_metralha", "nome": "Salva de Metralha", "tipo": "ataque",
        "alvo_tipo": "inimigo", "regra_alvo": "MAIS_PERTO_HEROI",
        "alcance": 22.0, "aoe": 6.5, "dano": 30, "cura": 0, "escudo": 0,
        "ignora_armadura": 0.65, "cd_max": 5, "custo_recurso": 20, "custo_hp": 0,
        "desc": "Rajada curta que ignora 65% da armadura."
    },
}

HERO_DEFS = {
    "bastiao": {
        "id": "bastiao", "nome": "Bastião", "classe": "Tanque", "cor": "#eab308", "sigla": "BA",
        "hp_max": 240, "armadura": 6, "cd_heroi": 2, "tempo_respawn": 15,
        "recurso_nome": "Fúria", "recurso_max": 100, "recurso_regen": 3, "recurso_ao_apanhar": 10,
        "exp_pesos": {
            "ataque": 1.0, "dano_sofrido": 0.55, "abate": 4.0, "cura": 1.0,
            "status_aplicado": 3.0, "status_sofrido": 5.0, "turno_em_combate": 2.5
        },
        "iniciais": ["egide_sagrada", "golpe_escudo"],
        "pool": ["martelo_juizo", "sacrificio_martir"],
    },
    "liria": {
        "id": "liria", "nome": "Líria", "classe": "Healer", "cor": "#34d399", "sigla": "LI",
        "hp_max": 120, "armadura": 2, "cd_heroi": 2, "tempo_respawn": 13,
        "recurso_nome": "Mana", "recurso_max": 100, "recurso_regen": 9, "recurso_ao_apanhar": 0,
        "exp_pesos": {
            "ataque": 0.6, "dano_sofrido": 0.2, "abate": 2.0, "cura": 0.6,
            "status_aplicado": 5.0, "status_sofrido": 2.5, "turno_em_combate": 0.4
        },
        "iniciais": ["prece_restauradora", "luz_solar"],
        "pool": ["bencao_vigor", "purificacao_arcana"],
    },
    "kael": {
        "id": "kael", "nome": "Kael", "classe": "Arqueiro", "cor": "#38bdf8", "sigla": "KA",
        "hp_max": 110, "armadura": 1, "cd_heroi": 1, "tempo_respawn": 11,
        "recurso_nome": "Foco", "recurso_max": 80, "recurso_regen": 7, "recurso_ao_apanhar": 0,
        "exp_pesos": {
            "ataque": 2.0, "dano_sofrido": 0.15, "abate": 14.0, "cura": 0.0,
            "status_aplicado": 2.0, "status_sofrido": 1.0, "turno_em_combate": 0.2
        },
        "iniciais": ["tiro_perfurante", "flecha_precisa"],
        "pool": ["chuva_flechas", "flecha_gelo"],
    },
    "ignis": {
        "id": "ignis", "nome": "Ignis", "classe": "Piromante", "cor": "#fb923c", "sigla": "IG",
        "hp_max": 105, "armadura": 1, "cd_heroi": 2, "tempo_respawn": 13,
        "recurso_nome": "Mana", "recurso_max": 100, "recurso_regen": 8, "recurso_ao_apanhar": 0,
        "exp_pesos": {
            "ataque": 1.5, "dano_sofrido": 0.15, "abate": 7.0, "cura": 0.0,
            "status_aplicado": 6.5, "status_sofrido": 1.5, "turno_em_combate": 0.2
        },
        "iniciais": ["bola_de_fogo", "centelha"],
        "pool": ["muro_cinzas", "erupcao_solar"],
    },
    "nyx": {
        "id": "nyx", "nome": "Nyx", "classe": "Ladina", "cor": "#c084fc", "sigla": "NY",
        "hp_max": 125, "armadura": 2, "cd_heroi": 1, "tempo_respawn": 11,
        "recurso_nome": "Energia", "recurso_max": 100, "recurso_regen": 9, "recurso_ao_apanhar": 0,
        "exp_pesos": {
            "ataque": 1.5, "dano_sofrido": 0.2, "abate": 12.0, "cura": 0.0,
            "status_aplicado": 5.5, "status_sofrido": 1.5, "turno_em_combate": 0.4
        },
        "iniciais": ["execucao_sombria", "adaga_toxica"],
        "pool": ["dardo_paralisante", "bomba_fumaca"],
    },
    "thorin": {
        "id": "thorin", "nome": "Thorin", "classe": "Artilheiro", "cor": "#f87171", "sigla": "TH",
        "hp_max": 150, "armadura": 4, "cd_heroi": 3, "tempo_respawn": 14,
        "recurso_nome": "Carga", "recurso_max": 60, "recurso_regen": 6, "recurso_ao_apanhar": 0,
        "exp_pesos": {
            "ataque": 2.2, "dano_sofrido": 0.25, "abate": 10.0, "cura": 0.0,
            "status_aplicado": 3.5, "status_sofrido": 1.5, "turno_em_combate": 0.7
        },
        "iniciais": ["canhao_trovao", "morteiro_leve"],
        "pool": ["mina_criogenica", "salva_metralha"],
    },
}

ENEMY_DEFS = {
    "goblin": {
        "tipo": "goblin", "nome": "Goblin", "cor": "#84cc16", "sigla": "G",
        "hp_max": 58, "armadura": 0, "velocidade": 2.5, "alcance": 7.5,
        "dano": 9, "cd_max": 2, "custo_fuga": 1, "exp_abate": 12, "status_inf": None
    },
    "orc": {
        "tipo": "orc", "nome": "Orc", "cor": "#16a34a", "sigla": "O",
        "hp_max": 120, "armadura": 2, "velocidade": 1.85, "alcance": 8.0,
        "dano": 15, "cd_max": 3, "custo_fuga": 2, "exp_abate": 22, "status_inf": None
    },
    "arqueiro_gelo": {
        "tipo": "arqueiro_gelo", "nome": "Arq. Gelo", "cor": "#67e8f9", "sigla": "A",
        "hp_max": 78, "armadura": 1, "velocidade": 1.95, "alcance": 18.0,
        "dano": 11, "cd_max": 3, "custo_fuga": 2, "exp_abate": 24,
        "status_inf": {"tipo": "LENTIDAO", "turnos": 3, "valor": 0.4}
    },
    "xama_veneno": {
        "tipo": "xama_veneno", "nome": "Xamã", "cor": "#a855f7", "sigla": "X",
        "hp_max": 92, "armadura": 1, "velocidade": 1.75, "alcance": 16.5,
        "dano": 9, "cd_max": 3, "custo_fuga": 3, "exp_abate": 28,
        "status_inf": {"tipo": "VENENO", "turnos": 3, "valor": 4.0}
    },
    "bruto": {
        "tipo": "bruto", "nome": "Bruto", "cor": "#64748b", "sigla": "B",
        "hp_max": 250, "armadura": 6, "velocidade": 1.25, "alcance": 8.5,
        "dano": 24, "cd_max": 4, "custo_fuga": 4, "exp_abate": 42, "status_inf": None
    },
    "yeti_chefe": {
        "tipo": "yeti_chefe", "nome": "Yeti Chefe", "cor": "#f1f5f9", "sigla": "Y",
        "hp_max": 680, "armadura": 7, "velocidade": 1.0, "alcance": 11.0,
        "dano": 36, "cd_max": 3, "custo_fuga": 10, "exp_abate": 140,
        "status_inf": {"tipo": "LENTIDAO", "turnos": 4, "valor": 0.45}
    },
}

WAVES = [
    # Onda 1
    [
        ("goblin", "oeste", 1), ("goblin", "oeste", 3), ("goblin", "oeste", 5),
        ("orc", "norte", 3), ("goblin", "oeste", 8), ("orc", "norte", 9),
        ("goblin", "norte", 12), ("goblin", "oeste", 14),
    ],
    # Onda 2
    [
        ("orc", "oeste", 1), ("goblin", "oeste", 2), ("arqueiro_gelo", "norte", 3),
        ("orc", "norte", 6), ("goblin", "oeste", 8), ("arqueiro_gelo", "oeste", 10),
        ("goblin", "norte", 12), ("orc", "oeste", 14), ("arqueiro_gelo", "norte", 16),
    ],
    # Onda 3
    [
        ("bruto", "oeste", 1), ("xama_veneno", "norte", 2), ("orc", "norte", 5),
        ("goblin", "oeste", 6), ("goblin", "oeste", 7), ("xama_veneno", "oeste", 10),
        ("bruto", "norte", 12), ("orc", "oeste", 15), ("xama_veneno", "norte", 17),
    ],
    # Onda 4
    [
        ("bruto", "oeste", 1), ("arqueiro_gelo", "oeste", 2), ("xama_veneno", "norte", 3),
        ("bruto", "norte", 6), ("orc", "oeste", 7), ("arqueiro_gelo", "norte", 9),
        ("goblin", "norte", 11), ("goblin", "oeste", 12), ("xama_veneno", "oeste", 14),
        ("bruto", "oeste", 17), ("arqueiro_gelo", "norte", 19),
    ],
    # Onda 5 (Chefe)
    [
        ("bruto", "oeste", 1), ("xama_veneno", "oeste", 3), ("arqueiro_gelo", "norte", 4),
        ("yeti_chefe", "norte", 6), ("bruto", "oeste", 9), ("xama_veneno", "norte", 11),
        ("arqueiro_gelo", "oeste", 13), ("bruto", "norte", 16),
    ],
]

def dist_cart(ax, ay, bx, by):
    return math.hypot(ax - bx, ay - by)

def precompute_route(pts):
    segs = []
    total = 0.0
    for i in range(len(pts) - 1):
        x1, y1 = pts[i]
        x2, y2 = pts[i + 1]
        d = dist_cart(x1, y1, x2, y2)
        segs.append((x1, y1, x2, y2, total, total + d))
        total += d
    return {"segs": segs, "total": total}

ROUTES_CACHE = {k: precompute_route(v) for k, v in MAP1_DATA["rotas"].items()}

def pos_on_route(rota_id, d):
    info = ROUTES_CACHE[rota_id]
    if d <= 0:
        s = info["segs"][0]
        return s[0], s[1]
    if d >= info["total"]:
        s = info["segs"][-1]
        return s[2], s[3]
    for x1, y1, x2, y2, d0, d1 in info["segs"]:
        if d0 <= d <= d1:
            t = 0.0 if d1 == d0 else (d - d0) / (d1 - d0)
            return x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
    s = info["segs"][-1]
    return s[2], s[3]

def clone_maneuver(mid):
    m = copy.deepcopy(MANEUVER_TEMPLATES[mid])
    m["nivel"] = 1
    m["cd_restante"] = 0
    return m

def make_hero_state(hid):
    d = HERO_DEFS[hid]
    return {
        "id": hid,
        "nome": d["nome"],
        "classe": d["classe"],
        "cor": d["cor"],
        "sigla": d["sigla"],
        "nivel": 1,
        "exp": 0.0,
        "exp_prox": 55.0,
        "hp_max": float(d["hp_max"]),
        "hp": float(d["hp_max"]),
        "escudo": 0.0,
        "armadura": float(d["armadura"]),
        "cd_heroi": d["cd_heroi"],
        "cd_heroi_restante": 0,
        "tempo_respawn": d["tempo_respawn"],
        "respawn_restante": 0,
        "recurso_nome": d["recurso_nome"],
        "recurso_max": float(d["recurso_max"]),
        "recurso": float(d["recurso_max"]) * (0.35 if hid == "bastiao" else 0.8),
        "recurso_regen": float(d["recurso_regen"]),
        "recurso_ao_apanhar": float(d["recurso_ao_apanhar"]),
        "exp_pesos": copy.deepcopy(d["exp_pesos"]),
        "slot_id": None,
        "ultimo_slot": None,
        "vivo": True,
        "status": [],  # list of {tipo, turnos, valor, origem}
        "provocar_turnos": 0,
        "manobras": [clone_maneuver(mid) for mid in d["iniciais"]],
        "lento_skip": False,
        "abates": 0,
        "dano_total": 0,
        "cura_total": 0,
    }

class GameEngine:
    def __init__(self, seed=42):
        self.reset(seed)

    def reset(self, seed=42):
        self.seed = int(seed)
        self.rng = random.Random(self.seed)
        self.estado = "PREP"  # PREP, EM_ONDA, DRAFT, VITORIA, DERROTA
        self.estado_pos_draft = "EM_ONDA"
        self.vidas = 20
        self.vidas_max = 20
        self.onda_idx = 0
        self.tick = 0
        self.total_abates = 0
        self.total_fugas = 0
        self.grupo_nivel = 1
        self.grupo_exp = 0.0
        self.grupo_exp_prox = 90.0
        self.draft_opcoes = []
        self.edit_between_waves = True
        self.pause_on_respawn = True
        self.respawn_alerta = []
        self.quiet_start = None
        self.quiet_count = 0
        self.last_enemy_count = 0
        self.next_eid = 1
        self.wave_spawns = []
        self.enemies = []
        self.log = []
        # DRAGO: instrumentação não altera RNG nem regras do jogo.
        self.drago_trace = []
        self.drago_committed = set()
        self.drago_waves = []
        self.drago_choices = []
        self.drago_offers = []
        self.drago_actions = []
        self.drago_truncated = False
        self.heroes = {hid: make_hero_state(hid) for hid in HERO_DEFS}
        self.slots = {s["id"]: {"id": s["id"], "x": s["x"], "y": s["y"], "hero_id": None} for s in MAP1_DATA["slots"]}

        # Posicionamento inicial equilibrado para testar rápido no celular
        self.place_hero("S1", "liria", silent=True)
        self.place_hero("S2", "bastiao", silent=True)
        self.place_hero("S3", "kael", silent=True)

        self._push_log("onda", f"Run iniciada (Seed {self.seed}). Mapa 1 pronto com 3 heróis posicionados — ajuste ou inicie a Onda 1.")

    def _flush_quiet(self):
        if self.quiet_count > 0:
            s = self.quiet_start
            e = s + self.quiet_count - 1
            intervalo = f"Tick {s}" if s == e else f"Ticks {s}–{e}"
            self._push_raw("quiet", f"{intervalo}: avanço sem combate ({self.last_enemy_count} inimigo(s) em rota).")
            self.quiet_start = None
            self.quiet_count = 0

    def _push_raw(self, cat, txt):
        self.log.append({"tick": self.tick, "cat": cat, "txt": txt})
        if len(self.log) > 400:
            self.log = self.log[-400:]

    def _push_log(self, cat, txt):
        self._flush_quiet()
        self._push_raw(cat, txt)

    def can_edit_config(self):
        if self.estado == "EM_ONDA" or self.estado == "DRAFT":
            return False
        if self.onda_idx == 0 and self.estado == "PREP":
            return True
        return self.edit_between_waves and self.estado == "PREP"

    def place_hero(self, slot_id, hero_id, silent=False):
        if slot_id not in self.slots or hero_id not in self.heroes:
            return {"ok": False, "msg": "Slot ou herói inválido."}
        h = self.heroes[hero_id]
        if not h["vivo"]:
            return {"ok": False, "msg": f"{h['nome']} ainda está em respawn ({h['respawn_restante']}t)."}
        if h["slot_id"] is not None and h["slot_id"] != slot_id:
            return {"ok": False, "msg": f"{h['nome']} já está em {h['slot_id']} (não pode repetir)."}
        slot = self.slots[slot_id]
        if slot["hero_id"] is not None and slot["hero_id"] != hero_id:
            prev_h = self.heroes[slot["hero_id"]]
            prev_h["slot_id"] = None
        slot["hero_id"] = hero_id
        if self.drago_trace:
            self.drago_committed.add(hero_id)
            self.drago_actions.append([self.tick, "place", slot_id, hero_id])
        h["slot_id"] = slot_id
        h["ultimo_slot"] = slot_id
        if h["hp"] <= 0:
            h["hp"] = h["hp_max"] * 0.6
        if not silent:
            self._push_log("onda", f"{h['nome']} ({h['classe']}) posicionado em {slot_id} ({slot['x']:.1f}, {slot['y']:.1f}).")
        return {"ok": True}

    def remove_hero(self, slot_id):
        if slot_id not in self.slots:
            return {"ok": False, "msg": "Slot inválido."}
        hid = self.slots[slot_id]["hero_id"]
        if hid:
            self.heroes[hid]["slot_id"] = None
            if self.drago_trace:
                self.drago_actions.append([self.tick, "remove", slot_id, hid])
            self.slots[slot_id]["hero_id"] = None
            self._push_log("onda", f"{self.heroes[hid]['nome']} removido de {slot_id}.")
        return {"ok": True}

    def set_maneuver_target(self, hero_id, man_idx, regra):
        if not self.can_edit_config():
            return {"ok": False, "msg": "Alvos travados durante a onda."}
        h = self.heroes[hero_id]
        if 0 <= man_idx < len(h["manobras"]):
            h["manobras"][man_idx]["regra_alvo"] = regra
            return {"ok": True}
        return {"ok": False, "msg": "Manobra inválida."}

    def move_maneuver_priority(self, hero_id, man_idx, delta):
        if not self.can_edit_config():
            return {"ok": False, "msg": "Prioridade travada durante a onda."}
        h = self.heroes[hero_id]
        new_idx = man_idx + delta
        if 0 <= man_idx < len(h["manobras"]) and 0 <= new_idx < len(h["manobras"]):
            h["manobras"][man_idx], h["manobras"][new_idx] = h["manobras"][new_idx], h["manobras"][man_idx]
            return {"ok": True}
        return {"ok": False, "msg": "Limite atingido."}

    def start_wave(self):
        if self.estado != "PREP":
            return {"ok": False, "msg": "Aguardando fim da ação atual."}
        if self.onda_idx >= len(WAVES):
            return {"ok": False, "msg": "Todas as ondas já foram concluídas."}
        self.respawn_alerta = []
        raw_wave = WAVES[self.onda_idx]
        self.wave_spawns = [
            {"tipo": t, "rota": r, "spawn_tick": self.tick + dt}
            for (t, r, dt) in raw_wave
        ]
        self.estado = "EM_ONDA"
        self.drago_committed.update(h["id"] for h in self.heroes.values() if h["slot_id"] is not None)
        self.drago_waves.append({
            "wave": self.onda_idx + 1, "tick": self.tick,
            "formation": [{"slot": s["id"], "hero": s["hero_id"]} for s in self.slots.values()],
            "policies": {h["id"]: [[m["id"], m["nivel"], m["regra_alvo"]] for m in h["manobras"]] for h in self.heroes.values() if h["slot_id"] is not None},
        })
        if not self.drago_trace:
            self._drago_sample()
        self._push_log("onda", f"=== INÍCIO DA ONDA {self.onda_idx + 1}/{len(WAVES)} ({len(raw_wave)} inimigos) ===")
        return {"ok": True}

    def _hero_pos(self, h):
        s = self.slots[h["slot_id"]]
        return s["x"], s["y"]

    def _grant_exp(self, h, amount, motivo):
        if amount <= 0:
            return
        h["exp"] += amount
        self.grupo_exp += amount * 0.72
        while h["exp"] >= h["exp_prox"]:
            h["exp"] -= h["exp_prox"]
            h["nivel"] += 1
            h["exp_prox"] = round(h["exp_prox"] * 1.42)
            h["hp_max"] += 16.0
            h["hp"] = min(h["hp_max"], h["hp"] + 20.0)
            h["armadura"] += 0.4
            self._push_log("nivel", f"★ {h['nome']} subiu para Nível {h['nivel']}! (+HP máx / poder das manobras)")

    def _maneuver_power(self, h, m, field):
        base = m[field]
        if base <= 0:
            return 0.0
        scale = 1.0 + 0.22 * (m["nivel"] - 1) + 0.08 * (h["nivel"] - 1)
        return base * scale

    def _pick_enemy_target(self, h, m):
        hx, hy = self._hero_pos(h)
        in_range = [
            e for e in self.enemies
            if e["hp"] > 0 and dist_cart(hx, hy, e["x"], e["y"]) <= m["alcance"]
        ]
        if not in_range:
            return None
        rule = m["regra_alvo"]
        if rule == "MAIS_AVANCADO":
            return max(in_range, key=lambda e: e["progresso"])
        if rule == "MENOS_AVANCADO":
            return min(in_range, key=lambda e: e["progresso"])
        if rule == "MAIS_LONGE_HEROI":
            return max(in_range, key=lambda e: dist_cart(hx, hy, e["x"], e["y"]))
        if rule == "MAIS_PERTO_HEROI":
            return min(in_range, key=lambda e: dist_cart(hx, hy, e["x"], e["y"]))
        if rule == "MENOR_HP":
            return min(in_range, key=lambda e: e["hp"])
        if rule == "MAIOR_HP":
            return max(in_range, key=lambda e: e["hp"])
        if rule == "COM_STATUS":
            with_st = [e for e in in_range if len(e["status"]) > 0]
            pool = with_st if with_st else in_range
            return max(pool, key=lambda e: e["progresso"])
        return max(in_range, key=lambda e: e["progresso"])

    def _pick_ally_target(self, h, m):
        hx, hy = self._hero_pos(h)
        rule = m["regra_alvo"]
        if rule == "SI_MESMO":
            if m["tipo"] == "buff":
                inimigos_perto = any(
                    e["hp"] > 0 and dist_cart(hx, hy, e["x"], e["y"]) <= 22.0
                    for e in self.enemies
                )
                if inimigos_perto or h["hp"] < h["hp_max"] * 0.9:
                    return h
                return None
            return h if h["hp"] < h["hp_max"] else None

        in_range = [
            a for a in self.heroes.values()
            if a["vivo"] and a["slot_id"] is not None
            and dist_cart(hx, hy, self._hero_pos(a)[0], self._hero_pos(a)[1]) <= m["alcance"]
        ]
        if m["tipo"] == "cura" and m["escudo"] == 0:
            in_range = [a for a in in_range if a["hp"] < a["hp_max"]]
        elif m["tipo"] == "cura":
            in_range = [a for a in in_range if a["hp"] < a["hp_max"] or a["escudo"] < 5]
        if not in_range:
            return None
        if rule == "ALIADO_MENOR_HP_PCT":
            return min(in_range, key=lambda a: a["hp"] / a["hp_max"])
        if rule == "ALIADO_MENOR_HP":
            return min(in_range, key=lambda a: a["hp"])
        if rule == "ALIADO_MAIS_FERIDO":
            return max(in_range, key=lambda a: a["hp_max"] - a["hp"])
        return min(in_range, key=lambda a: a["hp"] / a["hp_max"])

    def _apply_status_to_enemy(self, e, st, source_hero):
        tipo = st["tipo"]
        for cur in e["status"]:
            if cur["tipo"] == tipo:
                cur["turnos"] = max(cur["turnos"], st["turnos"])
                cur["valor"] = max(cur["valor"], st["valor"])
                cur["origem"] = source_hero["id"]
                return False
        e["status"].append({
            "tipo": tipo, "turnos": st["turnos"], "valor": st["valor"], "origem": source_hero["id"]
        })
        return True

    def _apply_status_to_hero(self, h, st):
        tipo = st["tipo"]
        for cur in h["status"]:
            if cur["tipo"] == tipo:
                cur["turnos"] = max(cur["turnos"], st["turnos"])
                cur["valor"] = max(cur["valor"], st["valor"])
                return
        h["status"].append({"tipo": tipo, "turnos": st["turnos"], "valor": st["valor"]})

    def _kill_enemy(self, e, killer_id):
        if e["hp"] > 0 or e.get("morto_proc"):
            return
        e["morto_proc"] = True
        self.total_abates += 1
        k_hero = self.heroes.get(killer_id) if killer_id else None
        if k_hero:
            k_hero["abates"] += 1
            exp_abate = k_hero["exp_pesos"]["abate"] + e["exp_abate"] * 0.45
            self._grant_exp(k_hero, exp_abate, "abate")
            self._push_log("abate", f"☠ {e['nome']} abatido por {k_hero['nome']}! (+{exp_abate:.0f} EXP ind.)")
        else:
            self.grupo_exp += e["exp_abate"] * 0.5
            self._push_log("abate", f"☠ {e['nome']} derrotado por status.")

    def _execute_maneuver(self, h, m):
        if m["cd_restante"] > 0 or h["cd_heroi_restante"] > 0:
            return False
        if h["recurso"] < m["custo_recurso"]:
            return False
        if m["custo_hp"] > 0 and h["hp"] <= m["custo_hp"]:
            return False

        if m["alvo_tipo"] == "inimigo":
            target = self._pick_enemy_target(h, m)
            if not target:
                return False
            # Consome custos e seta cooldowns separados (manobra vs herói)
            h["recurso"] -= m["custo_recurso"]
            if m["custo_hp"] > 0:
                h["hp"] -= m["custo_hp"]
            if m.get("ganha_recurso"):
                h["recurso"] = min(h["recurso_max"], h["recurso"] + m["ganha_recurso"])
            m["cd_restante"] = m["cd_max"]
            h["cd_heroi_restante"] = h["cd_heroi"]

            raw_dmg = self._maneuver_power(h, m, "dano")
            if m["aoe"] > 0:
                alvos = [
                    e for e in self.enemies
                    if e["hp"] > 0 and dist_cart(target["x"], target["y"], e["x"], e["y"]) <= m["aoe"]
                ]
            else:
                alvos = [target]

            hits_log = []
            self._grant_exp(h, h["exp_pesos"]["ataque"], "ataque")
            for e in alvos:
                eff_arm = e["armadura"] * (1.0 - m["ignora_armadura"])
                dmg = raw_dmg
                if m.get("bonus_execucao") and (e["hp"] / e["hp_max"]) < 0.5:
                    dmg *= 1.45
                final_dmg = max(1.0, dmg - eff_arm)
                e["hp"] -= final_dmg
                e["ultimo_atacante"] = h["id"]
                h["dano_total"] += round(final_dmg)
                hits_log.append(f"{e['nome']}(-{final_dmg:.0f})")
                if m.get("status"):
                    novo = self._apply_status_to_enemy(e, m["status"], h)
                    if novo:
                        self._grant_exp(h, h["exp_pesos"]["status_aplicado"], "status")
            extra_st = f" [{m['status']['tipo']}]" if m.get("status") else ""
            custo_txt = f" (-{m['custo_hp']}HP)" if m["custo_hp"] > 0 else ""
            self._push_log("dano", f"⚔ {h['nome']} → {m['nome']}{custo_txt}: {', '.join(hits_log)}{extra_st} [CD m:{m['cd_max']} / h:{h['cd_heroi']}]")
            for e in alvos:
                if e["hp"] <= 0:
                    self._kill_enemy(e, h["id"])
            return True

        # Alvo aliado (cura / buff)
        target = self._pick_ally_target(h, m)
        if not target:
            return False
        h["recurso"] -= m["custo_recurso"]
        m["cd_restante"] = m["cd_max"]
        h["cd_heroi_restante"] = h["cd_heroi"]

        heal_val = self._maneuver_power(h, m, "cura")
        shield_val = self._maneuver_power(h, m, "escudo")
        if m["aoe"] > 0:
            tx, ty = self._hero_pos(target)
            alvos = [
                a for a in self.heroes.values()
                if a["vivo"] and a["slot_id"] is not None
                and dist_cart(tx, ty, self._hero_pos(a)[0], self._hero_pos(a)[1]) <= m["aoe"]
            ]
        else:
            alvos = [target]

        curados = []
        for a in alvos:
            if heal_val > 0:
                antes = a["hp"]
                a["hp"] = min(a["hp_max"], a["hp"] + heal_val)
                ganho = a["hp"] - antes
                h["cura_total"] += round(ganho)
                self._grant_exp(h, max(2.0, ganho * h["exp_pesos"]["cura"]), "cura")
            if shield_val > 0:
                a["escudo"] = min(120.0, a["escudo"] + shield_val)
                self._grant_exp(h, h["exp_pesos"]["status_aplicado"], "status")
            if m.get("limpa_debuff") and a["status"]:
                a["status"] = []
                self._grant_exp(h, 4.0, "status")
            if m.get("provocar_turnos"):
                a["provocar_turnos"] = max(a["provocar_turnos"], m["provocar_turnos"])
            curados.append(a["nome"])
        self._push_log("cura", f"✚ {h['nome']} → {m['nome']} em {', '.join(curados)} (Cura:{heal_val:.0f}/Esc:{shield_val:.0f})")
        return True

    def _build_draft(self):
        vivos = [h for h in self.heroes.values() if h["vivo"] and h["slot_id"] is not None]
        if not vivos:
            return False
        candidatos = []
        for h in vivos:
            owned_ids = {m["id"] for m in h["manobras"]}
            for mid in HERO_DEFS[h["id"]]["pool"]:
                if mid not in owned_ids:
                    tpl = MANEUVER_TEMPLATES[mid]
                    candidatos.append({
                        "kind": "nova",
                        "hero_id": h["id"],
                        "hero_nome": h["nome"],
                        "man_id": mid,
                        "titulo": f"Nova: {tpl['nome']}",
                        "desc": f"[{h['nome']}] {tpl['desc']} (CD {tpl['cd_max']}, Alc {tpl['alcance']:.0f}, Custo {tpl['custo_recurso'] or tpl['custo_hp']})",
                    })
            for m in h["manobras"]:
                if m["nivel"] < 5:
                    cd_bonus = " e -1 CD" if (m["cd_max"] >= 2 and (m["nivel"] + 1) in (2, 4)) else ""
                    candidatos.append({
                        "kind": "melhoria",
                        "hero_id": h["id"],
                        "hero_nome": h["nome"],
                        "man_id": m["id"],
                        "titulo": f"Upar: {m['nome']} (Nv.{m['nivel']}→{m['nivel']+1})",
                        "desc": f"[{h['nome']}] +22% poder, +1.5 alcance{cd_bonus}.",
                    })
        if not candidatos:
            return False
        n = min(3, len(candidatos))
        self.draft_opcoes = self.rng.sample(candidatos, n)
        self.drago_offers.append({"tick": self.tick, "cards": [[c["kind"], c["hero_id"], c["man_id"]] for c in self.draft_opcoes]})
        self.estado_pos_draft = self.estado
        self.estado = "DRAFT"
        self._push_log("nivel", f"★ GRUPO EVOLUIU (Nv.{self.grupo_nivel + 1})! Escolha 1 entre {n} cards (apenas heróis vivos).")
        return True

    def choose_draft(self, idx):
        if self.estado != "DRAFT" or not (0 <= idx < len(self.draft_opcoes)):
            return {"ok": False, "msg": "Card inválido."}
        c = self.draft_opcoes[idx]
        self.drago_choices.append({"tick": self.tick, "index": idx, "card": [c["kind"], c["hero_id"], c["man_id"]]})
        h = self.heroes[c["hero_id"]]
        if c["kind"] == "nova":
            h["manobras"].append(clone_maneuver(c["man_id"]))
            self._push_log("nivel", f"Card escolhido: {h['nome']} aprendeu [{MANEUVER_TEMPLATES[c['man_id']]['nome']}]!")
        else:
            for m in h["manobras"]:
                if m["id"] == c["man_id"]:
                    m["nivel"] += 1
                    m["alcance"] += 1.5
                    if m["cd_max"] >= 2 and m["nivel"] in (2, 4):
                        m["cd_max"] -= 1
                    self._push_log("nivel", f"Card escolhido: {h['nome']} evoluiu [{m['nome']}] para Nv.{m['nivel']}!")
                    break
        self.grupo_nivel += 1
        self.grupo_exp = max(0.0, self.grupo_exp - self.grupo_exp_prox)
        self.grupo_exp_prox = round(self.grupo_exp_prox * 1.45)
        self.draft_opcoes = []
        self.estado = self.estado_pos_draft
        self._check_wave_clear()
        return {"ok": True}

    def _check_wave_clear(self):
        if self.estado == "EM_ONDA" and not self.wave_spawns and not self.enemies:
            self.onda_idx += 1
            if self.onda_idx >= len(WAVES):
                self.estado = "VITORIA"
                self._push_log("onda", f"🏆 VITÓRIA! Todas as {len(WAVES)} ondas foram destruídas com {self.vidas} vida(s) restante(s)!")
            else:
                self.estado = "PREP"
                self._push_log("onda", f"✓ Onda {self.onda_idx} concluída! Prepare-se para a Onda {self.onda_idx + 1}.")

    def _drago_sample(self):
        # Um estado por tick; a ameaça é uma carga observável, não P(vitória).
        if len(self.drago_trace) >= 6000:
            self.drago_truncated = True
            return
        committed = [self.heroes[k] for k in self.drago_committed]
        hp_max = sum(h["hp_max"] for h in committed)
        hp = sum(max(0.0, min(h["hp"], h["hp_max"])) for h in committed if h["vivo"] and h["slot_id"] is not None)
        readiness = hp / hp_max if hp_max else 0.0
        total = sum(ENEMY_DEFS[t]["custo_fuga"] for wave in WAVES for t, _, _ in wave)
        if self.estado == "VITORIA":
            remaining = 0.0
        else:
            first_future = self.onda_idx if self.estado == "PREP" else self.onda_idx + 1
            remaining = sum(ENEMY_DEFS[t]["custo_fuga"] for wave in WAVES[first_future:] for t, _, _ in wave)
            remaining += sum(ENEMY_DEFS[sp["tipo"]]["custo_fuga"] for sp in self.wave_spawns)
            remaining += sum(e["custo_fuga"] * max(0.0, min(1.0, e["hp"] / e["hp_max"])) for e in self.enemies if e["hp"] > 0)
        threat = remaining / total if total else 0.0
        a = (self.vidas / self.vidas_max) * readiness - threat
        self.drago_trace.append([self.tick, self.vidas, round(readiness, 6), round(threat, 6), round(a, 6)])

    def step_tick(self):
        before = self.tick
        result = self._step_tick()
        if self.tick > before:
            self._drago_sample()
        return result

    def _step_tick(self):
        if self.estado != "EM_ONDA":
            return {"ok": False, "events": 0}
        self.tick += 1
        log_before = len(self.log)
        quiet_before = self.quiet_count
        self.respawn_alerta = []

        # 1. Respawns de heróis mortos
        for h in self.heroes.values():
            if not h["vivo"]:
                h["respawn_restante"] -= 1
                if h["respawn_restante"] <= 0:
                    h["vivo"] = True
                    h["hp"] = h["hp_max"] * 0.85
                    h["escudo"] = 0.0
                    h["status"] = []
                    h["respawn_restante"] = 0
                    self.respawn_alerta.append(h["nome"])
                    self._push_log("cura", f"↺ {h['nome']} concluiu respawn e pode ser reposicionado!")

        # 2. Spawn de inimigos da onda
        remaining = []
        for sp in self.wave_spawns:
            if sp["spawn_tick"] <= self.tick:
                ed = ENEMY_DEFS[sp["tipo"]]
                sx, sy = pos_on_route(sp["rota"], 0.0)
                self.enemies.append({
                    "eid": self.next_eid,
                    "tipo": ed["tipo"], "nome": ed["nome"], "cor": ed["cor"], "sigla": ed["sigla"],
                    "rota": sp["rota"], "dist": 0.0, "progresso": 0.0,
                    "x": sx, "y": sy,
                    "hp_max": float(ed["hp_max"]), "hp": float(ed["hp_max"]),
                    "armadura": float(ed["armadura"]), "velocidade": float(ed["velocidade"]),
                    "alcance": float(ed["alcance"]), "dano": float(ed["dano"]),
                    "cd_max": ed["cd_max"], "cd_restante": 0,
                    "custo_fuga": ed["custo_fuga"], "exp_abate": ed["exp_abate"],
                    "status_inf": ed["status_inf"], "status": [],
                    "ultimo_atacante": None,
                })
                self.next_eid += 1
                self._push_log("onda", f"▶ Spawn: {ed['nome']} entrou pela rota {sp['rota'].capitalize()}.")
            else:
                remaining.append(sp)
        self.wave_spawns = remaining

        # 3. Turno dos heróis posicionados e vivos
        for sid in sorted(self.slots.keys()):
            hid = self.slots[sid]["hero_id"]
            if not hid:
                continue
            h = self.heroes[hid]
            if not h["vivo"]:
                continue
            h["recurso"] = min(h["recurso_max"], h["recurso"] + h["recurso_regen"])
            if h["provocar_turnos"] > 0:
                h["provocar_turnos"] -= 1

            # Status no herói (DoT e Lentidão)
            lentidao_ativa = False
            novos_st = []
            for st in h["status"]:
                if st["tipo"] == "VENENO":
                    h["hp"] -= st["valor"]
                    self._grant_exp(h, st["valor"] * h["exp_pesos"]["dano_sofrido"], "dot")
                    self._push_log("status", f"☠ {h['nome']} sofreu {st['valor']:.0f} de Veneno.")
                elif st["tipo"] == "LENTIDAO":
                    lentidao_ativa = True
                st["turnos"] -= 1
                if st["turnos"] > 0:
                    novos_st.append(st)
            h["status"] = novos_st
            if h["hp"] <= 0:
                self._kill_hero(h, "Veneno")
                continue

            # Cooldowns separados: herói vs cada manobra
            if lentidao_ativa:
                h["lento_skip"] = not h["lento_skip"]
                if not h["lento_skip"] and h["cd_heroi_restante"] > 0:
                    h["cd_heroi_restante"] -= 1
            elif h["cd_heroi_restante"] > 0:
                h["cd_heroi_restante"] -= 1

            for m in h["manobras"]:
                if m["cd_restante"] > 0:
                    m["cd_restante"] -= 1

            # Executa a primeira manobra elegível pela ordem de prioridade
            agiu = False
            if h["cd_heroi_restante"] == 0:
                for m in h["manobras"]:
                    if self._execute_maneuver(h, m):
                        agiu = True
                        break

            if not agiu:
                hx, hy = self._hero_pos(h)
                if any(e["hp"] > 0 and dist_cart(hx, hy, e["x"], e["y"]) <= 20.0 for e in self.enemies):
                    self._grant_exp(h, h["exp_pesos"]["turno_em_combate"], "presenca")

        # 4. Turno dos inimigos (DoT, combate cartesiano contra herói, movimento)
        vivos_inimigos = []
        for e in self.enemies:
            if e["hp"] <= 0:
                continue
            atordoado = False
            mult_vel = 1.0
            novos_st = []
            for st in e["status"]:
                if st["tipo"] in ("QUEIMADURA", "VENENO"):
                    e["hp"] -= st["valor"]
                    if e["hp"] <= 0:
                        self._kill_enemy(e, st.get("origem"))
                        break
                elif st["tipo"] == "LENTIDAO":
                    mult_vel = min(mult_vel, 1.0 - st["valor"])
                elif st["tipo"] == "ATORDOADO":
                    atordoado = True
                st["turnos"] -= 1
                if st["turnos"] > 0:
                    novos_st.append(st)
            if e["hp"] <= 0:
                continue
            e["status"] = novos_st
            if e["cd_restante"] > 0:
                e["cd_restante"] -= 1
            if atordoado:
                vivos_inimigos.append(e)
                continue

            # Checa heróis no alcance (DISTÂNCIA CARTESIANA)
            em_alcance = []
            for h in self.heroes.values():
                if h["vivo"] and h["slot_id"] is not None:
                    hx, hy = self._hero_pos(h)
                    d = dist_cart(e["x"], e["y"], hx, hy)
                    if d <= e["alcance"]:
                        em_alcance.append((d, h))

            bloqueado = False
            if em_alcance:
                provocando = [(d, h) for (d, h) in em_alcance if h["provocar_turnos"] > 0]
                pool = provocando if provocando else em_alcance
                alvo_h = min(pool, key=lambda x: x[0])[1]
                if e["alcance"] <= 11.5:
                    bloqueado = True  # inimigo corpo a corpo para para duelar
                if e["cd_restante"] == 0:
                    e["cd_restante"] = e["cd_max"]
                    dmg = max(1.0, e["dano"] - alvo_h["armadura"])
                    abs_esc = min(alvo_h["escudo"], dmg)
                    alvo_h["escudo"] -= abs_esc
                    dano_hp = dmg - abs_esc
                    alvo_h["hp"] -= dano_hp
                    alvo_h["recurso"] = min(alvo_h["recurso_max"], alvo_h["recurso"] + alvo_h["recurso_ao_apanhar"])
                    self._grant_exp(alvo_h, max(1.5, dmg * alvo_h["exp_pesos"]["dano_sofrido"]), "dano_sofrido")
                    st_msg = ""
                    if e["status_inf"]:
                        self._apply_status_to_hero(alvo_h, e["status_inf"])
                        self._grant_exp(alvo_h, alvo_h["exp_pesos"]["status_sofrido"], "status_sofrido")
                        st_msg = f" [{e['status_inf']['tipo']}]"
                    self._push_log("dano", f"⚡ {e['nome']} golpeou {alvo_h['nome']} (-{dano_hp:.0f} HP / -{abs_esc:.0f} Esc){st_msg}")
                    if alvo_h["hp"] <= 0:
                        self._kill_hero(alvo_h, e["nome"])

            if not bloqueado:
                vel_eff = e["velocidade"] * mult_vel * (0.55 if em_alcance else 1.0)
                e["dist"] += vel_eff
                total = ROUTES_CACHE[e["rota"]]["total"]
                e["progresso"] = min(1.0, e["dist"] / total)
                e["x"], e["y"] = pos_on_route(e["rota"], e["dist"])
                if e["dist"] >= total:
                    self.vidas = max(0, self.vidas - e["custo_fuga"])
                    self.total_fugas += 1
                    self._push_log("fuga", f"✖ {e['nome']} escapou! (-{e['custo_fuga']} vida(s), restam {self.vidas})")
                    continue
            vivos_inimigos.append(e)
        self.enemies = vivos_inimigos

        # Contabiliza tick vazio (sem evento real de log)
        real_event_added = (len(self.log) > log_before and self.quiet_count == quiet_before)
        if not real_event_added:
            if self.quiet_start is None:
                self.quiet_start = self.tick
            self.quiet_count += 1
            self.last_enemy_count = len(self.enemies)

        # Derrota
        if self.vidas <= 0:
            self.estado = "DERROTA"
            self._push_log("fuga", "💀 DERROTA! Muitos inimigos passaram pelas defesas.")
            return {"ok": True, "events": 1}

        # Draft do grupo (apenas se houver herói vivo posicionado!)
        if self.grupo_exp >= self.grupo_exp_prox:
            self._build_draft()

        # Fim de onda
        if self.estado == "EM_ONDA":
            self._check_wave_clear()

        return {"ok": True, "events": 1 if real_event_added or self.estado != "EM_ONDA" else 0}

    def _kill_hero(self, h, motivo):
        sid = h["slot_id"]
        h["hp"] = 0.0
        h["escudo"] = 0.0
        h["vivo"] = False
        h["status"] = []
        h["respawn_restante"] = h["tempo_respawn"]
        if sid:
            self.slots[sid]["hero_id"] = None
            h["slot_id"] = None
        self._push_log("fuga", f"☠ Herói {h['nome']} caiu ({motivo})! Respawn em {h['tempo_respawn']} ticks.")

    def step_until_event(self, max_ticks=50):
        for _ in range(max_ticks):
            if self.estado != "EM_ONDA":
                break
            res = self.step_tick()
            if res["events"] > 0 or self.estado != "EM_ONDA":
                break
            if self.pause_on_respawn and self.respawn_alerta:
                break
        return self.export_state()

    def finish_wave(self, max_ticks=400):
        for _ in range(max_ticks):
            if self.estado != "EM_ONDA":
                break
            self.step_tick()
            if self.pause_on_respawn and self.respawn_alerta:
                break
        return self.export_state()

    def export_state(self):
        return {
            "estado": self.estado,
            "seed": self.seed,
            "vidas": self.vidas,
            "vidas_max": self.vidas_max,
            "onda_num": min(self.onda_idx + 1, len(WAVES)),
            "total_ondas": len(WAVES),
            "tick": self.tick,
            "total_abates": self.total_abates,
            "total_fugas": self.total_fugas,
            "grupo_nivel": self.grupo_nivel,
            "grupo_exp": round(self.grupo_exp, 1),
            "grupo_exp_prox": round(self.grupo_exp_prox, 1),
            "draft_opcoes": self.draft_opcoes,
            "can_edit": self.can_edit_config(),
            "edit_between_waves": self.edit_between_waves,
            "pause_on_respawn": self.pause_on_respawn,
            "respawn_alerta": self.respawn_alerta,
            "map": MAP1_DATA,
            "slots": list(self.slots.values()),
            "heroes": list(self.heroes.values()),
            "enemies": [
                {
                    "eid": e["eid"], "nome": e["nome"], "cor": e["cor"], "sigla": e["sigla"],
                    "x": round(e["x"], 2), "y": round(e["y"], 2),
                    "hp": round(e["hp"], 1), "hp_max": e["hp_max"],
                    "alcance": e["alcance"], "custo_fuga": e["custo_fuga"],
                    "status": [s["tipo"] for s in e["status"]],
                }
                for e in self.enemies
            ],
            "regras_inimigo": TARGET_RULES_ENEMY,
            "regras_aliado": TARGET_RULES_ALLY,
            "log": self.log[-180:],
            "quiet_pendente": self.quiet_count,
            "drago": {
                "trace": self.drago_trace, "waves": self.drago_waves,
                "offers": self.drago_offers, "choices": self.drago_choices,
                "actions": self.drago_actions, "truncated": self.drago_truncated,
            },
        }

ENGINE = GameEngine(42)

def api_get_state():
    return json.dumps(ENGINE.export_state(), ensure_ascii=False)

def api_reset(seed):
    ENGINE.reset(int(seed))
    return api_get_state()

def api_start_wave():
    res = ENGINE.start_wave()
    return json.dumps({"res": res, "state": ENGINE.export_state()}, ensure_ascii=False)

def api_step_event():
    return json.dumps(ENGINE.step_until_event(), ensure_ascii=False)

def api_finish_wave():
    return json.dumps(ENGINE.finish_wave(), ensure_ascii=False)

def api_place_hero(slot_id, hero_id):
    res = ENGINE.place_hero(slot_id, hero_id)
    return json.dumps({"res": res, "state": ENGINE.export_state()}, ensure_ascii=False)

def api_remove_hero(slot_id):
    res = ENGINE.remove_hero(slot_id)
    return json.dumps({"res": res, "state": ENGINE.export_state()}, ensure_ascii=False)

def api_set_target(hero_id, man_idx, regra):
    res = ENGINE.set_maneuver_target(hero_id, int(man_idx), regra)
    return json.dumps({"res": res, "state": ENGINE.export_state()}, ensure_ascii=False)

def api_move_prio(hero_id, man_idx, delta):
    res = ENGINE.move_maneuver_priority(hero_id, int(man_idx), int(delta))
    return json.dumps({"res": res, "state": ENGINE.export_state()}, ensure_ascii=False)

def api_choose_draft(idx):
    res = ENGINE.choose_draft(int(idx))
    return json.dumps({"res": res, "state": ENGINE.export_state()}, ensure_ascii=False)

def api_set_opts(edit_between, pause_respawn):
    ENGINE.edit_between_waves = bool(edit_between)
    ENGINE.pause_on_respawn = bool(pause_respawn)
    return api_get_state()
