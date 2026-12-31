#!/usr/bin/env python3
"""Guion hablado de la campaña → data/campania/voces.json. Cada clave tiene quién habla, cómo y sus variantes.
modo: radio (susurro por el auricular) · normal (cara a cara) · grito · guardia (sin radio, desde donde está parado)."""
import json, os
R = os.path.join(os.path.dirname(__file__), '..', '..')
V = {}
def f(quien, modo, clave, *textos):
    """Un texto «@alex.puerta_1» usa esa grabación, que ya está: no se vuelve a pagar."""
    v = {'quien': quien, 'modo': modo, 'textos': []}
    for i, t in enumerate(textos):
        if t[0] == '@':
            k, n = t[1:].rsplit('_', 1); t = V[k]['textos'][int(n)]; v.setdefault('de', {})[str(i)] = '%s_%s' % (k, n)
        v['textos'].append(t)
    V['%s.%s' % (quien, clave)] = v

# ── Oliver (el jugador): salen solas según lo que hace ──
O = lambda c, *t: f('oliver', 'radio', c, *t)
O('avanzo', 'Avanzo.', 'Voy.', 'Me muevo.')
O('quieto', 'Quieto.', 'Paro aquí.')
O('oigo', 'Oigo algo.', 'Pasos. Cerca.')
O('veo_uno', 'Lo veo.', 'Tengo uno.', 'Uno. Lo tengo en la mira.')
O('veo_varios', 'Son varios.', 'Dos. Los veo.')
O('esquina', 'Esquina.', 'En posición.')
O('limpio', 'Limpio.', 'Despejado.', 'Nada por aquí.')
O('espero', 'Espero.', 'Recibido. Espero.')
O('listo', 'Listo.', 'Lo tengo. A mi disparo.')
O('abajo', 'Abajo.', 'Cayó.', 'Uno menos.')
O('visor_si', 'Visor puesto.')
O('visor_no', 'Visor fuera.')
O('recargo', 'Recargo.', 'Cambio cargador.')
O('seguimos', 'Dame un segundo.', 'Ya voy.')
O('contacto', '¡Contacto!', '¡Nos han visto!')
O('cubreme', '¡Cúbreme!', '¡Me muevo, cúbreme!')
O('puerta', 'Puerta. Cúbreme.', 'Puerta. Abro yo.')
O('te_cubro', 'Te cubro.', 'Te cubro. Ponte ahí.')
O('listo_puerta', 'Listo. Abre.', 'Cuando quieras.')
O('voy_por_ti', '¡Voy a por ti! ¡Aguanta!', '¡Alex! ¡Aguanta, voy!')
O('caido', 'Me han dado...', 'Estoy en el suelo...')
O('gracias', 'Gracias. Estoy bien.', 'Te debo una.')
O('registro', 'Lo registro.', 'Lleva munición.')
O('curo', 'Me curo. Vigila.')

# ── Alex (el compañero) ──
L = lambda c, *t: f('alex', 'radio', c, *t)
L('avanzamos', 'Sigue. Te cubro.', 'Muévete. Yo miro atrás.')
L('quieto', 'Quieto.', 'Alto. No te muevas.', 'Para. Escucha.')
L('oigo', 'Escucho ruido.', 'Oigo pasos.', 'Hay alguien ahí.', 'Oigo actividad.')
L('veo_uno', 'Actividad al frente. Uno.', 'Un objetivo. Al frente.', 'Contacto visual. Está solo.')
L('veo_varios', 'Dos al frente.', 'Son varios. Espera.', 'Más de uno. Con calma.')
L('izquierda', 'A la izquierda.', 'A tu izquierda.')
L('derecha', 'A la derecha.', 'A tu derecha.')
L('detras', 'Detrás de ti.')
L('voy_izq', 'Voy por la izquierda.', 'Tú, derecha. Yo, izquierda.')
L('voy_der', 'Voy por la derecha.', 'Tú, izquierda. Yo, derecha.')
L('esquina', 'En posición.', 'Esquina. Miro yo.', 'Aquí. Te veo.')
L('limpio', 'Limpio.', 'Despejado.', 'Nada por aquí. Sigue.')
L('todavia', 'Todavía no.', 'Espera. Lo están viendo.', 'Déjalo pasar.', 'Aún no. Que se separen.')
L('ahora', 'Ahora.', 'Está solo. Es tuyo.', 'Ahora. Limpio y rápido.')
L('yo_der', 'Yo, el de la derecha. A tu disparo.', 'El de la derecha es mío. Cuando quieras.')
L('yo_izq', 'Yo, el de la izquierda. A tu disparo.', 'El de la izquierda es mío. Cuando quieras.')
L('abajo', 'Abajo.', 'Buen tiro.', 'Uno menos.', 'Limpio. Bien hecho.')
L('dos_abajo', 'Los dos, abajo.', 'Perfecto. Ni se han enterado.')
L('luz', 'Aquí hay luz. Visor fuera.', 'Luz. Quítate el visor.')
L('oscuro', 'Oscuro. Visor puesto.', 'Sin luz. Ponte el visor.')
L('recargo', 'Recargo.', 'Cubre. Cambio cargador.')
L('no_corras', 'No corras. Te van a oír.')
L('seguimos', '¿Seguimos?', 'Cuando quieras.', 'Estoy contigo. Tú mandas.')
L('sospecha', 'Nos ha oído. Quieto.', 'No te muevas. Que pase.', 'Mira hacia aquí. No respires.')
L('se_fue', 'Ya está. Se va.', 'Ha faltado poco.')
L('descubiertos', '¡Nos han visto!', '¡Contacto! ¡A cubierto!', 'Se acabó el silencio.')
L('combate', '¡Muévete, te cubro!', '¡Por el flanco!', '¡A cubierto!')
L('refuerzos', '¡Vienen más!', '¡Más gente! ¡Aguanta!', 'Hay que salir de aquí.')
L('calma', 'Respira. Seguimos.', 'Bien. Recarga y seguimos.')
L('me_dieron', 'Me han dado...', 'Oliver... ayúdame.')
L('aguanta', '¡Aguanta, voy!', 'Te tengo. Arriba.')
L('curado', 'Estoy bien. Sigue.', 'Gracias. Vamos.')
L('oliver_contesta', 'Oliver... Oliver, contesta.')
L('municion', 'Regístralo. Puede llevar munición.', 'Coge lo que necesites. Yo vigilo.')
L('municion_baja', 'Vas justo de balas. Mira los cuerpos.')
L('cuerpo', 'Que no vean el cuerpo.')
L('puerta', 'Puerta. Cúbreme.', 'Puerta. Apunta tú.')
L('te_cubro', 'Te cubro.', 'Te cubro. Cuando quieras.')
L('listo_puerta', 'Listo. Abre.', 'En posición. Abre.')
L('abro', 'Abro.', 'Abro. Atento.')
L('hay_alguien', 'Hay alguien detrás.', 'Se oyen voces.')

# ── Alex se adelanta a lo que Oliver está por hacer (dueño 30/12/2026: «que nos anticipe y nos calme») ──
L('no_espera', 'No. Espera.', 'No, no. Aún no.', 'Espera, espera...', 'Quita el dedo del gatillo.', 'Ese no. Lo están mirando.')
L('ahora_ya', 'Ahora sí. Ahora.', 'Ya. Tuyo.', 'Se ha girado. Ahora.')
L('mucho_ruido', 'Vas a hacer mucho ruido. Esperemos.', 'Si disparas ahora, nos oyen todos.', 'Demasiada gente cerca. Paciencia.')
L('no_dispares', 'No dispares. Nos movemos.', 'Baja el arma. Pasamos por detrás.')
L('tranquilo', 'Tranquilo. Analiza.', 'Respira. Mira cómo se mueven.', 'Sin prisa. Tenemos toda la noche.')
L('observa', 'Fíjate. Siempre para en el mismo sitio.', 'Apréndete su ruta.', 'Se gira... y vuelve. ¿Lo ves?', 'Cuando te dé la espalda.')
L('no_cruces', 'No salgas. Te va a ver.', 'Todavía no cruces.', 'Quieto ahí. Mira hacia aquí.')
L('cruza', 'Ahora. Cruza.', 'Pasa. Rápido y bajo.')
L('rodeamos', 'Podemos pasar sin tocarlo.', 'Si prefieres, lo rodeamos.')
L('te_dije', 'Te dije que esperaras.', 'Eso ha sido arriesgado.', 'Hemos tenido suerte. No lo repitas.')
L('bien_visto', '¿Ves? Con calma sale solo.', 'Eso es. Así se hace.')
L('agachate', 'Agáchate.', 'Baja. Más bajo.')
O('vale_espero', 'Vale. Espero.', 'Tienes razón.')
O('lo_estudio', 'Lo estoy viendo.', 'Dame un segundo. Lo estudio.')

# ── Capítulo 1: una sola vez ──
f('oliver', 'normal', 'c1_trenes', '¿Seguro que ya no pasan trenes?')
f('alex', 'normal', 'c1_pasa_uno', 'Pasa uno. A las dos y veinte.')
f('oliver', 'normal', 'c1_arriba', '¿Y los de arriba?')
f('alex', 'normal', 'c1_discuten', 'Ya deberían estar saltando.')
f('alex', 'normal', 'c1_radios', 'Bien. Radios dentro.')
L('c1_recibes', '¿Me recibes?')
O('c1_claro', 'Alto y claro.')
L('c1_equipo_dos', 'Equipo dos, estamos en posición. Entramos.')
f('bruno', 'radio', 'c1_suerte', 'Recibido, equipo uno. Buena caza.')
L('c1_laser', 'Visor puesto. ¿Ves mi láser?')
O('c1_lo_veo', 'Lo veo.')
L('c1_mercenarios', 'No son vigilantes. Son mercenarios. Van bien armados.')
L('c1_anden', 'Uno, junto a la columna. Está solo.')
L('c1_tren', 'Espera al tren. Que tape el disparo.')
L('c1_tren_ahora', 'Ahora. Dispara.')
L('c1_escalera', 'Arriba, las cocheras. Despacio.')
L('c1_cocheras', 'Mucha gente. Vamos de coche en coche.')
L('c1_cuadro', 'El cuadro de la luz está en la sala de máquinas. Hay que cortarla.')
L('c1_corta', 'Aquí está. Corta.')
O('c1_luz_fuera', 'Luz fuera.')
L('c1_ventaja', 'Ahora la noche es nuestra. Visor puesto.')
L('c1_cruce', 'Dos. Se están viendo. Si cae uno, grita el otro.')
L('c1_armeria', 'La tarjeta está en la armería. Es donde duermen.')
O('c1_tarjeta', 'Tengo la tarjeta.')
L('c1_clave', 'Falta la clave. Oficinas del banco, planta uno.')
L('c1_fin', 'Buen trabajo, Oliver. Subimos.')
f('dante', 'radio', 'c1_azotea', 'Aquí equipo dos. Estamos en la azotea. Sin novedad.')

# ── Avión: Bruno y Dante van por el costado hasta la rampa ──
f('bruno', 'grito', 'av_minuto', '¡Un minuto!')
f('dante', 'grito', 'av_veces', '¿Cuántas veces has hecho esto?')
f('bruno', 'grito', 'av_contando', '¿Contando esta?')
f('dante', 'grito', 'av_gracioso', 'Muy gracioso.')
f('bruno', 'grito', 'av_posicion', 'Equipo dos, en posición. Nos acercamos a la rampa.')
f('dante', 'grito', 'av_edificio', 'Lo veo. Todo a oscuras menos el banco.')
f('bruno', 'grito', 'av_salto', 'Nos vemos abajo. Salto.')

# ── La mesa ──
M = lambda q, c, t: f(q, 'normal', 'mesa_' + c, t)
M('alex', '01', 'Edificio Meridiano. Treinta plantas. Esta noche, cerrado al público.')
M('alex', '02', 'En el banco hay una caja. La cuarenta y siete.')
M('oliver', '03', '¿Qué hay dentro?')
M('alex', '04', 'Una lista. Testigos protegidos, con sus direcciones. Y todos los nombres de nuestra agencia.')
M('oliver', '05', 'Los nuestros también.')
M('alex', '06', 'Tú, yo, y cada uno de esta mesa.')
M('bruno', '07', 'El dueño del banco la vende mañana, a las seis.')
M('alex', '08', 'La protege un grupo de mercenarios. Muchos. Con visores, blindaje y ganas de disparar.')
M('dante', '09', 'Bonita puerta. ¿Cómo se abre?')
M('alex', '10', 'Con dos personas a la vez. Una abajo, en el banco. Otra arriba, en presidencia.')
M('alex', '11', 'Oliver y yo entramos por el túnel del metro. Cortamos la luz, cogemos la tarjeta y la clave.')
M('bruno', '12', 'Nosotros, por arriba. Saltamos del avión y caemos en la azotea.')
M('dante', '13', '¿Y si hay viento?')
M('bruno', '14', 'Entonces caes en otro edificio.')
M('alex', '15', 'Si salta la alarma, mandan la lista en el acto. Así que nada de ruido.')
M('alex', '16', 'Visor, silenciador y paciencia. Nos vemos arriba.')

# ── Mercenarios: tres voces para todos ──

def g(c, a, b, d):
    for q, t in (('merc_a', a), ('merc_b', b), ('merc_c', d)):
        f(q, 'guardia', c, *([t] if isinstance(t, str) else t))
g('rutina', ('Sector tranquilo.', 'Ojos abiertos.'), ('Qué frío hace aquí abajo.', 'No me gusta este sitio.'), ('Otra noche más.', 'Cuatro horas todavía...'))
g('pregunta', '¿A qué hora es el relevo?', '¿Has oído lo del tren?', '¿Tienes fuego?')
g('respuesta', 'A las seis. Calla y vigila.', 'No. Y no quiero saberlo.', 'Ya sabes que no.')
g('sin_luz', '¡Se ha ido la luz! ¡Linternas!', '¿Qué pasa con la luz?', 'Otra vez la luz. Voy a mirar.')
g('oye', ('¿Quién anda ahí?', '¿Qué ha sido eso?'), ('¿Hay alguien ahí?', 'He oído algo.'), ('¿Eh? ¿Quién es?', '¿Lo has oído?'))
g('va', 'Voy a comprobarlo.', 'Voy a ver...', 'Quédate aquí. Voy a mirar.')
g('nada', 'Nada. Falsa alarma.', 'Aquí no hay nadie.', 'Sería una rata.')
g('puerta', 'Esta puerta estaba cerrada.', '¿Quién ha dejado esto abierto?', 'Yo cerré esta puerta.')
g('cuerpo', '¡Hombre caído! ¡Todos aquí!', '¡Está muerto! ¡Está muerto!', '¡Tenemos una baja!')
g('sin_respuesta', 'Puesto tres, contesta.', '¿Me oyes? Contesta, por favor.', 'Contesta, hombre. No estoy para bromas.')
g('descubre', '¡Intrusos! ¡Fuego!', '¡Están aquí! ¡Están aquí!', '¡Contacto! ¡Disparad!')
g('combate', ('¡Rodeadlos!', '¡Por la derecha!'), ('¡Cubridme!', '¡Recargo!'), ('¡No los dejéis salir!', '¡Fuego de cobertura!'))
g('herido', '¡Me han dado!', '¡Ah! ¡Estoy herido!', '¡Me han alcanzado!')
g('busca', 'Tienen que estar cerca. Buscad.', '¿Dónde se han metido?', 'Revisa detrás de los coches.')
g('desiste', 'Volved a los puestos.', 'Se han ido... creo.', 'Aquí no hay nadie. Vuelvo.')
g('charla1', 'Tres contratos en este país y ninguno tan raro.', 'Dicen que hay una lista. Con nombres.', 'Yo cobro y no pregunto.')
g('charla2', 'El jefe viene en el tren de las seis. Quiero todo limpio.', 'Demasiada gente para vigilar un banco.', 'Mañana cobramos y adiós.')

# ═════════ 31/12/2026 · Alex es un operador más; los mercenarios tienen vida (docs/VOCES_CAMPANIA.md) ═════════
# ── Alex: juntos y separados ──
L('esperame', 'Espérame. Vas muy rápido.', 'Más despacio.', 'Espera. No llego.', 'Afloja un poco. No te sigo.')
L('voy_lento', 'Voy contigo, pero más despacio.', 'Baja el ritmo, Oliver.', 'Con calma. Que no nos oigan.')
L('contigo', '@alex.seguimos_2', 'Ya estoy. Sigue.', 'Juntos otra vez. Vamos.')
L('cubrime', 'Estoy lejos. Cúbreme, me junto.', 'Desde aquí me ven. Cúbreme y cruzo.', 'Cúbreme. Voy hacia ti.')
L('voy', 'Voy.', 'Cruzo.', 'Me muevo. Ahora.')
L('me_oculto', 'Me oculto.', 'Me quedo aquí. No me ven.', 'A cubierto. Tú también.')
# ── Alex: lo que ve ──
L('detecto', 'Detecto actividad al frente.', 'Movimiento al frente. Uno.', 'Tengo a uno. No nos ha visto.')
L('veo_dos', '@alex.veo_varios_0', 'Son dos. Al frente.', 'Dos. Los tengo a la vista.')
L('veo_tres', 'Tres al frente. Quieto.', 'Son tres. Con calma.')
L('veo_muchos', '@alex.veo_varios_1', '@alex.veo_varios_2')
L('no_solos', 'Espera. No creo que estén solos.', 'Mantén. Aquí falta alguien.', 'No me cierra. Esperemos un poco.', 'Demasiado tranquilos... Tiene que haber otro.')
L('puerta_frente', 'Puerta al frente.', 'Puerta. Está cerrada.', 'Cuidado con esa puerta.')
L('se_oyen', '@alex.hay_alguien_1', 'Están hablando. Al otro lado.', 'Voces. Detrás de esa puerta.')
# ── El trato ──
L('entramos', '¿Entramos o lo dejamos?', '¿Qué hacemos? ¿Entramos?')
L('entro_contigo', 'Entro contigo.', 'Vale. Entro detrás y voy al otro lado.')
L('lo_dejamos', 'Vale. Lo dejamos.', 'Mejor. Seguimos.')
L('izq_o_der', '¿Izquierda o derecha?', 'Dos. Elige el tuyo.', '¿Cuál quieres?')
L('yo_el_otro', 'Vale. Yo, el otro.', 'Bien. El otro es mío.')
L('un_segundo', 'Dame un segundo. No lo tengo.', 'Espera. No tengo ángulo.', 'Todavía no. Me acomodo.')
L('lo_tengo', 'Lo tengo. A tu disparo.', 'Listo. Cuando dispares, disparo.', 'Estoy preparado. Tú primero.')
L('listo_ejecutar', 'Estoy listo para ejecutar. Tú decides.', 'Lo tengo en la mira. Es tuyo si quieres.', 'Preparado. A tu señal.')
L('improvise', 'Te has adelantado. Tuve que improvisar.', 'La próxima, espérame.', 'Por los pelos. Avísame antes.')
O('tomo_izq', 'Tomo el de la izquierda.', 'El de la izquierda es mío.')
O('tomo_der', 'Tomo el de la derecha.', 'El de la derecha es mío.')
O('entramos', 'Entramos.', 'Entramos. Conmigo.')
O('lo_dejamos', 'Lo dejamos. Seguimos.', 'No. Seguimos de largo.')
V['oliver.te_cubro']['textos'] += ['Te cubro. Estoy listo.', 'Cruza. Yo miro.']

# ── Mercenarios: a y b, españoles · c, argentino · m, mexicano · r, brasileño · h, chileno ──
G = lambda q, c, *t: f('merc_' + q, 'guardia', c, *t)
mas = lambda q, c, *t: V['merc_%s.%s' % (q, c)]['textos'].extend(t)
mas('a', 'rutina', 'Aquí no se mueve ni el polvo.'); mas('b', 'rutina', 'Me duelen los pies.'); mas('c', 'rutina', 'Qué noche larga, viejo.', 'Me muero por un café.')
mas('a', 'oye', 'Silencio. He oído pasos.', 'Eso no ha sido el viento.'); mas('b', 'oye', 'Eh... ¿eres tú?', '¿Has oído eso o me lo invento?'); mas('c', 'oye', '¿Quién anda ahí?', 'Pará. ¿Escuchaste eso?')
mas('a', 'va', 'Voy yo. Tú cubre la puerta.'); mas('b', 'va', 'Seguro que no es nada... Voy.'); mas('c', 'va', 'Voy a ver qué fue.', 'Bancame acá. Ya vuelvo.')
mas('a', 'nada', 'Despejado. Vuelvo a mi puesto.', 'Nadie. Este edificio cruje solo.'); mas('b', 'nada', 'Nada. Me estoy volviendo loco.', 'Vale. No hay nadie. Menos mal.'); mas('c', 'nada', 'No hay nadie. Ya veo cosas.', 'Nada, che. Falsa alarma.')
mas('a', 'puerta', 'Alguien ha pasado por aquí.'); mas('b', 'puerta', 'Eh, ¿esta puerta no iba cerrada?'); mas('c', 'puerta', '¿Quién dejó esta puerta abierta?')
mas('a', 'sin_luz', 'Han cortado la corriente. Atentos.'); mas('b', 'sin_luz', 'No me gusta esto. No veo nada.'); mas('c', 'sin_luz', 'Se cortó la luz. ¿Qué pasó?')
mas('a', 'cuerpo', '¡Aquí hay un muerto! ¡Alarma!'); mas('b', 'cuerpo', '¡Dios! ¡Lo han matado!'); mas('c', 'cuerpo', '¡Lo mataron! ¡Vengan, lo mataron!')
mas('a', 'sin_respuesta', 'Repito: contesta. ¿Dónde estás?'); mas('b', 'sin_respuesta', 'Oye... no tiene gracia. ¿Dónde te has metido?'); mas('c', 'sin_respuesta', 'Che, contestá. ¿Me escuchás?')
mas('a', 'descubre', '¡Ahí están! ¡A por ellos!'); mas('b', 'descubre', '¡Los veo! ¡Los veo!'); mas('c', 'descubre', '¿Qué hacen acá estos hijos de puta?', '¡Están acá! ¡Tiren!')
mas('a', 'herido', '¡Joder! ¡Me ha dado!'); mas('b', 'herido', '¡Me desangro! ¡Ayuda!'); mas('c', 'herido', '¡Me dieron, la puta madre!')
mas('a', 'busca', 'Separaos. Mirad cada rincón.', 'Sé que estás ahí.'); mas('b', 'busca', 'Estaba aquí hace un momento...'); mas('c', 'busca', 'Se escondió. Busquen bien.', 'Salí, dale. No te va a doler.')
mas('a', 'desiste', 'Se han esfumado. Doblad la guardia.'); mas('b', 'desiste', 'No están. Vuelvo, ¿vale?'); mas('c', 'desiste', 'Los perdimos. Cada uno a su puesto.')
G('a', 'tiros', '¡Eso ha sido un disparo!'); G('b', 'tiros', '¡Disparos! ¡Han disparado!'); G('c', 'tiros', '¡Eso fue un tiro!')
G('a', 'perdio', '¡Lo he perdido!', '¿Dónde se ha metido?'); G('b', 'perdio', '¡Ya no lo veo!'); G('c', 'perdio', '¡Lo perdí! ¡Se movió!')
G('a', 'grita', '@merc_a.combate_0', '@merc_a.combate_1', '¡Tú, por el otro lado!', '¡No lo dejéis respirar!')
G('b', 'grita', '@merc_b.combate_0', '¡Cubridme, que avanzo!', '¡Se mueve! ¡Se mueve!')
G('c', 'grita', '@merc_c.combate_1', '¡Rodéenlo!', '¡Cubrime, que voy!', '¡Que no se escape!')
G('a', 'insulto', '¡Vete a tomar por culo!', '¡Hijo de la gran puta!', '¡Sal de ahí, cobarde!', '¡Te voy a reventar, cabrón!')
G('b', 'insulto', '¡Que te follen!', '¡Muérete, cabrón!', '¡Me cago en tu puta madre!', '¡Gilipollas, te has equivocado de sitio!')
G('c', 'insulto', '¡La concha de tu madre!', '¡Andate a la mierda!', '¡Morite, hijo de puta!', '¡Vení, cagón, vení!', '¡Te voy a cagar a tiros, forro!')
G('a', 'suerte', '¡Hoy no es tu día de suerte, cabrón!'); G('b', 'suerte', '¡Te pillé, desgraciado!'); G('c', 'suerte', '¡Hoy no es tu día, papá!')
G('a', 'acribillan', '¡Nos están acribillando!', '¡Nos están cazando uno a uno!'); G('b', 'acribillan', '¡Nos ha caído el diablo encima!', '¡No puedo asomarme, joder!'); G('c', 'acribillan', '¡Nos están cagando a tiros!', '¡Nos cayó el diablo, boludo!')
G('a', 'cae_uno', '¡Ha caído uno de los nuestros!', '¡Hombre abatido!'); G('b', 'cae_uno', '¡Ha caído uno! ¡Ha caído uno!', '¡Lo han matado delante de mí!'); G('c', 'cae_uno', '¡Cayó uno! ¡Cayó uno!', '¡Lo mataron, loco, lo mataron!')
G('a', 'cae_pelado', '¡Han matado al Pelado!'); G('b', 'cae_pelado', '¡El Pelado! ¡Se han cargado al Pelado!'); G('c', 'cae_rubio', '¡Mataron al Rubio!'); G('b', 'cae_rubio', '¡No, el Rubio no! ¡Lo han matado!')

# las tres voces nuevas: el juego completo, para que ninguno quede mudo
def voz(q, **k):
    for c, t in k.items(): G(q, c, *t)
voz('m', rutina=('Pinche frío.', 'Puro silencio. No me gusta.', 'Ya merito amanece.'), pregunta=('Oye, güey, ¿a qué hora nos relevan?',), respuesta=('Sepa la chingada.',),
    oye=('¿Qué fue eso?', '¿Quién anda ahí?', 'Shh... ¿oíste, güey?'), va=('Voy a ver.', 'Aguántame. Voy a checar.'), nada=('No hay nadie, güey.', 'Nada. Puro susto.'), puerta=('Alguien abrió esta puerta.',),
    sin_luz=('Se fue la luz, güey.',), cuerpo=('¡Lo mataron! ¡Vengan, cabrones!',), sin_respuesta=('¿Me copias? Contesta, güey.',), descubre=('¡No mames, nos cayeron!', '¡Ya te vi, güey!'), herido=('¡A la verga, me dieron!',),
    busca=('¿Dónde se metieron estos cabrones?', 'Sal, cabrón. No te escondas.'), desiste=('Ya se fueron. A sus puestos.',), tiros=('¡Eso fue un balazo!',), perdio=('¡Se me peló! ¡Ya no lo veo!',),
    grita=('¡Órale, cabrones, por allá!', '¡Cúbreme, güey!', '¡Que no se pele!'), insulto=('¡Chinga tu puta madre, cabrón!', '¡Muérete, vato culero!', '¡Órale, hijo de la chingada!', '¡Asómate, puto!'), suerte=('¡Hoy no es tu día de suerte, cabrón!',),
    acribillan=('¡Nos cayó el diablo, güey!', '¡Nos están acribillando!'), cae_uno=('¡Ya cayó uno! ¡Ya cayó uno!', '¡Le dieron, güey, le dieron!'), cae_pelado=('¡Mataron al Pelado!',))
voz('r', rutina=('Que noite longa...', 'Muito quieto isto. Muito quieto.', 'Aquí... frío do caralho.'), pregunta=('¿A qué hora... como se diz... el cambio?',), respuesta=('Não sei. Nadie me fala nada.',),
    oye=('¿Quem tá aí?', '¿Escutou isso?', 'Alguém... alguien anda por ahí.'), va=('Eu vou... yo voy a ver.', 'Fica aí. Ya vuelvo.'), nada=('Nada. Ninguém.', 'Era nada. Um rato... una rata.'), puerta=('¿Quién abrió esta porta?',),
    sin_luz=('A luz... se fue la luz.',), cuerpo=('¡Tá morto! ¡Vengan, tá morto!',), sin_respuesta=('¿Tá me ouvindo? Contesta.',), descubre=('¡Filho da puta! ¡Aquí, aquí!', '¡Tão aqui! ¡Atira!'), herido=('¡Caralho! ¡Me acertaram!',),
    busca=('¿Cadê eles?', 'Aparece, vai. No te hago nada.'), desiste=('Foram embora. Volvemos.',), tiros=('¡Tiro! ¡Eso fue tiro!',), perdio=('¡Sumiu! ¡No lo veo!',),
    grita=('¡Vai, vai! ¡Por el otro lado!', '¡Me cobre! ¡Cúbreme!'), insulto=('¡Vai tomar no cu!', '¡Morre, desgraçado!', '¡Seu filho da puta!'), suerte=('¡Hoje não é teu dia, parceiro!',),
    acribillan=('¡Nos van a matar a todos, porra!',), cae_uno=('¡Caiu um! ¡Caiu um!',), cae_pelado=('¡Mataram o Pelado!',))
voz('h', rutina=('Qué fome esta pega.', 'Estoy cagado de frío.'), pregunta=('¿A qué hora nos cambian, po?',), respuesta=('Ni idea, compadre.',),
    oye=('¿Qué fue eso?', '¿Quién anda ahí, po?', '¿Cachaste ese ruido?'), va=('Voy a cachar.', 'Espérate. Voy al tiro.'), nada=('No hay nadie, po.', 'Nada. Puro susto.'), puerta=('¿Quién abrió esta puerta?',),
    sin_luz=('Se cortó la luz, po.',), cuerpo=('¡Lo mataron! ¡Vengan, lo mataron!',), sin_respuesta=('Contesta, po. ¿Dónde estái?',), descubre=('¡Conchetumadre, nos cayeron!', '¡Ahí están los weones!'), herido=('¡Me dieron, weón!',),
    busca=('¿Dónde se metieron estos weones?',), desiste=('Se fueron. Vuelvan a la pega.',), tiros=('¡Eso fue un balazo!',), perdio=('¡Lo perdí, weón!',),
    grita=('¡Por allá, por allá!', '¡Cúbreme, compadre!'), insulto=('¡Ándate a la chucha!', '¡Muérete, weón culiao!', '¡Sale de ahí, maricón de mierda!'), suerte=('¡Hasta aquí no más llegaste, weón!',),
    acribillan=('¡Nos están haciendo pebre!',), cae_uno=('¡Cayó uno! ¡Cayó uno, weón!',), cae_rubio=('¡Mataron al Rubio!',))
V['merc_h.insulto']['textos'][2] = '¡Sale de ahí, cobarde de mierda!'

# ── Avisos con lugar: el comienzo y el lugar se graban una vez y se arman afuera del juego (armar.py). Clave: merc_X.en_<lugar>, una variante por comienzo ──
LUGARES = {'escalera': 'en la escalera', 'anden': 'en el andén', 'cocheras': 'en las cocheras', 'archivo': 'en el archivo', 'maquinas': 'en las máquinas', 'pasillo': 'en el pasillo', 'muelles': 'en los muelles',
           'ascensor': 'en el ascensor', 'banco': 'en el banco', 'sala': 'en la sala', 'habitacion': 'en la habitación', 'puerta': 'en la puerta'}
COMIENZOS = {'a': ['He visto algo', 'Hay alguien', 'Hay ruido'], 'b': ['He oído algo', 'Creo que hay alguien', 'Algo se ha movido'], 'c': ['Escuché algo', 'Hay alguien', 'Vi algo'], 'm': ['Oí algo', 'Hay alguien', 'Algo se movió'],
             'r': ['Escutei algo', 'Hay alguien'], 'h': ['Escuché algo', 'Hay alguien']}
for q, l in COMIENZOS.items():
    for k, t in LUGARES.items():
        V['merc_%s.en_%s' % (q, k)] = {'quien': 'merc_' + q, 'modo': 'armada', 'textos': ['%s... %s.' % (c, t) for c in l]}

# ── Charlas: de dos a cuatro renglones, entre dos que están juntos. `donde`: sólo en esos lugares ──
CH = []
def charla(id, *l, donde=''):
    r = []
    for i, x in enumerate(l):
        q, t = x.split(' ', 1)
        k = 'ch_%s_%d' % (id, i)
        if t[0] == '@': k = t[1:]
        else: G(q, k, t)
        r.append(['merc_' + q, 'merc_%s.%s' % (q, k)])
    CH.append({'id': id, 'l': r, **({'donde': donde} if donde else {})})
charla('relevo', 'a ¿A qué hora te toca el relevo?', 'b A las seis. Pero el que viene nunca llega a su hora.', 'a Pues te aguantas. Yo hice doble turno ayer.', 'b Ya. Y mira qué cara tienes.')
charla('lista', 'b Dicen que lo de la caja es una lista. Con nombres.', 'a Dicen muchas cosas. Tú vigila la puerta.', 'b ¿Y si tu nombre está en ella?', 'a Entonces vigila mejor.')
charla('ruidos', 'b Este sitio hace ruidos por la noche. ¿Los oyes?', 'a Son las tuberías.', 'b Las tuberías no caminan.')
charla('dormir', 'a Llevo dos días sin dormir.', 'b Cierra los ojos cinco minutos. Yo miro.', 'a La última vez que alguien me dijo eso, desperté sin botas.')
charla('puerta', 'a ¿Has cerrado la puerta del pasillo?', 'b Sí. Creo que sí.', 'a ¿Crees?', 'b Vale, vale. Luego voy y la miro.')
charla('cafe', 'c Mataría por un café.', 'a Hay una máquina arriba. No funciona.', 'c Como todo en este edificio.')
charla('ascensor', 'b Han dejado el ascensor de servicio sin arreglar.', 'c Y bueno, subí por la escalera. Te hace bien.', 'b Son treinta plantas.', 'c Por eso te digo.')
charla('cajas', 'a Hay que bajar esas cajas antes del amanecer.', 'c ¿Y qué tienen?', 'a Nadie lo ha preguntado.', 'c Bueno. Entonces yo tampoco.', donde='cochera,muelle,depósito,archivo,estación')
charla('plata', 'c ¿Qué vas a hacer con la plata de esto?', 'b Pagar lo que debo. ¿Y tú?', 'c Dormir una semana. Con el teléfono apagado.')
charla('familia', 'c Mi vieja cree que trabajo en un hotel.', 'a La mía cree que estoy muerto.', 'c Bueno. Ganaste.')
charla('jefe', 'b ¿Tú has visto al jefe alguna vez?', 'c De lejos. No habla. Te mira y ya sabés.', 'b Qué tranquilidad...')
charla('miedo', 'c No me gusta este laburo.', 'b A mí tampoco. Pero ya estamos aquí.', 'c Eso dijo el último. Y no volvió.')
charla('radio', 'a Prueba la radio.', 'b Se corta en cuanto bajas la escalera.', 'a Entonces no bajes.')
charla('frio', 'c ¿Siempre hace este frío acá abajo?', 'a Siempre.', 'c Y nadie avisa, claro.')
# con las voces nuevas
charla('cajas_m', 'm ¿Dónde dejo estas cajas, güey?', 'c Dejalas ahí. Mañana es problema de otro.', donde='cochera,muelle,depósito,archivo,estación')
charla('lana', 'm ¿Y tú qué vas a hacer con la lana?', 'c Me voy a la playa. Un mes. ¿Vos?', 'm Le compro una casa a mi jefa. Y luego la playa.')
charla('fantasma', 'm Aquí espantan, güey.', 'b No empieces.', 'm Te lo juro. Oí pasos y no había nadie.', 'b Que no empieces, hombre.')
charla('tacos', 'm Lo que daría por unos tacos.', 'a Hay galletas en la armería.', 'm Eso no es comida, compadre.')
charla('tren_h', 'h ¿Cachaste el tren de recién?', 'b Pasa todas las noches. Va vacío.', 'h Entonces, ¿quién lo maneja, po?')
charla('sueldo_h', 'h ¿A vos te pagaron ya?', 'c La mitad. La otra, si salimos.', 'h Linda la pega, compadre.')
charla('saudade', 'r En mi tierra ahora es verano. Playa, cerveza...', 'a Y tú aquí, conmigo.', 'r Eu fiz algo mal, cara.')
charla('mapa_r', 'r ¿Esta es la... andar menos uno?', 'm La planta menos uno, carnal.', 'r Isso. Me perdí dos veces ya.')
# la escena de las cocheras
charla('escena', 'r Oye... ¿cómo se dice... elevador?', 'c Ascensor, Rony. Ascensor.', 'r Isso. El ascensor. Está roto otra vez.', 'c Andá por la escalera y no hagas quilombo.', 'r Yo hablo bien español. Muito bem.', 'c Sí, sí. Un poeta, sos.',
       'r En mi tierra ahora hace calor. Aquí... frío do caralho.', 'r Tá bom. Yo subo... por la escada.', donde='escena')

if __name__ == '__main__':
    json.dump(V, open(os.path.join(R, 'data', 'campania', 'voces.json'), 'w'), ensure_ascii=False, indent=1)
    json.dump(CH, open(os.path.join(R, 'data', 'campania', 'charlas.json'), 'w'), ensure_ascii=False, indent=1)
    n = sum(len(v['textos']) for v in V.values())
    print(len(V), 'claves', n, 'frases', sum(len(t) for v in V.values() for t in v['textos']), 'letras')
