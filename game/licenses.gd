class_name Licenses
extends Control
## The page "Licenses" in the main menu, and the same text as LICENSES.txt beside every build (tools/notices.gd).

const NOTE := "Vampire Inbound is a free fan project. It is not affiliated with, endorsed by or sponsored by any manufacturer, navy, armed force or government. Names of real ships, aircraft and weapons are only used to describe the real hardware they stand for. All pictures, models, sounds and music were made for this game by its own code."

const PRIVACY := "Privacy: for quick matches and games by code the game connects to a server of Hexperience in Germany (Hetzner). The server sees your internet address and the name you play under, only as long as you are connected, to bring players together and pass their orders on. A game hosted for everybody shows the name and rank of its host in the list of open games, until the host leaves. Your career (experience, rank, medals) stays on your computer; others only see your rank. For the ladder of quick matches the server keeps your name, your rating and a hash of a random key that your game made, nothing else: no address, no email, no account. Nothing else is written down or kept, there is no tracking and there are no ads. Without searching, the main menu and battles against the computer only ask the server how many players are searching. Questions: the GitHub page or the itch.io page of the game."

const OWN := """Vampire Inbound

MIT License

Copyright (c) 2026 Hexperience

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."""

const DEJAVU := """DejaVu fonts (DejaVu Sans Condensed)

Copyright (c) 2003 by Bitstream, Inc. All Rights Reserved. Bitstream Vera is
a trademark of Bitstream, Inc. DejaVu changes are in public domain.

Permission is hereby granted, free of charge, to any person obtaining a copy
of the fonts accompanying this license ("Fonts") and associated
documentation files (the "Font Software"), to reproduce and distribute the
Font Software, including without limitation the rights to use, copy, merge,
publish, distribute, and/or sell copies of the Font Software, and to permit
persons to whom the Font Software is furnished to do so, subject to the
following conditions:

The above copyright and trademark notices and this permission notice shall
be included in all copies of one or more of the Font Software typefaces.

The Font Software may be modified, altered, or added to, and in particular
the designs of glyphs or characters in the Fonts may be modified and
additional glyphs or characters may be added to the Fonts, only if the fonts
are renamed to names not containing either the words "Bitstream" or the word
"Vera".

This License becomes null and void to the extent applicable to Fonts or Font
Software that has been modified and is distributed under the "Bitstream
Vera" names.

The Font Software may be sold as part of a larger software package but no
copy of one or more of the Font Software typefaces may be sold by itself.

THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF COPYRIGHT, PATENT,
TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL BITSTREAM OR THE GNOME
FOUNDATION BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, INCLUDING
ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL DAMAGES,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF
THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM OTHER DEALINGS IN THE
FONT SOFTWARE.

Except as contained in this notice, the names of Gnome, the Gnome
Foundation, and Bitstream Inc., shall not be used in advertising or
otherwise to promote the sale, use or other dealings in this Font Software
without prior written authorization from the Gnome Foundation or Bitstream
Inc., respectively. For further information, contact: fonts at gnome dot
org."""

const RULE := "\n\n------------------------------------------------------------------------------\n\n"

var done: Callable
var _box: ScrollContainer


## Everything that has to go with a copy of the game.
static func text() -> String:
	var all := [NOTE, PRIVACY, OWN, DEJAVU, "This game uses the Godot Engine.\n\n" + Engine.get_license_text()]
	var parts := ["Third-party components of the Godot Engine and their licenses:"]
	for c: Dictionary in Engine.get_copyright_info():
		var lines := [str(c.name)]
		for p: Dictionary in c.parts:
			for w: String in p.copyright: lines.append("  Copyright (c) " + w)
			lines.append("  License: " + str(p.license))
		parts.append("\n".join(lines))
	all.append("\n\n".join(parts))
	var info := Engine.get_license_info()
	var names := info.keys()
	names.sort()
	for n: String in names: all.append("License: %s\n\n%s" % [n, info[n]])
	return RULE.join(all) + "\n"


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_box = ScrollContainer.new()
	_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_box)
	var l := Label.new()
	l.text = text()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", Hud.FONT)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Hud.INK)
	_box.add_child(l)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var w := minf(size.x - 80, 1100.0)
	_box.position = Vector2((size.x - w) / 2, 110)
	_box.size = Vector2(w, size.y - 150)
	_box.get_child(0).custom_minimum_size.x = w - 20


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.045, 0.06, 0.97))
	draw_string(Hud.BOLD, Vector2(_box.position.x, 70), "LICENSES", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	var x := _close()
	var m := get_local_mouse_position()
	draw_rect(x, Color(0.12, 0.24, 0.28) if x.has_point(m) else Color(0.05, 0.11, 0.14))
	draw_rect(x, Color(1, 1, 1, 0.25), false, 2)
	draw_string(Hud.BOLD, x.position + Vector2(0, 31), "Back", HORIZONTAL_ALIGNMENT_CENTER, x.size.x, 20, Color.WHITE)


func _close() -> Rect2:
	return Rect2(_box.position.x + _box.size.x - 140, 34, 140, 46)


func _process(_d: float) -> void:
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _close().has_point(e.position):
		Sfx.play("click", -4.0, 0.0)
		done.call()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		done.call()
