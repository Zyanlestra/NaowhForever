-- How many times its budget a timed check may take before it fails. A budget is what the code
-- takes on a quiet desktop; CI runners and busy machines run slower and vary, so every check
-- allows twice its budget. NF_TIMING_SLACK=1 checks the bare budgets, to see whether a change
-- made something slower. Not a test itself (run-all.sh runs only test*.lua). Run from the repo
-- root.
--
--   local SLACK = dofile("Tools/regression/timing_slack.lua")
--   check("the list redrawn takes under 2 ms", ms < 2 * SLACK)
local DEFAULT = 2

local slack = tonumber(os.getenv("NF_TIMING_SLACK") or "")
if not slack or slack <= 0 then slack = DEFAULT end
return slack
