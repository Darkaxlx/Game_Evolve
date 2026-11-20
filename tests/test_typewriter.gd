@tool
extends McpTestSuite




func suite_name() -> String:
	return "typewriter"


func test_types_with_the_openings_pauses() -> void :
	var w: = Typewriter.new()
	w.add_line("Ab, cd.")
	w.advance(0.0)
	assert_eq(w.shown_lines(), PackedStringArray(["A"]), "the first character at once")
	w.advance(1.0 / ProtoConsole.TYPE_RATE + 0.001)
	w.advance(1.0 / ProtoConsole.TYPE_RATE + 0.001)
	assert_eq(w.shown_lines(), PackedStringArray(["Ab,"]))
	w.advance(ProtoConsole.COMMA_PAUSE * 0.5)
	assert_eq(w.shown_lines(), PackedStringArray(["Ab,"]), "a breath after the comma")
	w.advance(ProtoConsole.COMMA_PAUSE)
	assert_eq(w.shown_lines(), PackedStringArray(["Ab, "]))
	w.free()


func test_hurry_and_finished() -> void :
	var w: = Typewriter.new()
	var done: = [false]
	w.finished.connect( func() -> void : done[0] = true)
	var called: = [0]
	w.add_line("A long first line, typed slowly.")
	w.add_call( func() -> void : called[0] += 1)
	w.add_line("Second.")
	w.advance(0.0)
	w.hurry()
	assert_eq(w.shown_lines()[0], "A long first line, typed slowly.", "a click finishes the line")
	assert_true(w.is_typing(), "the rest is still to come")
	for i in 200:
		w.advance(0.05)
	assert_eq(called[0], 1, "calls run in order, once")
	assert_eq(w.shown_lines(), PackedStringArray(["A long first line, typed slowly.", "Second."]))
	assert_true(done[0], "finished once everything has typed")
	assert_false(w.is_typing())
	w.free()
