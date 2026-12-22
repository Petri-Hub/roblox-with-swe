-- How code reports that it asked for something only Studio has. The reason is remembered,
-- so a test still fails when a `pcall` or `toThrow` catches the error.
local stop = { reason = nil :: string? }

function stop.because(reason: string): never
	local line = `{reason}: run make test-on-system`
	stop.reason = stop.reason or line
	error(line, 0)
end

function stop.engine(what: string): never
	return stop.because(`this spec uses {what}, which needs the engine`)
end

function stop.unsupported(what: string): never
	return stop.because(`make test does not support {what}`)
end

return stop
