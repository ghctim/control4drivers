-- Nex Playground (No-Control AV Source) - Control4 DriverWorks
-- Exposes an HDMI Audio/Video output for Watch routing with no IR/IP/Serial control.

local PROXY_BINDING_ID = 5001

local function dbg(msg)
  if Properties and Properties["Debug Mode"] == "On" then
    print("[Nex Playground AV] " .. tostring(msg))
  end
end

function OnDriverLateInit()
  dbg("Nex Playground AV Source initialized (No Control).")
end

function ReceivedFromProxy(idBinding, strCommand, tParams)
  -- Intentionally no-op: Nex Playground is controlled via its physical remote / motion camera.
  dbg("Ignored proxy command id=" .. tostring(idBinding) .. " cmd=" .. tostring(strCommand))
end
