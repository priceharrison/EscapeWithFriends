extends Node
## EconomyManager (Technical Design Document section 2.1 / 9; Networking
## Architecture document section 4)
##
## Single source of truth for the team's run-scoped cash total.
##
## IMPORTANT: per the Networking Architecture document's authority model,
## this MUST be host-authoritative once real multiplayer is wired in --
## clients request changes via RPC, the host validates and broadcasts the
## new total. This is the one system where a bad or malicious client could
## otherwise break the game's stakes for everyone (free money).
##
## M0 SCOPE NOTE: add_cash() below just mutates locally. The host-authoritative
## RPC flow is a Roadmap M3 task -- it doesn't make sense to build the
## authority pattern before there's an actual economy loop to protect.

signal team_cash_changed(new_total: int)

var team_cash: int = 0


func add_cash(amount: int) -> void:
	# TODO (Roadmap M3): route this through the host via RPC instead of
	# mutating locally on every peer. See Networking Architecture document
	# section 4 ("Authority Model") before changing this.
	team_cash += amount
	team_cash_changed.emit(team_cash)


func reset_run_cash() -> void:
	team_cash = 0
	team_cash_changed.emit(team_cash)
