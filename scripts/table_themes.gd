class_name TableThemes
extends RefCounted
## Table colour themes. To add one:
##   1. add a name to the Id enum
##   2. add a matching entry to THEMES (fg = foreground, bg = background)
## It shows up in the Table's theme dropdown automatically.

enum Id {
	BLACK_ON_WHITE,
	WHITE_ON_BLACK,
}

const THEMES := {
	Id.BLACK_ON_WHITE: { "fg": Color(0.13, 0.13, 0.13), "bg": Color(0.944, 0.944, 0.944, 1.0) },
	Id.WHITE_ON_BLACK: { "fg": Color(0.944, 0.944, 0.944, 1.0), "bg": Color(0.13, 0.13, 0.13) },
}


static func foreground(id: Id) -> Color:
	return THEMES[id]["fg"]


static func background(id: Id) -> Color:
	return THEMES[id]["bg"]
