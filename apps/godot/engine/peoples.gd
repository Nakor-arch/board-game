## Les six peuples (port de packages/shared/src/peoples.ts). L'ordre de IDS est celui de l'original.
extends RefCounted

const IDS: Array = ["sylvains", "fermiers", "nains", "nomades", "marchands", "orques"]

const IDENTITY := {
	"sylvains": {"id": "sylvains", "name": "Sylvains", "color": "#15803d", "theme": "Gardiens des forêts, patients et discrets."},
	"fermiers": {"id": "fermiers", "name": "Fermiers", "color": "#ca8a04", "theme": "Peuple des plaines, tenace et nourricier."},
	"nains": {"id": "nains", "name": "Nains", "color": "#64748b", "theme": "Bâtisseurs des montagnes, solides comme la pierre."},
	"nomades": {"id": "nomades", "name": "Nomades", "color": "#0891b2", "theme": "Voyageurs insaisissables, toujours en mouvement."},
	"marchands": {"id": "marchands", "name": "Marchands", "color": "#9333ea", "theme": "Négociants rusés qui font fructifier chaque échange."},
	"orques": {"id": "orques", "name": "Orques", "color": "#b91c1c", "theme": "Guerriers brutaux, forts dans la mêlée."},
}
