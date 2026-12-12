--!strict
local test = require("@std/test")

local ui = require("@utils/ui")

test.suite("ui.normalizeAnswer", function(suite)
	suite:case("strips the CRLF that Lute keeps on Windows", function(assert)
		assert.eq(ui.normalizeAnswer("y\r\n"), "y")
	end)

	suite:case("strips a bare newline", function(assert)
		assert.eq(ui.normalizeAnswer("yes\n"), "yes")
	end)

	suite:case("keeps an empty answer empty", function(assert)
		assert.eq(ui.normalizeAnswer("\r\n"), "")
		assert.eq(ui.normalizeAnswer(""), "")
	end)

	suite:case("trims surrounding whitespace", function(assert)
		assert.eq(ui.normalizeAnswer("  y  "), "y")
	end)

	suite:case("keeps inner spaces of a project name", function(assert)
		assert.eq(ui.normalizeAnswer("my project\r\n"), "my project")
	end)
end)

test.suite("ui.splitAnswers", function(suite)
	suite:case("a typed answer with a newline yields one answer", function(assert)
		local answers = ui.splitAnswers("y\n")
		assert.eq(#answers, 1)
		assert.eq(answers[1], "y")
	end)

	suite:case("a piped script yields one answer per line", function(assert)
		local answers = ui.splitAnswers("y\r\ndemo project\r\n1\r\n")
		assert.eq(#answers, 3)
		assert.eq(answers[1], "y")
		assert.eq(answers[2], "demo project")
		assert.eq(answers[3], "1")
	end)

	suite:case("a blank line is kept as an empty answer", function(assert)
		local answers = ui.splitAnswers("y\r\n\r\n1\r\n")
		assert.eq(#answers, 3)
		assert.eq(answers[2], "")
	end)

	suite:case("an answer without a trailing newline is kept", function(assert)
		local answers = ui.splitAnswers("demo")
		assert.eq(#answers, 1)
		assert.eq(answers[1], "demo")
	end)

	suite:case("empty input yields no answers", function(assert)
		assert.eq(#ui.splitAnswers(""), 0)
	end)
end)

return true
