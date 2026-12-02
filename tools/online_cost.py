#!/usr/bin/env python3
"""Calculadora de gasto del tiempo real (Supabase Realtime): mensajes por partida, partidas por mes y costo.
Uso:  python3 tools/online_cost.py                 (tabla de escenarios)
      python3 tools/online_cost.py 12 10 0.3 1.5   (jugadores por sala, minutos por partida, fracción del tiempo con alguien cerca, vecinos medios)

Cuenta mensajes ENVIADOS + ENTREGADOS (cada receptor cuenta), que es la forma más cara de leer la cuota; si Supabase cuenta sólo los
enviados, el gasto real es menor. Valores de Supabase (docs «Realtime Limits» y «Realtime Pricing»), a revisar antes de pagar:
  Free: 200 conexiones, 100 mensajes/s, 2 M mensajes/mes.   Pro (25 USD/mes): 500 conexiones, 500 mensajes/s, 5 M incluidos y 2,50 USD por M extra.
"""
import sys

CELL_HB = 4.0        # s entre latidos de celda (InterestGrid.HEARTBEAT_MOVING): los oyen los de hasta 2 celdas
GLOBAL_HB = 20.0     # s entre latidos globales lentos (InterestGrid.GLOBAL_HB_MOVING): los oyen todos los de la sala
POS_HZ = 5.0         # posición rápida cuando hay alguien cerca (1 / POS_PERIOD_NEAR)
SHOTS_PER_MIN = 6.0  # eventos de ruido fuerte por jugador y minuto (ráfagas agrupadas: máximo 4 por segundo)
CELLS = 25.0         # celdas del mapa (5 columnas de 12 m × 5 pisos)
HB_CELLS = 7.0       # celdas que se escuchan para latidos (2 columnas a cada lado + pisos vecinos)

def per_match(n, minutes, near_frac, near_neighbors, cell_hb=CELL_HB, global_hb=GLOBAL_HB, pos_hz=POS_HZ):
    secs = minutes * 60.0
    glob_sent = n * secs / global_hb
    glob_total = glob_sent * (1 + (n - 1))                        # cada latido global llega a toda la sala
    hb_neighbors = (n - 1) * HB_CELLS / CELLS                     # a cuántos llega un latido de celda (jugadores repartidos parejo)
    hb_sent = n * secs / cell_hb
    hb_total = hb_sent * (1 + hb_neighbors)
    pos_sent = n * secs * near_frac * pos_hz
    pos_total = pos_sent * (1 + near_neighbors)                   # sólo lo escuchan los de celdas vecinas
    noise_sent = n * minutes * SHOTS_PER_MIN * near_frac * 2.0
    noise_total = noise_sent * (1 + (n - 1))                      # los disparos se oyen en toda la sala
    hello = n * (1 + 3)                                           # saludo + respuestas escalonadas (aprox.)
    total = glob_total + hb_total + pos_total + noise_total + hello
    peak = (n / global_hb) * n + (n / cell_hb) * (1 + hb_neighbors) + (n * near_frac * pos_hz) * (1 + near_neighbors)   # msg/s en la sala
    return total, peak

def table(rows):
    print("%-26s %12s %10s %14s %14s" % ("escenario", "msgs/partida", "pico msg/s", "partidas/mes FREE", "USD/1000 partidas PRO"))
    for label, n, minutes, nf, nn, hb in rows:
        total, peak = per_match(n, minutes, nf, nn, hb)
        free = 2_000_000 / total
        pro_extra = max(total * 1000 - 5_000_000, 0) / 1_000_000 * 2.5     # USD por 1000 partidas por encima de lo incluido
        print("%-26s %12.0f %10.1f %14.0f %14.2f" % (label, total, peak, free, pro_extra))

if __name__ == "__main__":
    if len(sys.argv) == 5:
        n, m, nf, nn = int(sys.argv[1]), float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
        total, peak = per_match(n, m, nf, nn)
        print("%d jugadores, %.0f min: %.0f mensajes por partida, pico %.1f msg/s; %.0f partidas por mes en Free" % (n, m, total, peak, 2_000_000 / total))
        sys.exit(0)
    print("Tiempo real por cuadrantes: mensajes enviados + entregados\n")
    table([("6 jugadores · 10 min", 6, 10, 0.3, 1.0, CELL_HB), ("10 jugadores · 10 min", 10, 10, 0.3, 1.2, CELL_HB),
           ("20 jugadores · 10 min", 20, 10, 0.3, 1.5, CELL_HB), ("20 jugadores · latidos 8 s", 20, 10, 0.3, 1.5, 8.0)])
    print("\nSin cuadrantes (todos mandan a todos a 10 Hz): 10 jugadores · 10 min =", int(10 * 600 * 10 * 10), "mensajes (%.0f partidas/mes en Free)" % (2_000_000 / (10 * 600 * 10 * 10)))
    print("Salas medianas (10 jugadores) en el límite de Free: ~%.0f partidas/mes = ~%.0f partidas de jugador/mes" % (2_000_000 / per_match(10, 10, 0.3, 1.2)[0], 10 * 2_000_000 / per_match(10, 10, 0.3, 1.2)[0]))
