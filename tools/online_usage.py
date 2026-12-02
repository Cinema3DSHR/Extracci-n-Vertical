#!/usr/bin/env python3
"""Calculadora de uso de Supabase SIN tiempo real (el modo actual: cada uno juega contra la IA y sólo se guarda cuenta, progreso, logros y ranking).
Uso:  python3 tools/online_usage.py                      (escenarios)
      python3 tools/online_usage.py <jugadores_activos_mes> <partidas_por_jugador_por_dia> [min_por_partida]
Las constantes salen de docs/COSTOS_Y_DATOS.md (inventario de llamadas). Los límites de Supabase son los publicados al 2026-12 y deben
revisarse antes de decidir: https://supabase.com/pricing y https://supabase.com/docs/guides/realtime/limits
"""
import sys

# --- por partida (una BUSCAR PARTIDA terminada)
CALLS_PER_MATCH = 1 + 1 + 3 + 0.5     # find_match + submit_result + put_save (≈3: al salir, al extraer, tras comprar) + unlock_achievements (la mitad de las veces)
SAVE_KB = 6.0                          # perfil guardado (depósito lleno ≈ 6 KB; tope del servidor 16 KB)
EGRESS_KB_PER_MATCH = 3 * 0.3 + 1.2 + 1.0 + 0.5   # respuestas de put_save/find_match/submit_result/otros (el put_save sube, no baja)
INGRESS_KB_PER_MATCH = 3 * SAVE_KB + 0.4
DB_KB_PER_MATCH = 0.25                 # fila en matches
# --- por apertura de la app (sesión)
CALLS_PER_SESSION = 6                  # refresh de sesión, perfil, get_save, client_config, ranking/otros
EGRESS_KB_PER_SESSION = SAVE_KB + 3.0
# --- por jugador (una vez)
DB_KB_PER_PLAYER = SAVE_KB + 1.5       # perfil + ranking + logros

LIMITS = {"Free": {"db_mb": 500, "egress_gb": 5, "mau": 50_000}, "Pro (25 USD/mes)": {"db_mb": 8_192, "egress_gb": 250, "mau": 100_000}}

def month(players, matches_per_day, minutes=10.0, sessions_per_day=1.5, new_players=None):
    new_players = players * 0.3 if new_players is None else new_players
    matches = players * matches_per_day * 30
    sessions = players * sessions_per_day * 30
    calls = matches * CALLS_PER_MATCH + sessions * CALLS_PER_SESSION
    egress_gb = (matches * EGRESS_KB_PER_MATCH + sessions * EGRESS_KB_PER_SESSION) / 1024 / 1024
    db_mb = (players * DB_KB_PER_PLAYER + matches * DB_KB_PER_MATCH) / 1024
    peak_rps = players * sessions_per_day / 24 / 3600 * 6 * 8      # pico ≈ 8 veces el promedio (noche)
    return {"matches": matches, "calls": calls, "egress_gb": egress_gb, "db_mb": db_mb, "peak_rps": peak_rps}

def show(players, mpd, minutes=10.0):
    r = month(players, mpd, minutes)
    fits = [name for name, l in LIMITS.items() if r["db_mb"] < l["db_mb"] and r["egress_gb"] < l["egress_gb"] and players < l["mau"]]
    print("%8d jug. · %4.1f partidas/día · %9.0f partidas/mes · %10.0f llamadas · %6.2f GB salida · %7.1f MB base · pico %5.2f llamadas/s · alcanza en: %s"
          % (players, mpd, r["matches"], r["calls"], r["egress_gb"], r["db_mb"], r["peak_rps"], ", ".join(fits) or "ninguno"))

if __name__ == "__main__":
    if len(sys.argv) >= 3:
        show(int(sys.argv[1]), float(sys.argv[2]), float(sys.argv[3]) if len(sys.argv) > 3 else 10.0)
        sys.exit(0)
    for players in (100, 1_000, 5_000, 20_000, 50_000):
        for mpd in (1.0, 3.0):
            show(players, mpd)
