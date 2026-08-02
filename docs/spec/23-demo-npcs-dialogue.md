# 23. NPCs & Dialogue Content

Complete NPC definitions and dialogue trees. Spanish lines shown inline are
the values of their localization keys (key = `dlg_id.node_id[.n]`,
options `dlg_id.node_id.opt_x` — Section 20.2). Long dialogues use the
schema of Section 14.1; only content-bearing fields are shown.

## 23.1 NPC roster

| Field | `npc_bouncer` | `npc_drunk` | `npc_friend` |
|-------|---------------|-------------|--------------|
| Name | «Portero» (Gonzalo) | «Rufino» | «Marcos» |
| Subtitle color | `#7FB2FF` | `#FFB84D` | `#7FFF9E` |
| States | `guarding` → `distracted` → (timer) → `guarding` | `mourning` → `happy` | `djing` (only) |
| Room | `room_street` | `room_alley` | `room_bar_interior` |
| Dialogue bindings (ordered) | `distracted` → `dlg_bouncer_distracted`; quest ≥ `find_friend_inside` → `dlg_bouncer_after`; fallback → `dlg_bouncer` | `happy` → `dlg_drunk_happy`; fallback → `dlg_drunk` | flag `bar.music_playing` → `dlg_marcos_cant_hear`; fallback → `dlg_marcos_reunion` |
| Look lines (per state) | `guarding`: «Brazos como jamones y paciencia de funcionario. Un profesional.» · `distracted`: «Está contando faltas de ortografía. Le va a dar algo.» | `mourning`: «Un señor mayor llorándole a una rejilla. El viernes tiene niveles.» · `happy`: «Rufino y Herminia, reunidos. Me niego a encontrarle defectos a esta imagen.» | `djing`: «Ese de los cascos me suena muchísimo. …No. No puede ser.» |

Dani (`pc_player`): subtitle `#FFFFFF`; look-at-self returns the current
quest `summary_key` (Section 17.3) prefixed by «A ver, resumen:».

## 23.2 `dlg_bouncer` (Gonzalo, guarding)

```jsonc
{ "id": "dlg_bouncer", "start": "intro",
  "nodes": {
    "intro": { "type": "line", "speaker": "npc_bouncer", "variants": "sequence",
      // .1 «Está cerrado.»
      // .2 «Sigue cerrado.»
      // .3 «Que sí, que cerrado. El concepto no ha cambiado en cinco minutos.»
      "effects": [ { "op": "if",
        "condition": { "quest_stage": "quest_find_friend", "is": "reach_bar" },
        "then": [ { "op": "set_quest_stage", "quest_id": "quest_find_friend",
                    "stage": "get_inside" } ] } ],
      "next": "menu" },

    "menu": { "type": "choice", "options": [
      { "id": "opt_music", "once": true, "next": "music",
        // «¿Cerrado? Se oye música ahí dentro.»
      },
      { "id": "opt_flyers", "once": true, "next": "brag",
        // «Bonitos folletos, los de la puerta.»
      },
      { "id": "opt_rufino", "once": true, "next": "rufino_tip",
        // «¿Quién más anda por aquí a estas horas?»
      },
      { "id": "opt_password", "next": "pass_wall",
        "conditions": [ { "flag": "street.knows_password", "is": true } ],
        // «Sé la contraseña.»
      },
      { "id": "opt_bye", "next": "@end"
        // «Nada, nada. Buena guardia.»  → Gonzalo responde en "bye" si se quiere; ver nota
      } ] },

    "music": { "type": "line", "speaker": "npc_bouncer", "next": "music_2",
      // «Es… el frigorífico. Un frigorífico con mucho ritmo.»
    },
    "music_2": { "type": "line", "speaker": "pc_player", "next": "music_3",
      // «Ya. ¿Y las luces?»
    },
    "music_3": { "type": "line", "speaker": "npc_bouncer", "next": "menu",
      // «Luces de emergencia. Muy festivas ellas.»
    },

    "brag": { "type": "line", "speaker": "npc_bouncer", "next": "brag_2",
      "effects": [ { "op": "set_flag", "name": "street.heard_brag", "value": true } ],
      // «¿Verdad? Los diseñé yo. Tipografía, márgenes, todo. Impecable.»
    },
    "brag_2": { "type": "line", "speaker": "pc_player", "next": "menu",
      // «Impecable. Sí. Interesante palabra.»
    },

    "rufino_tip": { "type": "line", "speaker": "npc_bouncer", "next": "rufino_tip_2",
      // «El único que entra y sale es Rufino. Ahora anda por el callejón, llorándole a una rejilla.»
    },
    "rufino_tip_2": { "type": "line", "speaker": "pc_player", "next": "rufino_tip_3",
      // «¿A una rejilla?»
    },
    "rufino_tip_3": { "type": "line", "speaker": "npc_bouncer", "next": "menu",
      // «Cada uno gestiona el viernes como puede.»
    },

    "pass_wall": { "type": "line", "speaker": "npc_bouncer", "next": "menu",
      // «Y yo la tabla del siete. Mientras yo esté delante de esa puerta, da igual lo que sepas.»
      //  (pista honesta: el problema ya no es la contraseña, es que él esté delante)
    }
  } }
```

*Note:* `opt_bye` closes with Gonzalo's «Siempre.» (a `bye` line node
before `@end` — omitted above for brevity, present in data).

## 23.3 `dlg_bouncer_distracted` / `dlg_bouncer_after`

- `dlg_bouncer_distracted` — single line, variants sequence, → `@end`:
  1. «Ahora no. Estoy… auditando.»
  2. «¿"Zecreta"? ¿CÓMO he podido escribir "Zecreta"?»
  3. «Una errata la tiene cualquiera. Tres son un estilo. NO ME HABLES.»
- `dlg_bouncer_after` — single line, variants sequence, → `@end`:
  1. «No he visto nada. Yo estaba aquí. Siempre estuve aquí.»
  2. «La puerta se abrió sola. Es lo que pondré en el informe.»

## 23.4 `dlg_drunk` (Rufino, mourning)

```jsonc
{ "id": "dlg_drunk", "start": "intro",
  "nodes": {
    "intro": { "type": "line", "speaker": "npc_drunk", "variants": "sequence", "next": "intro_2",
      // .1 «Herminia… ¡HERMINIA!»
      // .2 «Sigue ahí abajo. Brillando. Ignorándome.»
    },
    "intro_2": { "type": "branch", "cases": [
      { "conditions": [ { "node_visits": "dlg_drunk.intro", "gte": 2 } ], "next": "menu" },
      { "next": "intro_3" } ] },
    "intro_3": { "type": "line", "speaker": "pc_player", "next": "intro_4",
      // «¿Está usted bien?»
    },
    "intro_4": { "type": "line", "speaker": "npc_drunk", "next": "menu",
      // «¿Tengo pinta de estar bien? Se me ha caído ahí abajo lo mejor que me ha pasado este año.»
    },

    "menu": { "type": "choice", "options": [
      { "id": "opt_herminia", "once": true, "next": "herminia",
        // «¿Quién es Herminia?»
      },
      { "id": "opt_password", "next": "pass_locked",
        "conditions": [ { "has_item": "item_flyer" } ],
        // «El folleto dice que hace falta una contraseña para entrar en El Bar.»
      },
      { "id": "opt_bye", "next": "bye"
        // «Voy… a ver qué puedo hacer.»
      } ] },

    "herminia": { "type": "line", "speaker": "npc_drunk", "next": "herminia_2",
      // «Una moneda. De las de antes. Me ha acompañado a todo: bares, bodas, un exorcismo…»
    },
    "herminia_2": { "type": "line", "speaker": "pc_player", "next": "herminia_3",
      // «¿Un exorcismo?»
    },
    "herminia_3": { "type": "line", "speaker": "npc_drunk", "next": "menu",
      // «Larga historia. Sácala de ahí y te la cuento.»
    },

    "pass_locked": { "type": "line", "speaker": "npc_drunk", "next": "pass_locked_2",
      // «La sé. Claro que la sé. Pero yo de contraseñas solo hablo con Herminia delante.»
    },
    "pass_locked_2": { "type": "line", "speaker": "pc_player", "next": "pass_locked_3",
      // «Eso es chantaje emocional.»
    },
    "pass_locked_3": { "type": "line", "speaker": "npc_drunk", "next": "menu",
      // «Es viernes. Todo es emocional.»
    },

    "bye": { "type": "line", "speaker": "npc_drunk", "next": "@end"
      // «Tráemela. Por favor. Y no la juzgues.»
    }
  } }
```

## 23.5 `dlg_drunk_grateful` (started by using `item_coin` on Rufino)

Linear: `give` (Dani: «Creo que esto es suyo.») → `joy` (Rufino:
«¡HERMINIA! ¡Estás helada! ¿Qué te han hecho ahí abajo?» — plays
`anim_hug_coin`) → `reveal` (Rufino: «Chaval, te has ganado un tesoro. La
contraseña es: "Croquetas para todos".») → `reveal_2` (Dani: «…¿"Croquetas
para todos"?») → `reveal_3` (Rufino: «No la elegí yo. Pero la respeto.»,
effects: `remove_item item_coin`, `set_flag street.knows_password true`,
`set_entity_state npc_drunk happy`) → `@end`.

`dlg_drunk_happy` — single line, variants cycle, → `@end`:
1. «Croquetas. Para. Todos. No lo olvides nunca.»
2. «Herminia y yo te deseamos lo mejor en la vida.»

## 23.6 `dlg_marcos_cant_hear` (while `bar.music_playing`)

Linear shout-fest, all lines auto-advance disabled, → `@end`:

1. Dani: «¡Marcos!» — Marcos: «¡¿QUÉ?!»
2. Dani: «¡Que soy DANI!» — Marcos: «¡NO TE OIGO! ¡HAY MUCHA MÚSICA!»
3. Dani: «¡¿Y SI LA BAJAS?!» — Marcos: «¡¿QUE SI ME GUSTAN LAS GAMBAS?!
   ¡MUCHO!»
4. Dani (final, the honest clue): «Vale. Plan B: la mesa de mezclas.»

## 23.7 `dlg_marcos_reunion` (music off — the finale conversation)

1. Marcos: «¿Tú sabes lo que cuesta que la gente baile un martes?» —
   Dani: «Es viernes.» — Marcos: «¿¡ES VIERNES!?»
2. Dani: «Me dijiste "ven al Bar". La puerta cerrada. UN portero.» —
   Marcos: «¡Sorpresa! ¡Debuto como DJ! ¡DJ Marquitos!»
3. Dani: «¿Y no podías abrirme la puerta?» — Marcos: «Es una sesión
   secreta. Lo pone el folleto. Lo hizo Gonzalo, quedó genial.» — Dani:
   «…Sí. Impecable.»
4. Marcos: «¿Te quedas?» — Dani: «Me quedo. Pero pon algo que se pueda
   bailar.» — final node effects: `set_quest_stage quest_find_friend
   completed` (terminal stage `on_enter` runs `seq_demo_finale`,
   Section 25.4) → `@end`.

## 23.8 Coverage check

Patterns of 14.3 all present: conditional start (via NPC bindings),
knowledge gating (`opt_password` × both NPCs), escalation (bouncer/knock
counters — Section 24.1), one-shot gags (`once` options), progress-aware
NPCs (`dlg_bouncer_after`, `dlg_drunk_happy`). Every NPC keeps a fallback
binding (15.2 lint) and every menu keeps an always-available farewell
(14.2.4 lint).
