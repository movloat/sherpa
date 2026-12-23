-- Tiny "Did you mean?" helper: case-insensitive Levenshtein distance over ASCII identifiers.

const Suggest = {}

--- Levenshtein distance between two identifiers, ignoring case.
function Suggest.distance(left: string, right: string): number
	const a = string.lower(left)
	const b = string.lower(right)
	const aLength = #a
	const bLength = #b

	if aLength == 0 then
		return bLength
	end
	if bLength == 0 then
		return aLength
	end

	local previous: { number } = {}
	for index = 0, bLength do
		previous[index] = index
	end

	for i = 1, aLength do
		const current: { number } = { i }
		current[0] = i
		for j = 1, bLength do
			const cost = if string.byte(a, i) == string.byte(b, j) then 0 else 1
			current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
		end
		previous = current
	end

	return previous[bLength]
end

--- Distance threshold for an identifier: short inputs only tolerate one edit.
function Suggest.threshold(input: string): number
	if #input < 2 then
		return 0
	end
	if #input == 2 then
		return 1
	end
	return 2
end

--- Closest candidate within the threshold, or nil.
function Suggest.closest(input: string, candidates: { string }): string?
	const limit = Suggest.threshold(input)
	if limit == 0 then
		return nil
	end

	local best: string? = nil
	local bestDistance = limit + 1

	for _, candidate in candidates do
		if candidate ~= "" then
			const distance = Suggest.distance(input, candidate)
			if distance <= limit and distance < bestDistance then
				best = candidate
				bestDistance = distance
			end
		end
	end

	return best
end

return table.freeze(Suggest)
