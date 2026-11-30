extends Node
## Barramento global de eventos (autoload "Events").
##
## Sistemas independentes (HUD, áudio, câmera, progresso) escutam estes sinais
## em vez de se referenciarem diretamente. Isso mantém os módulos desacoplados:
## quem emite não precisa saber quem está ouvindo.

@warning_ignore_start("unused_signal")

# --- Jogador -----------------------------------------------------------------
signal player_spawned(player: Node3D)
signal player_jumped(player: Node3D, is_double: bool)
signal player_landed(player: Node3D, impact_speed: float)
signal player_died(player: Node3D, cause: StringName)
signal player_respawned(player: Node3D)
## Algo feriu o jogador (inimigo, fogo, bola de neve).
signal player_hurt(cause: StringName)

# --- Elementos de fase ------------------------------------------------------------
## Um coletável foi tocado; a sessão decide se ele é consumido (pickup.consume()).
signal pickup_touched(pickup: Node3D)
signal level_exit_reached

# --- Fase / sessão -----------------------------------------------------------
signal level_started(level: Node)
signal game_paused(paused: bool)

# --- Sistema -----------------------------------------------------------------
signal settings_changed
signal bindings_changed

@warning_ignore_restore("unused_signal")
