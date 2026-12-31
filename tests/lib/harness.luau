--!strict
-- Harness mínimo de tests en Luau puro (sin dependencias, corre en Lune).
-- Uso:
--   local Harness = require("../lib/harness")
--   local t, results = Harness.new()
--   t.describe("modulo", function()
--       t.it("hace algo", function()
--           t.expect(1 + 1).toBe(2)
--       end)
--   end)

local Harness = {}

export type Results = {
	passed: number,
	failed: number,
	failures: { string },
}

export type Expect = {
	toBe: (any) -> (),
	toEqual: (any) -> (),
	toBeTruthy: () -> (),
	toBeFalsy: () -> (),
	toContain: (any) -> (),
}

export type Context = {
	describe: (string, () -> ()) -> (),
	it: (string, () -> ()) -> (),
	expect: (any) -> Expect,
}

export type Module = {
	new: () -> (Context, Results),
}

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function describeValue(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

function Harness.new(): (Context, Results)
	local results: Results = { passed = 0, failed = 0, failures = {} }
	local suitePath: { string } = {}

	local function fullName(name: string): string
		local parts = table.clone(suitePath)
		table.insert(parts, name)
		return table.concat(parts, " > ")
	end

	local t: any = {}

	function t.describe(name: string, body: () -> ())
		table.insert(suitePath, name)
		local ok, err = pcall(body)
		if not ok then
			results.failed += 1
			local label = table.concat(suitePath, " > ")
			table.insert(results.failures, label .. ": " .. tostring(err))
			print("FAIL  " .. label .. ": " .. tostring(err))
		end
		table.remove(suitePath)
	end

	function t.it(name: string, body: () -> ())
		local label = fullName(name)
		local ok, err = pcall(body)
		if ok then
			results.passed += 1
			print("  ok  " .. label)
		else
			results.failed += 1
			table.insert(results.failures, label .. ": " .. tostring(err))
			print("FAIL  " .. label .. ": " .. tostring(err))
		end
	end

	function t.expect(actual: any): Expect
		local function fail(message: string): ()
			error(message, 2)
		end

		return {
			toBe = function(expected: any)
				if actual ~= expected then
					fail(
						"esperaba "
							.. describeValue(expected)
							.. ", recibio "
							.. describeValue(actual)
					)
				end
			end,
			toEqual = function(expected: any)
				if not deepEqual(actual, expected) then
					fail(
						"esperaba "
							.. describeValue(expected)
							.. ", recibio "
							.. describeValue(actual)
					)
				end
			end,
			toBeTruthy = function()
				if not actual then
					fail("esperaba un valor truthy, recibio " .. describeValue(actual))
				end
			end,
			toBeFalsy = function()
				if actual then
					fail("esperaba un valor falsy, recibio " .. describeValue(actual))
				end
			end,
			toContain = function(needle: any)
				if type(actual) == "string" and type(needle) == "string" then
					if string.find(actual, needle, 1, true) == nil then
						fail(
							"esperaba que "
								.. describeValue(actual)
								.. " contenga "
								.. describeValue(needle)
						)
					end
					return
				end
				if type(actual) == "table" then
					if table.find(actual, needle) == nil then
						fail("esperaba que la tabla contenga " .. describeValue(needle))
					end
					return
				end
				fail("toContain solo aplica a string o tabla")
			end,
		}
	end

	return t :: Context, results
end

return Harness
