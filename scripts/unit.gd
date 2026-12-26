class_name Unit
extends RefCounted
## One fighter on the field.

var id := ""            # hero id, or the stage's id for a named foe
var name := ""
var cls := ""
var team := "enemy"     # player | ally | enemy
var hero := false
var lord := false
var boss := false
var ai := "charge"
var lv := 1
var exp := 0
var tier := 0
var path := ""          # promotions chosen so far: "", "a"/"b", then "aa", "ab", "ba", "bb"
var hp := 1
var mhp := 1
var mp := 0
var mmp := 0
var atk := 0
var def := 0
var mag := 0
var spd := 0
var weapon := ""
var armor := ""
var helmet := ""
var boots := ""
var acc := ""
var drop := ""
var x := 0
var y := 0
var dir := Vector2i(0, 1)
var acted := false
var status := {}        # name -> turns left
var buffs: Array = []   # {stat, amount, turns}
var look := {}
var actor: Node3D

func cell() -> Vector2i:
	return Vector2i(x, y)

func alive() -> bool:
	return hp > 0

func gear_ids() -> Array:
	return [weapon, armor, helmet, boots, acc]
