// Append-only: the change note belongs to the actual release whose games are recorded.
export const RELEASES = Object.freeze([
  { version: "1.0.0", date: "2026-12-24", note: "Baseline: regras de FrostGuard preservadas; instrumentação DRAGO, histórico e painel de versões adicionados.", protocol: "drago-frost-1", engineHash: "8c40a27f2a5a453f6626a3d85720f1062d5b1308a7577822ac423fbf11365e3f" },
  { version: "1.1.0", date: "2026-12-24", note: "Remove aviso e controle de envio da área de combate; corrige sincronização e diagnóstico de telemetria, preserva filas pendentes; adiciona laboratório automático com oito políticas e cem sementes; separa dados humanos, sintéticos e validações. Regras de combate inalteradas.", protocol: "drago-frost-1", engineHash: "8c40a27f2a5a453f6626a3d85720f1062d5b1308a7577822ac423fbf11365e3f" }
]);
export const CURRENT_RELEASE = RELEASES[RELEASES.length - 1];
export const API_URL = "https://frostguard-td.vercel.app/api/drago";
